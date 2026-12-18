import Combine
import CryptoKit
import Foundation
import ImageIO
import SwiftUI
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

struct ComicReaderPage: View {
    @EnvironmentObject private var platformAccounts: PlatformAccountService
    @EnvironmentObject private var readingHistory: ReadingHistoryService
    @EnvironmentObject private var followUpdates: FollowUpdatesService
    @EnvironmentObject private var readingDuration: ReadingDurationService
    @Environment(\.displayScale) private var displayScale
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(ReaderSettingsKey.progressStyle) private var progressStyle = ReaderProgressStyle.circular.rawValue
    @AppStorage(ReaderSettingsKey.progressPosition) private var progressPosition = ReaderProgressPosition.trailing.rawValue
    @AppStorage(ReaderSettingsKey.showsPageLabel) private var showsPageLabel = true
    @AppStorage(ReaderSettingsKey.progressFollowsUIVisibility) private var progressFollowsUIVisibility = false
    @AppStorage(ReaderSettingsKey.progressTapSelectionEnabled) private var progressTapSelectionEnabled = false
    @AppStorage(ReaderSettingsKey.progressBackgroundOpacity) private var progressBackgroundOpacity = 0.78
    @AppStorage(ReaderSettingsKey.progressBottomInset) private var progressBottomInset = 0.0
    @AppStorage(ReaderSettingsKey.readingMode) private var readingMode = ReaderReadingMode.topToBottomContinuous.rawValue
    @AppStorage(ReaderSettingsKey.wholeBookContinuousReading) private var wholeBookContinuousReading = false
    @AppStorage(ReaderSettingsKey.multiBookContinuousReading) private var multiBookContinuousReading = false
    @AppStorage(ReaderSettingsKey.wholeBookContinuesReadingList) private var wholeBookContinuesReadingList = false
    @AppStorage(ReaderSettingsKey.imageSpacing) private var imageSpacing = 0.0
    @AppStorage(ReaderSettingsKey.firstImageTopPadding) private var firstImageTopPadding = 115.0
    @AppStorage(ReaderSettingsKey.lastImageBottomPadding) private var lastImageBottomPadding = 0.0
    @AppStorage(ReaderSettingsKey.preloadImageCount) private var preloadImageCount = 3
    @AppStorage(ReaderSettingsKey.preloadsNextChapterNearEnd) private var preloadsNextChapterNearEnd = false
    @AppStorage(ReaderSettingsKey.chapterEndPageThreshold) private var chapterEndPageThreshold = 3
    @AppStorage(ReaderSettingsKey.pagedPreloadDelay) private var pagedPreloadDelay = 1.2
    @AppStorage(ReaderSettingsKey.imageRetryCount) private var imageRetryCount = 2
    @AppStorage(ReaderSettingsKey.imageRetryInterval) private var imageRetryInterval = 1.0
    @AppStorage(ReaderSettingsKey.reducesImageBrightnessInDarkMode) private var reducesImageBrightnessInDarkMode = false
    @AppStorage(ReaderSettingsKey.hidesStatusBar) private var hidesStatusBar = false
    @AppStorage(ReaderSettingsKey.uiToggleMode) private var uiToggleMode = ReaderUIToggleMode.single.rawValue
    @AppStorage(ReaderSettingsKey.tapPagingEnabled) private var tapPagingEnabled = false
    @AppStorage(ReaderSettingsKey.tapPagingInverted) private var tapPagingInverted = false
    @AppStorage(ReaderSettingsKey.tapPagingEdgePercent) private var tapPagingEdgePercent = 28
    @AppStorage(ReaderSettingsKey.tapPagingDistancePercent) private var tapPagingDistancePercent = 85
    @AppStorage(ReaderSettingsKey.pinchZoomEnabled) private var pinchZoomEnabled = true
    @AppStorage(ReaderSettingsKey.doubleTapZoomEnabled) private var doubleTapZoomEnabled = true
    @AppStorage(ReaderSettingsKey.doubleTapZoomScale) private var doubleTapZoomScale = 1.75
    @AppStorage(ReaderSettingsKey.longPressZoomEnabled) private var longPressZoomEnabled = true
    @AppStorage(ReaderSettingsKey.longPressZoomScale) private var longPressZoomScale = 1.75
    @AppStorage(ReaderSettingsKey.longPressZoomTriggerDuration) private var longPressZoomTriggerDuration = ReaderZoomConfiguration.defaultLongPressTriggerDuration
    @AppStorage(ReaderSettingsKey.autoPagingInterval) private var autoPagingInterval = 6.0
    @AppStorage(ReaderSettingsKey.autoPagingDistancePercent) private var autoPagingDistancePercent = 85
    @AppStorage(ReaderSettingsKey.smoothContinuousAutoPaging) private var smoothContinuousAutoPaging = false
    @AppStorage(ReaderSettingsKey.autoPagingTurnsChapter) private var autoPagingTurnsChapter = true
    @AppStorage(ReaderSettingsKey.showsNextChapterButtonAtEnd) private var showsNextChapterButtonAtEnd = false
    @AppStorage(ReaderSettingsKey.chapterEndButtonPosition) private var chapterEndButtonPosition = ReaderOverlayPosition.bottomTrailing.rawValue
    @AppStorage(ReaderSettingsKey.chapterEndButtonHorizontalInset) private var chapterEndButtonHorizontalInset = 20.0
    @AppStorage(ReaderSettingsKey.chapterEndButtonVerticalInset) private var chapterEndButtonVerticalInset = 24.0
    @AppStorage(ReaderSettingsKey.nextChapterButtonSwitchesBooks) private var nextChapterButtonSwitchesBooks = false
    @AppStorage(ReaderSettingsKey.showsChapterCommentsAtEnd) private var showsChapterCommentsAtEnd = false
    @AppStorage(ReaderSettingsKey.showsSystemStatus) private var showsSystemStatus = false
    @AppStorage(ReaderSettingsKey.systemStatusFollowsUIVisibility) private var systemStatusFollowsUIVisibility = false
    @AppStorage(ReaderSettingsKey.systemStatusStyle) private var systemStatusStyle = ReaderSystemStatusStyle.compact.rawValue
    @AppStorage(ReaderSettingsKey.systemStatusPosition) private var systemStatusPosition = ReaderOverlayPosition.bottomLeading.rawValue
    @AppStorage(ReaderSettingsKey.systemStatusBottomInset) private var systemStatusBottomInset = 0.0
    @AppStorage(ReaderSettingsKey.usesProgressGlassBackground) private var usesProgressGlassBackground = false
    @AppStorage(ReaderSettingsKey.usesSystemStatusGlassBackground) private var usesSystemStatusGlassBackground = false
    @AppStorage(ReaderSettingsKey.showsReadingListBookToast) private var showsReadingListBookToast = true
    @AppStorage(ReaderSettingsKey.readingListAutoAdvancesAtBoundary) private var readingListAutoAdvancesAtBoundary = true
    @AppStorage(ReaderSettingsKey.backgroundTheme) private var backgroundThemeRawValue = ReaderBackgroundTheme.black.rawValue
    @AppStorage(ReaderSettingsKey.keepsScreenAwake) private var keepsScreenAwake = false
    @AppStorage(ReaderSettingsKey.autoHidesUIOnScroll) private var autoHidesUIOnScroll = true
    @AppStorage(ReaderSettingsKey.showsInlineHUDScrubber) private var showsInlineHUDScrubber = true
    @AppStorage(ReaderSettingsKey.dualPageMode) private var dualPageModeRaw = ReaderDualPageMode.automatic.rawValue
    @AppStorage(ReaderSettingsKey.dualPageCoverSingle) private var dualPageCoverSingle = true
    @AppStorage(ReaderSettingsKey.dualPageSpineStyle) private var dualPageSpineStyleRaw = ReaderDualPageSpineStyle.seamless.rawValue
    @AppStorage(ReaderSettingsKey.continuousReadingWidthMode) private var continuousReadingWidthModeRaw = ReaderContinuousWidthMode.comfortable.rawValue
    @AppStorage(ReaderSettingsKey.allowsVerticalReaderToolbar) private var allowsVerticalReaderToolbar = true

    private var detail: ComicDetailInfo { viewModel.detail }
    let initialChapterIndex: Int
    let initialPageIndex: Int
    let ignoresHistoryProgress: Bool
    let recordsReadingHistory: Bool
    let service: ComicContentService
    let localChapterImageProvider: ((ComicChapter, Int) async -> [ComicChapterImage])?
    private let initialLocalChapterCommentsProvider: ((ComicChapter, Int) async -> [ComicComment])?
    private let initialHistoryChapterIndexResolver: (Int) -> Int
    let listContext: ComicReaderListContext?
    let initialToastMessage: String?
    let readerUIHiddenState: Binding<Bool>?
    let autoPagingState: Binding<Bool>?
    let deletesLocalDownloadOnExit: Binding<Bool>?
    let shouldHandleReaderExit: () -> Bool
    let onReaderExit: (() -> Void)?
    @StateObject private var viewModel: ComicReaderViewModel
    @State private var presentedChapterSheetTab: ReaderChapterSheetTab?
    @State private var showsPageBookmarks = false
    @State private var locallyHidesReaderUI = false
    @State private var pagedPageIndex = 0
    @State private var continuousScrollBridge = ReaderContinuousScrollBridge()
    @State private var continuousScrollTracker = ReaderContinuousScrollTracker()
    @State private var continuousViewportPosition = ReaderViewportScrollPosition<Int>()
    @State private var continuousLoadableImageIDs = Set<String>()
    @State private var pagedScrollRestoreToken = UUID()
    @State private var isRestoringPagedScrollPosition = false
    @State private var locallyAutoPaging = false
    @State private var isAutoPagingTurnInFlight = false
    @State private var isChapterEndActionInFlight = false
    @State private var autoPagingCommentActionChapterIndex: Int?
    @State private var readerToastMessage: String?
    @State private var readerToastTask: Task<Void, Never>?
    @State private var historyRecordTask: Task<Void, Never>?
    @State private var pendingHistoryRecord: ReaderHistoryRecordSnapshot?
    @State private var progressSelectionContext: ReaderProgressSelectionContext?
    @State private var progressJumpRequest: ReaderProgressJumpRequest?
    @State private var detailRequest: ComicListDetailRequest?
    @State private var showsBurnAfterReadingConfirmation = false
    @State private var showsQuickSettings = false
    @State private var keepAwakeToken = UUID()
    @State private var readingDurationSessionStart: Date?
    @State private var didShowInitialToast = false
    @State private var spreadAspectRatioRevision = 0
    @Namespace private var navigationTransitionNamespace

    init(
        detail: ComicDetailInfo,
        initialChapterIndex: Int = 0,
        initialPageIndex: Int = 0,
        ignoresHistoryProgress: Bool = false,
        recordsReadingHistory: Bool = true,
        service: ComicContentService,
        localChapterImageProvider: ((ComicChapter, Int) async -> [ComicChapterImage])? = nil,
        localChapterCommentsProvider: ((ComicChapter, Int) async -> [ComicComment])? = nil,
        historyChapterIndexResolver: @escaping (Int) -> Int = { $0 },
        initialContinuousBook: ReaderContinuousBook? = nil,
        listContext: ComicReaderListContext? = nil,
        initialToastMessage: String? = nil,
        readerUIHiddenState: Binding<Bool>? = nil,
        autoPagingState: Binding<Bool>? = nil,
        deletesLocalDownloadOnExit: Binding<Bool>? = nil,
        shouldHandleReaderExit: @escaping () -> Bool = { true },
        onReaderExit: (() -> Void)? = nil
    ) {
        self.initialChapterIndex = initialChapterIndex
        self.initialPageIndex = initialPageIndex
        self.ignoresHistoryProgress = ignoresHistoryProgress
        self.recordsReadingHistory = recordsReadingHistory
        self.service = service
        self.localChapterImageProvider = localChapterImageProvider
        self.initialLocalChapterCommentsProvider = localChapterCommentsProvider
        self.initialHistoryChapterIndexResolver = historyChapterIndexResolver
        self.listContext = listContext
        self.initialToastMessage = initialToastMessage
        self.readerUIHiddenState = readerUIHiddenState
        self.autoPagingState = autoPagingState
        self.deletesLocalDownloadOnExit = deletesLocalDownloadOnExit
        self.shouldHandleReaderExit = shouldHandleReaderExit
        self.onReaderExit = onReaderExit
        _viewModel = StateObject(wrappedValue: ComicReaderViewModel(
            detail: detail,
            initialChapterIndex: initialChapterIndex,
            initialPageIndex: initialPageIndex,
            service: service,
            localChapterImageProvider: localChapterImageProvider,
            initialContinuousBook: initialContinuousBook
        ))
    }

    @ViewBuilder
    var body: some View {
        readerLifecycleContent
    }

    private var readerLifecycleContent: some View {
        readerPresentationContent
            .task {
                await startReader()
            }
            .onDisappear(perform: handleReaderDisappear)
            .onChange(of: scenePhase, perform: handleScenePhaseChange)
            .onChange(of: viewModel.currentChapterIndex) { _ in
                handleChapterChange()
            }
            .onChange(of: preloadsNextChapterNearEnd, perform: handlePreloadSettingChange)
            .onChange(of: chapterEndPageThreshold) { _ in
                handlePreloadThresholdChange()
            }
            .onChange(of: keepsScreenAwake) { isAwake in
                syncKeepScreenAwake(isAwake)
            }
    }

