import SwiftUI

private enum ReaderWholeBookPagedItem {
    case spread(section: ReaderWholeBookChapterSection, spread: ReaderDualPageSpread)
    case comments(section: ReaderWholeBookChapterSection)

    var id: String {
        switch self {
        case .spread(let section, let spread):
            "whole-book-spread-\(section.chapterIndex)-\(spread.id)"
        case .comments(let section):
            "whole-book-comments-\(section.chapterIndex)"
        }
    }

    var primaryPageID: ReaderWholeBookPageID? {
        guard case .spread(let section, let spread) = self else { return nil }
        return ReaderWholeBookPageID(
            chapterIndex: section.chapterIndex,
            pageIndex: spread.primaryPageIndex
        )
    }

    func contains(chapterIndex: Int, pageIndex: Int) -> Bool {
        guard case .spread(let section, let spread) = self else { return false }
        return section.chapterIndex == chapterIndex && spread.contains(pageIndex: pageIndex)
    }
}

struct ReaderWholeBookPagedView: View {
    let item: ComicListItem
    let chapters: [ComicChapter]
    let readingMode: ReaderReadingMode
    let initialChapterIndex: Int
    let initialPageIndex: Int
    let initialImages: [ComicChapterImage]
    let service: ComicContentService
    let account: PlatformAccount?
    let localCommentsProvider: ((ComicChapter, Int) async -> [ComicComment])?
    let loadChapterImages: (Int) async throws -> [ComicChapterImage]
    let preloadImageCount: Int
    let chapterLoadThreshold: Int
    let retryCount: Int
    let retryInterval: Double
    let targetPixelWidth: Int?
    let displaySize: CGSize
    let duoMetrics: DuoViewportLayoutMetrics
    let displayScale: CGFloat
    let dualPageMode: ReaderDualPageMode
    let dualPageCoverSingle: Bool
    let dualPageSpineStyle: ReaderDualPageSpineStyle
    let backgroundColor: Color
    let zoomConfiguration: ReaderZoomConfiguration
    let dimsImages: Bool
    let showsChapterComments: Bool
    let uiToggleMode: ReaderUIToggleMode
    let tapPagingEnabled: Bool
    let tapPagingEdgePercent: Int
    let tapPagingInverted: Bool
    let doubleTapZoomEnabled: Bool
    let isAutoPaging: Bool
    let autoPagingInterval: Double
    @Binding var progressJumpRequest: ReaderProgressJumpRequest?
    let onToggleUI: () -> Void
    let onPositionChange: (Int, Int, Int) -> Void
    let onReachedBookEnd: () -> Void

    @State private var sections: [ReaderWholeBookChapterSection]
    @State private var selectedItemID: String
    @State private var selectedPage: ReaderWholeBookPageID
    @State private var loadableImageIDs = Set<String>()
    @State private var preloadTask: Task<Void, Never>?
    @State private var isLoadingNextChapter = false
    @State private var nextChapterError: String?
    @State private var appendTask: Task<Void, Never>?
    @State private var pendingForwardTurn = false
    @State private var isAutoPagingTurnInFlight = false
    @State private var isRestoringLayoutPosition = false
    @State private var layoutRestoreToken = UUID()
    @State private var spreadAspectRatioRevision = 0

