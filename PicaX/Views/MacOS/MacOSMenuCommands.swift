#if os(macOS)
import SwiftUI

struct MacOSMenuCommands: Commands {
    @ObservedObject var router: MacOSAppRouter
    @ObservedObject var downloadService: DownloadService
    @ObservedObject var appLock: AppLockService
    @FocusedValue(\.macOSReaderActions) private var readerActions

    var body: some Commands {
        CommandGroup(after: .appInfo) {
            Button("检查更新…") {
                router.trigger(.checkForUpdates)
            }

            Button("查看更新日志…") {
                router.trigger(.showReleaseNotes)
            }

            if appLock.isEnabled {
                Divider()
                Button("立即锁定 PicaX") {
                    appLock.lockNow()
                }
                .keyboardShortcut("l", modifiers: [.control, .command])
            }
        }

        CommandGroup(after: .newItem) {
            Button("打开漫画链接…") {
                router.trigger(.openLink)
            }
            .keyboardShortcut("l", modifiers: .command)

            Button("输入 JM 车牌号…") {
                router.trigger(.openJMComicID)
            }
            .keyboardShortcut("l", modifiers: [.shift, .command])

            Button("导入本地漫画…") {
                router.trigger(.importLocalComic)
            }
            .keyboardShortcut("i", modifiers: .command)

            Divider()

            Button("在访达中打开下载目录") {
                if let url = downloadService.downloadsRootDirectoryURL() {
                    MacOSDesktopService.openDirectoryInFinder(url)
                }
            }
            .keyboardShortcut("o", modifiers: [.shift, .command])
        }

        CommandMenu("前往") {
            ForEach(MacOSSidebarDestination.browseDestinations) { destination in
                Button(destination.title) {
                    router.navigate(to: destination)
                }
                .keyboardShortcut(KeyEquivalent(destination.shortcutDigit), modifiers: .command)
            }

            Button("聚焦搜索") {
                router.trigger(.focusSearch)
            }
            .keyboardShortcut("f", modifiers: .command)

            Divider()

            ForEach(MacOSSidebarDestination.libraryDestinations) { destination in
                Button(destination.title) {
                    router.navigate(to: destination)
                }
                .keyboardShortcut(KeyEquivalent(destination.shortcutDigit), modifiers: [.option, .command])
            }
        }

        CommandMenu("阅读") {
            Button("上一页") {
                readerActions?.onPreviousPage()
            }
            .disabled(readerActions == nil)

            Button("下一页") {
                readerActions?.onNextPage()
            }
            .disabled(readerActions == nil)

            Divider()

            Button("上一章") {
                readerActions?.onPreviousChapter()
            }
            .keyboardShortcut("[", modifiers: .command)
            .disabled(readerActions?.canLoadPreviousChapter != true)

            Button("下一章") {
                readerActions?.onNextChapter()
            }
            .keyboardShortcut("]", modifiers: .command)
            .disabled(readerActions?.canLoadNextChapter != true)

            Divider()

            Button("放大") {
                readerActions?.onZoomIn()
            }
            .keyboardShortcut("+", modifiers: .command)
            .disabled(readerActions == nil)

            Button("缩小") {
                readerActions?.onZoomOut()
            }
            .keyboardShortcut("-", modifiers: .command)
            .disabled(readerActions == nil)

            Button("实际大小") {
                readerActions?.onResetZoom()
            }
            .keyboardShortcut("0", modifiers: .command)
            .disabled(readerActions == nil)

            Divider()

            Button(readerActions?.isAutoPaging == true ? "停止自动翻页" : "开始自动翻页") {
                readerActions?.onToggleAutoPaging()
            }
            .disabled(readerActions == nil)

            Button(readerActions?.isUIHidden == true ? "显示控制栏" : "隐藏控制栏") {
                readerActions?.onToggleUI()
            }
            .disabled(readerActions == nil)

            Button("切换单页 / 双页跨页") {
                readerActions?.onToggleDualPage()
            }
            .keyboardShortcut("d", modifiers: [.shift, .command])
            .disabled(readerActions == nil)

            Divider()

            Button("章节目录…") {
                readerActions?.onShowChapters()
            }
            .keyboardShortcut("c", modifiers: [.shift, .command])
            .disabled(readerActions == nil)

            Button("页级书签…") {
                readerActions?.onShowBookmarks()
            }
            .keyboardShortcut("b", modifiers: .command)
            .disabled(readerActions == nil)

            Button("快捷阅读设置…") {
                readerActions?.onShowQuickSettings()
            }
            .keyboardShortcut("r", modifiers: [.shift, .command])
            .disabled(readerActions == nil)

            Divider()

            Button("进入 / 退出全屏") {
                MacOSDesktopService.toggleKeyWindowFullScreen()
            }
            .keyboardShortcut("f", modifiers: [.control, .command])
        }
    }
}
#endif