    private var readerPresentationContent: some View {
        readerToolbarContent
            .picaxComicDetailDestination(
                item: $detailRequest,
                in: navigationTransitionNamespace,
                service: service
            )
            .sheet(isPresented: $showsPageBookmarks) {
                ReaderBookmarksSheet(current: currentPageBookmark, comicID: detail.item.readingHistoryID,
                                     availableChapterIDs: Set(detail.chapters.map(\.id))) { bookmark in
                    guard let index = detail.chapters.firstIndex(where: { $0.id == bookmark.chapterID }) else { return }
                    Task {
                        if usesWholeBookContinuousReading || index == viewModel.currentChapterIndex {
                            requestProgressJump(to: bookmark.pageIndex, chapterIndex: index)
                        } else {
                            await loadChapter(at: index, pageIndex: bookmark.pageIndex)
                        }
                    }
                }
                .picaxMacSheetFrame(width: 480, height: 500)
            }
            .sheet(item: $presentedChapterSheetTab) { tab in
                ReaderChapterPickerSheet(
                    chapters: detail.chapters,
                    selectedIndex: viewModel.currentChapterIndex,
                    initialTab: tab,
                    listContext: listContext,
                    onSelectReadingListEntry: { entry in
                        selectReadingListEntry(entry)
                    }
                ) { index in
                    presentedChapterSheetTab = nil
                    requestChapterLoad(at: index)
                }
                .picaxPresentationDetents([.medium, .large])
                .picaxMacSheetFrame(width: 480, height: 540)
            }
            .sheet(item: $progressSelectionContext) { context in
                ReaderProgressSelectionDialog(context: context) { pageIndex in
                    requestProgressJump(to: pageIndex, chapterIndex: context.chapterIndex)
                }
                .picaxPresentationDetents([.height(280), .medium])
                .picaxMacSheetFrame(width: 420, height: 260, minWidth: 380, minHeight: 240)
            }
            .sheet(isPresented: $showsQuickSettings) {
                ReaderQuickSettingsSheet()
                    .picaxPresentationDetents([.medium, .large])
                    .picaxMacSheetFrame(width: 480, height: 560)
            }
            .alert("开启“阅后即焚”？", isPresented: $showsBurnAfterReadingConfirmation) {
                Button("开启", role: .destructive) {
                    deletesLocalDownloadOnExit?.wrappedValue = true
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text(burnAfterReadingConfirmationMessage)
            }
    }

    private var readerToolbarContent: some View {
        readerDecoratedContent
            .toolbar {
                ToolbarItem(placement: .picaxTopBarTrailing) {
                    Button { showsPageBookmarks = true } label: {
                        Label("页级书签", systemImage: "bookmark")
                    }
                }

                ToolbarItem(placement: .picaxTopBarTrailing) {
                    ReaderOptionsMenu(
                        isAutoPaging: isAutoPaging,
                        autoPagingInterval: $autoPagingInterval,
                        autoPagingIntervalOptions: autoPagingIntervalOptions,
                        autoPagingDistancePercent: $autoPagingDistancePercent,
                        autoPagingDistanceOptions: autoPagingDistanceOptions,
                        readingMode: readerReadingMode,
                        smoothContinuousAutoPaging: $smoothContinuousAutoPaging,
                        autoPagingTurnsChapter: $autoPagingTurnsChapter,
                        wholeBookContinuousReading: $wholeBookContinuousReading,
                        wholeBookContinuesReadingList: $wholeBookContinuesReadingList,
                        multiBookContinuousReading: $multiBookContinuousReading,
                        showsWholeBookReadingListContinuation: hasReadingList,
                        deletesLocalDownloadOnExit: deletesLocalDownloadOnExit?.wrappedValue,
                        onToggleAutoPaging: toggleAutoPaging,
                        onToggleBurnAfterReading: toggleBurnAfterReading,
                        onOpenDetail: openDetail,
                        onSelectProgress: selectProgressFromMenu,
                        onOpenQuickSettings: {
                            AppHaptics.lightImpact()
                            showsQuickSettings = true
                        }
                    )
                    .picaxComicDetailTransitionSource(
                        id: ComicDetailTransitionID(detail.item),
                        in: navigationTransitionNamespace
                    )
                }
            }
            .modifier(ReaderControlsToolbar(
                isVisible: showsReaderUI,
                isAutoPaging: isAutoPaging,
                showsReadingList: hasReadingList,
                allowsVerticalToolbar: allowsVerticalReaderToolbar,
                canMovePreviousBook: canMoveToPreviousBook,
                canLoadPreviousChapter: viewModel.canLoadPreviousChapter,
                canLoadNextChapter: viewModel.canLoadNextChapter,
                canMoveNextBook: canMoveToNextBook,
                onToggleAutoPaging: toggleAutoPaging,
                onShowChapters: showChapterPicker,
                onShowReadingList: showReadingListPicker,
                onMovePreviousBook: moveToPreviousBook,
                onLoadPreviousChapter: requestPreviousChapter,
                onLoadNextChapter: requestNextChapter,
                onMoveNextBook: moveToNextBook
            ))
    }

    private var readerBackgroundColor: Color {
        (ReaderBackgroundTheme(rawValue: backgroundThemeRawValue) ?? .black).color
    }

    private var showsInlineScrubber: Bool {
        showsReaderUI
            && showsInlineHUDScrubber
            && viewModel.currentChapterPageCount > 1
            && !isChapterSheetPresented
            && !showsQuickSettings
            && !showsPageBookmarks
    }

    private var readerDecoratedContent: some View {
        readerStateContent
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(readerBackgroundColor.ignoresSafeArea())
        .picaxSensitiveImageContent(containsChapterImages)
        .navigationTitle(viewModel.navigationTitle)
        .picaxNavigationBarTitleDisplayModeInline()
        .picaxHidesTabBar()
        .picaxReaderChrome(hidesNavigationBar: shouldHideNavigationBar, hidesStatusBar: hidesStatusBar)
        .tint(.white)
        .overlay {
            PicaxDuoMetricsReader { _, duoMetrics in
                VStack(spacing: 8) {
                    ReaderAuxiliaryOverlayLayer(
                        configuration: auxiliaryOverlayConfiguration,
                        onSelectProgress: {
                            presentProgressSelection()
                        }
                    )
                    if showsInlineScrubber {
                        let scrubberInsets = duoMetrics.bottomCenteredOverlayInsets(
                            baseHorizontal: 16,
                            baseBottom: 16
                        )
                        ReaderInlineScrubberBar(
                            chapterTitle: viewModel.navigationTitle,
                            currentPageIndex: viewModel.currentPageIndex,
                            pageCount: viewModel.currentChapterPageCount,
                            canLoadPreviousChapter: viewModel.canLoadPreviousChapter,
                            canLoadNextChapter: viewModel.canLoadNextChapter,
                            onJumpToPage: { pageIndex in
                                requestProgressJump(to: pageIndex, chapterIndex: viewModel.currentChapterIndex)
                            },
                            onLoadPreviousChapter: requestPreviousChapter,
                            onLoadNextChapter: requestNextChapter
                        )
                        .padding(scrubberInsets)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .overlay {
            ReaderChromeOverlayLayer(
                configuration: chromeOverlayConfiguration,
                onChapterEndAction: performChapterEndAction
            )
        }
        .modifier(ReaderKeyboardShortcutsModifier(
            isEnabled: !isChapterSheetPresented && !showsQuickSettings && !showsPageBookmarks && detailRequest == nil,
            readingMode: readerReadingMode,
            onToggleUI: toggleReaderUI,
            onToggleAutoPaging: toggleAutoPaging,
            onPreviousPage: {
                let target = max(viewModel.currentPageIndex - 1, 0)
                if target != viewModel.currentPageIndex {
                    requestProgressJump(to: target, chapterIndex: viewModel.currentChapterIndex)
                } else if viewModel.canLoadPreviousChapter {
                    requestPreviousChapter()
                }
            },
            onNextPage: {
                let maxPage = max(viewModel.currentChapterPageCount - 1, 0)
                let target = min(viewModel.currentPageIndex + 1, maxPage)
                if target != viewModel.currentPageIndex {
                    requestProgressJump(to: target, chapterIndex: viewModel.currentChapterIndex)
                } else if viewModel.canLoadNextChapter {
                    requestNextChapter()
                }
            },
            onPreviousChapter: {
                if viewModel.canLoadPreviousChapter {
                    requestPreviousChapter()
                }
            },
            onNextChapter: {
                if viewModel.canLoadNextChapter {
                    requestNextChapter()
                }
            }
        ))
        .animation(.easeInOut(duration: 0.18), value: showsSystemStatus)
        .animation(readerChromeAnimation, value: showsReaderUI)
        .animation(.easeInOut(duration: 0.16), value: readerToastMessage)
        .animation(.easeInOut(duration: 0.18), value: chapterEndAction)
        #if os(macOS)
        .focusedSceneValue(
            \.macOSReaderActions,
            MacOSReaderFocusedActions(
                title: viewModel.navigationTitle,
                canLoadPreviousChapter: viewModel.canLoadPreviousChapter,
                canLoadNextChapter: viewModel.canLoadNextChapter,
                isAutoPaging: isAutoPaging,
                isUIHidden: !showsReaderUI,
                onPreviousPage: {
                    let target = max(viewModel.currentPageIndex - 1, 0)
                    if target != viewModel.currentPageIndex {
                        requestProgressJump(to: target, chapterIndex: viewModel.currentChapterIndex)
                    } else if viewModel.canLoadPreviousChapter {
                        requestPreviousChapter()
                    }
                },
                onNextPage: {
                    let maxPage = max(viewModel.currentChapterPageCount - 1, 0)
                    let target = min(viewModel.currentPageIndex + 1, maxPage)
                    if target != viewModel.currentPageIndex {
                        requestProgressJump(to: target, chapterIndex: viewModel.currentChapterIndex)
                    } else if viewModel.canLoadNextChapter {
                        requestNextChapter()
                    }
                },
                onPreviousChapter: {
                    if viewModel.canLoadPreviousChapter {
                        requestPreviousChapter()
                    }
                },
                onNextChapter: {
                    if viewModel.canLoadNextChapter {
                        requestNextChapter()
                    }
                },
                onToggleUI: toggleReaderUI,
                onToggleAutoPaging: toggleAutoPaging,
                onShowChapters: showChapterPicker,
                onShowBookmarks: { showsPageBookmarks = true },
                onShowQuickSettings: { showsQuickSettings = true },
                onToggleDualPage: {
                    let current = ReaderDualPageMode(rawValue: dualPageModeRaw) ?? .automatic
                    let next: ReaderDualPageMode = current == .off ? .always : .off
                    dualPageModeRaw = next.rawValue
                    showReaderToast(next == .off ? "已切换为单页阅读" : "已切换为双页跨页")
                },
                onZoomIn: {
                    NotificationCenter.default.post(name: .picaxMacOSReaderZoomIn, object: nil)
                },
                onZoomOut: {
                    NotificationCenter.default.post(name: .picaxMacOSReaderZoomOut, object: nil)
                },
                onResetZoom: {
                    NotificationCenter.default.post(name: .picaxMacOSReaderResetZoom, object: nil)
                }
            )
        )
        #endif
    }

    @ViewBuilder
    private var readerStateContent: some View {
        switch viewModel.state {
        case .idle, .loading:
            ReaderLoadingContent(
                uiToggleMode: readerUIToggleMode,
                tapPagingEdgePercent: boundedTapPagingEdgePercent,
                tapPagingInverted: tapPagingInverted,
                doubleTapZoomEnabled: effectiveDoubleTapZoomEnabled,
                readingMode: readerReadingMode,
                onToggleUI: toggleReaderUI
            )
        case .loaded(let images):
            if images.isEmpty {
                ContentUnavailableView(
                    "暂无图片",
                    systemImage: "photo",
                    description: Text("这个章节没有返回可阅读图片")
                )
            } else {
                readerContent(images: images)
            }
        case .failed(let message):
            ReaderLoadFailureContent(message: message, onRetry: retryLoad)
        }
    }

    private func startReader() async {
        syncKeepScreenAwake(keepsScreenAwake)
        if recordsReadingHistory {
            followUpdates.markAsRead(item: detail.item)
        }
        startReadingDurationSessionIfNeeded()
        showInitialToastIfNeeded()
        await load()
    }

    private func handleReaderDisappear() {
        ReaderIdleTimerKeeper.release(token: keepAwakeToken)
        viewModel.cancelAllPreloads()
        flushPendingHistoryRecord()
        flushReadingDurationSession()
        readerToastTask?.cancel()
        if autoPagingState == nil {
            locallyAutoPaging = false
        }
        isAutoPagingTurnInFlight = false
        autoPagingCommentActionChapterIndex = nil
        if detailRequest == nil, shouldHandleReaderExit() {
            onReaderExit?()
        }
    }

    private func toggleBurnAfterReading() {
        guard let deletesLocalDownloadOnExit else { return }
        if deletesLocalDownloadOnExit.wrappedValue {
            deletesLocalDownloadOnExit.wrappedValue = false
        } else {
            showsBurnAfterReadingConfirmation = true
        }
    }

    private func handleScenePhaseChange(_ newValue: ScenePhase) {
        switch newValue {
        case .active:
            startReadingDurationSessionIfNeeded()
        case .inactive, .background:
            flushPendingHistoryRecord()
            flushReadingDurationSession()
        @unknown default:
            break
        }
    }

    private func handleChapterChange() {
        autoPagingCommentActionChapterIndex = nil
        isChapterEndActionInFlight = false
    }

    private func handlePreloadSettingChange(_ isEnabled: Bool) {
        guard case .loaded = viewModel.state else { return }
        if isEnabled {
            scheduleNextChapterPreload(targetPixelWidth: nil)
        } else {
            viewModel.cancelNextChapterPreload(clearCachedChapter: true)
        }
    }

    private func handlePreloadThresholdChange() {
        guard preloadsNextChapterNearEnd,
              case .loaded = viewModel.state else { return }
        scheduleNextChapterPreload(targetPixelWidth: nil)
    }

    private var canMoveToPreviousBook: Bool {
        listContext?.canMovePrevious ?? false
    }

    private var canMoveToNextBook: Bool {
        listContext?.canMoveNext ?? false
    }

    private var chapterEndAction: ReaderChapterEndAction? {
        guard showsNextChapterButtonAtEnd,
              !isAutoPaging,
              isAtChapterEnd else {
            return nil
        }
        if !usesWholeBookContinuousReading, viewModel.canLoadNextChapter {
            return .nextChapter
        }
        if usesWholeBookContinuousReading, viewModel.canLoadNextChapter {
            return nil
        }
        if nextChapterButtonSwitchesBooks, hasReadingList, canMoveToNextBook {
            return .nextBook
        }
        return nil
    }

    private var isAtChapterEnd: Bool {
        guard case .loaded(let images) = viewModel.state, !images.isEmpty else { return false }
        return viewModel.isCurrentPageNearChapterEnd(pageThreshold: boundedChapterEndPageThreshold)
    }

    private var hasFinishedCurrentBook: Bool {
        guard !viewModel.canLoadNextChapter,
              case .loaded(let images) = viewModel.state,
              !images.isEmpty else {
            return false
        }
        if usesWholeBookContinuousReading {
            guard !detail.chapters.isEmpty,
                  viewModel.currentChapterIndex >= detail.chapters.count - 1 else {
                return false
            }
            return viewModel.currentPageIndex >= max(viewModel.currentChapterPageCount - 1, 0)
        }
        switch readerReadingMode {
        case .topToBottomContinuous:
            return reachedContinuousBottom(in: images)
        case .topToBottom, .leftToRight, .rightToLeft, .pageCurl:
            let finalPageIndex = pagedCommentPageIndex(for: images) ?? max(images.count - 1, 0)
            return pagedPageIndex >= finalPageIndex
        }
    }

    private var containsChapterImages: Bool {
        if case .loaded(let images) = viewModel.state {
            return !images.isEmpty
        }
        return false
    }

    private var hasReadingList: Bool {
        listContext != nil
    }

    private var isChapterSheetPresented: Bool {
        presentedChapterSheetTab != nil || showsPageBookmarks
    }

    private var autoPagingIntervalOptions: [Int] {
        [1, 3, 5, 6, 8, 10, 15, 20, 30]
    }

    private var autoPagingDistanceOptions: [Int] {
        [40, 60, 80, 85, 100, 120]
    }

    private func presentChapterSheet(_ tab: ReaderChapterSheetTab) {
        guard tab == .chapters || hasReadingList else { return }
        presentedChapterSheetTab = tab
    }

    private var currentPageBookmark: ComicPageBookmark? {
        guard let chapter = currentChapter,
              case .loaded(let images) = viewModel.state,
              !images.isEmpty else { return nil }
        let page = min(max(viewModel.currentPageIndex, 0), max(viewModel.currentChapterPageCount - 1, 0))
        return ComicPageBookmark(
            comicID: detail.item.readingHistoryID, chapterID: chapter.id, chapterTitle: chapter.title,
            chapterIndex: historyChapterIndexResolver(viewModel.currentChapterIndex), pageIndex: page,
            thumbnailURLString: viewModel.bookmarkImageURL(chapterIndex: viewModel.currentChapterIndex, pageIndex: page), note: ""
        )
    }

    private func requestChapterLoad(at index: Int) {
        Task {
            await loadChapter(at: index, pageIndex: 0, force: true)
        }
    }

    private func performChapterEndAction(_ action: ReaderChapterEndAction) {
        guard !isChapterEndActionInFlight else { return }
        isChapterEndActionInFlight = true
        Task { @MainActor in
            switch action {
            case .nextChapter:
                guard viewModel.canLoadNextChapter else {
                    isChapterEndActionInFlight = false
                    return
                }
                await loadNextChapter()
            case .nextBook:
                guard nextChapterButtonSwitchesBooks else {
                    isChapterEndActionInFlight = false
                    return
                }
                _ = moveReadingList(.next, completedCurrentBook: hasFinishedCurrentBook)
            }
            isChapterEndActionInFlight = false
        }
    }

    private func loadChapter(at index: Int, pageIndex: Int, force: Bool = false) async {
        await viewModel.loadChapter(
            index: index,
            pageIndex: pageIndex,
            account: platformAccounts.account(for: detail.item.platform),
            force: force,
            preloadImageCount: boundedPreloadImageCount,
            preloadDelay: readerPreloadDelay
        )
    }

    private func loadPreviousChapter() async {
        guard viewModel.canLoadPreviousChapter else { return }
        await viewModel.loadPreviousChapter(
            account: platformAccounts.account(for: detail.item.platform),
            preloadImageCount: boundedPreloadImageCount,
            preloadDelay: readerPreloadDelay
        )
    }

    private func loadNextChapter() async {
        guard viewModel.canLoadNextChapter else { return }
        await viewModel.loadNextChapter(
            account: platformAccounts.account(for: detail.item.platform),
            preloadImageCount: boundedPreloadImageCount,
            preloadDelay: readerPreloadDelay
        )
    }

    private var effectiveUsesProgressGlassBackground: Bool {
        supportsLiquidGlassBackground && usesProgressGlassBackground
    }

    private var chromeOverlayConfiguration: ReaderChromeOverlayConfiguration {
        ReaderChromeOverlayConfiguration(
            toastMessage: readerToastMessage,
            chapterEndAction: chapterEndAction,
            isChapterEndActionLoading: isChapterEndActionInFlight,
            chapterEndButtonPosition: readerChapterEndButtonPosition,
            chapterEndButtonHorizontalInset: boundedChapterEndButtonHorizontalInset,
            chapterEndButtonVerticalPadding: chapterEndButtonVerticalPadding
        )
    }

    private var auxiliaryOverlayConfiguration: ReaderAuxiliaryOverlayConfiguration {
        ReaderAuxiliaryOverlayConfiguration(
            showsProgress: showsProgressOverlay,
            progressTitle: viewModel.progressTitle,
            progress: viewModel.progress,
            progressStyle: readerProgressStyle,
            showsPageLabel: showsPageLabel,
            backgroundOpacity: progressBackgroundOpacity,
            usesProgressGlassBackground: effectiveUsesProgressGlassBackground,
            progressPosition: readerProgressPosition,
            progressBottomPadding: progressBottomPadding,
            allowsProgressSelection: progressTapSelectionEnabled,
            showsSystemStatus: showsSystemStatusOverlay,
            systemStatusStyle: readerSystemStatus,
            usesSystemStatusGlassBackground: effectiveUsesSystemStatusGlassBackground,
            systemStatusPosition: readerSystemStatusPosition,
            systemStatusInsets: readerSystemStatusInsets
        )
    }

    private var effectiveUsesSystemStatusGlassBackground: Bool {
        supportsLiquidGlassBackground && usesSystemStatusGlassBackground
    }

    private var supportsLiquidGlassBackground: Bool {
        if #available(iOS 26, macOS 26, visionOS 26, *) {
            return true
        } else {
            return false
        }
    }

    private func retryLoad() {
        Task {
            await load(force: true)
        }
    }

    private func openDetail() {
        detailRequest = ComicListDetailRequest(item: detail.item)
    }

    private func selectProgressFromMenu() {
        presentProgressSelection(respectsTapSetting: false)
    }

    private func showChapterPicker() {
        presentChapterSheet(.chapters)
    }

    private func showReadingListPicker() {
        presentChapterSheet(.readingList)
    }

    private func selectReadingListEntry(_ entry: ReadingListEntry) {
        guard let listContext else { return }
        let destinationIndex = listContext.entries.firstIndex { $0.id == entry.id }
        if hasFinishedCurrentBook,
           destinationIndex.map({ $0 > listContext.currentIndex }) == true {
            listContext.selectEntryAfterFinishingCurrent(entry)
        } else {
            listContext.selectEntry(entry)
        }
    }

    private func moveToPreviousBook() {
        _ = moveReadingList(.previous)
    }

    private func moveToNextBook() {
        _ = moveReadingList(.next, completedCurrentBook: hasFinishedCurrentBook)
    }

    private func syncKeepScreenAwake(_ isAwake: Bool) {
        if isAwake {
            ReaderIdleTimerKeeper.acquire(token: keepAwakeToken)
        } else {
            ReaderIdleTimerKeeper.release(token: keepAwakeToken)
        }
    }

    private func requestPreviousChapter() {
        AppHaptics.lightImpact()
        Task {
            await loadPreviousChapter()
        }
    }

    private func requestNextChapter() {
        AppHaptics.lightImpact()
        Task {
            await loadNextChapter()
        }
    }

    @ViewBuilder
    private func readerContent(images: [ComicChapterImage]) -> some View {
        if usesWholeBookContinuousReading {
            wholeBookReaderContent(images: images)
        } else {
            standardReaderContent(images: images)
        }
    }

    @ViewBuilder
    private func standardReaderContent(images: [ComicChapterImage]) -> some View {
        switch readerReadingMode {
        case .topToBottomContinuous:
            continuousReaderContent(images: images)
        case .topToBottom:
            verticalPagedReaderContent(images: images)
        case .leftToRight, .rightToLeft:
            horizontalPagedReaderContent(images: images)
        case .pageCurl:
            #if os(iOS)
            pageCurlReaderContent(images: images)
            #else
            horizontalPagedReaderContent(images: images)
            #endif
        }
    }

    @ViewBuilder
    private func wholeBookReaderContent(images: [ComicChapterImage]) -> some View {
        PicaxDuoMetricsReader { geometry, duoMetrics in
            let continuousWidth = readerContinuousWidthMode.effectiveWidth(for: geometry.size.width)
            let targetPixelWidth = readerTargetPixelWidth(
                for: readerReadingMode == .topToBottomContinuous ? continuousWidth : geometry.size.width
            )
            if readerReadingMode == .topToBottomContinuous {
                ReaderWholeBookContinuousView(
                    initialBook: continuousBook,
                    listContext: usesMultiBookContinuousReading ? listContext : nil,
                    initialChapterIndex: viewModel.loadedChapterIndex,
                    initialPageIndex: viewModel.requestedPageIndex,
                    initialImages: images,
                    service: service,
                    imageSpacing: CGFloat(imageSpacing),
                    firstImageTopPadding: CGFloat(firstImageTopPadding),
                    lastImageBottomPadding: CGFloat(lastImageBottomPadding),
                    preloadImageCount: boundedPreloadImageCount,
                    chapterLoadThreshold: boundedChapterEndPageThreshold,
                    retryCount: boundedImageRetryCount,
                    retryInterval: boundedImageRetryInterval,
                    targetPixelWidth: targetPixelWidth,
                    displaySize: geometry.size,
                    continuousWidthMode: readerContinuousWidthMode,
                    backgroundColor: readerBackgroundColor,
                    zoomConfiguration: readerZoomConfiguration,
                    dimsImages: dimsReaderImages,
                    showsChapterComments: showsChapterCommentsAtEnd,
                    uiToggleMode: readerUIToggleMode,
                    tapPagingEnabled: tapPagingEnabled,
                    tapPagingEdgePercent: boundedTapPagingEdgePercent,
                    tapPagingInverted: tapPagingInverted,
                    tapPagingDistancePercent: boundedTapPagingDistancePercent,
                    doubleTapZoomEnabled: effectiveDoubleTapZoomEnabled,
                    isAutoPaging: isAutoPaging,
                    isAutoPagingSuspended: isChapterSheetPresented,
                    autoPagingInterval: boundedAutoPageInterval,
                    autoPagingDistancePercent: boundedAutoPageDistancePercent,
                    smoothContinuousAutoPaging: smoothContinuousAutoPaging,
                    automaticallyContinuesToNextBook: !usesMultiBookContinuousReading && wholeBookContinuesReadingList && listContext?.canMoveNext == true,
                    progressJumpRequest: $progressJumpRequest,
                    onToggleUI: { toggleReaderUI() },
                    onPositionChange: updateContinuousReadingPosition,
                    onReachedBookEnd: { handleWholeBookEndReached() }
                )
                .id(usesMultiBookContinuousReading)
            } else {
                ReaderWholeBookPagedView(
                    item: detail.item,
                    chapters: detail.chapters,
                    readingMode: readerReadingMode,
                    initialChapterIndex: viewModel.loadedChapterIndex,
                    initialPageIndex: viewModel.requestedPageIndex,
                    initialImages: images,
                    service: service,
                    account: platformAccounts.account(for: detail.item.platform),
                    localCommentsProvider: localChapterCommentsProvider,
                    loadChapterImages: { chapterIndex in
                        try await viewModel.chapterImages(
                            index: chapterIndex,
                            account: platformAccounts.account(for: detail.item.platform)
                        )
                    },
                    preloadImageCount: boundedPreloadImageCount,
                    chapterLoadThreshold: boundedChapterEndPageThreshold,
                    retryCount: boundedImageRetryCount,
                    retryInterval: boundedImageRetryInterval,
                    targetPixelWidth: targetPixelWidth,
                    displaySize: geometry.size,
                    duoMetrics: duoMetrics,
                    displayScale: displayScale,
                    dualPageMode: readerDualPageMode,
                    dualPageCoverSingle: dualPageCoverSingle,
                    dualPageSpineStyle: readerDualPageSpineStyle,
                    backgroundColor: readerBackgroundColor,
                    zoomConfiguration: readerZoomConfiguration,
                    dimsImages: dimsReaderImages,
                    showsChapterComments: shouldShowChapterCommentsAtEnd,
                    uiToggleMode: readerUIToggleMode,
                    tapPagingEnabled: tapPagingEnabled,
                    tapPagingEdgePercent: boundedTapPagingEdgePercent,
                    tapPagingInverted: tapPagingInverted,
                    doubleTapZoomEnabled: effectiveDoubleTapZoomEnabled,
                    isAutoPaging: isAutoPaging,
                    autoPagingInterval: boundedAutoPageInterval,
                    progressJumpRequest: $progressJumpRequest,
                    onToggleUI: { toggleReaderUI() },
                    onPositionChange: { chapterIndex, pageIndex, pageCount in
                        updateWholeBookReadingPosition(
                            chapterIndex: chapterIndex,
                            pageIndex: pageIndex,
                            pageCount: pageCount
                        )
                    },
                    onReachedBookEnd: { handleWholeBookEndReached() }
                )
            }
        }
        .ignoresSafeArea(.container)
    }

    private func updateWholeBookReadingPosition(chapterIndex: Int, pageIndex: Int, pageCount: Int) {
        let didChange = viewModel.updateReadingPosition(
            chapterIndex: chapterIndex,
            pageIndex: pageIndex,
            pageCount: pageCount
        )
        guard didChange else { return }
        scheduleReadingHistoryRecord(pageIndex: pageIndex, totalPages: pageCount)
    }

    private var continuousBook: ReaderContinuousBook {
        if let book = viewModel.continuousBook { return book }
        return .make(
            id: listContext?.currentEntryID ?? detail.item.readingHistoryID,
            detail: detail,
            service: service,
            account: platformAccounts.account(for: detail.item.platform),
            localImages: localChapterImageProvider,
            localComments: initialLocalChapterCommentsProvider,
            historyChapterIndex: initialHistoryChapterIndexResolver
        )
    }

    private var localChapterCommentsProvider: ((ComicChapter, Int) async -> [ComicComment])? {
        if let book = viewModel.continuousBook { return book.localCommentsProvider }
        return initialLocalChapterCommentsProvider
    }

    private var historyChapterIndexResolver: (Int) -> Int {
        viewModel.continuousBook?.historyChapterIndex ?? initialHistoryChapterIndexResolver
    }

    private func updateContinuousReadingPosition(
        section: ReaderContinuousChapterSection,
        pageIndex: Int,
        completedBook: ReaderContinuousChapterSection?
    ) {
        let changesBook = continuousBook.id != section.book.id
        if changesBook {
            flushPendingHistoryRecord()
            flushReadingDurationSession()
            if recordsReadingHistory, let completedBook {
                persistHistoryRecord(ReaderHistoryRecordSnapshot(
                    item: completedBook.book.detail.item,
                    chapterIndex: completedBook.book.historyChapterIndex(completedBook.chapterIndex),
                    pageIndex: completedBook.images.count - 1,
                    totalPages: completedBook.images.count,
                    totalChapters: completedBook.book.detail.chapters.count
                ))
            }
        }
        let changed = viewModel.adoptContinuousPosition(section: section, pageIndex: pageIndex)
        if changesBook {
            listContext?.didReadContinuousBook(section.book, completedBook != nil)
            if recordsReadingHistory { followUpdates.markAsRead(item: detail.item) }
            startReadingDurationSessionIfNeeded()
            if showsReadingListBookToast { showReaderToast(detail.item.title) }
        }
        if changed {
            scheduleReadingHistoryRecord(pageIndex: pageIndex, totalPages: section.images.count)
        }
    }

    private func handleWholeBookEndReached() {
        if !usesMultiBookContinuousReading, wholeBookContinuesReadingList,
           (!isAutoPaging || autoPagingTurnsChapter),
           moveReadingList(
               .next,
               completedCurrentBook: true
           ) {
            return
        }
        if isAutoPaging {
            stopAutoPaging(toast: usesMultiBookContinuousReading ? "已读完阅读列表" : "已读完全书")
        } else {
            showReaderToast(usesMultiBookContinuousReading ? "已读完阅读列表" : "已读完全书")
        }
    }

    @ViewBuilder
    private func continuousReaderContent(images: [ComicChapterImage]) -> some View {
        GeometryReader { geometry in
            let contentWidth = readerContinuousWidthMode.effectiveWidth(for: geometry.size.width)
            let targetPixelWidth = readerTargetPixelWidth(for: contentWidth)
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: CGFloat(imageSpacing)) {
                        ForEach(images.indices, id: \.self) { index in
                            ReaderImageView(
                                image: images[index],
                                retryCount: boundedImageRetryCount,
                                retryInterval: boundedImageRetryInterval,
                                targetPixelWidth: targetPixelWidth,
                                displayWidth: contentWidth,
                                containerSize: nil,
                                isLoadAllowed: continuousLoadableImageIDs.contains(images[index].urlString),
                                zoomConfiguration: readerZoomConfiguration,
                                dimsImage: dimsReaderImages,
                                pageNumber: index + 1,
                                onAspectRatioResolved: { aspectRatio in
                                    let sourceScrollY = continuousScrollTracker.scrollY
                                    if let adjustedY = continuousScrollTracker.updateAspectRatio(
                                        aspectRatio,
                                        for: index,
                                        images: images,
                                        displayWidth: contentWidth,
                                        imageSpacing: CGFloat(imageSpacing),
                                        firstImageTopPadding: CGFloat(firstImageTopPadding),
                                        lastImageBottomPadding: CGFloat(lastImageBottomPadding)
                                    ) {
                                        restoreContinuousScrollPosition(
                                            ReaderContinuousScrollSnapshot(
                                                chapterIndex: viewModel.currentChapterIndex,
                                                sourceScrollY: sourceScrollY,
                                                scrollY: adjustedY
                                            )
                                        )
                                    }
                                }
                            )
                                .padding(.top, index == images.startIndex ? CGFloat(firstImageTopPadding) : 0)
                                .padding(.bottom, index == images.index(before: images.endIndex) ? CGFloat(lastImageBottomPadding) : 0)
                                .id(readerPageID(index))
                                .background {
                                    GeometryReader { pageGeometry in
                                        Color.clear.preference(
                                            key: ReaderVisiblePageFramesPreferenceKey.self,
                                            value: [
                                                index: pageGeometry.frame(
                                                    in: .named(continuousReaderCoordinateSpace)
                                                )
                                            ]
                                        )
                                    }
                                }
                        }
                        if shouldShowChapterCommentsAtEnd,
                           let chapter = currentChapter {
                            ReaderChapterCommentsView(
                                item: detail.item,
                                chapter: chapter,
                                chapterIndex: viewModel.currentChapterIndex,
                                service: service,
                                account: platformAccounts.account(for: detail.item.platform),
                                localCommentsProvider: localChapterCommentsProvider
                            )
                            .id(readerCommentsPageID())
                            .padding(.horizontal, 10)
                            .onAppear {
                                handleContinuousAutoPagingEnteredComments(targetPixelWidth: targetPixelWidth)
                            }
                        }
                    }
                    .frame(width: contentWidth)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .readerContinuousScrollBridge(continuousScrollBridge) { metrics in
                        continuousScrollTracker.updateMetrics(metrics)
                        if autoHidesUIOnScroll, showsReaderUI, metrics.isUserInteracting, metrics.offsetY > 24 {
                            withAnimation(readerChromeAnimation) {
                                setReaderUIHidden(true)
                            }
                        }
                    }
                }
                .coordinateSpace(name: continuousReaderCoordinateSpace)
                .background(readerBackgroundColor)
                .ignoresSafeArea(.container)
                .readerInteractionGesture(
                    size: geometry.size,
                    mode: readerUIToggleMode,
                    tapPagingEnabled: tapPagingEnabled,
                    tapPagingEdgePercent: boundedTapPagingEdgePercent,
                    tapPagingInverted: tapPagingInverted,
                    doubleTapZoomEnabled: effectiveDoubleTapZoomEnabled,
                    readingMode: readerReadingMode,
                    toggleUI: { toggleReaderUI() },
                    turnPage: { direction in
                        Task {
                            await handleContinuousTapPage(
                                direction,
                                images: images,
                                viewportHeight: geometry.size.height,
                                targetPixelWidth: targetPixelWidth,
                                proxy: proxy
                            )
                        }
                    }
                )
                .readerAutoPaging(
                    isEnabled: isAutoPaging && !isChapterSheetPresented && !smoothContinuousAutoPaging,
                    interval: boundedAutoPageInterval
                ) {
                    handleContinuousAutoPageTick(
                        images: images,
                        viewportHeight: geometry.size.height,
                        targetPixelWidth: targetPixelWidth
                    )
                }
                .readerSmoothAutoPaging(
                    isEnabled: isAutoPaging && !isChapterSheetPresented && smoothContinuousAutoPaging,
                    pointsPerSecond: smoothAutoPagingPointsPerSecond(viewportHeight: geometry.size.height)
                ) { distance in
                    handleSmoothContinuousAutoPageStep(
                        distance: distance,
                        viewportHeight: geometry.size.height,
                        targetPixelWidth: targetPixelWidth
                    )
                }
                .onPreferenceChange(ReaderVisiblePageFramesPreferenceKey.self) { pageFrames in
                    syncContinuousVisiblePage(
                        pageFrames: pageFrames,
                        viewportHeight: geometry.size.height,
                        viewportWidth: contentWidth,
                        images: images,
                        targetPixelWidth: targetPixelWidth,
                        proxy: proxy
                    )
                }
                .onChange(of: contentWidth) { width in
                    continuousScrollBridge.cancelPendingScrollAdjustment()
                    continuousViewportPosition.updateViewportWidth(
                        width,
                        isUserInteracting: continuousScrollBridge.isUserInteracting
                    )
                }
                .task(id: viewModel.currentChapterIndex) {
                    resetContinuousImageState()
                    continuousScrollTracker.reset()
                    continuousViewportPosition.reset()
                    scrollContinuous(toY: 0, animated: false)
                    focusContinuousLoadableImage(viewModel.currentPageIndex, images: images)
                    updateReadingPage(viewModel.currentPageIndex, totalPages: images.count, targetPixelWidth: targetPixelWidth, force: true)
                    await scrollToInitialPage(proxy: proxy)
                }
                .onChange(of: progressJumpRequest) { request in
                    continuousViewportPosition.cancelRestoration()
                    handleProgressJumpRequest(
                        request,
                        images: images,
                        targetPixelWidth: targetPixelWidth
                    ) { pageIndex in
                        continuousScrollTracker.setReady()
                        focusContinuousLoadableImage(pageIndex, images: images)
                        scrollToPage(pageIndex, proxy: proxy, animated: true)
                    }
                }
                .readerContinuousZoom(
                    configuration: readerZoomConfiguration,
                    resetID: continuousZoomResetID,
                    allowsInteraction: allowsContinuousZoom(images: images)
                )
                .onDisappear {
                    continuousViewportPosition.reset()
                }
            }
        }
        .ignoresSafeArea(.container)
    }

    #if os(iOS)
    @ViewBuilder
    private func pageCurlReaderContent(images: [ComicChapterImage]) -> some View {
        GeometryReader { geometry in
            let targetPixelWidth = readerTargetPixelWidth(for: geometry.size.width)
            let pageCount = images.count + (pagedCommentPageIndex(for: images) == nil ? 0 : 1)

            ReaderPageCurlView(
                pageCount: pageCount,
                selectedIndex: $pagedPageIndex,
                contentID: pageCurlContentID(images: images)
            ) { index in
                ZStack {
                    Color.black

                    if images.indices.contains(index) {
                        ReaderImageView(
                            image: images[index],
                            retryCount: boundedImageRetryCount,
                            retryInterval: boundedImageRetryInterval,
                            targetPixelWidth: targetPixelWidth,
                            containerSize: geometry.size,
                            isLoadAllowed: isImageInPreloadWindow(
                                index,
                                around: pagedPageIndex,
                                imageCount: images.count
                            ),
                            zoomConfiguration: readerZoomConfiguration,
                            dimsImage: dimsReaderImages
                        )
                    } else if index == images.count,
                              shouldShowChapterCommentsAtEnd,
                              let chapter = currentChapter {
                        ReaderChapterCommentsView(
                            item: detail.item,
                            chapter: chapter,
                            chapterIndex: viewModel.currentChapterIndex,
                            service: service,
                            account: platformAccounts.account(for: detail.item.platform),
                            localCommentsProvider: localChapterCommentsProvider
                        )
                    }
                }
                .frame(width: geometry.size.width, height: geometry.size.height)
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
            .background(Color.black)
            .ignoresSafeArea(.container)
            .readerInteractionGesture(
                size: geometry.size,
                mode: readerUIToggleMode,
                tapPagingEnabled: tapPagingEnabled,
                tapPagingEdgePercent: boundedTapPagingEdgePercent,
                tapPagingInverted: tapPagingInverted,
                doubleTapZoomEnabled: effectiveDoubleTapZoomEnabled,
                readingMode: readerReadingMode,
                toggleUI: { toggleReaderUI() },
                turnPage: { direction in
                    Task {
                        await turnPage(
                            direction,
                            images: images,
                            targetPixelWidth: targetPixelWidth
                        ) { pageIndex in
                            setPagedPageIndex(pageIndex, animated: true)
                        }
                    }
                }
            )
            .readerAutoPaging(
                isEnabled: isAutoPaging && !isChapterSheetPresented,
                interval: boundedAutoPageInterval
            ) {
                handleAutoPageTick(images: images, targetPixelWidth: targetPixelWidth) { pageIndex in
                    setPagedPageIndex(pageIndex, animated: true)
                }
            }
            .onAppear {
                _ = syncPagedSelection(images: images, targetPixelWidth: targetPixelWidth)
            }
            .onChange(of: viewModel.currentChapterIndex) { _ in
                _ = syncPagedSelection(images: images, targetPixelWidth: targetPixelWidth)
            }
            .onChange(of: pagedPageIndex) { newValue in
                if images.indices.contains(newValue) {
                    updateReadingPage(
                        newValue,
                        totalPages: images.count,
                        targetPixelWidth: targetPixelWidth
                    )
                }
            }
            .onChange(of: progressJumpRequest) { request in
                handleProgressJumpRequest(
                    request,
                    images: images,
                    targetPixelWidth: targetPixelWidth
                ) { pageIndex in
                    setPagedPageIndex(pageIndex, animated: true)
                }
            }
        }
        .ignoresSafeArea(.container)
    }

    private func pageCurlContentID(images: [ComicChapterImage]) -> String {
        "page-curl-\(detail.item.platform.rawValue)-\(detail.item.id)-\(viewModel.currentChapterIndex)-\(images.count)-\(shouldShowChapterCommentsAtEnd)"
    }
    #endif

    @ViewBuilder
    private func horizontalPagedReaderContent(images: [ComicChapterImage]) -> some View {
        PicaxDuoMetricsReader { geometry, duoMetrics in
            let isDualPage = ReaderDualPagePlanner.shouldUseDualPage(
                mode: readerDualPageMode,
                readingMode: readerReadingMode,
                viewportSize: geometry.size,
                hasActiveVerticalFold: duoMetrics.activeFoldDivision?.axis == .vertical
            )
            let spreads = isDualPage ? makeHorizontalSpreads(for: images) : []
            let targetPixelWidth = readerTargetPixelWidth(
                for: isDualPage ? geometry.size.width / 2 : geometry.size.width
            )
            ScrollViewReader { proxy in
                horizontalPagedScroll(
                    images: images,
                    size: geometry.size,
                    duoMetrics: duoMetrics,
                    isDualPage: isDualPage,
                    spreads: spreads,
                    targetPixelWidth: targetPixelWidth
                )
                    .frame(width: geometry.size.width, height: geometry.size.height)
                    .background(readerBackgroundColor)
                    .environment(\.layoutDirection, readerReadingMode == .rightToLeft ? .rightToLeft : .leftToRight)
                    .readerInteractionGesture(
                        size: geometry.size,
                        mode: readerUIToggleMode,
                        tapPagingEnabled: tapPagingEnabled,
                        tapPagingEdgePercent: boundedTapPagingEdgePercent,
                        tapPagingInverted: tapPagingInverted,
                        doubleTapZoomEnabled: effectiveDoubleTapZoomEnabled,
                        readingMode: readerReadingMode,
                        toggleUI: { toggleReaderUI() },
                        turnPage: { direction in
                            Task {
                                await turnHorizontalPage(
                                    direction,
                                    images: images,
                                    isDualPage: isDualPage,
                                    spreads: spreads,
                                    targetPixelWidth: targetPixelWidth,
                                    proxy: proxy
                                )
                            }
                        }
                    )
                    .readerAutoPaging(isEnabled: isAutoPaging && !isChapterSheetPresented, interval: boundedAutoPageInterval) {
                        handleHorizontalAutoPageTick(
                            images: images,
                            isDualPage: isDualPage,
                            spreads: spreads,
                            targetPixelWidth: targetPixelWidth,
                            proxy: proxy
                        )
                    }
                    .onAppear {
                        let pageIndex = syncPagedSelection(images: images, targetPixelWidth: targetPixelWidth)
                        restoreHorizontalPagedScrollPosition(
                            to: pageIndex,
                            isDualPage: isDualPage,
                            spreads: spreads,
                            proxy: proxy
                        )
                    }
                    .onChange(of: viewModel.currentChapterIndex) { _ in
                        let pageIndex = syncPagedSelection(images: images, targetPixelWidth: targetPixelWidth)
                        restoreHorizontalPagedScrollPosition(
                            to: pageIndex,
                            isDualPage: isDualPage,
                            spreads: spreads,
                            proxy: proxy
                        )
                    }
                    .onChange(of: geometry.size) { _ in
                        restoreHorizontalPagedScrollPosition(
                            to: pagedPageIndex,
                            isDualPage: isDualPage,
                            spreads: spreads,
                            proxy: proxy
                        )
                    }
                    .onChange(of: isDualPage) { newIsDualPage in
                        let nextSpreads = newIsDualPage ? makeHorizontalSpreads(for: images) : []
                        restoreHorizontalPagedScrollPosition(
                            to: pagedPageIndex,
                            isDualPage: newIsDualPage,
                            spreads: nextSpreads,
                            proxy: proxy
                        )
                    }
                    .onChange(of: dualPageCoverSingle) { _ in
                        guard isDualPage else { return }
                        restoreHorizontalPagedScrollPosition(
                            to: pagedPageIndex,
                            isDualPage: true,
                            spreads: makeHorizontalSpreads(for: images),
                            proxy: proxy
                        )
                    }
                    .onChange(of: pagedPageIndex) { newValue in
                        if images.indices.contains(newValue) {
                            updateReadingPage(newValue, totalPages: images.count, targetPixelWidth: targetPixelWidth)
                        }
                    }
                    .onChange(of: progressJumpRequest) { request in
                        handleProgressJumpRequest(
                            request,
                            images: images,
                            targetPixelWidth: targetPixelWidth
                        ) { pageIndex in
                            setPagedPageIndex(pageIndex, animated: false)
                            scrollToHorizontalPageTarget(
                                pageIndex,
                                isDualPage: isDualPage,
                                spreads: spreads,
                                proxy: proxy,
                                animated: true
                            )
                        }
                    }
            }
        }
        .ignoresSafeArea(.container)
    }

    @ViewBuilder
    private func horizontalPagedScroll(
        images: [ComicChapterImage],
        size: CGSize,
        duoMetrics: DuoViewportLayoutMetrics,
        isDualPage: Bool,
        spreads: [ReaderDualPageSpread],
        targetPixelWidth: Int?
    ) -> some View {
        let scroll = ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 0) {
                if isDualPage {
                    ForEach(spreads) { spread in
                        ReaderDualPageSpreadView(
                            spread: spread,
                            images: images,
                            readingMode: readerReadingMode,
                            containerSize: size,
                            duoMetrics: duoMetrics,
                            spineStyle: readerDualPageSpineStyle,
                            retryCount: boundedImageRetryCount,
                            retryInterval: boundedImageRetryInterval,
                            displayScale: displayScale,
                            isLoadAllowed: { pageIndex in
                                isImageInPreloadWindow(
                                    pageIndex,
                                    around: pagedPageIndex,
                                    imageCount: images.count,
                                    extraRadius: 2
                                )
                            },
                            zoomConfiguration: readerZoomConfiguration,
                            dimsImages: dimsReaderImages,
                            backgroundColor: readerBackgroundColor,
                            onAspectRatioResolved: { _, aspectRatio in
                                if ReaderDualPagePlanner.isLandscapeSpreadImage(aspectRatio: aspectRatio) {
                                    spreadAspectRatioRevision &+= 1
                                }
                            }
                        )
                        .id(readerSpreadID(spread))
                        .onAppear {
                            guard !isRestoringPagedScrollPosition else { return }
                            if !spread.contains(pageIndex: pagedPageIndex) {
                                pagedPageIndex = spread.primaryPageIndex
                            }
                        }
                    }
                } else {
                    ForEach(images.indices, id: \.self) { index in
                        ReaderImageView(
                            image: images[index],
                            retryCount: boundedImageRetryCount,
                            retryInterval: boundedImageRetryInterval,
                            targetPixelWidth: targetPixelWidth,
                            containerSize: size,
                            isLoadAllowed: isImageInPreloadWindow(index, around: pagedPageIndex, imageCount: images.count),
                            zoomConfiguration: readerZoomConfiguration,
                            dimsImage: dimsReaderImages
                        )
                        .frame(width: size.width, height: size.height)
                        .id(readerPageID(index))
                        .onAppear {
                            guard !isRestoringPagedScrollPosition else { return }
                            if pagedPageIndex != index {
                                pagedPageIndex = index
                            }
                        }
                    }
                }
                if shouldShowChapterCommentsAtEnd,
                   let chapter = currentChapter {
                    ReaderChapterCommentsView(
                        item: detail.item,
                        chapter: chapter,
                        chapterIndex: viewModel.currentChapterIndex,
                        service: service,
                        account: platformAccounts.account(for: detail.item.platform),
                        localCommentsProvider: localChapterCommentsProvider
                    )
                    .frame(width: size.width, height: size.height)
                    .id(readerCommentsPageID())
                    .onAppear {
                        guard !isRestoringPagedScrollPosition else { return }
                        if pagedPageIndex != images.count {
                            pagedPageIndex = images.count
                        }
                    }
                }
            }
            .modifier(ReaderScrollTargetLayoutModifier())
        }

        scroll
            .modifier(ReaderPagingScrollModifier())
            .readerScrollOffsetObserver(axis: .horizontal) { oldValue, newValue in
                syncHorizontalPagedScrollOffset(
                    oldValue: oldValue,
                    newValue: newValue,
                    pageExtent: size.width,
                    images: images,
                    isDualPage: isDualPage,
                    spreads: spreads,
                    targetPixelWidth: targetPixelWidth
                )
            }
    }

