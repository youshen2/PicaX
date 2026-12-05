import SwiftUI

struct ComicListHoistedActionLink: View {
    let item: ComicListItem
    var layoutMode = ComicListLayoutMode.list
    var hasReadingProgress = false
    var readingProgressText: String?
    var displayTags: [String]?
    var isReadLater = false
    var showsFavoriteState = true
    var showsTags = true
    var maxVisibleTags = 5
    var showsPopularity = true
    let comicDetailTransitionNamespace: Namespace.ID
    let openDetail: (ComicListItem) -> Void
    let onPrepareReader: (ComicListItem, Bool) -> Void
    let onOpenFavorite: (ComicListItem) -> Void
    let onToggleReadLater: (ComicListItem) -> Void
    var onOpenDetailInNewWindow: ((ComicListItem) -> Void)?
    var onReadInNewWindow: ((ComicListItem, Bool) -> Void)?
    var onDeleteItem: ((ComicListItem) -> Void)?
    var onAppear: (() -> Void)?

    var body: some View {
        contextMenuSource
            .onAppear {
                onAppear?()
            }
    }

    @ViewBuilder
    private var contextMenuSource: some View {
        if layoutMode == .waterfall {
            if #available(iOS 16, macOS 13, visionOS 1, *) {
                actionButton
                    .contextMenu {
                        contextMenuItems
                    } preview: {
                        waterfallContextMenuPreview
                    }
            } else {
                actionButton
                    .contextMenu {
                        contextMenuItems
                    }
            }
        } else {
            actionButton
                .contextMenu {
                    contextMenuItems
                }
        }
    }

    private var actionButton: some View {
        Button {
            openDetail(item)
        } label: {
            actionLabel
        }
        .buttonStyle(.plain)
        .contentShape(Rectangle())
#if os(iOS) || os(visionOS)
        .contentShape(
            .contextMenuPreview,
            RoundedRectangle(
                cornerRadius: layoutMode == .waterfall ? 18 : 8,
                style: .continuous
            )
        )
#endif
    }

    @ViewBuilder
    private var actionLabel: some View {
        if layoutMode == .waterfall {
            ComicListWaterfallCard(
                item: item,
                readingProgressText: readingProgressText,
                displayTags: displayTags,
                showsFavoriteState: showsFavoriteState,
                showsTags: showsTags,
                maxVisibleTags: maxVisibleTags,
                showsPopularity: showsPopularity,
                coverTransitionSource: ComicDetailTransitionSource(
                    item: item,
                    namespace: comicDetailTransitionNamespace
                )
            )
            .equatable()
        } else {
            ComicListRow(
                item: item,
                readingProgressText: readingProgressText,
                displayTags: displayTags,
                showsFavoriteState: showsFavoriteState,
                showsTags: showsTags,
                maxVisibleTags: maxVisibleTags,
                showsPopularity: showsPopularity
            )
            .equatable()
            .picaxComicDetailTransitionSource(
                id: ComicDetailTransitionID(item),
                in: comicDetailTransitionNamespace
            )
        }
    }

    @ViewBuilder
    private var contextMenuItems: some View {
        Button {
            openDetail(item)
        } label: {
            Label("查看详情", systemImage: "info.circle")
        }

        #if os(macOS)
        if let onOpenDetailInNewWindow {
            Button {
                onOpenDetailInNewWindow(item)
            } label: {
                Label("在新窗口中打开详情", systemImage: "macwindow.badge.plus")
            }
        }
        #endif

        Button {
            onPrepareReader(item, !hasReadingProgress)
        } label: {
            Label(hasReadingProgress ? "继续阅读" : "从头阅读", systemImage: "book")
        }

        #if os(macOS)
        if let onReadInNewWindow {
            Button {
                onReadInNewWindow(item, !hasReadingProgress)
            } label: {
                Label("在新窗口中阅读", systemImage: "macwindow")
            }
        }
        #endif

        if hasReadingProgress {
            Button {
                onPrepareReader(item, true)
            } label: {
                Label("从头阅读", systemImage: "arrow.counterclockwise")
            }
        }

        Button {
            onOpenFavorite(item)
        } label: {
            Label("收藏", systemImage: "heart")
        }

        Button {
            onToggleReadLater(item)
        } label: {
            Label(isReadLater ? "移出稍后再读" : "稍后再读", systemImage: isReadLater ? "bookmark.slash" : "bookmark")
        }

        if let onDeleteItem {
            Divider()
            Button(role: .destructive) {
                onDeleteItem(item)
            } label: {
                Label("移出收藏", systemImage: "trash")
            }
        }
    }

    private var waterfallContextMenuPreview: some View {
        ComicListWaterfallCard(
            item: item,
            readingProgressText: readingProgressText,
            displayTags: displayTags,
            showsFavoriteState: showsFavoriteState,
            showsTags: showsTags,
            maxVisibleTags: maxVisibleTags,
            showsPopularity: showsPopularity,
            usesOpaqueSurface: true
        )
        .equatable()
        .frame(width: 280)
    }
}

