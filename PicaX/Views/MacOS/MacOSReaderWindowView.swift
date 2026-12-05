#if os(macOS)
import AppKit
import SwiftUI

struct MacOSReaderWindowView: View {
    @EnvironmentObject private var router: MacOSAppRouter
    @AppStorage(MacOSSettingsKey.readerWindowFloatingByDefault) private var floatingByDefault = false
    @State private var isWindowFloating = false
    @State private var resolvedWindow: NSWindow?

    let windowID: UUID
    private let contentService = ComicContentService()

    var body: some View {
        Group {
            if let payload = router.readerPayload(for: windowID) {
                NavigationStack {
                    readerDestination(for: payload)
                        .toolbar {
                            ToolbarItemGroup(placement: .automatic) {
                                Button {
                                    isWindowFloating.toggle()
                                    applyWindowLevel()
                                } label: {
                                    Label(
                                        isWindowFloating ? "取消置顶" : "窗口置顶",
                                        systemImage: isWindowFloating ? "pin.fill" : "pin"
                                    )
                                }
                                .help(isWindowFloating ? "取消阅读器窗口置顶" : "使阅读器窗口保持在其他窗口上方")

                                Button {
                                    resolvedWindow?.toggleFullScreen(nil)
                                } label: {
                                    Label("全屏阅读", systemImage: "arrow.up.left.and.arrow.down.right")
                                }
                                .help("切换全屏阅读 (⌃⌘F)")
                            }
                        }
                }
                .navigationTitle(payload.windowTitle)
            } else {
                ContentUnavailableView(
                    "阅读会话已结束",
                    systemImage: "book.closed",
                    description: Text("可以从主窗口重新打开漫画阅读。")
                )
            }
        }
        .frame(minWidth: 680, idealWidth: 1080, minHeight: 540, idealHeight: 820)
        .background {
            MacOSWindowAccessor { window in
                if resolvedWindow !== window {
                    resolvedWindow = window
                    window.isRestorable = false
                    applyWindowLevel()
                }
            }
        }
        .onAppear {
            isWindowFloating = floatingByDefault
            applyWindowLevel()
        }
        .onDisappear {
            resolvedWindow?.level = .normal
            router.removeReader(windowID)
        }
    }

    @ViewBuilder
    private func readerDestination(for payload: MacOSReaderWindowPayload) -> some View {
        switch payload {
        case .online(let detail, let chapterIndex, let ignoresHistoryProgress):
            ComicReaderPage(
                detail: detail,
                initialChapterIndex: chapterIndex,
                ignoresHistoryProgress: ignoresHistoryProgress,
                service: contentService
            )
        case .downloaded(let request):
            DownloadedComicReaderPage(request: request, service: contentService)
        case .readingList(let request):
            ReadingListReaderPage(request: request, service: contentService)
        }
    }

    private func applyWindowLevel() {
        resolvedWindow?.level = isWindowFloating ? .floating : .normal
    }
}

struct MacOSDetailWindowView: View {
    @EnvironmentObject private var router: MacOSAppRouter
    let windowID: UUID
    private let contentService = ComicContentService()

    var body: some View {
        Group {
            if let payload = router.detailPayload(for: windowID) {
                NavigationStack {
                    ComicDetailPage(item: payload.item, service: contentService)
                }
                .navigationTitle(payload.item.title)
            } else {
                ContentUnavailableView(
                    "详情窗口已过期",
                    systemImage: "book.closed",
                    description: Text("请从主窗口重新打开该漫画。")
                )
            }
        }
        .frame(minWidth: 760, idealWidth: 960, minHeight: 580, idealHeight: 740)
        .background {
            MacOSWindowAccessor { window in
                window.isRestorable = false
            }
        }
        .onDisappear {
            router.removeDetail(windowID)
        }
    }
}
#endif