    @ViewBuilder
    private func verticalPagedReaderContent(images: [ComicChapterImage]) -> some View {
        GeometryReader { geometry in
            let targetPixelWidth = readerTargetPixelWidth(for: geometry.size.width)
            ScrollViewReader { proxy in
                verticalPagedScroll(images: images, size: geometry.size, targetPixelWidth: targetPixelWidth)
                    .frame(width: geometry.size.width, height: geometry.size.height)
                    .background(readerBackgroundColor)
                    .readerInteractionGesture(
                        size: geometry.size,
                        mode: readerUIToggleMode,
                        tapPagingEnabled: tapPagingEnabled,
                        tapPagingEdgePercent: boundedTapPagingEdgePercent,
                        tapPagingInverted: tapPagingInverted,
                        doubleTapZoomEnabled: effectiveDoubleTapZoomEnabled,
                        readingMode: readerReadingMode,
                        toggleUI: { toggleReaderUI() },
                        turnPage: { direction in
                            Task {
                                await turnPage(direction, images: images, targetPixelWidth: targetPixelWidth) { pageIndex in
                                    setPagedPageIndex(pageIndex, animated: false)
                                    if pageIndex == images.count, pagedCommentPageIndex(for: images) != nil {
                                        scrollToComments(proxy: proxy, animated: true)
                                    } else {
                                        scrollToPage(pageIndex, proxy: proxy, animated: true)
                                    }
                                }
                            }
                        }
                    )
                    .readerAutoPaging(isEnabled: isAutoPaging && !isChapterSheetPresented, interval: boundedAutoPageInterval) {
                        handleAutoPageTick(images: images, targetPixelWidth: targetPixelWidth) { pageIndex in
                            setPagedPageIndex(pageIndex, animated: false)
                            if pageIndex == images.count, pagedCommentPageIndex(for: images) != nil {
                                scrollToComments(proxy: proxy, animated: true)
                            } else {
                                scrollToPage(pageIndex, proxy: proxy, animated: true)
                            }
                        }
                    }
                    .onAppear {
                        let pageIndex = syncPagedSelection(images: images, targetPixelWidth: targetPixelWidth)
                        scrollToPagedSelection(pageIndex, proxy: proxy)
                    }
                    .onChange(of: viewModel.currentChapterIndex) { _ in
                        let pageIndex = syncPagedSelection(images: images, targetPixelWidth: targetPixelWidth)
                        scrollToPagedSelection(pageIndex, proxy: proxy)
                    }
                    .onChange(of: geometry.size) { _ in
                        scrollToPagedSelection(pagedPageIndex, proxy: proxy)
                    }
                    .onChange(of: pagedPageIndex) { newValue in
                        if images.indices.contains(newValue) {
                            updateReadingPage(newValue, totalPages: images.count, targetPixelWidth: targetPixelWidth)
                        }
                    }
	                    .onChange(of: progressJumpRequest) { request in
	                        handleProgressJumpRequest(
	                            request,
	                            images: images,
	                            targetPixelWidth: targetPixelWidth
	                        ) { pageIndex in
	                            setPagedPageIndex(pageIndex, animated: false)
	                            scrollToPage(pageIndex, proxy: proxy, animated: true)
	                        }
	                    }
            }
        }
        .ignoresSafeArea(.container)
    }