    init(
        item: ComicListItem,
        chapters: [ComicChapter],
        readingMode: ReaderReadingMode,
        initialChapterIndex: Int,
        initialPageIndex: Int,
        initialImages: [ComicChapterImage],
        service: ComicContentService,
        account: PlatformAccount?,
        localCommentsProvider: ((ComicChapter, Int) async -> [ComicComment])?,
        loadChapterImages: @escaping (Int) async throws -> [ComicChapterImage],
        preloadImageCount: Int,
        chapterLoadThreshold: Int,
        retryCount: Int,
        retryInterval: Double,
        targetPixelWidth: Int?,
        displaySize: CGSize,
        duoMetrics: DuoViewportLayoutMetrics,
        displayScale: CGFloat,
        dualPageMode: ReaderDualPageMode = .automatic,
        dualPageCoverSingle: Bool = true,
        dualPageSpineStyle: ReaderDualPageSpineStyle = .seamless,
        backgroundColor: Color = .black,
        zoomConfiguration: ReaderZoomConfiguration,
        dimsImages: Bool,
        showsChapterComments: Bool,
        uiToggleMode: ReaderUIToggleMode,
        tapPagingEnabled: Bool,
        tapPagingEdgePercent: Int,
        tapPagingInverted: Bool,
        doubleTapZoomEnabled: Bool,
        isAutoPaging: Bool,
        autoPagingInterval: Double,
        progressJumpRequest: Binding<ReaderProgressJumpRequest?>,
        onToggleUI: @escaping () -> Void,
        onPositionChange: @escaping (Int, Int, Int) -> Void,
        onReachedBookEnd: @escaping () -> Void
    ) {
        self.item = item
        self.chapters = chapters
        self.readingMode = readingMode
        self.initialChapterIndex = initialChapterIndex
        self.initialPageIndex = initialPageIndex
        self.initialImages = initialImages
        self.service = service
        self.account = account
        self.localCommentsProvider = localCommentsProvider
        self.loadChapterImages = loadChapterImages
        self.preloadImageCount = preloadImageCount
        self.chapterLoadThreshold = chapterLoadThreshold
        self.retryCount = retryCount
        self.retryInterval = retryInterval
        self.targetPixelWidth = targetPixelWidth
        self.displaySize = displaySize
        self.duoMetrics = duoMetrics
        self.displayScale = displayScale
        self.dualPageMode = dualPageMode
        self.dualPageCoverSingle = dualPageCoverSingle
        self.dualPageSpineStyle = dualPageSpineStyle
        self.backgroundColor = backgroundColor
        self.zoomConfiguration = zoomConfiguration
        self.dimsImages = dimsImages
        self.showsChapterComments = showsChapterComments
        self.uiToggleMode = uiToggleMode
        self.tapPagingEnabled = tapPagingEnabled
        self.tapPagingEdgePercent = tapPagingEdgePercent
        self.tapPagingInverted = tapPagingInverted
        self.doubleTapZoomEnabled = doubleTapZoomEnabled
        self.isAutoPaging = isAutoPaging
        self.autoPagingInterval = autoPagingInterval
        _progressJumpRequest = progressJumpRequest
        self.onToggleUI = onToggleUI
        self.onPositionChange = onPositionChange
        self.onReachedBookEnd = onReachedBookEnd

        let boundedChapterIndex = min(max(initialChapterIndex, 0), max(chapters.count - 1, 0))
        let chapter = chapters.indices.contains(boundedChapterIndex)
            ? chapters[boundedChapterIndex]
            : ComicChapter(id: "reader-empty", title: "", subtitle: nil)
        let boundedPageIndex = min(max(initialPageIndex, 0), max(initialImages.count - 1, 0))
        let section = ReaderWholeBookChapterSection(
            chapterIndex: boundedChapterIndex,
            chapter: chapter,
            images: initialImages
        )
        let usesDualPage = ReaderDualPagePlanner.shouldUseDualPage(
            mode: dualPageMode,
            readingMode: readingMode,
            viewportSize: displaySize,
            hasActiveVerticalFold: duoMetrics.activeFoldDivision?.axis == .vertical
        )
        let initialSpreads = Self.spreads(
            for: section,
            isDualPage: usesDualPage,
            coverSingle: dualPageCoverSingle
        )
        let initialSpreadIndex = ReaderDualPagePlanner.spreadIndex(
            containing: boundedPageIndex,
            in: initialSpreads
        )
        let initialSpread = initialSpreads.indices.contains(initialSpreadIndex)
            ? initialSpreads[initialSpreadIndex]
            : ReaderDualPageSpread(spreadIndex: 0, pageIndices: [boundedPageIndex])

        _sections = State(initialValue: [section])
        _selectedPage = State(initialValue: ReaderWholeBookPageID(
            chapterIndex: boundedChapterIndex,
            pageIndex: boundedPageIndex
        ))
        _selectedItemID = State(initialValue: ReaderWholeBookPagedItem.spread(
            section: section,
            spread: initialSpread
        ).id)
    }

