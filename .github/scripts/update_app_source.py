#!/usr/bin/env python3
"""Update the LiveContainer source from the published standalone iOS IPA."""

import argparse
import hashlib
import json
from pathlib import Path
import plistlib
from zipfile import ZipFile


def update_source(source: Path, release: dict, ipa: Path) -> None:
    catalog = json.loads(source.read_text(encoding="utf-8"))
    app = catalog["apps"][0]
    asset = next(a for a in release["assets"] if a["name"] == "PicaX-unsigned.ipa")
    digest = hashlib.sha256(ipa.read_bytes()).hexdigest()
    if asset["size"] != ipa.stat().st_size or (asset.get("digest") and asset["digest"] != f"sha256:{digest}"):
        raise ValueError("IPA does not match the published asset")

    with ZipFile(ipa) as package:
        info = plistlib.loads(package.read("Payload/PicaX.app/Info.plist"))
        notes = package.read("Payload/PicaX.app/ReleaseNotes.md").decode("utf-8").strip()
    version = info["CFBundleShortVersionString"]
    if info["CFBundleIdentifier"] != app["bundleIdentifier"] or release["tag_name"] != f"v{version}":
        raise ValueError("IPA bundle identifier or version does not match the release")

    app["versions"] = [{
        "version": version,
        "buildNumber": str(info["CFBundleVersion"]),
        "date": release["published_at"],
        "localizedDescription": notes,
        "downloadURL": asset["browser_download_url"],
        "size": asset["size"],
        "minOSVersion": info["MinimumOSVersion"],
        "sha256": digest,
    }]
    source.write_text(json.dumps(catalog, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("release", type=Path)
    parser.add_argument("ipa", type=Path)
    args = parser.parse_args()
    update_source(Path("app.json"), json.loads(args.release.read_text(encoding="utf-8")), args.ipa)