    @ViewBuilder
    private func verticalPagedScroll(images: [ComicChapterImage], size: CGSize, targetPixelWidth: Int?) -> some View {
        let scroll = ScrollView(.vertical) {
            LazyVStack(spacing: 0) {
                ForEach(images.indices, id: \.self) { index in
                    ReaderImageView(
                        image: images[index],
                        retryCount: boundedImageRetryCount,
                        retryInterval: boundedImageRetryInterval,
                        targetPixelWidth: targetPixelWidth,
                        containerSize: size,
                        isLoadAllowed: isImageInPreloadWindow(index, around: pagedPageIndex, imageCount: images.count),
                        zoomConfiguration: readerZoomConfiguration,
                        dimsImage: dimsReaderImages
                    )
                        .frame(width: size.width, height: size.height)
                        .id(readerPageID(index))
                        .onAppear {
                            guard !isRestoringPagedScrollPosition else { return }
                            if pagedPageIndex != index {
                                pagedPageIndex = index
                            }
                        }
                }
                if shouldShowChapterCommentsAtEnd,
                   let chapter = currentChapter {
                    ReaderChapterCommentsView(
                        item: detail.item,
                        chapter: chapter,
                        chapterIndex: viewModel.currentChapterIndex,
                        service: service,
                        account: platformAccounts.account(for: detail.item.platform),
                        localCommentsProvider: localChapterCommentsProvider
                    )
                    .frame(width: size.width, height: size.height)
                    .id(readerCommentsPageID())
                    .onAppear {
                        guard !isRestoringPagedScrollPosition else { return }
                        if pagedPageIndex != images.count {
                            pagedPageIndex = images.count
                        }
                    }
                }
            }
            .modifier(ReaderScrollTargetLayoutModifier())
        }

        scroll
            .modifier(ReaderPagingScrollModifier())
            .readerScrollOffsetObserver(axis: .vertical) { oldValue, newValue in
                syncPagedScrollOffset(
                    oldValue: oldValue,
                    newValue: newValue,
                    pageExtent: size.height,
                    images: images,
                    targetPixelWidth: targetPixelWidth
                )
            }
    }

