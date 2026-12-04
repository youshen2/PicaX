import Combine
import Foundation

@MainActor
final class ComicDetailViewModel: ObservableObject {
    @Published private(set) var state: ComicDetailLoadState = .idle
    @Published private(set) var isRefreshingFromNetwork = false

    var loadedDetail: ComicDetailInfo? {
        if case .loaded(let detail) = state {
            return detail
        }
        return nil
    }

    private let item: ComicListItem
    private let service: ComicContentService
    private var refreshTask: Task<Void, Never>?

    init(item: ComicListItem, service: ComicContentService) {
        self.item = item
        self.service = service
    }

    deinit {
        refreshTask?.cancel()
    }

    func load(account: PlatformAccount?, force: Bool = false) async {
        if case .loaded = state, !force {
            return
        }

        refreshTask?.cancel()

        if !force, let cachedDetail = await ComicDetailCacheService.detail(for: item, account: account) {
            state = .loaded(cachedDetail)
            refreshTask = Task { [weak self] in
                await self?.loadFromNetwork(account: account, showsLoading: false)
            }
            return
        }

        await loadFromNetwork(account: account, showsLoading: loadedDetail == nil)
    }

    private func loadFromNetwork(account: PlatformAccount?, showsLoading: Bool) async {
        if showsLoading {
            state = .loading
        } else {
            isRefreshingFromNetwork = true
        }
        defer { isRefreshingFromNetwork = false }

        do {
            let detail = try await service.loadDetail(item: item, account: account)
            try Task.checkCancellation()
            state = .loaded(detail)
            await ComicDetailCacheService.store(detail, account: account)
        } catch where error.isTaskCancellation {
            return
        } catch {
            if showsLoading {
                state = .failed(error.localizedDescription)
            }
        }
    }

    func updateLikeState(_ isLiked: Bool, account: PlatformAccount?) async {
        guard var detail = loadedDetail else { return }
        detail.isLiked = isLiked
        state = .loaded(detail)
        await ComicDetailCacheService.store(detail, account: account)
    }
}

@MainActor
final class ComicCommentsViewModel: ObservableObject {
    @Published private(set) var state: ComicCommentsLoadState = .idle
    @Published var draft = ""
    @Published private(set) var isPosting = false
    @Published var postErrorMessage: String?

    private let item: ComicListItem
    private let service: ComicContentService
    private let account: PlatformAccount?

    init(item: ComicListItem, service: ComicContentService, account: PlatformAccount?) {
        self.item = item
        self.service = service
        self.account = account
    }

    func load(force: Bool = false) async {
        if case .loaded = state, !force {
            return
        }

        if !force {
            state = .loading
        }
        do {
            let comments = try await service.loadComments(item: item, account: account)
            state = .loaded(comments)
        } catch where error.isTaskCancellation {
            return
        } catch {
            if case .loaded = state {
                return
            }
            state = .failed(error.localizedDescription)
        }
    }

    func post() async -> Bool {
        let content = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !content.isEmpty, !isPosting else {
            return false
        }

        isPosting = true
        postErrorMessage = nil
        defer { isPosting = false }

        do {
            try await service.postComment(item: item, content: content, account: account)
            draft = ""
            await load(force: true)
            return true
        } catch where error.isTaskCancellation {
            return false
        } catch {
            postErrorMessage = error.localizedDescription
            return false
        }
    }
}

enum ComicDetailLoadState {
    case idle
    case loading
    case loaded(ComicDetailInfo)
    case failed(String)
}

enum ComicCommentsLoadState {
    case idle
    case loading
    case loaded([ComicComment])
    case failed(String)
}
