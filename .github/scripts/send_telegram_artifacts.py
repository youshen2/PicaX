#!/usr/bin/env python3

"""Publish unsigned builds to Telegram, splitting oversized multipart requests."""

from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import subprocess
import sys
import time
from urllib.parse import quote


# Leave room for multipart boundaries, filenames and the UTF-8 caption.
MAX_BATCH_BYTES = 49_000_000
ARTIFACTS = (
    "PicaX-unsigned.ipa",
    "PicaX-with-watch-unsigned.ipa",
    "PicaX-WatchApp-unsigned.zip",
    "PicaX.dmg",
)


class UploadTooLarge(RuntimeError):
    pass


def telegram(method: str, fields: dict[str, str], files: dict[str, Path] | None = None):
    command = [
        "curl", "--silent", "--show-error", "--connect-timeout", "15",
        "--max-time", "600" if files else "60", "--write-out", "\\n%{http_code}",
        f"https://api.telegram.org/bot{os.environ['TELEGRAM_BOT_TOKEN']}/{method}",
        "--form-string", f"chat_id={os.environ['TELEGRAM_CHAT_ID']}",
    ]
    for name, value in fields.items():
        command.extend(["--form-string", f"{name}={value}"])
    for name, path in (files or {}).items():
        command.extend(["--form", f"{name}=@{path};type=application/octet-stream"])

    for attempt in range(2):
        response = subprocess.run(command, capture_output=True, text=True)
        body, _, status = response.stdout.rpartition("\n")
        if status == "413":
            raise UploadTooLarge("HTTP 413")
        if response.returncode:
            raise RuntimeError(f"Telegram {method} 请求失败，curl 退出码 {response.returncode}")
        try:
            data = json.loads(body)
        except json.JSONDecodeError:
            raise RuntimeError(f"Telegram {method} 返回 HTTP {status}，响应不是 JSON") from None
        if data.get("ok"):
            return data["result"]
        description = data.get("description", "未知错误")
        if data.get("error_code") == 413 or "file is too big" in description.lower():
            raise UploadTooLarge(description)
        retry_after = data.get("parameters", {}).get("retry_after")
        if attempt == 0 and status == "429" and retry_after:
            time.sleep(retry_after)
            continue
        raise RuntimeError(f"Telegram {method} 返回 HTTP {status}，{description}")


def upload(batch: list[Path], caption: str | None) -> int:
    fields = {"disable_notification": "true" if caption is None else "false"}
    if len(batch) == 1:
        if caption is not None:
            fields["caption"] = caption
        return telegram("sendDocument", fields, {"document": batch[0]})["message_id"]

    files = {f"artifact_{index}": path for index, path in enumerate(batch)}
    media = [{"type": "document", "media": f"attach://{name}"} for name in files]
    if caption is not None:
        media[0]["caption"] = caption
    fields["media"] = json.dumps(media, ensure_ascii=False)
    return telegram("sendMediaGroup", fields, files)[0]["message_id"]


def download_links(paths: list[Path], release: bool) -> str:
    repo = f"{os.environ['GITHUB_SERVER_URL']}/{os.environ['GITHUB_REPOSITORY']}"
    if release:
        tag = quote(os.environ["GITHUB_REF_NAME"], safe="")
        return "\n".join(f"{repo}/releases/download/{tag}/{path.name}" for path in paths)
    names = "\n".join(path.name for path in paths)
    return f"{names}\n{repo}/actions/runs/{os.environ['GITHUB_RUN_ID']}"


def publish(paths: list[Path], caption: str, release: bool) -> None:
    sizes = {path: path.stat().st_size for path in paths}
    first_id = None
    oversized = []

    def send_batch(batch: list[Path]) -> None:
        nonlocal first_id
        size = sum(sizes[path] for path in batch)
        if size <= MAX_BATCH_BYTES:
            print(f"上传 {size:,} 字节：{', '.join(path.name for path in batch)}")
            try:
                message_id = upload(batch, caption if first_id is None else None)
            except UploadTooLarge as error:
                print(f"::warning::Telegram 拒绝本批附件，{error}")
            else:
                if first_id is None:
                    first_id = message_id
                return

        if len(batch) == 1:
            oversized.append(batch[0])
            return
        # Split only the rejected batch, keeping the two iOS builds together when possible.
        middle = len(batch) // 2
        send_batch(batch[:middle])
        send_batch(batch[middle:])

    send_batch(paths)
    if oversized:
        text = "以下文件超过 Telegram 上传限制，请从 GitHub 下载：\n" + download_links(oversized, release)
        result = telegram("sendMessage", {
            "text": f"{caption}\n\n{text}" if first_id is None else text,
            "disable_notification": "true" if first_id is not None else "false",
        })
        if first_id is None:
            first_id = result["message_id"]

    if release:
        telegram("pinChatMessage", {"message_id": str(first_id), "disable_notification": "false"})


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--caption", type=Path, required=True)
    parser.add_argument("--release", action="store_true")
    args = parser.parse_args()
    for secret in ("TELEGRAM_BOT_TOKEN", "TELEGRAM_CHAT_ID"):
        if not os.environ.get(secret):
            print(f"::error::缺少 Actions Secret：{secret}", file=sys.stderr)
            return 1
    paths = [Path("telegram-assets") / name for name in ARTIFACTS]
    try:
        publish(paths, args.caption.read_text(encoding="utf-8").rstrip("\n"), args.release)
    except (OSError, RuntimeError) as error:
        print(f"::error::{error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
