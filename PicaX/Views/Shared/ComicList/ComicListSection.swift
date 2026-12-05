import SwiftUI

struct ComicListSection: View {
    @EnvironmentObject private var readingHistory: ReadingHistoryService
    @EnvironmentObject private var blockingKeywords: BlockingKeywordService
    @EnvironmentObject private var readLater: ReadLaterService
    @EnvironmentObject private var platformAccounts: PlatformAccountService
    #if os(macOS)
    @EnvironmentObject private var macOSRouter: MacOSAppRouter
    @Environment(\.openWindow) private var openWindow
    @AppStorage(MacOSSettingsKey.opensReaderInStandaloneWindow) private var opensReaderInStandaloneWindow = true
    #endif
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @AppStorage(ComicListSettingsKey.layoutMode) private var layoutMode = ComicListLayoutMode.list.rawValue
    @AppStorage(AppAppearanceSettingsKey.usesAdaptiveWideLayout) private var usesAdaptiveWideLayout = true
    @AppStorage(ReadFilterSettingsKey.hidesReadComicsInLists) private var hidesReadComicsInLists = false
    @AppStorage(ReadFilterSettingsKey.hidesReadLaterComicsInLists) private var hidesReadLaterComicsInLists = false
    @AppStorage(ReadFilterSettingsKey.hiddenProgressThreshold) private var hiddenProgressThreshold = 100
    @AppStorage(ComicTitleMatchingSettingsKey.isEnabled) private var matchesComicTitles = ComicTitleMatchingSettingsKey.defaultIsEnabled
    @AppStorage(ComicTitleMatchingSettingsKey.similarityThreshold) private var comicTitleSimilarityThreshold = ComicTitleMatchingSettingsKey.defaultSimilarityThreshold
    @AppStorage(ComicListSettingsKey.showsReadingProgress) private var showsListReadingProgress = true
    @AppStorage(ComicListSettingsKey.showsFavoriteState) private var showsListFavoriteState = true
    @AppStorage(ComicListSettingsKey.showsTags) private var showsListTags = true
    @AppStorage(ComicListSettingsKey.maxVisibleTags) private var maxVisibleTags = 5
    @AppStorage(ComicListSettingsKey.showsPopularity) private var showsListPopularity = true

    let comics: [ComicListItem]
    let service: ComicContentService
    var isLoadingMore = false
    var hasMore = false
    var loadMoreError: String? = nil
    var appliesBlocking = true
    var appliesReadProgressFilter = true
    var appliesReadLaterFilter = true
    var showsReadAll = false
    var readAllTitle = "阅读列表"
    var readAllComics: [ComicListItem]?
    var isPreparingReadAll = false
    var readAllAction: (() -> Void)?
    var onDeleteItem: ((ComicListItem) -> Void)?
    var loadMore: (() -> Void)?

    @State private var detailRequest: ComicListDetailRequest?
    @State private var readerRequest: ComicListReaderRequest?
    @State private var readingListRequest: ReadingListRequest?
    @State private var favoriteContext: ComicListFavoriteContext?
    @State private var isPreparingReader = false
    @State private var readerErrorMessage: String?
    @State private var toastMessage: PicaxToastMessage?
    @State private var renderedComicCount = Self.initialRenderedComicCount
    @State private var renderSnapshot = ComicListRenderSnapshot.empty
    @State private var tagDisplayVersion = 0
    @State private var showsBlockingDetails = false
    @State private var lastWaterfallPaginationTrigger: ComicWaterfallPaginationTrigger?
    @Namespace private var waterfallScrollCoordinateSpace
    @Namespace private var navigationTransitionNamespace

    private static let initialRenderedComicCount = 48
    private static let renderedComicPageSize = 48
    private static let waterfallSpacing: CGFloat = 12
    private static let waterfallHorizontalPadding: CGFloat = 16
    private static let waterfallBottomLoadThreshold: CGFloat = 80