    private var isDualPageActive: Bool {
        ReaderDualPagePlanner.shouldUseDualPage(
            mode: dualPageMode,
            readingMode: readingMode,
            viewportSize: displaySize,
            hasActiveVerticalFold: duoMetrics.activeFoldDivision?.axis == .vertical
        )
    }

    var body: some View {
        ScrollViewReader { proxy in
            Group {
                if readingMode == .topToBottom {
                    verticalScroll(proxy: proxy)
                } else {
                    horizontalScroll(proxy: proxy)
                }
            }
            .frame(width: displaySize.width, height: displaySize.height)
            .background(backgroundColor)
            .environment(\.layoutDirection, readingMode == .rightToLeft ? .rightToLeft : .leftToRight)
            .readerInteractionGesture(
                size: displaySize,
                mode: uiToggleMode,
                tapPagingEnabled: tapPagingEnabled,
                tapPagingEdgePercent: tapPagingEdgePercent,
                tapPagingInverted: tapPagingInverted,
                doubleTapZoomEnabled: doubleTapZoomEnabled,
                readingMode: readingMode,
                toggleUI: onToggleUI,
                turnPage: { direction in
                    turnPage(direction, proxy: proxy, animated: true)
                }
            )
            .readerAutoPaging(isEnabled: isAutoPaging, interval: autoPagingInterval) {
                handleAutoPageTick(proxy: proxy)
            }
            .overlay(alignment: .bottom) {
                chapterLoadOverlay
            }
            .onAppear {
                reconcileSelectedItemForCurrentPage()
                focusLoadableImages(aroundItemID: selectedItemID)
                reportPosition(forItemID: selectedItemID)
                restoreScrollPosition(toItemID: selectedItemID, proxy: proxy)
            }
            .onDisappear {
                appendTask?.cancel()
                appendTask = nil
                preloadTask?.cancel()
                preloadTask = nil
            }
            .onChange(of: displaySize) { _ in
                reanchorAfterLayoutChange(proxy: proxy)
            }
            .onChange(of: isDualPageActive) { _ in
                reanchorAfterLayoutChange(proxy: proxy)
            }
            .onChange(of: dualPageCoverSingle) { _ in
                reanchorAfterLayoutChange(proxy: proxy)
            }
            .onChange(of: sections.count) { _ in
                guard pendingForwardTurn else { return }
                pendingForwardTurn = false
                turnPage(.next, proxy: proxy, animated: true)
            }
            .onChange(of: progressJumpRequest) { request in
                handleProgressJump(request, proxy: proxy)
            }
        }
    }

    private static func spreads(
        for section: ReaderWholeBookChapterSection,
        isDualPage: Bool,
        coverSingle: Bool
    ) -> [ReaderDualPageSpread] {
        guard isDualPage else {
            return section.images.indices.map {
                ReaderDualPageSpread(spreadIndex: $0, pageIndices: [$0])
            }
        }
        return ReaderDualPagePlanner.buildSpreads(
            pageCount: section.images.count,
            coverSingle: coverSingle
        ) { index in
            ReaderImageAspectRatioCache.shared.aspectRatio(for: section.images[index].urlString)
        }
    }

    private var pagedItems: [ReaderWholeBookPagedItem] {
        _ = spreadAspectRatioRevision
        let dualPage = isDualPageActive
        let coverSingle = dualPageCoverSingle
        return sections.flatMap { section in
            let sectionSpreads = Self.spreads(
                for: section,
                isDualPage: dualPage,
                coverSingle: coverSingle
            )
            var items = sectionSpreads.map {
                ReaderWholeBookPagedItem.spread(section: section, spread: $0)
            }
            if showsChapterComments {
                items.append(.comments(section: section))
            }
            return items
        }
    }

