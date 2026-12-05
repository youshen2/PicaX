import SwiftUI

struct ComicDetailPage: View {
    @EnvironmentObject private var platformAccounts: PlatformAccountService
    @EnvironmentObject private var readingHistory: ReadingHistoryService
    @EnvironmentObject private var readLater: ReadLaterService
    #if os(macOS)
    @EnvironmentObject private var macOSRouter: MacOSAppRouter
    @Environment(\.openWindow) private var openWindow
    #endif
    @Environment(\.openURL) private var openURL

    let item: ComicListItem
    let service: ComicContentService
    @StateObject private var viewModel: ComicDetailViewModel
    @State private var favoriteContext: FavoriteSheetContext?
    @State private var downloadContext: DownloadSheetContext?
    @State private var otherSourcesRequest: ComicListDetailRequest?
    @State private var isLocallyFavorited = false
    @State private var isLiking = false
    @State private var isLiked = false
    @State private var likeErrorMessage: String?
    @State private var toastMessage: PicaxToastMessage?

    init(item: ComicListItem, service: ComicContentService = ComicContentService()) {
        self.item = item
        self.service = service
        _viewModel = StateObject(wrappedValue: ComicDetailViewModel(item: item, service: service))
    }

    var body: some View {
        Group {
            switch viewModel.state {
            case .idle, .loading:
                LoadingStateView(title: "正在加载详情")
            case .loaded(let detail):
                ComicDetailContent(
                    detail: detail,
                    isRefreshingChapters: viewModel.isRefreshingFromNetwork,
                    service: service,
                    onTitleCopied: {
                        toastMessage = PicaxToastMessage("已复制标题", systemImage: "checkmark.circle.fill")
                    }
                ) {
                    await load(force: true)
                }
            case .failed(let message):
                ContentUnavailableView {
                    Label("加载失败", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(message)
                } actions: {
                    Button("重试") {
                        Task { await load(force: true) }
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
        }
        .background(AppColor.groupedBackground)
        .navigationTitle("漫画详情")
        .picaxNavigationBarTitleDisplayModeInline()
        .picaxHidesTabBar()
        .picaxToast($toastMessage)
        .sheet(item: $favoriteContext) { context in
            FavoriteSelectionSheet(
                item: context.item,
                service: service,
                account: platformAccounts.account(for: context.item.platform)
            )
            .picaxPresentationDetents([.medium, .large])
            .picaxMacSheetFrame(width: 460, height: 480)
        }
        .sheet(item: $downloadContext) { context in
            DownloadSelectionSheet(detail: context.detail)
                .picaxPresentationDetents([.medium, .large])
                .picaxMacSheetFrame(width: 500, height: 540)
        }
        .picaxNavigationDestination(item: $otherSourcesRequest) { request in
            OtherComicSourcesPage(item: request.item, service: service)
        }
        .toolbar {
            ToolbarItemGroup(placement: .picaxTopBarTrailing) {
                Button {
                    AppHaptics.lightImpact()
                    if let detail = viewModel.loadedDetail {
                        favoriteContext = FavoriteSheetContext(item: detail.item)
                    }
                } label: {
                    Image(systemName: isLocallyFavorited ? "heart.fill" : "heart")
                        .foregroundStyle(isLocallyFavorited ? .pink : .primary)
                }
                .disabled(viewModel.loadedDetail == nil)
                .accessibilityLabel(isLocallyFavorited ? "已收藏 · 管理收藏夹" : "收藏")
                .help(isLocallyFavorited ? "管理收藏夹" : "收藏")

                Button {
                    toggleReadLater()
                } label: {
                    readLaterToolbarContent
                }
                .accessibilityLabel(readLater.contains(readLaterItem) ? "移出稍后再读" : "稍后再读")
                .help(readLater.contains(readLaterItem) ? "移出稍后再读" : "加入稍后再读")

                moreActionsMenu
            }
        }
        .task {
            refreshLocalFavoriteState()
            await load()
        }
        .onReceive(NotificationCenter.default.publisher(for: .picaxLocalFavoritesDidChange)) { _ in
            refreshLocalFavoriteState()
        }
        .onReceive(viewModel.$state) { state in
            if case .loaded(let detail) = state, let loadedIsLiked = detail.isLiked {
                isLiked = loadedIsLiked
            }
        }
        .alert("点赞失败", isPresented: likeErrorBinding) {
            Button("好", role: .cancel) {}
        } message: {
            Text(likeErrorMessage ?? "")
        }
    }

    private var moreActionsMenu: some View {
        Menu {
            #if os(macOS)
            if let detail = viewModel.loadedDetail, !detail.chapters.isEmpty {
                Button {
                    let id = macOSRouter.registerReader(.online(
                        detail: detail,
                        chapterIndex: 0,
                        ignoresHistoryProgress: false
                    ))
                    openWindow(id: MacOSWindowID.reader, value: id)
                } label: {
                    Label("在新窗口中阅读", systemImage: "macwindow.badge.plus")
                }

                Divider()
            }
            #endif

            if canDownloadLoadedDetail, let detail = viewModel.loadedDetail {
                Button {
                    AppHaptics.lightImpact()
                    downloadContext = DownloadSheetContext(detail: detail)
                } label: {
                    Label("下载章节", systemImage: "arrow.down.circle")
                }
            }

            if service.supportsLike(platform: item.platform), viewModel.loadedDetail != nil {
                Button {
                    Task {
                        await setLikeState(!isLiked)
                    }
                } label: {
                    Label(isLiked ? "取消点赞" : "点赞", systemImage: isLiked ? "hand.thumbsup.fill" : "hand.thumbsup")
                }
                .disabled(isLiking)
            }

            Button {
                otherSourcesRequest = ComicListDetailRequest(item: item)
            } label: {
                Label("其他来源与版本", systemImage: "square.stack.3d.up")
            }

            if let shareURL = detailWebURL {
                Divider()

                if #available(iOS 16.0, macOS 13.0, *) {
                    ShareLink(item: shareURL) {
                        Label("分享链接", systemImage: "square.and.arrow.up")
                    }
                }

                Button {
                    openURL(shareURL)
                } label: {
                    Label("在浏览器中打开", systemImage: "safari")
                }
            }
        } label: {
            Image(systemName: "ellipsis.circle")
        }
        .accessibilityLabel("更多操作")
    }

    private var detailWebURL: URL? {
        guard let copyAction = readLaterItem.copyAction,
              let url = URL(string: copyAction.value),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else {
            return nil
        }
        return url
    }

    private func refreshLocalFavoriteState() {
        isLocallyFavorited = !service.localFavoriteFolderIDs(containing: readLaterItem).isEmpty
    }

    private func toggleReadLater() {
        let wasSaved = readLater.contains(readLaterItem)
        readLater.toggle(readLaterItem)
        AppHaptics.selection()
        toastMessage = PicaxToastMessage(
            wasSaved ? "已移出稍后再读" : "已加入稍后再读",
            systemImage: wasSaved ? "bookmark.slash" : "bookmark.fill"
        )
    }

    private func load(force: Bool = false) async {
        let wasLoaded = viewModel.loadedDetail != nil
        await viewModel.load(account: platformAccounts.account(for: item.platform), force: force)
        if (!wasLoaded || force), let detail = viewModel.loadedDetail {
            readingHistory.recordViewed(detail.item)
        }
        if let loadedIsLiked = viewModel.loadedDetail?.isLiked {
            isLiked = loadedIsLiked
        }
    }

    private var canDownloadLoadedDetail: Bool {
        guard let detail = viewModel.loadedDetail else { return false }
        return item.platform != .local && !detail.chapters.isEmpty
    }

    private var readLaterItem: ComicListItem {
        viewModel.loadedDetail?.item ?? item
    }

    @ViewBuilder
    private var readLaterToolbarContent: some View {
        let isSaved = readLater.contains(readLaterItem)
        Image(systemName: isSaved ? "bookmark.fill" : "bookmark")
            .symbolRenderingMode(isSaved ? .hierarchical : .monochrome)
            .foregroundStyle(isSaved ? item.accentColor : .primary)
    }

    private var likeErrorBinding: Binding<Bool> {
        Binding {
            likeErrorMessage != nil
        } set: { isPresented in
            if !isPresented {
                likeErrorMessage = nil
            }
        }
    }

    @MainActor
    private func setLikeState(_ newValue: Bool) async {
        guard let detail = viewModel.loadedDetail, !isLiking else { return }
        isLiking = true
        likeErrorMessage = nil
        defer { isLiking = false }

        do {
            try await service.setComicLiked(
                item: detail.item,
                isLiked: newValue,
                account: platformAccounts.account(for: detail.item.platform)
            )
            isLiked = newValue
            AppHaptics.success()
            toastMessage = PicaxToastMessage(
                newValue ? "已点赞" : "已取消点赞",
                systemImage: newValue ? "hand.thumbsup.fill" : "hand.thumbsup"
            )
            await viewModel.updateLikeState(newValue, account: platformAccounts.account(for: detail.item.platform))
        } catch where error.isTaskCancellation {
            return
        } catch {
            AppHaptics.error()
            likeErrorMessage = error.localizedDescription
        }
    }
}

private struct ComicDetailContent: View {
    @EnvironmentObject private var platformAccounts: PlatformAccountService
    @EnvironmentObject private var readingHistory: ReadingHistoryService
    @EnvironmentObject private var downloadService: DownloadService
    #if os(macOS)
    @EnvironmentObject private var macOSRouter: MacOSAppRouter
    @Environment(\.openWindow) private var openWindow
    @AppStorage(MacOSSettingsKey.opensReaderInStandaloneWindow) private var opensReaderInStandaloneWindow = true
    #endif
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @AppStorage(DetailSettingsKey.chapterSortOrder) private var chapterSortOrder = ComicDetailChapterSortOrder.ascending.rawValue
    @AppStorage(DetailSettingsKey.showsChaptersAsSection) private var showsChaptersAsSection = false
    @AppStorage(DetailSettingsKey.contentOrder) private var contentOrderRaw = ComicDetailContentSectionKind.defaultRawValue
    @AppStorage(DownloadSettingsKey.recordsDownloadedReadingHistory) private var recordsDownloadedReadingHistory = true
    @AppStorage(AppAppearanceSettingsKey.usesAdaptiveWideLayout) private var usesAdaptiveWideLayout = true

    let detail: ComicDetailInfo
    let isRefreshingChapters: Bool
    let service: ComicContentService
    let onTitleCopied: () -> Void
    let onRefresh: () async -> Void

    @State private var commentSheet: CommentSheetContext?
    @State private var readerTarget: ComicReaderTarget?
    @State private var localReaderRequest: DownloadedComicReaderRequest?
    @State private var selectedTag: ComicTagReference?
    @State private var relatedDetailRequest: ComicListDetailRequest?
    @State private var relatedReaderRequest: ComicListReaderRequest?
    @Namespace private var navigationTransitionNamespace

    var body: some View {
        PicaxDuoMetricsReader { geometry, duoMetrics in
            let usesTwoPaneLayout = shouldUseTwoPaneLayout(
                viewportSize: geometry.size,
                duoMetrics: duoMetrics
            )
            Group {
                if usesTwoPaneLayout {
                    twoPaneBookContent(duoMetrics: duoMetrics)
                } else {
                    singleColumnList(sections: contentOrder, includesHeader: true)
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .picaxSensitiveImageContent(detail.item.coverURL != nil)
        .picaxNavigationDestination(item: $readerTarget) { target in
            ComicReaderPage(
                detail: detail,
                initialChapterIndex: target.chapterIndex,
                ignoresHistoryProgress: target.ignoresProgress,
                service: service
            )
        }
        .picaxNavigationDestination(item: $localReaderRequest) { request in
            DownloadedComicReaderPage(request: request, service: service)
        }
        .picaxNavigationDestination(item: $selectedTag) { tag in
            ComicTagComicsPage(tag: tag, service: service)
        }
        .picaxComicDetailDestination(
            item: $relatedDetailRequest,
            in: navigationTransitionNamespace,
            service: service
        )
        .picaxNavigationDestination(item: $relatedReaderRequest) { request in
            ComicReaderPage(
                detail: request.detail,
                initialChapterIndex: 0,
                ignoresHistoryProgress: request.ignoresHistoryProgress,
                service: service
            )
        }
        .sheet(item: $commentSheet) { context in
            ComicCommentsSheet(
                item: context.item,
                service: service,
                account: platformAccounts.account(for: context.item.platform)
            )
            .picaxPresentationDetents([.medium, .large])
            .picaxMacSheetFrame(width: 520, height: 560)
        }
    }

    private func hasReadingProgress(for item: ComicListItem) -> Bool {
        readingHistory.hasReadingProgress(for: item)
    }

    private var downloadedRecord: DownloadRecord? {
        downloadService.record(for: detail.item)
    }

    private var downloadedChapterIndexes: Set<Int> {
        Set(downloadedRecord?.chapters.map(\.index) ?? [])
    }

    private var historyProgress: ReadingProgress? {
        readingHistory.record(for: detail.item)?.progress
    }

    private func openDownloadedReader() {
        guard let record = downloadedRecord else { return }
        let downloadedChapters = record.chapters.sorted { $0.index < $1.index }
        guard !downloadedChapters.isEmpty else { return }

        let localChapterIndexes = downloadedChapters.map(\.index)
        let progress = readingHistory.record(for: record.item)?.progress
        let initialChapterIndex: Int
        let initialPageIndex: Int
        if let progress,
           (progress.status == .reading || progress.status == .finished),
           let compactIndex = localChapterIndexes.firstIndex(of: progress.chapterIndex) {
            initialChapterIndex = compactIndex
            initialPageIndex = progress.pageIndex
        } else {
            initialChapterIndex = 0
            initialPageIndex = 0
        }

        let request = DownloadedComicReaderRequest(
            record: record,
            detail: localDetail(for: record, downloadedChapters: downloadedChapters),
            localChapterIndexes: localChapterIndexes,
            initialChapterIndex: initialChapterIndex,
            initialPageIndex: initialPageIndex,
            ignoresHistoryProgress: true,
            recordsReadingHistory: recordsDownloadedReadingHistory
        )
        #if os(macOS)
        if opensReaderInStandaloneWindow {
            let windowID = macOSRouter.registerReader(.downloaded(request: request))
            openWindow(id: MacOSWindowID.reader, value: windowID)
            return
        }
        #endif
        localReaderRequest = request
    }

    private func openOnlineReader(target: ComicReaderTarget) {
        #if os(macOS)
        if opensReaderInStandaloneWindow {
            let windowID = macOSRouter.registerReader(.online(
                detail: detail,
                chapterIndex: target.chapterIndex,
                ignoresHistoryProgress: target.ignoresProgress
            ))
            openWindow(id: MacOSWindowID.reader, value: windowID)
            return
        }
        #endif
        readerTarget = target
    }

    private func localDetail(for record: DownloadRecord, downloadedChapters: [DownloadedChapterRecord]) -> ComicDetailInfo {
        let sourceDetail = record.detail ?? detail
        var localDetail = ComicDetailInfo(
            item: sourceDetail.item,
            description: sourceDetail.description,
            tagGroups: sourceDetail.tagGroups,
            chapters: downloadedChapters.map(\.chapter),
            related: sourceDetail.related,
            updatedText: sourceDetail.updatedText
        )
        localDetail.isLiked = sourceDetail.isLiked
        localDetail.uploader = sourceDetail.uploader
        return localDetail
    }

    private var sortedChapterDisplayItems: [ComicChapterDisplayItem] {
        ComicChapterDisplayItem.items(from: detail.chapters, sortOrder: selectedChapterSortOrder)
    }

    private var selectedChapterSortOrder: ComicDetailChapterSortOrder {
        ComicDetailChapterSortOrder(rawValue: chapterSortOrder) ?? .ascending
    }

    private var contentOrder: [ComicDetailContentSectionKind] {
        ComicDetailContentSectionKind.normalizedOrder(from: contentOrderRaw)
    }

    private var primaryPaneSections: [ComicDetailContentSectionKind] {
        contentOrder.filter { section in
            switch section {
            case .comments, .actions, .description, .uploader, .information:
                true
            case .chapters, .tags, .related:
                false
            }
        }
    }

    private var secondaryPaneSections: [ComicDetailContentSectionKind] {
        contentOrder.filter { section in
            switch section {
            case .chapters, .tags, .related:
                true
            case .comments, .actions, .description, .uploader, .information:
                false
            }
        }
    }

    private var hasSecondaryPaneContent: Bool {
        secondaryPaneSections.contains { section in
            switch section {
            case .chapters:
                showsChaptersAsSection && !detail.chapters.isEmpty
            case .tags:
                !detail.tagGroups.isEmpty
            case .related:
                !detail.related.isEmpty
            default:
                false
            }
        }
    }

    private func shouldUseTwoPaneLayout(
        viewportSize: CGSize,
        duoMetrics: DuoViewportLayoutMetrics
    ) -> Bool {
        guard usesAdaptiveWideLayout, hasSecondaryPaneContent else {
            return false
        }
        if duoMetrics.activeFoldDivision?.axis == .vertical && viewportSize.width >= 560 {
            return true
        }
        #if os(macOS)
        return viewportSize.width >= 720
        #else
        return horizontalSizeClass == .regular && viewportSize.width >= 720
        #endif
    }

    @ViewBuilder
    private func twoPaneBookContent(duoMetrics: DuoViewportLayoutMetrics) -> some View {
        #if os(iOS) && compiler(>=6.4)
        if #available(iOS 27.1, *) {
            ArrangementView {
                singleColumnList(sections: primaryPaneSections, includesHeader: true)
            } secondary: {
                singleColumnList(sections: secondaryPaneSections, includesHeader: false)
            }
            .arrangementViewStyle(.split.axes(.horizontal))
        } else {
            fallbackTwoPaneBookContent(duoMetrics: duoMetrics)
        }
        #else
        fallbackTwoPaneBookContent(duoMetrics: duoMetrics)
        #endif
    }

    @ViewBuilder
    private func fallbackTwoPaneBookContent(duoMetrics: DuoViewportLayoutMetrics) -> some View {
        #if os(macOS)
        let leadingWidth = min(max(duoMetrics.containerSize.width * 0.44, 360), 460)
        HStack(spacing: 0) {
            singleColumnList(sections: primaryPaneSections, includesHeader: true)
                .frame(width: leadingWidth)

            Divider()

            singleColumnList(sections: secondaryPaneSections, includesHeader: false)
                .frame(maxWidth: .infinity)
        }
        #else
        let split = duoMetrics.bookSplitGeometry(
            includeInactiveFold: true,
            defaultGap: 1,
            minimumPhysicalGap: 12
        )
        HStack(spacing: 0) {
            singleColumnList(sections: primaryPaneSections, includesHeader: true)
                .frame(width: split?.leadingWidth)

            if let dividerWidth = split?.dividerWidth, dividerWidth > 0 {
                AppColor.groupedBackground
                    .frame(width: dividerWidth)
            }

            singleColumnList(sections: secondaryPaneSections, includesHeader: false)
                .frame(width: split?.trailingWidth)
        }
        #endif
    }

    private func singleColumnList(
        sections: [ComicDetailContentSectionKind],
        includesHeader: Bool
    ) -> some View {
        PicaxGroupedList {
            if includesHeader {
                Section {
                    ComicDetailHeader(
                        detail: detail,
                        isRefreshingChapters: isRefreshingChapters,
                        showsChapterButton: !showsChaptersAsSection,
                        canOpenLocalReader: downloadedRecord?.chapters.isEmpty == false,
                        downloadedChapterIndexes: downloadedChapterIndexes,
                        onOpenReader: { target in
                            openOnlineReader(target: target)
                        },
                        onOpenLocalReader: {
                            openDownloadedReader()
                        },
                        onTitleCopied: onTitleCopied
                    )
                    .padding(.vertical, 4)
                }
            }

            ForEach(sections) { section in
                contentSection(for: section)
            }
        }
        .refreshable {
            await onRefresh()
        }
    }

    @ViewBuilder
    private func contentSection(for section: ComicDetailContentSectionKind) -> some View {
        switch section {
        case .comments:
            if detail.item.supportsComments {
                Section {
                    Button {
                        commentSheet = CommentSheetContext(item: detail.item)
                    } label: {
                        HStack {
                            Label("查看评论", systemImage: "text.bubble")
                                .foregroundStyle(.primary)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }

        case .actions:
            if detail.item.copyAction != nil {
                Section("操作") {
                    ComicCopyActionButton(item: detail.item)
                }
            }

        case .chapters:
            if showsChaptersAsSection, !detail.chapters.isEmpty {
                Section {
                    ForEach(sortedChapterDisplayItems) { item in
                        Button {
                            AppHaptics.selection()
                            openOnlineReader(target: ComicReaderTarget(chapterIndex: item.originalIndex, ignoresProgress: true))
                        } label: {
                            ComicChapterRow(
                                chapter: item.chapter,
                                isCurrentRead: historyProgress?.chapterIndex == item.originalIndex && historyProgress?.status != .viewed,
                                isRead: historyProgress?.readChapterIndexes.contains(item.originalIndex) == true,
                                isDownloaded: downloadedChapterIndexes.contains(item.originalIndex)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                } header: {
                    ComicChaptersSectionHeader(
                        chapterCount: detail.chapters.count,
                        sortOrder: $chapterSortOrder
                    )
                }
            }

        case .description:
            if !detail.description.isEmpty {
                Section("简介") {
                    Text(detail.description)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
            }

        case .uploader:
            if let uploader = detail.uploader {
                Section("上传者") {
                    ComicUploaderInfoRow(uploader: uploader, accentColor: detail.item.accentColor) { tag in
                        selectedTag = tag
                    }
                }
            }

        case .information:
            Section("信息") {
                ComicInfoLine(title: "来源", value: detail.item.platformTitle)
                if let authorText = detail.selectableAuthorText {
                    ComicInfoLine(title: "作者", value: authorText)
                }
                if let pageText = detail.item.pageText {
                    ComicInfoLine(title: "页数", value: pageText)
                }
                if let updatedText = detail.updatedText, !updatedText.isEmpty {
                    ComicInfoLine(title: "更新", value: updatedText)
                }
                ComicInfoLine(title: "编号", value: detail.item.target, monospaced: true)
            }

        case .tags:
            ForEach(detail.tagGroups) { group in
                Section(group.title) {
                    FlowTagLinks(tags: group.tags, color: detail.item.accentColor) { tag in
                        selectedTag = tag
                    }
                    .padding(.vertical, 4)
                }
            }

        case .related:
            if !detail.related.isEmpty {
                Section("相关推荐") {
                    ForEach(Array(detail.related.prefix(6))) { comic in
                        ComicListActionLink(
                            item: comic,
                            service: service,
                            hasReadingProgress: hasReadingProgress(for: comic),
                            comicDetailTransitionNamespace: navigationTransitionNamespace,
                            openDetail: { relatedDetailRequest = ComicListDetailRequest(item: $0) },
                            openReader: { relatedReaderRequest = $0 }
                        )
                        .padding(.vertical, 2)
                    }
                }
            }
        }
    }
}

private extension ComicDetailInfo {
    var selectableAuthorText: String? {
        let authorTitles = tagGroups
            .first { group in
                let title = group.title.lowercased()
                return title.contains("作者") || title.contains("artist")
            }?
            .tags
            .map(\.title) ?? []
        let uniqueAuthors = uniqueNonEmpty(authorTitles)
        if !uniqueAuthors.isEmpty {
            return uniqueAuthors.joined(separator: "、")
        }

        switch item.platform {
        case .picacg, .jmComic, .nhentai, .hitomi:
            let subtitle = item.subtitle.trimmingCharacters(in: .whitespacesAndNewlines)
            return subtitle.isEmpty ? nil : subtitle
        case .eHentai, .htManga, .local:
            return nil
        }
    }

    private func uniqueNonEmpty(_ values: [String]) -> [String] {
        var seen = Set<String>()
        var result = [String]()
        for value in values {
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, seen.insert(trimmed).inserted else { continue }
            result.append(trimmed)
        }
        return result
    }
}

private struct FavoriteSheetContext: Identifiable {
    let item: ComicListItem
    var id: String { "\(item.platform.id)-\(item.id)" }
}

private struct DownloadSheetContext: Identifiable {
    let detail: ComicDetailInfo
    var id: String { "\(detail.item.platform.id)-\(detail.item.id)" }
}

private struct CommentSheetContext: Identifiable {
    let item: ComicListItem
    var id: String { "\(item.platform.id)-\(item.id)" }
}