    var body: some View {
        Group {
            comicList
        }
        .safeAreaInset(edge: .top) {
            if !renderSnapshot.blockedComics.isEmpty {
                Button("已屏蔽 \(renderSnapshot.blockedComics.count) 项 · 查看原因") { showsBlockingDetails = true }
                    .font(.footnote).padding(8).frame(maxWidth: .infinity).background(.bar)
            }
        }
        .sheet(isPresented: $showsBlockingDetails) {
            BlockedComicResultsSheet(matches: renderSnapshot.blockedComics, service: service)
                .picaxMacSheetFrame(width: 500, height: 520)
        }
        .sheet(item: $favoriteContext) { context in
            FavoriteSelectionSheet(
                item: context.item,
                service: service,
                account: platformAccounts.account(for: context.item.platform)
            )
            .picaxPresentationDetents([.medium, .large])
            .picaxMacSheetFrame(width: 460, height: 480)
        }
        .alert("打开失败", isPresented: readerErrorBinding) {
            Button("好", role: .cancel) {}
        } message: {
            Text(readerErrorMessage ?? "")
        }
        .picaxToast($toastMessage)
        .picaxComicDetailDestination(
            item: $detailRequest,
            in: navigationTransitionNamespace,
            service: service
        )
        .picaxNavigationDestination(item: $readerRequest) { request in
            ComicReaderPage(
                detail: request.detail,
                initialChapterIndex: 0,
                ignoresHistoryProgress: request.ignoresHistoryProgress,
                service: service
            )
        }
        .picaxNavigationDestination(item: $readingListRequest) { request in
            ReadingListReaderPage(request: request, service: service)
        }
    }

    private var readerErrorBinding: Binding<Bool> {
        Binding {
            readerErrorMessage != nil
        } set: { isPresented in
            if !isPresented {
                readerErrorMessage = nil
            }
        }
    }

    private var comicList: some View {
        let request = makeSnapshotRequest()
        let snapshot = renderSnapshot
        let snapshotIsCurrent = snapshot.key == request.key
        let keepsStaleSnapshot = !snapshotIsCurrent && snapshot.canDisplayWhileRebuilding(for: request)
        let usesSnapshot = snapshotIsCurrent || keepsStaleSnapshot
        let visibleComics = usesSnapshot ? snapshot.visibleComics : []
        let readingRecordsByID = usesSnapshot ? snapshot.readingRecordsByID : [:]
        let crossPlatformReadingIDs = usesSnapshot ? snapshot.crossPlatformReadingIDs : []
        let displayTagsByID = usesSnapshot ? snapshot.displayTagsByID : [:]
        let totalVisibleCount = visibleComics.count
        let displayCount = renderedCount(for: totalVisibleCount)
        let readLaterIDs = readLater.allRecordIDs
        let displayedRows = makeDisplayedRows(
            from: visibleComics,
            count: displayCount,
            readingRecordsByID: readingRecordsByID,
            crossPlatformReadingIDs: crossPlatformReadingIDs,
            displayTagsByID: displayTagsByID,
            readLaterIDs: readLaterIDs
        )
        let readingListComics = readAllComics ?? (usesSnapshot ? visibleComics : [])
        let isPreparingSnapshot = !snapshotIsCurrent && !comics.isEmpty
        let activeLayoutMode = ComicListLayoutMode(rawValue: layoutMode) ?? .list

        return Group {
            if activeLayoutMode == .waterfall {
                waterfallList(
                    displayedRows: displayedRows,
                    readingListComics: readingListComics,
                    totalVisibleCount: totalVisibleCount,
                    isPreparingSnapshot: isPreparingSnapshot,
                    snapshotIsCurrent: snapshotIsCurrent
                )
            } else {
                standardList(
                    displayedRows: displayedRows,
                    readingListComics: readingListComics,
                    totalVisibleCount: totalVisibleCount,
                    isPreparingSnapshot: isPreparingSnapshot,
                    snapshotIsCurrent: snapshotIsCurrent
                )
            }
        }
        .transaction { transaction in
            transaction.animation = nil
        }
        .picaxSensitiveImageContent(!displayedRows.isEmpty)
        .task(id: request.key) {
            await rebuildRenderSnapshot(for: request)
        }
        .onReceive(NotificationCenter.default.publisher(for: .picaxNhentaiTagNamesDidChange)) { _ in
            tagDisplayVersion &+= 1
        }
        .onReceive(NotificationCenter.default.publisher(for: .picaxEhTagTranslationsDidChange)) { _ in
            tagDisplayVersion &+= 1
        }
    }

