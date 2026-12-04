import Combine
import Foundation

struct CategoryDisplayGroup: Identifiable {
    let title: String
    let items: [ComicCategoryItem]

    var id: String { title }
}

@MainActor
final class CategoriesViewModel: ObservableObject {
    @Published private(set) var state: CategoriesLoadState = .idle
    @Published private(set) var groupedDisplayItems: [CategoryDisplayGroup] = []

    private let service: ComicContentService
    private var currentPlatform: ComicPlatform?
    private let pageSize = 12

    init(service: ComicContentService) {
        self.service = service
    }

    var canLoadMore: Bool {
        guard case .loaded(let items, let visibleCount) = state else { return false }
        return visibleCount < items.count
    }

    func load(platform: ComicPlatform, account: PlatformAccount?, force: Bool = false) async {
        if currentPlatform == platform, !force, case .loaded = state {
            return
        }

        let isSamePlatform = currentPlatform == platform
        currentPlatform = platform
        if !isSamePlatform || !force {
            state = .loading
            groupedDisplayItems = []
        }

        do {
            let items = try await service.loadCategories(platform: platform, account: account)
            try Task.checkCancellation()
            let initialVisibleCount = items.contains { $0.groupTitle != nil } ? items.count : min(pageSize, items.count)
            state = .loaded(items, visibleCount: initialVisibleCount)
            rebuildGroups(items: items, visibleCount: initialVisibleCount, fallbackTitle: platform.title)
        } catch where error.isTaskCancellation {
            return
        } catch {
            if case .loaded = state, isSamePlatform {
                return
            }
            state = .failed(error.localizedDescription)
        }
    }

    func loadMoreCategories() {
        guard case .loaded(let items, let visibleCount) = state else { return }
        let nextCount = min(visibleCount + pageSize, items.count)
        state = .loaded(items, visibleCount: nextCount)
        rebuildGroups(items: items, visibleCount: nextCount, fallbackTitle: currentPlatform?.title ?? "")
    }

    private func rebuildGroups(items: [ComicCategoryItem], visibleCount: Int, fallbackTitle: String) {
        var groupIndexByTitle: [String: Int] = [:]
        var titles: [String] = []
        var grouped: [[ComicCategoryItem]] = []

        for item in items.prefix(visibleCount) {
            let title = item.groupTitle ?? fallbackTitle
            if let index = groupIndexByTitle[title] {
                grouped[index].append(item)
            } else {
                groupIndexByTitle[title] = titles.count
                titles.append(title)
                grouped.append([item])
            }
        }

        groupedDisplayItems = zip(titles, grouped).map { CategoryDisplayGroup(title: $0, items: $1) }
    }
}

enum CategoriesLoadState {
    case idle
    case loading
    case loaded([ComicCategoryItem], visibleCount: Int)
    case failed(String)
}