struct ComicListActionLink: View {
    @EnvironmentObject private var platformAccounts: PlatformAccountService
    @EnvironmentObject private var readLater: ReadLaterService

    let item: ComicListItem
    let service: ComicContentService
    var layoutMode = ComicListLayoutMode.list
    var hasReadingProgress = false
    var readingProgressText: String?
    var displayTags: [String]?
    var showsFavoriteState = true
    var showsTags = true
    var maxVisibleTags = 5
    var showsPopularity = true
    let comicDetailTransitionNamespace: Namespace.ID
    let openDetail: (ComicListItem) -> Void
    let openReader: (ComicListReaderRequest) -> Void
    var onAppear: (() -> Void)?

    @State private var favoriteContext: ComicListFavoriteContext?
    @State private var isPreparingReader = false
    @State private var errorMessage: String?

    var body: some View {
        ComicListHoistedActionLink(
            item: item,
            layoutMode: layoutMode,
            hasReadingProgress: hasReadingProgress,
            readingProgressText: readingProgressText,
            displayTags: displayTags,
            isReadLater: readLater.contains(item),
            showsFavoriteState: showsFavoriteState,
            showsTags: showsTags,
            maxVisibleTags: maxVisibleTags,
            showsPopularity: showsPopularity,
            comicDetailTransitionNamespace: comicDetailTransitionNamespace,
            openDetail: openDetail,
            onPrepareReader: { _, ignoresHistoryProgress in
                prepareReader(ignoresHistoryProgress: ignoresHistoryProgress)
            },
            onOpenFavorite: { comic in
                favoriteContext = ComicListFavoriteContext(item: comic)
            },
            onToggleReadLater: { comic in
                AppHaptics.selection()
                readLater.toggle(comic)
            },
            onAppear: onAppear
        )
        .sheet(item: $favoriteContext) { context in
            FavoriteSelectionSheet(
                item: context.item,
                service: service,
                account: platformAccounts.account(for: context.item.platform)
            )
            .picaxPresentationDetents([.medium, .large])
        }
        .alert("打开失败", isPresented: readerErrorBinding) {
            Button("好", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
        .disabled(isPreparingReader)
    }

    private var readerErrorBinding: Binding<Bool> {
        Binding {
            errorMessage != nil
        } set: { isPresented in
            if !isPresented {
                errorMessage = nil
            }
        }
    }

    @MainActor
    private func prepareReader(ignoresHistoryProgress: Bool) {
        guard !isPreparingReader else { return }
        isPreparingReader = true
        errorMessage = nil
        let account = platformAccounts.account(for: item.platform)
        Task { @MainActor in
            defer { isPreparingReader = false }
            do {
                let detail = try await service.loadDetail(item: item, account: account)
                openReader(ComicListReaderRequest(detail: detail, ignoresHistoryProgress: ignoresHistoryProgress))
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}

struct ComicListFavoriteContext: Identifiable {
    let item: ComicListItem
    var id: String { "\(item.platform.id)-\(item.id)" }
}

struct ComicListDetailRequest: Identifiable, Hashable {
    let id = UUID()
    let item: ComicListItem

    static func == (lhs: ComicListDetailRequest, rhs: ComicListDetailRequest) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

struct ComicListReaderRequest: Identifiable, Hashable {
    let id = UUID()
    let detail: ComicDetailInfo
    let ignoresHistoryProgress: Bool

    static func == (lhs: ComicListReaderRequest, rhs: ComicListReaderRequest) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}