    private func standardList(
        displayedRows: [ComicListDisplayedRow],
        readingListComics: [ComicListItem],
        totalVisibleCount: Int,
        isPreparingSnapshot: Bool,
        snapshotIsCurrent: Bool
    ) -> some View {
        List {
            Section {
                if showsReadAll, !readingListComics.isEmpty {
                    readAllButton(comics: readingListComics)
                }

                if isPreparingSnapshot, displayedRows.isEmpty {
                    PreparingComicListSnapshotRow()
                }

                if snapshotIsCurrent, totalVisibleCount == 0, !comics.isEmpty {
                    hiddenResultsView
                        .listRowBackground(Color.clear)
                }

                ForEach(displayedRows) { row in
                    comicActionLink(for: row, layoutMode: .list)
                        .listRowInsets(EdgeInsets(top: 8, leading: 14, bottom: 8, trailing: 14))
                        .swipeActions(edge: .leading, allowsFullSwipe: true) {
                            Button {
                                AppHaptics.lightImpact()
                                prepareReader(for: row.item, ignoresHistoryProgress: !row.hasReadingProgress)
                            } label: {
                                Label(row.hasReadingProgress ? "继续阅读" : "阅读", systemImage: "book.fill")
                            }
                            .tint(row.item.accentColor)
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            if let onDeleteItem {
                                Button(role: .destructive) {
                                    AppHaptics.warning()
                                    onDeleteItem(row.item)
                                } label: {
                                    Label("移除", systemImage: "trash")
                                }
                            }

                            Button {
                                toggleReadLater(for: row.item)
                            } label: {
                                Label(
                                    row.isReadLater ? "移出稍后" : "稍后再读",
                                    systemImage: row.isReadLater ? "bookmark.slash" : "bookmark"
                                )
                            }
                            .tint(.orange)

                            Button {
                                AppHaptics.lightImpact()
                                favoriteContext = ComicListFavoriteContext(item: row.item)
                            } label: {
                                Label("收藏", systemImage: "heart")
                            }
                            .tint(.pink)
                        }
                }

                paginationFooter(
                    displayedRows: displayedRows,
                    totalVisibleCount: totalVisibleCount,
                    isPreparingSnapshot: isPreparingSnapshot,
                    snapshotIsCurrent: snapshotIsCurrent
                )
            }
        }
        .picaxInsetGroupedListStyle()
    }