    private var hasReachedBookEnd: Bool {
        guard let lastSection = sections.last else { return true }
        return lastSection.chapterIndex >= chapters.count - 1
    }

    private var pageAnchor: UnitPoint {
        readingMode == .topToBottom ? .top : .leading
    }

    @ViewBuilder
    private func verticalScroll(proxy: ScrollViewProxy) -> some View {
        let scroll = ScrollView(.vertical, showsIndicators: false) {
            LazyVStack(spacing: 0) {
                pagedContent
            }
            .modifier(ReaderScrollTargetLayoutModifier())
        }
        scroll.modifier(ReaderPagingScrollModifier())
    }

    @ViewBuilder
    private func horizontalScroll(proxy: ScrollViewProxy) -> some View {
        let scroll = ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 0) {
                pagedContent
            }
            .modifier(ReaderScrollTargetLayoutModifier())
        }
        scroll.modifier(ReaderPagingScrollModifier())
    }

    @ViewBuilder
    private var pagedContent: some View {
        ForEach(pagedItems, id: \.id) { item in
            switch item {
            case .spread(let section, let spread):
                Group {
                    if isDualPageActive && !spread.isSinglePage {
                        ReaderDualPageSpreadView(
                            spread: spread,
                            images: section.images,
                            readingMode: readingMode,
                            containerSize: displaySize,
                            duoMetrics: duoMetrics,
                            spineStyle: dualPageSpineStyle,
                            retryCount: retryCount,
                            retryInterval: retryInterval,
                            displayScale: displayScale,
                            isLoadAllowed: { pageIndex in
                                section.images.indices.contains(pageIndex)
                                    && loadableImageIDs.contains(section.images[pageIndex].urlString)
                            },
                            zoomConfiguration: zoomConfiguration,
                            dimsImages: dimsImages,
                            backgroundColor: backgroundColor,
                            onAspectRatioResolved: { _, aspectRatio in
                                if ReaderDualPagePlanner.isLandscapeSpreadImage(aspectRatio: aspectRatio) {
                                    spreadAspectRatioRevision &+= 1
                                }
                            }
                        )
                    } else if section.images.indices.contains(spread.primaryPageIndex) {
                        let pageIndex = spread.primaryPageIndex
                        ReaderImageView(
                            image: section.images[pageIndex],
                            retryCount: retryCount,
                            retryInterval: retryInterval,
                            targetPixelWidth: targetPixelWidth,
                            containerSize: displaySize,
                            isLoadAllowed: loadableImageIDs.contains(section.images[pageIndex].urlString),
                            zoomConfiguration: zoomConfiguration,
                            dimsImage: dimsImages,
                            pageNumber: pageIndex + 1,
                            onAspectRatioResolved: { aspectRatio in
                                if isDualPageActive,
                                   ReaderDualPagePlanner.isLandscapeSpreadImage(aspectRatio: aspectRatio) {
                                    spreadAspectRatioRevision &+= 1
                                }
                            }
                        )
                    }
                }
                .frame(width: displaySize.width, height: displaySize.height)
                .id(item.id)
                .onAppear {
                    guard !isRestoringLayoutPosition else { return }
                    select(item)
                }
            case .comments(let section):
                ReaderChapterCommentsView(
                    item: self.item,
                    chapter: section.chapter,
                    chapterIndex: section.chapterIndex,
                    service: service,
                    account: account,
                    localCommentsProvider: localCommentsProvider
                )
                .frame(width: displaySize.width, height: displaySize.height)
                .id(item.id)
                .onAppear {
                    guard !isRestoringLayoutPosition else { return }
                    selectedItemID = item.id
                }
            }
        }
    }

    @ViewBuilder
    private var chapterLoadOverlay: some View {
        if isLoadingNextChapter {
            ProgressView("正在加载下一章…")
                .tint(.white)
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.black.opacity(0.72), in: Capsule())
                .padding(.bottom, 24)
        } else if let nextChapterError {
            Button {
                requestNextChapter()
            } label: {
                Label(nextChapterError, systemImage: "arrow.clockwise")
                    .lineLimit(2)
            }
            .buttonStyle(.borderedProminent)
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
    }

    private func reconcileSelectedItemForCurrentPage() {
        if let match = pagedItems.first(where: {
            $0.contains(chapterIndex: selectedPage.chapterIndex, pageIndex: selectedPage.pageIndex)
        }) {
            selectedItemID = match.id
        }
    }

    private func reanchorAfterLayoutChange(proxy: ScrollViewProxy) {
        reconcileSelectedItemForCurrentPage()
        focusLoadableImages(aroundItemID: selectedItemID)
        restoreScrollPosition(toItemID: selectedItemID, proxy: proxy)
    }

    private func restoreScrollPosition(toItemID itemID: String, proxy: ScrollViewProxy) {
        let token = UUID()
        layoutRestoreToken = token
        isRestoringLayoutPosition = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            guard layoutRestoreToken == token else { return }
            proxy.scrollTo(itemID, anchor: pageAnchor)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                guard layoutRestoreToken == token else { return }
                isRestoringLayoutPosition = false
            }
        }
    }

    private func select(_ item: ReaderWholeBookPagedItem) {
        guard case .spread(let section, let spread) = item else { return }
        selectedItemID = item.id
        selectedPage = ReaderWholeBookPageID(
            chapterIndex: section.chapterIndex,
            pageIndex: spread.primaryPageIndex
        )
        focusLoadableImages(aroundItemID: item.id)
        onPositionChange(section.chapterIndex, spread.primaryPageIndex, section.images.count)
        if section.chapterIndex == sections.last?.chapterIndex,
           spread.lastPageIndex >= max(section.images.count - chapterLoadThreshold, 0) {
            requestNextChapter()
        }
    }

    private func reportPosition(forItemID itemID: String) {
        guard let item = pagedItems.first(where: { $0.id == itemID }),
              case .spread(let section, let spread) = item else {
            return
        }
        onPositionChange(section.chapterIndex, spread.primaryPageIndex, section.images.count)
    }

    private func focusLoadableImages(aroundItemID itemID: String) {
        let items = pagedItems
        guard let center = items.firstIndex(where: { $0.id == itemID }) else { return }
        let radius = min(max(preloadImageCount, 0), 15)
        let start = max(center - radius, 0)
        let end = min(center + radius, items.count - 1)
        var imageIDs = Set<String>()
        for item in items[start...end] {
            if case .spread(let section, let spread) = item {
                for pageIndex in spread.pageIndices where section.images.indices.contains(pageIndex) {
                    imageIDs.insert(section.images[pageIndex].urlString)
                }
            }
        }
        if imageIDs != loadableImageIDs {
            loadableImageIDs = imageIDs
        }

        let orderedIndices = ComicReaderViewModel.orderedPreloadIndices(
            around: center,
            count: radius,
            total: items.count
        )
        var urlsToPreload: [String] = []
        for idx in orderedIndices {
            if case .spread(let section, let spread) = items[idx] {
                for pageIndex in spread.pageIndices where section.images.indices.contains(pageIndex) {
                    urlsToPreload.append(section.images[pageIndex].urlString)
                }
            }
        }
        let decodeWidth = isDualPageActive ? targetPixelWidth.map { max($0 / 2, 1) } : targetPixelWidth
        preloadTask?.cancel()
        preloadTask = Task(priority: .utility) {
            await ReaderImageDecoder.preload(urlStrings: urlsToPreload, targetPixelWidth: decodeWidth)
        }
    }

    private func turnPage(_ direction: ReaderPageTurnDirection, proxy: ScrollViewProxy, animated: Bool) {
        let items = pagedItems
        guard let currentIndex = items.firstIndex(where: { $0.id == selectedItemID }) else { return }
        let targetIndex = direction == .next ? currentIndex + 1 : currentIndex - 1
        guard items.indices.contains(targetIndex) else {
            if direction == .next {
                if hasReachedBookEnd {
                    onReachedBookEnd()
                } else {
                    pendingForwardTurn = true
                    requestNextChapter()
                }
            }
            return
        }

        let target = items[targetIndex]
        selectedItemID = target.id
        if case .spread(let section, let spread) = target {
            selectedPage = ReaderWholeBookPageID(
                chapterIndex: section.chapterIndex,
                pageIndex: spread.primaryPageIndex
            )
        }
        focusLoadableImages(aroundItemID: target.id)
        if animated {
            withAnimation(.easeInOut(duration: 0.22)) {
                proxy.scrollTo(target.id, anchor: pageAnchor)
            }
        } else {
            proxy.scrollTo(target.id, anchor: pageAnchor)
        }
        if case .spread(let section, let spread) = target {
            onPositionChange(section.chapterIndex, spread.primaryPageIndex, section.images.count)
        }
    }

    private func handleAutoPageTick(proxy: ScrollViewProxy) {
        guard isAutoPaging, !isAutoPagingTurnInFlight else { return }
        isAutoPagingTurnInFlight = true
        turnPage(.next, proxy: proxy, animated: true)
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 260_000_000)
            isAutoPagingTurnInFlight = false
        }
    }

    private func requestNextChapter() {
        guard !isLoadingNextChapter,
              let lastSection = sections.last,
              lastSection.chapterIndex < chapters.count - 1 else {
            return
        }
        let nextIndex = lastSection.chapterIndex + 1
        isLoadingNextChapter = true
        nextChapterError = nil
        appendTask?.cancel()
        appendTask = Task { @MainActor in
            do {
                let images = try await loadChapterImages(nextIndex)
                guard !Task.isCancelled else { return }
                guard !images.isEmpty else {
                    throw ReaderWholeBookPagedLoadError.emptyChapter
                }
                sections.append(ReaderWholeBookChapterSection(
                    chapterIndex: nextIndex,
                    chapter: chapters[nextIndex],
                    images: images
                ))
                isLoadingNextChapter = false
                appendTask = nil
            } catch {
                guard !Task.isCancelled else { return }
                pendingForwardTurn = false
                isLoadingNextChapter = false
                nextChapterError = "加载下一章失败，点按重试"
                appendTask = nil
            }
        }
    }

    private func handleProgressJump(_ request: ReaderProgressJumpRequest?, proxy: ScrollViewProxy) {
        guard let request else { return }
        defer {
            if progressJumpRequest?.id == request.id {
                progressJumpRequest = nil
            }
        }
        guard let section = sections.first(where: { $0.chapterIndex == request.chapterIndex }),
              !section.images.isEmpty else {
            return
        }
        let pageIndex = min(max(request.pageIndex, 0), section.images.count - 1)
        selectedPage = ReaderWholeBookPageID(chapterIndex: section.chapterIndex, pageIndex: pageIndex)
        let targetItem = pagedItems.first {
            $0.contains(chapterIndex: section.chapterIndex, pageIndex: pageIndex)
        }
        guard let target = targetItem else { return }
        selectedItemID = target.id
        focusLoadableImages(aroundItemID: target.id)
        withAnimation(.easeInOut(duration: 0.22)) {
            proxy.scrollTo(target.id, anchor: pageAnchor)
        }
        onPositionChange(section.chapterIndex, pageIndex, section.images.count)
    }
}

private enum ReaderWholeBookPagedLoadError: LocalizedError {
    case emptyChapter

    var errorDescription: String? {
        "章节没有返回可阅读图片。"
    }
}
