# PicaX

[![License](https://img.shields.io/github/license/youshen2/PicaX)](https://github.com/youshen2/PicaX/blob/master/LICENSE)
[![Download](https://img.shields.io/github/v/release/youshen2/PicaX)](https://github.com/youshen2/PicaX/releases)
[![stars](https://img.shields.io/github/stars/youshen2/PicaX)](https://github.com/youshen2/PicaX/stargazers)

PicaX 是一个使用 SwiftUI 构建的多漫画源阅读客户端，面向 iOS、watchOS、macOS 和 visionOS。项目以原生 Apple 平台体验为目标，把漫画源登录、浏览、搜索、收藏、阅读、下载、阅读统计、备份迁移和本地数据管理集中在一个应用里。

[![Android Version](https://img.shields.io/badge/Android-安卓版本-26Aaa1?style=for-the-badge&logo=android&logoColor=white)](https://github.com/youshen2/PicaX-Android)
[![Telegram Group](https://img.shields.io/badge/Telegram-加入群组-26A5E4?style=for-the-badge&logo=telegram&logoColor=white)](https://t.me/pica_x)

## 下载

<a href="https://github.com/youshen2/PicaX/releases">
<img src="https://user-images.githubusercontent.com/69304392/148696068-0cfea65d-b18f-4685-82b5-329a330b1c0d.png"
alt="Get it on GitHub" align="center" height="80" /></a>

使用 LiveContainer 时，在「源」中添加 [PicaX 应用源](https://raw.githubusercontent.com/youshen2/PicaX/main/app.json) 即可安装和更新 iOS 独立版。每次发布正式版后，GitHub Actions 会自动更新该源。

## 系统兼容性

| 平台 / 系统 | 支持情况 |
| --- | --- |
| iOS 15.2 | 支持主应用核心功能 |
| iOS 16.0 | 使用兼容导航实现，支持主应用核心功能 |
| iOS 16.1+ | 支持下载进度 Live Activity |
| iOS 17+ | 启用 SwiftUI `NavigationStack` 导航能力 |
| iOS 26+ | 在上述功能基础上启用 Liquid Glass 视觉效果 |
| watchOS 9+ | 支持配套 Apple Watch 应用。 |

主应用最低部署版本为 iOS 15.2。Live Activity 扩展最低需要 iOS 16.1，但不会阻止主应用安装或运行在 iOS 15.2 至 iOS 16.0。

## 支持的漫画源

- PicACG
- JMComic
- NHentai
- E-Hentai / ExHentai
- Hitomi
- 绅士漫画
- 拷贝漫画（主应用与 Apple Watch 均可浏览公开作品、搜索、按题材筛选和分章阅读，主应用支持本地收藏和下载）

## 已有功能

### 账号与来源

- 多平台账号管理，支持 API 登录、网页登录、Cookie / User-Agent 保存与复用。
- 每个漫画源都有独立的前端地址配置，便于随时进行修改。

### 浏览、搜索与发现

- 支持按来源进入随机、最新和排行榜等入口。
- 分类页支持按来源加载分类，并跳转到对应搜索结果。
- 搜索页支持单平台搜索和多平台聚合搜索。
- 搜索关键词支持 `/` 合并、`&` 组合和中英文括号嵌套；括号优先，`&` 优先于 `/`。例如 `(A/B)&C` 等价于 `A&C/B&C`，标签本身包含括号或运算符时可使用双引号包住。
- 可用 `category:冒险 & 旅行` 在 PicACG 指定分类并搜索关键词。E-Hentai、NHentai 支持带空格的标签值，例如 `artist:"alpha beta" & language:english`。Hitomi 先对词条索引取交集，再分页展示。
- JMComic 和绅士漫画按空格提交组合词。拷贝漫画以题材或首个关键词查询，其余词条在每页返回的标题、作者和题材中匹配。
- 支持 PicACG、NHentai、JMComic 等来源的高级排序选项，NHentai 和 E-Hentai 支持语言过滤。
- 搜索历史可记录关键词、来源、高级选项和断点；搜索工具菜单可保存、命名、置顶常用搜索。
- 搜索工具菜单提供表达式组合预览和逐平台请求进度，结果分批显示，失败请求可按平台单独重试。
- 搜索工具菜单可查看多源版本，展示各来源的语言和页数；长按条目可保持独立或指定共同分组，详情页提供其他来源入口。
- 支持剪贴板漫画链接和JM车牌号检测、打开分享链接、JM 车牌号直达详情。

### 详情、收藏与评论

- 漫画详情页展示封面、标题、作者 / 上传者、分类、标签、页数、热度、章节等信息。
- 支持本地收藏和各来源云端收藏夹。
- 支持评论区加载；支持的来源可发送评论或加载章节评论。
- 支持按标签继续浏览同类漫画。
- 列表可显示阅读进度、收藏状态、标签和热度，并可隐藏已读内容。
- 支持通用屏蔽词和 JMComic 专用屏蔽词，可逐条编辑和启停；应用通用屏蔽的列表显示屏蔽数量、命中规则，并可临时查看本页内容。

### 阅读器

- 在阅读或下载设置中选择画质增强模型。内置四款 Waifu2x 模型，可按需下载微量降噪和中度降噪版（每款约 2.2 MB）。iOS 18 及以上、macOS 和 visionOS 还可下载 [Real-CUGAN 2× SE](https://github.com/aiden0rchad/Waifu2x-Mac/blob/bba74ed48a5dce21258c4845325d1f8eaebc4ac1/docs/models.md)（每款约 2.6 MB）。线条清晰的图可选「保留线稿」，压缩噪点明显的图可试「强力降噪」。安装后在本机处理，阅读、下载和批量增强共用模型。
- iOS 16 及以上、macOS 和 visionOS 可下载 [Real-ESRGAN Anime 6B](https://huggingface.co/ddutchie/archwiz-upscalers)（约 8.3 MB）。适合彩漫和插画，按图块放大 4 倍后缩至 2 倍输出。处理较慢，密集的黑白网点容易被平滑。
- 同一入口提供 [MangaJaNai V1 1200p](https://github.com/the-database/MangaJaNai)（约 67.2 MB，[CC BY-NC 4.0](https://creativecommons.org/licenses/by-nc/4.0/)，仅限非商业使用）。适合带网点的黑白漫画，建议下载时或批量增强。应用在本机将 [ONNX 权重](https://huggingface.co/haesslerian/MangaJaNai_V1_ONNX) 转为半精度，分块放大 4 倍后以 2 倍输出。识别到彩页会自动改用内置 Waifu2x 轻度降噪。
- 支持竖向连续滚动、竖向分页、左到右分页、右到左分页。
- 支持章节切换、章节列表 Sheet、阅读列表 Sheet、阅读进度和阅读历史保存。
- 阅读器工具栏提供页级书签，可保存多个章节位置、页面缩略图和备注；在线与离线阅读共用书签，整本连续阅读支持跨章节跳转。
- 支持批量阅读，把已下载漫画或收藏夹内漫画组成临时阅读列表，阅读器内可上一本 / 下一本切换，也可从阅读列表删除条目。
- 支持点按翻页、自动翻页、两指缩放、双击缩放、长按临时缩放。
- 支持图片预加载、加载重试、深色模式降低图片亮度、图片间距、首图顶部留白和末图底部留白等。
- 支持章节末尾显示评论，已下载漫画会优先使用本地保存的章节评论。
- 支持页码、进度浮层、时间电量浮层、状态栏隐藏和 UI 显隐设置；iOS 26+ 使用液态玻璃背景，旧系统自动回退为常规材质。

### 下载与本地阅读

- 支持按章节下载漫画，可选择下载全部或部分章节。
- 支持下载详情评论和章节评论。
- 下载页支持平台筛选、完成状态筛选、排序和删除。
- 已下载漫画可离线阅读，阅读列表只包含已下载章节。
- 长按下载条目可检查完整性，按章节列出缺失或损坏页，并仅下载有问题的页面；本地导入文件可通过原文件重新导入恢复。
- 下载页可从系统文件选择器导入 ZIP、CBZ 和 PDF，图片按文件名自然排序，PDF 转为阅读页面且可设置分辨率。导入漫画使用独立本地来源，接入离线书库、进度、书签和阅读统计。ZIP / CBZ 图片解压总大小上限为 2 GB。
- 已下载漫画支持阅读全部。
- 已下载漫画支持长按以 ZIP 导出。
- 首页可显示最近下载记录。

### 统计、历史与首页

- 阅读历史记录章节、页码和进度，支持清空历史或只清空阅读进度。
- 阅读时长统计支持今日、累计、单本详情和趋势图。

### 应用保护

- iOS 的「设置 → App 行为 → 应用锁」支持 Face ID、Touch ID 或设备密码验证；启动需解锁，后台锁定时间可选立即、1 分钟、5 分钟或 15 分钟。
- 离开应用立即遮挡内容，锁定界面覆盖已打开的弹窗，解锁后保留导航位置。
- 漫画详情平滑过渡支持在快速右滑返回后恢复底部标签栏。

### 网络与内置代理

- 「设置 → 网络与代理」提供直连、代理服务器、内置代理三种线路，原有 HTTP 代理地址和端口会自动迁移。
- 内置代理沿用 PicaV 的进程内实现，使用 Yams 6.2.2 解析 Clash YAML，支持从文件、粘贴文本和 HTTPS 订阅链接导入，并提供节点选择、删除、连通性检查和导入结果说明。
- 支持 HTTP、SOCKS5、Shadowsocks（AES-GCM / ChaCha20-Poly1305）、VMess（alterId=0、AEAD TCP）和 Trojan（TCP + TLS）；导入结果会列出不支持的传输配置。
- 平台接口、登录接口、漫画图片、漫画下载、标签翻译更新和应用更新请求使用所选线路。可开启读取请求返回 HTTP 403 时按列表切换节点并重试。
- iOS 17+、macOS 和 visionOS 的网页登录通过本地代理桥接使用所选线路；iOS 15.2 / 16 的内置代理可用于接口、图片和漫画下载，网页登录会提示系统版本要求。
- 节点密钥及代理服务器凭据使用系统钥匙串保存，代理配置保留在本机；代理配置或连接失败时会中断请求。订阅地址只用于当次获取，YAML 大小限制为 5 MB，可选择订阅获取线路。

### 数据、备份与迁移

- 常用搜索、页级书签和版本分组随设置备份，可合并恢复；本地导入的文件随已下载漫画备份。
- 支持导出导入 `.picax` 备份，可选择账号、设置、本地收藏、阅读历史、阅读时长、搜索历史、屏蔽词和已下载漫画。
- 支持从 PicaComic 备份导入，覆盖账号、设置、下载、历史记录、本地收藏、搜索记录和屏蔽词等兼容数据。

## 相比原 PicaComic 更多的功能

相对原项目 `PicaComic` README 中列出的浏览、在线阅读、下载、本地 / 云端收藏、数据同步和阅读历史，PicaX 目前额外补充了：

- 原生 SwiftUI / Apple 平台 UI，以及 iOS 26+ Liquid Glass 适配。
- 阅读时长统计、单本趋势、首页阅读时长卡片和低于阈值不记录设置。
- 批量阅读：已下载、云端收藏夹、本地收藏夹等列表可直接阅读全部，并在阅读器内切换上一本 / 下一本。
- 搜索补全：NHentai 平台的搜索补全。
- 已下载漫画 ZIP 导出，并支持自定义 ZIP 文件名格式。
- PicaComic 备份迁移入口，导入前预览并支持覆盖 / 合并。
- 下载评论区、下载限速、下载高级筛选、离线阅读全部。
- 本地 `.picax` 精细化备份导出 / 导入，支持选择备份内容。
- 更详细的设置项。

## 构建

1. 克隆仓库：

   ```bash
   git clone https://github.com/youshen2/PicaX.git
   cd PicaX
   ```

2. 使用 Xcode 打开项目：

   ```bash
   open PicaX.xcodeproj
   ```

3. 选择 `PicaX` scheme，并选择 iOS 模拟器、真机、macOS 或 visionOS 目标进行构建运行。

项目当前部署目标为 iOS 15.2 / watchOS 9.0 / macOS 26.0 / visionOS 26.0，Live Activity 扩展的部署目标为 iOS 16.1。构建完整的 iPhone Duo 适配版本需要 Xcode 27 或更高版本（Swift 6.4 及以上，iOS SDK 27.1 及以上）。生成的 iOS 主应用仍可运行在 iOS 15.2 及更高版本。

### Telegram CI 发布

主分支构建成功后，GitHub Actions 会汇总上一次成功编译到本次编译之间的 Commit，并通过 Telegram Bot 将以下 4 个未签名产物发送到频道。

- `PicaX-unsigned.ipa`
- `PicaX-with-watch-unsigned.ipa`
- `PicaX-WatchApp-unsigned.zip`
- `PicaX.dmg`

普通构建和版本发布都按附件总大小分批，每批最多 49 MB，为表单和说明文字预留空间。收到 HTTP 413 时，机器人会继续拆分该批附件。单个文件超限时，机器人会发出对应的 Actions 构建页或 Release 文件下载链接。

首条消息附带提交摘要或版本更新说明，后续批次静默发送。摘要过长时会注明省略的 Commit 数量，并附上 Actions 链接。外部 Fork 发起的 Pull Request 只构建和保存产物。

版本标签由 GitHub Release 发布流程统一推送。所有批次发送成功后，机器人会置顶带更新说明的首条消息，需要频道的置顶消息权限。实际通知取决于订阅者的频道通知设置。

配置方式：

1. 通过 Telegram 的 `@BotFather` 创建机器人并取得 Bot Token。
2. 将机器人添加为目标频道管理员，并授予发布消息权限。
3. 在 GitHub 仓库的 `Settings > Secrets and variables > Actions` 中添加以下 Repository secrets：
   - `TELEGRAM_BOT_TOKEN`：机器人 Token。
   - `TELEGRAM_CHAT_ID`：频道标识；公开频道可填写 `@频道用户名`，私有频道可填写 `-100` 开头的数字 ID。

如果任一 Secret 缺失、机器人没有频道发布权限或 Telegram 发送失败，对应的 Telegram 任务会失败并显示原因。

## 特别鸣谢

[![Readme Card](https://github-readme-stats.vercel.app/api/pin/?username=ccbkv&repo=PicaComic)](https://github.com/ccbkv/PicaComic)

本项目参考的原始多源漫画客户端之一。

[![Readme Card](https://github-readme-stats.vercel.app/api/pin/?username=Pacalini&repo=PicaComic)](https://github.com/Pacalini/PicaComic)

原项目的原 fork，提供了可参考的跨平台功能与 README 信息。

[![Readme Card](https://github-readme-stats.vercel.app/api/pin/?username=tonquer&repo=JMComic-qt)](https://github.com/tonquer/JMComic-qt)

JMComic 图片重组相关实现的重要参考。

[![Readme Card](https://github-readme-stats.vercel.app/api/pin/?username=EhTagTranslation&repo=Database)](https://github.com/EhTagTranslation/Database)

E-Hentai 标签中文翻译数据来源。

各漫画源网站及其社区维护者。

## 免责声明

本项目仅用于学习与个人使用，请在下载后 24 小时内删除。

应用中展示的漫画内容、账号系统和平台数据均来自对应漫画源，版权与服务条款归各平台及其权利方所有。请遵守当地法律法规和对应平台规则。

## 协议

本项目使用 Mozilla Public License 2.0 开源，详见 [LICENSE](LICENSE)。