    private func waterfallList(
        displayedRows: [ComicListDisplayedRow],
        readingListComics: [ComicListItem],
        totalVisibleCount: Int,
        isPreparingSnapshot: Bool,
        snapshotIsCurrent: Bool
    ) -> some View {
        PicaxDuoMetricsReader(fallbackHorizontalMargin: Self.waterfallHorizontalPadding) { geometry, duoMetrics in
            let horizontalMargins = duoMetrics.asymmetricHorizontalMargins(
                fallback: Self.waterfallHorizontalPadding
            )
            let availableWidth = max(
                geometry.size.width - horizontalMargins.leading - horizontalMargins.trailing,
                0
            )
            let gridLayout = ComicWaterfallGridLayout.make(
                availableWidth: availableWidth,
                spacing: Self.waterfallSpacing,
                isAccessibilitySize: dynamicTypeSize.isAccessibilitySize,
                duoMetrics: duoMetrics,
                leadingMargin: horizontalMargins.leading,
                avoidsFoldCrease: usesAdaptiveWideLayout
            )

            ScrollView {
                VStack(alignment: .leading, spacing: Self.waterfallSpacing) {
                    if showsReadAll, !readingListComics.isEmpty {
                        readAllButton(comics: readingListComics)
                            .buttonStyle(.plain)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                AppColor.secondaryGroupedBackground,
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                            )
                    }

                    if isPreparingSnapshot, displayedRows.isEmpty {
                        PreparingComicListSnapshotRow()
                    }

                    if snapshotIsCurrent, totalVisibleCount == 0, !comics.isEmpty {
                        hiddenResultsView
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 24)
                    }

                    waterfallGrid(
                        displayedRows: displayedRows,
                        gridLayout: gridLayout
                    )

                    waterfallPaginationFooter(
                        displayedRows: displayedRows,
                        isPreparingSnapshot: isPreparingSnapshot,
                        snapshotIsCurrent: snapshotIsCurrent
                    )
                }
                .padding(.leading, horizontalMargins.leading)
                .padding(.trailing, horizontalMargins.trailing)
                .padding(.vertical, Self.waterfallSpacing)
            }
            .coordinateSpace(name: waterfallScrollCoordinateSpace)
            .background(AppColor.groupedBackground)
            .onPreferenceChange(ComicWaterfallBottomPreferenceKey.self) { bottomPosition in
                handleWaterfallBottomPosition(
                    bottomPosition,
                    viewportHeight: geometry.size.height,
                    displayedRows: displayedRows,
                    totalVisibleCount: totalVisibleCount,
                    isPreparingSnapshot: isPreparingSnapshot,
                    snapshotIsCurrent: snapshotIsCurrent
                )
            }
            .onDisappear {
                lastWaterfallPaginationTrigger = nil
            }
        }
    }

    @ViewBuilder
    private func waterfallGrid(
        displayedRows: [ComicListDisplayedRow],
        gridLayout: ComicWaterfallGridLayout
    ) -> some View {
        if #available(iOS 26, macOS 26, visionOS 26, *) {
            GlassEffectContainer(spacing: 8) {
                waterfallGridContent(displayedRows: displayedRows, gridLayout: gridLayout)
            }
        } else {
            waterfallGridContent(displayedRows: displayedRows, gridLayout: gridLayout)
        }
    }

    private func waterfallGridContent(
        displayedRows: [ComicListDisplayedRow],
        gridLayout: ComicWaterfallGridLayout
    ) -> some View {
        let columns = makeWaterfallColumns(
            rows: displayedRows,
            columnCount: gridLayout.columnCount,
            columnWidth: gridLayout.columnWidth
        )

        return HStack(alignment: .top, spacing: 0) {
            ForEach(Array(columns.enumerated()), id: \.element.id) { index, column in
                LazyVStack(spacing: Self.waterfallSpacing) {
                    ForEach(column.entries) { entry in
                        comicActionLink(for: entry.row, layoutMode: .waterfall)
                            .accessibilitySortPriority(Double(displayedRows.count - entry.sourceIndex))
                    }
                }
                .frame(width: gridLayout.columnWidth)

                if index < columns.count - 1 {
                    Color.clear
                        .frame(width: gridLayout.spacing(afterColumn: index))
                        .allowsHitTesting(false)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func makeWaterfallColumns(
        rows: [ComicListDisplayedRow],
        columnCount: Int,
        columnWidth: CGFloat
    ) -> [ComicWaterfallColumn] {
        var columns = (0..<columnCount).map {
            ComicWaterfallColumn(id: $0, entries: [])
        }
        var columnHeights = Array(repeating: CGFloat.zero, count: columnCount)

        for (sourceIndex, row) in rows.enumerated() {
            let targetColumn = columnHeights.indices.min {
                columnHeights[$0] < columnHeights[$1]
            } ?? 0
            let hasExistingCard = !columns[targetColumn].entries.isEmpty
            columns[targetColumn].entries.append(
                ComicWaterfallEntry(row: row, sourceIndex: sourceIndex)
            )
            if hasExistingCard {
                columnHeights[targetColumn] += Self.waterfallSpacing
            }
            columnHeights[targetColumn] += estimatedWaterfallCardHeight(
                for: row,
                columnWidth: columnWidth
            )
        }

        return columns
    }

    private func estimatedWaterfallCardHeight(
        for row: ComicListDisplayedRow,
        columnWidth: CGFloat
    ) -> CGFloat {
        let coverHeight = columnWidth * 112 / 82
        let contentWidth = max(columnWidth - 24, 1)
        var contentHeight: CGFloat = 25
        var sectionCount = 1

        contentHeight += estimatedTextLineCount(
            row.item.title,
            availableWidth: contentWidth,
            averageCharacterWidth: 9,
            maximumLines: 2
        ) * 19

        if !row.item.subtitle.isEmpty {
            sectionCount += 1
            contentHeight += estimatedTextLineCount(
                row.item.subtitle,
                availableWidth: contentWidth,
                averageCharacterWidth: 8,
                maximumLines: 2
            ) * 16
        }

        if hasWaterfallMetadata(for: row) {
            sectionCount += 1
            contentHeight += 17
        }

        let visibleTags = row.displayTags ?? row.item.tags
        if showsListTags, !visibleTags.isEmpty {
            sectionCount += 1
            contentHeight += 24
        }

        contentHeight += CGFloat(sectionCount - 1) * 8
        return coverHeight + contentHeight
    }

    private func estimatedTextLineCount(
        _ text: String,
        availableWidth: CGFloat,
        averageCharacterWidth: CGFloat,
        maximumLines: Int
    ) -> CGFloat {
        let charactersPerLine = max(Int(availableWidth / averageCharacterWidth), 1)
        let estimatedLines = max(
            (text.count + charactersPerLine - 1) / charactersPerLine,
            1
        )
        return CGFloat(min(estimatedLines, maximumLines))
    }

    private func hasWaterfallMetadata(for row: ComicListDisplayedRow) -> Bool {
        row.item.pageText != nil
            || row.readingProgressText != nil
            || (showsListPopularity && row.item.likesCount != nil)
            || (showsListFavoriteState && row.item.favoriteDate != nil)
    }

    private var hiddenResultsView: some View {
        ContentUnavailableView(
            "已隐藏全部结果",
            systemImage: "eye.slash",
            description: Text("当前列表内容命中了屏蔽词、阅读进度或稍后再读过滤，可在设置中调整。")
        )
    }

    private func readAllButton(comics: [ComicListItem]) -> some View {
        Button {
            AppHaptics.lightImpact()
            if let readAllAction {
                readAllAction()
            } else {
                let request = ReadingListRequest(
                    title: readAllTitle,
                    entries: comics.map(ReadingListEntry.online)
                )
                #if os(macOS)
                if opensReaderInStandaloneWindow {
                    let windowID = macOSRouter.registerReader(.readingList(request: request))
                    openWindow(id: MacOSWindowID.reader, value: windowID)
                    return
                }
                #endif
                readingListRequest = request
            }
        } label: {
            if isPreparingReadAll {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("正在准备阅读列表")
                }
            } else {
                Label("阅读全部", systemImage: "play.circle")
            }
        }
        .disabled(isPreparingReadAll)
    }

    private func comicActionLink(
        for row: ComicListDisplayedRow,
        layoutMode: ComicListLayoutMode
    ) -> some View {
        let openDetailInNewWindowAction: ((ComicListItem) -> Void)?
        let readInNewWindowAction: ((ComicListItem, Bool) -> Void)?
        #if os(macOS)
        openDetailInNewWindowAction = { comic in
            let windowID = macOSRouter.registerDetail(comic)
            openWindow(id: MacOSWindowID.comicDetail, value: windowID)
        }
        readInNewWindowAction = { comic, ignoresHistory in
            prepareReader(for: comic, ignoresHistoryProgress: ignoresHistory, forceNewWindow: true)
        }
        #else
        openDetailInNewWindowAction = nil
        readInNewWindowAction = nil
        #endif

        return ComicListHoistedActionLink(
            item: row.item,
            layoutMode: layoutMode,
            hasReadingProgress: row.hasReadingProgress,
            readingProgressText: row.readingProgressText,
            displayTags: row.displayTags,
            isReadLater: row.isReadLater,
            showsFavoriteState: showsListFavoriteState,
            showsTags: showsListTags,
            maxVisibleTags: maxVisibleTags,
            showsPopularity: showsListPopularity,
            comicDetailTransitionNamespace: navigationTransitionNamespace,
            openDetail: { detailRequest = ComicListDetailRequest(item: $0) },
            onPrepareReader: { comic, ignoresHistory in
                prepareReader(for: comic, ignoresHistoryProgress: ignoresHistory)
            },
            onOpenFavorite: { comic in
                AppHaptics.lightImpact()
                favoriteContext = ComicListFavoriteContext(item: comic)
            },
            onToggleReadLater: { comic in
                toggleReadLater(for: comic)
            },
            onOpenDetailInNewWindow: openDetailInNewWindowAction,
            onReadInNewWindow: readInNewWindowAction,
            onDeleteItem: onDeleteItem
        )
        .disabled(isPreparingReader)
    }

    private func toggleReadLater(for item: ComicListItem) {
        let wasSaved = readLater.contains(item)
        readLater.toggle(item)
        AppHaptics.selection()
        toastMessage = PicaxToastMessage(
            wasSaved ? "已移出稍后再读" : "已加入稍后再读",
            systemImage: wasSaved ? "bookmark.slash" : "bookmark.fill"
        )
    }

    @MainActor
    private func prepareReader(
        for item: ComicListItem,
        ignoresHistoryProgress: Bool,
        forceNewWindow: Bool = false
    ) {
        guard !isPreparingReader else { return }
        isPreparingReader = true
        readerErrorMessage = nil
        let account = platformAccounts.account(for: item.platform)
        Task { @MainActor in
            defer { isPreparingReader = false }
            do {
                let detail = try await service.loadDetail(item: item, account: account)
                #if os(macOS)
                if forceNewWindow || opensReaderInStandaloneWindow {
                    let windowID = macOSRouter.registerReader(.online(
                        detail: detail,
                        chapterIndex: 0,
                        ignoresHistoryProgress: ignoresHistoryProgress
                    ))
                    openWindow(id: MacOSWindowID.reader, value: windowID)
                    return
                }
                #endif
                readerRequest = ComicListReaderRequest(detail: detail, ignoresHistoryProgress: ignoresHistoryProgress)
            } catch {
                readerErrorMessage = error.localizedDescription
            }
        }
    }

    @ViewBuilder
    private func waterfallPaginationFooter(
        displayedRows: [ComicListDisplayedRow],
        isPreparingSnapshot: Bool,
        snapshotIsCurrent: Bool
    ) -> some View {
        VStack(spacing: 0) {
            if isPreparingSnapshot, !displayedRows.isEmpty {
                if isLoadingMore {
                    LoadingMoreRow()
                } else {
                    PreparingComicListSnapshotRow()
                }
            } else if snapshotIsCurrent, isLoadingMore {
                LoadingMoreRow()
            } else if snapshotIsCurrent, let loadMoreError, let loadMore {
                PaginationRetryRow(message: loadMoreError, onRetry: loadMore)
            }

            Color.clear
                .frame(height: 1)
                .background {
                    GeometryReader { geometry in
                        Color.clear.preference(
                            key: ComicWaterfallBottomPreferenceKey.self,
                            value: geometry.frame(in: .named(waterfallScrollCoordinateSpace)).minY
                        )
                    }
                }
        }
    }

    @ViewBuilder
    private func paginationFooter(
        displayedRows: [ComicListDisplayedRow],
        totalVisibleCount: Int,
        isPreparingSnapshot: Bool,
        snapshotIsCurrent: Bool
    ) -> some View {
        if isPreparingSnapshot, !displayedRows.isEmpty {
            if isLoadingMore {
                LoadingMoreRow()
            } else {
                PreparingComicListSnapshotRow()
            }
        } else if !snapshotIsCurrent {
            EmptyView()
        } else if isLoadingMore {
            LoadingMoreRow()
        } else if let loadMoreError, let loadMore {
            PaginationRetryRow(message: loadMoreError, onRetry: loadMore)
        } else if canRevealMoreLocalComics(totalVisibleCount: totalVisibleCount) {
            Color.clear
                .frame(height: 1)
                .listRowBackground(Color.clear)
                .onAppear {
                    revealMoreLocalComics(totalVisibleCount: totalVisibleCount)
                }
        } else if hasMore {
            Color.clear
                .frame(height: 1)
                .listRowBackground(Color.clear)
                .onAppear {
                    loadMore?()
                }
        }
    }

    private func handleWaterfallBottomPosition(
        _ bottomPosition: CGFloat,
        viewportHeight: CGFloat,
        displayedRows: [ComicListDisplayedRow],
        totalVisibleCount: Int,
        isPreparingSnapshot: Bool,
        snapshotIsCurrent: Bool
    ) {
        let isNearBottom = bottomPosition.isFinite
            && bottomPosition <= viewportHeight + Self.waterfallBottomLoadThreshold

        guard isNearBottom else {
            if snapshotIsCurrent,
               !isPreparingSnapshot,
               !isLoadingMore,
               lastWaterfallPaginationTrigger != nil {
                lastWaterfallPaginationTrigger = nil
            }
            return
        }

        guard snapshotIsCurrent,
              !isPreparingSnapshot,
              !isLoadingMore,
              loadMoreError == nil,
              !displayedRows.isEmpty else {
            return
        }

        let action: ComicWaterfallPaginationTrigger.Action
        if canRevealMoreLocalComics(totalVisibleCount: totalVisibleCount) {
            action = .revealLocal
        } else if hasMore {
            action = .loadRemote
        } else {
            return
        }

        let trigger = ComicWaterfallPaginationTrigger(
            action: action,
            firstComicID: displayedRows.first?.id,
            lastComicID: displayedRows.last?.id,
            displayedCount: displayedRows.count,
            totalVisibleCount: totalVisibleCount
        )
        guard trigger != lastWaterfallPaginationTrigger else { return }
        lastWaterfallPaginationTrigger = trigger

        switch action {
        case .revealLocal:
            revealMoreLocalComics(totalVisibleCount: totalVisibleCount)
        case .loadRemote:
            loadMore?()
        }
    }

    private func makeSnapshotRequest() -> ComicListSnapshotRequest {
        let filtersReadProgress = appliesReadProgressFilter && hidesReadComicsInLists
        let filtersReadLater = appliesReadLaterFilter && hidesReadLaterComicsInLists
        let readingRecordsByID = (filtersReadProgress || showsListReadingProgress)
            ? readingHistory.activeReadingRecordsByID
            : [:]
        let readingHistoryItems = (matchesComicTitles && showsListReadingProgress)
            ? readingHistory.records.map(\.item)
            : []
        let readLaterIDs = filtersReadLater ? readLater.allRecordIDs : []
        let readLaterItems = (matchesComicTitles && filtersReadLater)
            ? readLater.records.map(\.item)
            : []
        let blockingMatcher = blockingKeywords.commonKeywordMatcher
        let titleMatchingConfiguration = ComicTitleMatchingConfiguration(
            isEnabled: matchesComicTitles,
            similarityThreshold: comicTitleSimilarityThreshold
        )
        return ComicListSnapshotRequest(
            key: ComicListSnapshotKey(
                comics: comics,
                readingRecordsRevision: readingHistory.snapshotRevision,
                readLaterRevision: readLater.snapshotRevision,
                blockingMatcher: blockingMatcher,
                appliesBlocking: appliesBlocking,
                appliesReadProgressFilter: appliesReadProgressFilter,
                appliesReadLaterFilter: appliesReadLaterFilter,
                hidesReadComicsInLists: hidesReadComicsInLists,
                hidesReadLaterComicsInLists: hidesReadLaterComicsInLists,
                hiddenProgressThreshold: hiddenProgressThreshold,
                showsReadingProgress: showsListReadingProgress,
                titleMatchingConfiguration: titleMatchingConfiguration,
                tagDisplayVersion: tagDisplayVersion
            ),
            comics: comics,
            readingRecordsByID: readingRecordsByID,
            readingHistoryItems: readingHistoryItems,
            readLaterIDs: readLaterIDs,
            readLaterItems: readLaterItems,
            blockingMatcher: blockingMatcher,
            appliesBlocking: appliesBlocking,
            appliesReadProgressFilter: appliesReadProgressFilter,
            appliesReadLaterFilter: appliesReadLaterFilter,
            hidesReadComicsInLists: hidesReadComicsInLists,
            hidesReadLaterComicsInLists: hidesReadLaterComicsInLists,
            hiddenProgressThreshold: hiddenProgressThreshold,
            showsReadingProgress: showsListReadingProgress,
            titleMatchingConfiguration: titleMatchingConfiguration
        )
    }

    @MainActor
    private func rebuildRenderSnapshot(for request: ComicListSnapshotRequest) async {
        let buildTask = Task.detached(priority: .userInitiated) {
            try ComicListRenderSnapshot.make(for: request)
        }

        do {
            let snapshot = try await withTaskCancellationHandler {
                try await buildTask.value
            } onCancel: {
                buildTask.cancel()
            }
            guard !Task.isCancelled else { return }
            updateRenderedComicCount(oldSnapshot: renderSnapshot, newSnapshot: snapshot)
            renderSnapshot = snapshot
            service.warmNhentaiTagNameCache(for: snapshot.visibleComics)
        } catch where error.isTaskCancellation {
            return
        } catch {
            return
        }
    }

    private func makeDisplayedRows(
        from visibleComics: [ComicListItem],
        count: Int,
        readingRecordsByID: [String: ReadingHistoryRecord],
        crossPlatformReadingIDs: Set<String>,
        displayTagsByID: [String: [String]],
        readLaterIDs: Set<String>
    ) -> [ComicListDisplayedRow] {
        let displayCount = min(max(count, 0), visibleComics.count)
        var rows: [ComicListDisplayedRow] = []
        rows.reserveCapacity(displayCount)

        for comic in visibleComics.prefix(displayCount) {
            let readingRecord = readingRecordsByID[comic.readingHistoryID]
            rows.append(
                ComicListDisplayedRow(
                    item: comic,
                    hasReadingProgress: readingRecord != nil,
                    readingProgressText: showsListReadingProgress
                        ? readingRecord?.progressText ?? crossPlatformReadingText(for: comic, IDs: crossPlatformReadingIDs)
                        : nil,
                    displayTags: displayTagsByID[comic.readingHistoryID],
                    isReadLater: readLaterIDs.contains(comic.readingHistoryID)
                )
            )
        }
        return rows
    }

    private func crossPlatformReadingText(for comic: ComicListItem, IDs: Set<String>) -> String? {
        IDs.contains(comic.readingHistoryID) ? "已在别的平台阅读" : nil
    }

    private func renderedCount(for totalVisibleCount: Int) -> Int {
        min(max(renderedComicCount, 0), totalVisibleCount)
    }

    private func canRevealMoreLocalComics(totalVisibleCount: Int) -> Bool {
        renderedCount(for: totalVisibleCount) < totalVisibleCount
    }

    private func revealMoreLocalComics(totalVisibleCount: Int) {
        guard renderedComicCount < totalVisibleCount else { return }
        renderedComicCount = min(totalVisibleCount, renderedComicCount + Self.renderedComicPageSize)
    }

    private func updateRenderedComicCount(oldSnapshot: ComicListRenderSnapshot, newSnapshot: ComicListRenderSnapshot) {
        let oldIdentity = oldSnapshot.contentIdentity
        let newIdentity = newSnapshot.contentIdentity
        let minimumRenderedCount = min(Self.initialRenderedComicCount, max(newIdentity.totalCount, 1))
        if oldSnapshot.key.canPreserveRenderedCount(afterRebuildingFor: newSnapshot.key) {
            renderedComicCount = min(max(renderedComicCount, minimumRenderedCount), newIdentity.totalCount)
            return
        }

        let leadingContentChanged = oldIdentity.leadingCount != newIdentity.leadingCount
            || oldIdentity.leadingHash != newIdentity.leadingHash
        let contentShrank = newIdentity.totalCount < oldIdentity.totalCount

        if leadingContentChanged || contentShrank {
            renderedComicCount = minimumRenderedCount
        } else if renderedComicCount > newIdentity.totalCount {
            renderedComicCount = max(minimumRenderedCount, newIdentity.totalCount)
        } else if renderedComicCount < minimumRenderedCount {
            renderedComicCount = minimumRenderedCount
        }
    }
}

private struct LoadingMoreRow: View {
    var body: some View {
        HStack(spacing: 10) {
            ProgressView()
            Text("正在加载更多")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .listRowBackground(Color.clear)
    }
}

private struct PreparingComicListSnapshotRow: View {
    var body: some View {
        HStack(spacing: 10) {
            ProgressView()
            Text("正在整理列表")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .listRowBackground(Color.clear)
    }
}

private struct PaginationRetryRow: View {
    let message: String
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            Text(message)
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)

            Button {
                AppHaptics.lightImpact()
                onRetry()
            } label: {
                Label("加载失败 · 点击重试", systemImage: "arrow.clockwise")
                    .font(.footnote.weight(.medium))
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .listRowBackground(Color.clear)
    }
}