    private func load(force: Bool = false) async {
        let record = readingHistory.record(for: detail.item)
        let progress = ignoresHistoryProgress ? nil : record?.progress
        let chapterIndex = progress?.status == .viewed ? initialChapterIndex : progress?.chapterIndex ?? initialChapterIndex
        let pageIndex = progress?.status == .viewed ? initialPageIndex : progress?.pageIndex ?? initialPageIndex
        await loadChapter(at: chapterIndex, pageIndex: pageIndex, force: force)
    }

    private func scrollToInitialPage(proxy: ScrollViewProxy) async {
        let pageIndex = max(viewModel.requestedPageIndex, 0)
        try? await Task.sleep(nanoseconds: 250_000_000)
        guard !Task.isCancelled, !continuousScrollTracker.isReady else { return }
        continuousScrollTracker.setReady()
        guard !continuousScrollTracker.hasUserScrolled,
              !continuousScrollBridge.isUserInteracting else { return }
        scrollToPage(pageIndex, proxy: proxy, animated: false)
    }

    private func scrollToPage(
        _ pageIndex: Int,
        proxy: ScrollViewProxy,
        anchor: UnitPoint = .top,
        animated: Bool
    ) {
        if animated {
            withAnimation(readerPageTurnAnimation) {
                proxy.scrollTo(readerPageID(pageIndex), anchor: anchor)
            }
        } else {
            proxy.scrollTo(readerPageID(pageIndex), anchor: anchor)
        }
    }

    private func scrollToComments(
        proxy: ScrollViewProxy,
        anchor: UnitPoint = .top,
        animated: Bool
    ) {
        if animated {
            withAnimation(readerPageTurnAnimation) {
                proxy.scrollTo(readerCommentsPageID(), anchor: anchor)
            }
        } else {
            proxy.scrollTo(readerCommentsPageID(), anchor: anchor)
        }
    }

    private func scrollContinuous(toY y: CGFloat, animated: Bool) {
        continuousViewportPosition.cancelRestoration()
        let targetY = max(y, 0)
        if continuousScrollBridge.scroll(toY: targetY, animated: animated) {
            continuousScrollTracker.updateScrollY(targetY)
        }
    }

    private func setPagedPageIndex(_ pageIndex: Int, animated: Bool) {
        if animated {
            withAnimation(readerPageTurnAnimation) {
                pagedPageIndex = pageIndex
            }
        } else {
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                pagedPageIndex = pageIndex
            }
        }
    }

    private func readerPageID(_ index: Int) -> String {
        "page-\(viewModel.currentChapterIndex)-\(index)"
    }

    private func readerSpreadID(_ spread: ReaderDualPageSpread) -> String {
        "spread-\(viewModel.currentChapterIndex)-\(spread.id)"
    }

    private func makeHorizontalSpreads(for images: [ComicChapterImage]) -> [ReaderDualPageSpread] {
        _ = spreadAspectRatioRevision
        return ReaderDualPagePlanner.buildSpreads(
            pageCount: images.count,
            coverSingle: dualPageCoverSingle
        ) { index in
            ReaderImageAspectRatioCache.shared.aspectRatio(for: images[index].urlString)
        }
    }

    private var continuousZoomResetID: String {
        "\(detail.item.platform.rawValue)-\(detail.item.id)-\(viewModel.currentChapterIndex)"
    }

    private var continuousReaderCoordinateSpace: String {
        "reader-continuous-\(detail.item.platform.rawValue)-\(detail.item.id)-\(viewModel.currentChapterIndex)"
    }

    private func readerCommentsPageID() -> String {
        "comments-\(viewModel.currentChapterIndex)"
    }

    private func syncPagedSelection(images: [ComicChapterImage], targetPixelWidth: Int?) -> Int {
        let pageIndex = min(max(viewModel.requestedPageIndex, 0), max(images.count - 1, 0))
        pagedPageIndex = pageIndex
        updateReadingPage(pageIndex, totalPages: images.count, targetPixelWidth: targetPixelWidth, force: true)
        return pageIndex
    }

    private func syncPagedScrollOffset(
        oldValue: CGFloat,
        newValue: CGFloat,
        pageExtent: CGFloat,
        images: [ComicChapterImage],
        targetPixelWidth: Int?
    ) {
        guard pageExtent.isFinite, pageExtent > 0, !images.isEmpty, !isRestoringPagedScrollPosition else { return }
        let rawPage = max(newValue / pageExtent, 0)
        let incomingPage: Int
        if newValue < oldValue {
            incomingPage = Int(floor(rawPage))
        } else if newValue > oldValue {
            incomingPage = Int(ceil(rawPage))
        } else {
            incomingPage = Int(round(rawPage))
        }
        let pageIndex = min(max(incomingPage, 0), images.count - 1)
        guard pageIndex != pagedPageIndex else { return }

        pagedPageIndex = pageIndex
        updateReadingPage(pageIndex, totalPages: images.count, targetPixelWidth: targetPixelWidth)
    }

    private func scrollToPagedSelection(_ pageIndex: Int, proxy: ScrollViewProxy) {
        restorePagedScrollPosition(to: pageIndex, proxy: proxy, anchor: .top)
    }

    private func scrollToHorizontalPageTarget(
        _ pageIndex: Int,
        isDualPage: Bool,
        spreads: [ReaderDualPageSpread],
        proxy: ScrollViewProxy,
        animated: Bool
    ) {
        let targetID: String
        if isDualPage {
            let spreadIndex = ReaderDualPagePlanner.spreadIndex(containing: pageIndex, in: spreads)
            guard spreads.indices.contains(spreadIndex) else { return }
            targetID = readerSpreadID(spreads[spreadIndex])
        } else {
            targetID = readerPageID(pageIndex)
        }
        if animated {
            withAnimation(readerPageTurnAnimation) {
                proxy.scrollTo(targetID, anchor: .leading)
            }
        } else {
            proxy.scrollTo(targetID, anchor: .leading)
        }
    }

    private func restoreHorizontalPagedScrollPosition(
        to pageIndex: Int,
        isDualPage: Bool,
        spreads: [ReaderDualPageSpread],
        proxy: ScrollViewProxy
    ) {
        let token = UUID()
        pagedScrollRestoreToken = token
        isRestoringPagedScrollPosition = true

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            guard pagedScrollRestoreToken == token else { return }
            scrollToHorizontalPageTarget(
                pageIndex,
                isDualPage: isDualPage,
                spreads: spreads,
                proxy: proxy,
                animated: false
            )
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                guard pagedScrollRestoreToken == token else { return }
                isRestoringPagedScrollPosition = false
            }
        }
    }

    private func syncHorizontalPagedScrollOffset(
        oldValue: CGFloat,
        newValue: CGFloat,
        pageExtent: CGFloat,
        images: [ComicChapterImage],
        isDualPage: Bool,
        spreads: [ReaderDualPageSpread],
        targetPixelWidth: Int?
    ) {
        guard isDualPage else {
            syncPagedScrollOffset(
                oldValue: oldValue,
                newValue: newValue,
                pageExtent: pageExtent,
                images: images,
                targetPixelWidth: targetPixelWidth
            )
            return
        }
        guard pageExtent.isFinite, pageExtent > 0, !spreads.isEmpty, !isRestoringPagedScrollPosition else { return }
        let rawSlot = max(newValue / pageExtent, 0)
        let incomingSlot: Int
        if newValue < oldValue {
            incomingSlot = Int(floor(rawSlot))
        } else if newValue > oldValue {
            incomingSlot = Int(ceil(rawSlot))
        } else {
            incomingSlot = Int(round(rawSlot))
        }
        let spreadIndex = min(max(incomingSlot, 0), spreads.count - 1)
        let spread = spreads[spreadIndex]
        guard !spread.contains(pageIndex: pagedPageIndex) else { return }
        pagedPageIndex = spread.primaryPageIndex
        updateReadingPage(spread.primaryPageIndex, totalPages: images.count, targetPixelWidth: targetPixelWidth)
    }

    private func turnHorizontalPage(
        _ direction: ReaderPageTurnDirection,
        images: [ComicChapterImage],
        isDualPage: Bool,
        spreads: [ReaderDualPageSpread],
        targetPixelWidth: Int?,
        allowsChapterTurn: Bool = true,
        proxy: ScrollViewProxy
    ) async -> Bool {
        guard isDualPage, !spreads.isEmpty else {
            return await turnPage(
                direction,
                images: images,
                targetPixelWidth: targetPixelWidth,
                allowsChapterTurn: allowsChapterTurn
            ) { pageIndex in
                setPagedPageIndex(pageIndex, animated: false)
                if pageIndex == images.count, pagedCommentPageIndex(for: images) != nil {
                    scrollToComments(proxy: proxy, anchor: .leading, animated: true)
                } else {
                    scrollToPage(pageIndex, proxy: proxy, anchor: .leading, animated: true)
                }
            }
        }

        let commentPageIndex = pagedCommentPageIndex(for: images)
        if let commentPageIndex, pagedPageIndex == commentPageIndex, direction == .previous,
           let lastSpread = spreads.last {
            setPagedPageIndex(lastSpread.primaryPageIndex, animated: false)
            scrollToHorizontalPageTarget(
                lastSpread.primaryPageIndex,
                isDualPage: true,
                spreads: spreads,
                proxy: proxy,
                animated: true
            )
            updateReadingPage(lastSpread.primaryPageIndex, totalPages: images.count, targetPixelWidth: targetPixelWidth)
            return true
        }

        if let nextPageIndex = ReaderDualPagePlanner.steppedPageIndex(
            from: pagedPageIndex,
            direction: direction,
            in: spreads
        ) {
            setPagedPageIndex(nextPageIndex, animated: false)
            scrollToHorizontalPageTarget(
                nextPageIndex,
                isDualPage: true,
                spreads: spreads,
                proxy: proxy,
                animated: true
            )
            updateReadingPage(nextPageIndex, totalPages: images.count, targetPixelWidth: targetPixelWidth)
            return true
        }

        if direction == .next, let commentPageIndex, pagedPageIndex != commentPageIndex {
            setPagedPageIndex(commentPageIndex, animated: false)
            scrollToComments(proxy: proxy, anchor: .leading, animated: true)
            return true
        }

        guard allowsChapterTurn else { return false }
        switch direction {
        case .next:
            guard viewModel.canLoadNextChapter else {
                return moveReadingList(.next, respectsAutoAdvanceSetting: true, completedCurrentBook: true)
            }
            await viewModel.loadNextChapter(
                account: platformAccounts.account(for: detail.item.platform),
                preloadImageCount: boundedPreloadImageCount,
                preloadDelay: readerPreloadDelay
            )
            return true
        case .previous:
            guard viewModel.canLoadPreviousChapter else {
                return moveReadingList(.previous, respectsAutoAdvanceSetting: true)
            }
            await viewModel.loadPreviousChapter(
                account: platformAccounts.account(for: detail.item.platform),
                preloadImageCount: boundedPreloadImageCount,
                preloadDelay: readerPreloadDelay
            )
            return true
        }
    }

    private func handleHorizontalAutoPageTick(
        images: [ComicChapterImage],
        isDualPage: Bool,
        spreads: [ReaderDualPageSpread],
        targetPixelWidth: Int?,
        proxy: ScrollViewProxy
    ) {
        guard isAutoPaging, !isAutoPagingTurnInFlight, !isChapterSheetPresented else { return }
        isAutoPagingTurnInFlight = true
        Task {
            if await handlePagedAutoPagingAtCommentBoundary(images: images, selectPage: { pageIndex in
                setPagedPageIndex(pageIndex, animated: false)
                if pageIndex == images.count, pagedCommentPageIndex(for: images) != nil {
                    scrollToComments(proxy: proxy, anchor: .leading, animated: true)
                } else {
                    scrollToHorizontalPageTarget(
                        pageIndex,
                        isDualPage: isDualPage,
                        spreads: spreads,
                        proxy: proxy,
                        animated: true
                    )
                }
            }) {
                isAutoPagingTurnInFlight = false
                return
            }

            let didTurn = await turnHorizontalPage(
                .next,
                images: images,
                isDualPage: isDualPage,
                spreads: spreads,
                targetPixelWidth: targetPixelWidth,
                allowsChapterTurn: autoPagingTurnsChapter,
                proxy: proxy
            )
            isAutoPagingTurnInFlight = false
            if !didTurn {
                stopAutoPaging(toast: "已到最后一页")
            }
        }
    }

    private func restorePagedScrollPosition(to pageIndex: Int, proxy: ScrollViewProxy, anchor: UnitPoint) {
        let token = UUID()
        pagedScrollRestoreToken = token
        isRestoringPagedScrollPosition = true

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            guard pagedScrollRestoreToken == token else { return }
            scrollToPage(pageIndex, proxy: proxy, anchor: anchor, animated: false)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                guard pagedScrollRestoreToken == token else { return }
                isRestoringPagedScrollPosition = false
            }
        }
    }

    private func handleAutoPageTick(
        images: [ComicChapterImage],
        targetPixelWidth: Int?,
        selectPage: @escaping (Int) -> Void
    ) {
        guard isAutoPaging, !isAutoPagingTurnInFlight, !isChapterSheetPresented else { return }
        isAutoPagingTurnInFlight = true
        Task {
            if await handlePagedAutoPagingAtCommentBoundary(images: images, selectPage: selectPage) {
                isAutoPagingTurnInFlight = false
                return
            }

            let didTurn = await turnPage(
                .next,
                images: images,
                targetPixelWidth: targetPixelWidth,
                allowsChapterTurn: autoPagingTurnsChapter,
                selectPage: selectPage
            )
            isAutoPagingTurnInFlight = false
            if !didTurn {
                stopAutoPaging(toast: "已到最后一页")
            }
        }
    }

    @MainActor
    private func handlePagedAutoPagingAtCommentBoundary(
        images: [ComicChapterImage],
        selectPage: @escaping (Int) -> Void
    ) async -> Bool {
        guard let commentPageIndex = pagedCommentPageIndex(for: images) else {
            return false
        }

        let currentPage = min(max(pagedPageIndex, 0), commentPageIndex)
        guard currentPage >= max(images.count - 1, 0) else {
            return false
        }

        if autoPagingTurnsChapter, viewModel.canLoadNextChapter {
            await viewModel.loadNextChapter(
                account: platformAccounts.account(for: detail.item.platform),
                preloadImageCount: boundedPreloadImageCount,
                preloadDelay: readerPreloadDelay
            )
            return true
        }

        if autoPagingTurnsChapter,
           moveReadingList(
               .next,
               respectsAutoAdvanceSetting: true,
               completedCurrentBook: true
           ) {
            return true
        }

	        if currentPage != commentPageIndex {
	            selectPage(commentPageIndex)
	        }
        stopAutoPaging(toast: "已到最后一页")
        return true
    }

    private func handleContinuousAutoPageTick(
        images: [ComicChapterImage],
        viewportHeight: CGFloat,
        targetPixelWidth: Int?
    ) {
        guard isAutoPaging,
              !smoothContinuousAutoPaging,
              !continuousViewportPosition.isRestoring,
              !isAutoPagingTurnInFlight,
              !isChapterSheetPresented else {
            return
        }
        guard viewportHeight.isFinite, viewportHeight > 0 else { return }

        isAutoPagingTurnInFlight = true
        let distance = viewportHeight * CGFloat(boundedAutoPageDistancePercent) / 100
        let maxY = continuousScrollTracker.maxScrollY(fallbackViewportHeight: viewportHeight)
        let targetY = min(continuousScrollTracker.scrollY + max(distance, 1), maxY)

        scrollContinuous(toY: targetY, animated: true)

        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 260_000_000)
            isAutoPagingTurnInFlight = false
            guard isAutoPaging else { return }
            if reachedContinuousBottom(in: images) {
                if shouldShowChapterCommentsAtEnd {
                    await finishAutoPagingAtChapterEnd(targetPixelWidth: targetPixelWidth)
                    return
                }
                let didTurn = await turnPage(.next, images: images, targetPixelWidth: targetPixelWidth, allowsChapterTurn: autoPagingTurnsChapter) { pageIndex in
                    continuousScrollTracker.reset()
                    scrollContinuous(toY: 0, animated: false)
                    updateReadingPage(pageIndex, totalPages: images.count, targetPixelWidth: targetPixelWidth)
                }
                if !didTurn {
                    stopAutoPaging(toast: "已到最后一页")
                }
            }
        }
    }

    private func handleSmoothContinuousAutoPageStep(
        distance: CGFloat,
        viewportHeight: CGFloat,
        targetPixelWidth: Int?
    ) {
        guard case .loaded(let images) = viewModel.state,
              !images.isEmpty,
              isAutoPaging,
              smoothContinuousAutoPaging,
              !continuousViewportPosition.isRestoring,
              !isAutoPagingTurnInFlight,
              !isChapterSheetPresented,
              !continuousScrollBridge.isUserInteracting,
              continuousScrollTracker.hasContentMetrics,
              viewportHeight.isFinite,
              viewportHeight > 0,
              distance.isFinite,
              distance > 0 else {
            return
        }

        let maxY = continuousScrollTracker.maxScrollY(fallbackViewportHeight: viewportHeight)
        let targetY = min(continuousScrollTracker.scrollY + distance, maxY)
        scrollContinuous(toY: targetY, animated: false)

        guard targetY >= maxY - 0.5 else { return }
        isAutoPagingTurnInFlight = true
        Task { @MainActor in
            if shouldShowChapterCommentsAtEnd {
                await finishAutoPagingAtChapterEnd(targetPixelWidth: targetPixelWidth)
                return
            }

            let didTurn = await turnPage(
                .next,
                images: images,
                targetPixelWidth: targetPixelWidth,
                allowsChapterTurn: autoPagingTurnsChapter
            ) { pageIndex in
                continuousScrollTracker.reset()
                scrollContinuous(toY: 0, animated: false)
                updateReadingPage(pageIndex, totalPages: images.count, targetPixelWidth: targetPixelWidth)
            }
            isAutoPagingTurnInFlight = false
            if !didTurn {
                stopAutoPaging(toast: "已到最后一页")
            }
        }
    }

    private func handleContinuousAutoPagingEnteredComments(targetPixelWidth: Int?) {
        guard isAutoPaging,
              readerReadingMode == .topToBottomContinuous,
              autoPagingCommentActionChapterIndex != viewModel.currentChapterIndex else {
            return
        }
        autoPagingCommentActionChapterIndex = viewModel.currentChapterIndex
        isAutoPagingTurnInFlight = true

        Task { @MainActor in
            await finishAutoPagingAtChapterEnd(targetPixelWidth: targetPixelWidth)
        }
    }

    @MainActor
    private func finishAutoPagingAtChapterEnd(targetPixelWidth: Int?) async {
        if autoPagingTurnsChapter, viewModel.canLoadNextChapter {
            isAutoPagingTurnInFlight = true
            await viewModel.loadNextChapter(
                account: platformAccounts.account(for: detail.item.platform),
                preloadImageCount: boundedPreloadImageCount,
                preloadDelay: readerPreloadDelay
            )
            continuousScrollTracker.reset()
            scrollContinuous(toY: 0, animated: false)
            isAutoPagingTurnInFlight = false
            return
        }

        if autoPagingTurnsChapter,
           moveReadingList(
               .next,
               respectsAutoAdvanceSetting: true,
               completedCurrentBook: true
           ) {
            isAutoPagingTurnInFlight = false
            return
        }

        stopAutoPaging(toast: "已到最后一页")
    }

    private func handleContinuousTapPage(
        _ direction: ReaderPageTurnDirection,
        images: [ComicChapterImage],
        viewportHeight: CGFloat,
        targetPixelWidth: Int?,
        proxy: ScrollViewProxy
    ) async {
        guard viewportHeight.isFinite, viewportHeight > 0 else { return }
        let currentY = continuousScrollTracker.effectiveScrollY(fallback: nil)
        let maxY = continuousScrollTracker.maxScrollY(fallbackViewportHeight: viewportHeight)
        let distance = max(viewportHeight * CGFloat(boundedTapPagingDistancePercent) / 100, 1)

        switch direction {
        case .previous:
            if currentY <= 1 {
                _ = await turnPage(.previous, images: images, targetPixelWidth: targetPixelWidth, selectPage: { pageIndex in
                    scrollToPage(pageIndex, proxy: proxy, animated: true)
                })
                return
            }
            let targetY = max(currentY - distance, 0)
            scrollContinuous(toY: targetY, animated: true)
        case .next:
            if currentY >= maxY - 4 {
                _ = await turnPage(.next, images: images, targetPixelWidth: targetPixelWidth, selectPage: { pageIndex in
                    scrollToPage(pageIndex, proxy: proxy, animated: true)
                })
                return
            }
            let targetY = min(currentY + distance, maxY)
            scrollContinuous(toY: targetY, animated: true)
        }
    }

    @discardableResult
    private func turnPage(
        _ direction: ReaderPageTurnDirection,
        images: [ComicChapterImage],
        targetPixelWidth: Int?,
        allowsChapterTurn: Bool = true,
        selectPage: @escaping (Int) -> Void
    ) async -> Bool {
        guard !images.isEmpty else { return false }
        let commentPageIndex = pagedCommentPageIndex(for: images)
        let maxPageIndex = commentPageIndex ?? max(images.count - 1, 0)
        let currentCandidate = readerReadingMode == .topToBottomContinuous ? viewModel.currentPageIndex : pagedPageIndex
        let currentPage = min(max(currentCandidate, 0), maxPageIndex)
        let nextPage = direction == .next ? currentPage + 1 : currentPage - 1

        if images.indices.contains(nextPage) {
            selectPage(nextPage)
            updateReadingPage(nextPage, totalPages: images.count, targetPixelWidth: targetPixelWidth)
            return true
        }

        if let commentPageIndex, nextPage == commentPageIndex {
            selectPage(commentPageIndex)
            return true
        }

        guard allowsChapterTurn else { return false }
        switch direction {
        case .next:
            guard viewModel.canLoadNextChapter else {
                return moveReadingList(
                    .next,
                    respectsAutoAdvanceSetting: true,
                    completedCurrentBook: true
                )
            }
            await viewModel.loadNextChapter(
                account: platformAccounts.account(for: detail.item.platform),
                preloadImageCount: boundedPreloadImageCount,
                preloadDelay: readerPreloadDelay
            )
            return true
        case .previous:
            guard viewModel.canLoadPreviousChapter else {
                return moveReadingList(.previous, respectsAutoAdvanceSetting: true)
            }
            await viewModel.loadPreviousChapter(
                account: platformAccounts.account(for: detail.item.platform),
                preloadImageCount: boundedPreloadImageCount,
                preloadDelay: readerPreloadDelay
            )
            return true
        }
    }

    @MainActor
    private func moveReadingList(
        _ direction: ReaderPageTurnDirection,
        respectsAutoAdvanceSetting: Bool = false,
        completedCurrentBook: Bool = false
    ) -> Bool {
        guard let listContext else { return false }
        if respectsAutoAdvanceSetting, !readingListAutoAdvancesAtBoundary {
            return false
        }
        switch direction {
        case .previous:
            guard listContext.canMovePrevious else { return false }
            listContext.movePrevious()
            return true
        case .next:
            guard listContext.canMoveNext else { return false }
            if completedCurrentBook {
                listContext.moveNextAfterFinishingCurrent()
            } else {
                listContext.moveNext()
            }
            return true
        }
    }

    private var burnAfterReadingConfirmationMessage: String {
        if listContext != nil {
            return "开启后，本次“阅读全部”会一直保持阅后即焚，直到手动关闭或退出阅读器。只有读完当前漫画并成功切换到任意后续漫画后，才会自动删除上一部漫画的本地下载文件、下载记录和阅读列表项。未读完时切换或直接退出都不会删除；收藏与阅读历史会保留。"
        }
        return "退出当前阅读器后，将删除这本漫画的本地下载文件和下载记录。收藏与阅读历史会保留。"
    }

    private func updateReadingPage(_ index: Int, totalPages: Int, targetPixelWidth: Int?, force: Bool = false) {
        let didChange = viewModel.updateCurrentPage(index)
        guard didChange || force else { return }
        viewModel.scheduleImagePreload(
            aroundPage: index,
            count: boundedPreloadImageCount,
            delay: readerPreloadDelay,
            targetPixelWidth: targetPixelWidth
        )
        scheduleNextChapterPreload(targetPixelWidth: targetPixelWidth)
        scheduleReadingHistoryRecord(pageIndex: index, totalPages: totalPages)
    }

    private func scheduleNextChapterPreload(targetPixelWidth: Int?) {
        viewModel.scheduleNextChapterPreloadIfNeeded(
            enabled: preloadsNextChapterNearEnd,
            pageThreshold: boundedChapterEndPageThreshold,
            account: platformAccounts.account(for: detail.item.platform),
            preloadImageCount: boundedPreloadImageCount,
            targetPixelWidth: targetPixelWidth
        )
    }

    private func presentProgressSelection(respectsTapSetting: Bool = true) {
        guard !respectsTapSetting || progressTapSelectionEnabled else {
            return
        }

        let pageCount: Int
        if usesWholeBookContinuousReading {
            pageCount = viewModel.currentChapterPageCount
        } else if case .loaded(let images) = viewModel.state {
            pageCount = images.count
        } else {
            return
        }
        guard pageCount > 0 else { return }
        let pageIndex = min(max(viewModel.currentPageIndex, 0), pageCount - 1)
        progressSelectionContext = ReaderProgressSelectionContext(
            chapterIndex: viewModel.currentChapterIndex,
            chapterTitle: viewModel.navigationTitle,
            pageIndex: pageIndex,
            pageCount: pageCount
        )
    }

    private func requestProgressJump(to pageIndex: Int, chapterIndex: Int) {
        progressJumpRequest = ReaderProgressJumpRequest(
            chapterIndex: chapterIndex,
            pageIndex: pageIndex
        )
    }

    private func handleProgressJumpRequest(
        _ request: ReaderProgressJumpRequest?,
        images: [ComicChapterImage],
        targetPixelWidth: Int?,
        performJump: (Int) -> Void
    ) {
        guard let request else { return }
        defer {
            if progressJumpRequest?.id == request.id {
                progressJumpRequest = nil
            }
        }
        guard request.chapterIndex == viewModel.currentChapterIndex,
              !images.isEmpty else {
            return
        }

        let pageIndex = min(max(request.pageIndex, 0), images.count - 1)
        performJump(pageIndex)
        updateReadingPage(pageIndex, totalPages: images.count, targetPixelWidth: targetPixelWidth, force: true)
    }

    private func syncContinuousVisiblePage(
        pageFrames: [Int: CGRect],
        viewportHeight: CGFloat,
        viewportWidth: CGFloat,
        images: [ComicChapterImage],
        targetPixelWidth: Int?,
        proxy: ScrollViewProxy
    ) {
        guard readerReadingMode == .topToBottomContinuous,
              viewportHeight.isFinite,
              viewportHeight > 0,
              !images.isEmpty else {
            return
        }

        #if os(iOS)
        if let adjustment = continuousViewportPosition.updateFrames(
            pageFrames,
            viewportWidth: viewportWidth,
            scrollY: continuousScrollTracker.scrollY,
            isUserInteracting: continuousScrollBridge.isUserInteracting
        ) {
            switch adjustment {
            case .revealPage(let index):
                proxy.scrollTo(readerPageID(index), anchor: .top)
            case .scrollTo(let offset):
                if continuousScrollBridge.scroll(toY: offset, animated: false) {
                    let actualOffset = continuousScrollBridge.currentScrollY ?? offset
                    continuousScrollTracker.updateScrollY(actualOffset)
                    if abs(actualOffset - offset) > 0.5 {
                        continuousViewportPosition.cancelRestoration()
                    }
                }
            }
        }
        guard !continuousViewportPosition.isRestoring else { return }
        #endif

        let viewportHeight = continuousScrollTracker.visibleHeight > 0
            ? continuousScrollTracker.visibleHeight : viewportHeight
        let viewport = CGRect(x: 0, y: 0, width: .greatestFiniteMagnitude, height: viewportHeight)
        let viewportCenterY = viewportHeight / 2
        let visiblePages = pageFrames
            .filter { images.indices.contains($0.key) }
            .compactMap { index, frame -> (index: Int, visibleHeight: CGFloat, centerDistance: CGFloat)? in
                guard frame.minY.isFinite, frame.maxY.isFinite else { return nil }
                let visibleHeight = frame.intersection(viewport).height
                guard visibleHeight > 1 else { return nil }
                return (
                    index: index,
                    visibleHeight: visibleHeight,
                    centerDistance: abs(frame.midY - viewportCenterY)
                )
            }
        let pageIndex = visiblePages.max { lhs, rhs in
            if abs(lhs.visibleHeight - rhs.visibleHeight) > 1 {
                return lhs.visibleHeight < rhs.visibleHeight
            }
            return lhs.centerDistance > rhs.centerDistance
        }?.index

        guard let pageIndex else { return }
        focusContinuousLoadableImages(
            around: Set(visiblePages.map(\.index)),
            images: images
        )
        guard pageIndex != images.startIndex
                || viewModel.currentPageIndex == images.startIndex
                || continuousScrollTracker.isUserInteracting
                || continuousScrollTracker.wasLastUserScrollNearTop(
                    maximumOffset: (pageFrames[images.startIndex]?.height ?? viewportHeight) + CGFloat(imageSpacing)
                ) else {
            return
        }
        updateReadingPage(pageIndex, totalPages: images.count, targetPixelWidth: targetPixelWidth)
    }

    private func focusContinuousLoadableImages(
        around indices: Set<Int>,
        images: [ComicChapterImage]
    ) {
        guard !indices.isEmpty else {
            if continuousLoadableImageIDs.isEmpty {
                focusContinuousLoadableImage(viewModel.currentPageIndex, images: images)
            }
            return
        }

        let loadableIndices = expandedPreloadIndices(around: indices, imageCount: images.count)
        let imageIDs = Set(loadableIndices.map { images[$0].urlString })
        guard continuousLoadableImageIDs != imageIDs else { return }
        continuousLoadableImageIDs = imageIDs
    }

    private func focusContinuousLoadableImage(_ pageIndex: Int, images: [ComicChapterImage]) {
        guard !images.isEmpty else {
            continuousLoadableImageIDs.removeAll(keepingCapacity: true)
            return
        }

        let imageIDs = Set(preloadIndices(around: pageIndex, imageCount: images.count).map { images[$0].urlString })
        guard continuousLoadableImageIDs != imageIDs else { return }
        continuousLoadableImageIDs = imageIDs
    }

    private func isImageInPreloadWindow(
        _ index: Int,
        around pageIndex: Int,
        imageCount: Int,
        extraRadius: Int = 0
    ) -> Bool {
        preloadIndices(around: pageIndex, imageCount: imageCount, extraRadius: extraRadius).contains(index)
    }

    private func expandedPreloadIndices(around indices: Set<Int>, imageCount: Int) -> Set<Int> {
        guard imageCount > 0 else { return [] }
        var result = Set<Int>()
        for index in indices {
            result.formUnion(preloadIndices(around: index, imageCount: imageCount))
        }
        return result
    }

    private func preloadIndices(
        around pageIndex: Int,
        imageCount: Int,
        extraRadius: Int = 0
    ) -> Set<Int> {
        guard imageCount > 0 else { return [] }
        let boundedIndex = min(max(pageIndex, 0), imageCount - 1)
        let radius = boundedPreloadImageCount + max(extraRadius, 0)
        let startIndex = max(boundedIndex - radius, 0)
        let endIndex = min(boundedIndex + radius, imageCount - 1)
        return Set(startIndex...endIndex)
    }

    private func allowsContinuousZoom(images: [ComicChapterImage]) -> Bool {
        guard readerReadingMode == .topToBottomContinuous,
              !images.isEmpty else {
            return true
        }

        let pageIndex = min(max(viewModel.currentPageIndex, 0), images.count - 1)
        guard images.indices.contains(pageIndex) else { return true }
        return continuousLoadableImageIDs.contains(images[pageIndex].urlString)
    }

    private func resetContinuousImageState() {
        continuousScrollBridge.cancelPendingScrollAdjustment()
        continuousLoadableImageIDs.removeAll(keepingCapacity: true)
    }

    private func restoreContinuousScrollPosition(_ snapshot: ReaderContinuousScrollSnapshot) {
        guard readerReadingMode == .topToBottomContinuous,
              snapshot.chapterIndex == viewModel.currentChapterIndex,
              !continuousViewportPosition.isRestoring,
              !continuousScrollBridge.isUserInteracting else {
            return
        }

        continuousScrollBridge.scheduleScrollAdjustment(
            by: snapshot.scrollY - snapshot.sourceScrollY,
            expectedCurrentY: snapshot.sourceScrollY
        )
    }

    private func readerTargetPixelWidth(for width: CGFloat) -> Int? {
        guard width.isFinite, width > 0, displayScale > 0 else { return nil }
        return max(Int((width * displayScale).rounded(.up)), 1)
    }

    private func scheduleReadingHistoryRecord(pageIndex: Int, totalPages: Int) {
        guard recordsReadingHistory else { return }
        let snapshot = ReaderHistoryRecordSnapshot(
            item: detail.item,
            chapterIndex: historyChapterIndexResolver(viewModel.currentChapterIndex),
            pageIndex: pageIndex,
            totalPages: totalPages,
            totalChapters: detail.chapters.count
        )
        pendingHistoryRecord = snapshot
        historyRecordTask?.cancel()
        historyRecordTask = Task { [snapshot] in
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                persistPendingHistoryRecord(matching: snapshot)
            }
        }
    }

    private func flushPendingHistoryRecord() {
        historyRecordTask?.cancel()
        historyRecordTask = nil
        guard recordsReadingHistory else {
            pendingHistoryRecord = nil
            return
        }
        guard let pendingHistoryRecord else { return }
        persistHistoryRecord(pendingHistoryRecord)
        self.pendingHistoryRecord = nil
    }

    private func persistPendingHistoryRecord(matching snapshot: ReaderHistoryRecordSnapshot) {
        guard pendingHistoryRecord == snapshot else { return }
        persistHistoryRecord(snapshot)
        pendingHistoryRecord = nil
        historyRecordTask = nil
    }

    private func persistHistoryRecord(_ snapshot: ReaderHistoryRecordSnapshot) {
        readingHistory.recordReading(
            item: snapshot.item,
            chapterIndex: snapshot.chapterIndex,
            pageIndex: snapshot.pageIndex,
            totalPages: snapshot.totalPages,
            totalChapters: snapshot.totalChapters
        )
    }

    private func startReadingDurationSessionIfNeeded() {
        guard scenePhase == .active, readingDurationSessionStart == nil else { return }
        readingDurationSessionStart = Date()
    }

    private func flushReadingDurationSession() {
        guard let startedAt = readingDurationSessionStart else { return }
        readingDurationSessionStart = nil
        readingDuration.record(item: detail.item, seconds: Date().timeIntervalSince(startedAt))
    }

    private var readerProgressStyle: ReaderProgressStyle {
        ReaderProgressStyle(rawValue: progressStyle) ?? .circular
    }

    private var readerProgressPosition: ReaderProgressPosition {
        ReaderProgressPosition(rawValue: progressPosition) ?? .trailing
    }

    private var readerSystemStatus: ReaderSystemStatusStyle {
        ReaderSystemStatusStyle(rawValue: systemStatusStyle) ?? .compact
    }

    private var readerSystemStatusPosition: ReaderOverlayPosition {
        ReaderOverlayPosition(rawValue: systemStatusPosition) ?? .bottomLeading
    }

    private var readerChapterEndButtonPosition: ReaderOverlayPosition {
        ReaderOverlayPosition(rawValue: chapterEndButtonPosition) ?? .bottomTrailing
    }

    private var boundedChapterEndButtonHorizontalInset: CGFloat {
        CGFloat(min(max(chapterEndButtonHorizontalInset, 0), 120))
    }

    private var chapterEndButtonVerticalPadding: CGFloat {
        CGFloat(min(max(chapterEndButtonVerticalInset, 0), 120))
    }

    private var boundedPreloadImageCount: Int {
        min(max(preloadImageCount, 0), 15)
    }

    private var boundedChapterEndPageThreshold: Int {
        min(max(chapterEndPageThreshold, 1), 30)
    }

    private var boundedPagedPreloadDelay: Double {
        min(max(pagedPreloadDelay, 0), 5)
    }

    private var readerPreloadDelay: Double {
        boundedPagedPreloadDelay
    }

    private var boundedImageRetryCount: Int {
        min(max(imageRetryCount, 0), 8)
    }

    private var boundedImageRetryInterval: Double {
        min(max(imageRetryInterval, 0.2), 10)
    }

    private var boundedTapPagingEdgePercent: Int {
        min(max(tapPagingEdgePercent, 5), 45)
    }

    private var boundedTapPagingDistancePercent: Int {
        min(max(tapPagingDistancePercent, 10), 120)
    }

    private var boundedDoubleTapZoomScale: Double {
        min(max(doubleTapZoomScale, 1.2), 5)
    }

    private var boundedLongPressZoomScale: Double {
        min(max(longPressZoomScale, 1.2), 5)
    }

    private var readerZoomConfiguration: ReaderZoomConfiguration {
        ReaderZoomConfiguration(
            pinchEnabled: pinchZoomEnabled,
            doubleTapEnabled: effectiveDoubleTapZoomEnabled,
            doubleTapScale: CGFloat(boundedDoubleTapZoomScale),
            longPressEnabled: longPressZoomEnabled,
            longPressScale: CGFloat(boundedLongPressZoomScale),
            longPressTriggerDuration: longPressZoomTriggerDuration
        )
    }

    private var effectiveDoubleTapZoomEnabled: Bool {
        doubleTapZoomEnabled && readerUIToggleMode != .double
    }

    private var boundedAutoPageInterval: Double {
        min(max(autoPagingInterval, 1), 60)
    }

    private var boundedAutoPageDistancePercent: Int {
        min(max(autoPagingDistancePercent, 10), 120)
    }

    private func smoothAutoPagingPointsPerSecond(viewportHeight: CGFloat) -> CGFloat {
        guard viewportHeight.isFinite, viewportHeight > 0 else { return 0 }
        let distance = viewportHeight * CGFloat(boundedAutoPageDistancePercent) / 100
        return distance / CGFloat(boundedAutoPageInterval)
    }

    private var readerReadingMode: ReaderReadingMode {
        ReaderReadingMode(rawValue: readingMode) ?? .topToBottomContinuous
    }

    private var readerDualPageMode: ReaderDualPageMode {
        ReaderDualPageMode(rawValue: dualPageModeRaw) ?? .automatic
    }

    private var readerDualPageSpineStyle: ReaderDualPageSpineStyle {
        ReaderDualPageSpineStyle(rawValue: dualPageSpineStyleRaw) ?? .seamless
    }

    private var readerContinuousWidthMode: ReaderContinuousWidthMode {
        ReaderContinuousWidthMode(rawValue: continuousReadingWidthModeRaw) ?? .comfortable
    }

    private var usesWholeBookContinuousReading: Bool {
        (wholeBookContinuousReading || usesMultiBookContinuousReading) && readerReadingMode != .pageCurl
    }

    private var usesMultiBookContinuousReading: Bool {
        multiBookContinuousReading && hasReadingList && readerReadingMode == .topToBottomContinuous
    }

    private var currentChapter: ComicChapter? {
        guard detail.chapters.indices.contains(viewModel.currentChapterIndex) else { return nil }
        return detail.chapters[viewModel.currentChapterIndex]
    }

    private var shouldShowChapterCommentsAtEnd: Bool {
        showsChapterCommentsAtEnd && service.supportsChapterComments(platform: detail.item.platform)
    }

    private var dimsReaderImages: Bool {
        reducesImageBrightnessInDarkMode && colorScheme == .dark
    }

    private func pagedCommentPageIndex(for images: [ComicChapterImage]) -> Int? {
        guard readerReadingMode != .topToBottomContinuous,
              shouldShowChapterCommentsAtEnd,
              currentChapter != nil,
              !images.isEmpty else {
            return nil
        }
        return images.count
    }

    private var showsReaderUI: Bool {
        !hidesReaderUI
    }

    private var hidesReaderUI: Bool {
        readerUIHiddenState?.wrappedValue ?? locallyHidesReaderUI
    }

    private var isAutoPaging: Bool {
        !showsPageBookmarks && !showsQuickSettings && (autoPagingState?.wrappedValue ?? locallyAutoPaging)
    }

    private var showsProgressOverlay: Bool {
        !showsInlineScrubber && (showsReaderUI || !progressFollowsUIVisibility)
    }

    private var showsSystemStatusOverlay: Bool {
        showsSystemStatus && (showsReaderUI || !systemStatusFollowsUIVisibility)
    }

    private func toggleReaderUI() {
        withAnimation(readerChromeAnimation) {
            setReaderUIHidden(!hidesReaderUI)
        }
    }

    private func setReaderUIHidden(_ isHidden: Bool) {
        if let readerUIHiddenState {
            readerUIHiddenState.wrappedValue = isHidden
        } else {
            locallyHidesReaderUI = isHidden
        }
    }

    private func toggleAutoPaging() {
        AppHaptics.selection()
        if isAutoPaging {
            stopAutoPaging(toast: "已关闭自动翻页")
            return
        }

        syncAutoPagingStartPage()
        isAutoPagingTurnInFlight = false
        withAnimation(.easeOut(duration: 0.12)) {
            setAutoPaging(true)
            setReaderUIHidden(true)
        }
        showReaderToast("已开启自动翻页")
    }

    private func stopAutoPaging(toast message: String? = nil) {
        isAutoPagingTurnInFlight = false
        withAnimation(.easeOut(duration: 0.12)) {
            setAutoPaging(false)
        }
        if let message {
            showReaderToast(message)
        }
    }

    private func setAutoPaging(_ isEnabled: Bool) {
        if let autoPagingState {
            autoPagingState.wrappedValue = isEnabled
        } else {
            locallyAutoPaging = isEnabled
        }
    }

    private func syncAutoPagingStartPage() {
        guard case .loaded(let images) = viewModel.state, !images.isEmpty else { return }
        let candidatePage: Int
        switch readerReadingMode {
        case .topToBottomContinuous:
            continuousScrollTracker.effectiveScrollY(fallback: nil)
            candidatePage = viewModel.currentPageIndex
        case .topToBottom, .leftToRight, .rightToLeft, .pageCurl:
            candidatePage = pagedPageIndex
        }
        let pageCount = usesWholeBookContinuousReading ? viewModel.currentChapterPageCount : images.count
        let pageIndex = min(max(candidatePage, 0), max(pageCount - 1, 0))
        if usesWholeBookContinuousReading {
            _ = viewModel.updateReadingPosition(
                chapterIndex: viewModel.currentChapterIndex,
                pageIndex: pageIndex,
                pageCount: pageCount
            )
        } else {
            _ = viewModel.updateCurrentPage(pageIndex)
        }
    }

    private func reachedContinuousBottom(in images: [ComicChapterImage]) -> Bool {
        guard viewModel.isCurrentPageNearChapterEnd(pageThreshold: 1) else {
            return false
        }
        let maxY = continuousScrollTracker.maxScrollY(fallbackViewportHeight: 1)
        if continuousScrollTracker.hasContentMetrics {
            return continuousScrollTracker.scrollY >= maxY - 4
        }
        return viewModel.currentPageIndex >= images.count - 1
    }

    private func showReaderToast(_ message: String) {
        readerToastTask?.cancel()
        withAnimation(.easeInOut(duration: 0.16)) {
            readerToastMessage = message
        }
        readerToastTask = Task {
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                withAnimation(.easeInOut(duration: 0.16)) {
                    if readerToastMessage == message {
                        readerToastMessage = nil
                    }
                }
            }
        }
    }

    private func showInitialToastIfNeeded() {
        guard !didShowInitialToast else { return }
        didShowInitialToast = true
        guard showsReadingListBookToast,
              let initialToastMessage,
              !initialToastMessage.isEmpty else {
            return
        }
        showReaderToast(initialToastMessage)
    }

    private var readerUIToggleMode: ReaderUIToggleMode {
        ReaderUIToggleMode(rawValue: uiToggleMode) ?? .single
    }

    private var readerChromeAnimation: Animation {
        .easeInOut(duration: 0.26)
    }

    private var readerPageTurnAnimation: Animation {
        .easeInOut(duration: 0.22)
    }

    private var shouldHideNavigationBar: Bool {
        hidesReaderUI
    }

    private var progressBottomPadding: CGFloat {
        let padding = max(CGFloat(progressBottomInset), 0)
        guard showsSystemStatus else { return padding }
        switch (readerProgressPosition, readerSystemStatusPosition) {
        case (.leading, .bottomLeading), (.trailing, .bottomTrailing):
            return max(
                padding,
                max(CGFloat(systemStatusBottomInset), 0) + readerSystemStatus.bottomClearance
            )
        default:
            return padding
        }
    }

    private var readerSystemStatusInsets: EdgeInsets {
        var insets = readerSystemStatusPosition.edgeInsets
        switch readerSystemStatusPosition {
        case .topLeading, .topTrailing:
            break
        case .bottomLeading, .bottomTrailing:
            insets.bottom = max(CGFloat(systemStatusBottomInset), 0)
        }
        return insets
    }
}
