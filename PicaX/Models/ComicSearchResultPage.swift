import Foundation

nonisolated struct ComicSearchResultPage: Sendable {
    let items: [ComicListItem]
    let hasMore: Bool

    init(_ items: [ComicListItem], hasMore: Bool? = nil) {
        self.items = items
        self.hasMore = hasMore ?? !items.isEmpty
    }
}

extension String {
    nonisolated var searchQueryEncoded: String {
        addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed.subtracting(CharacterSet(charactersIn: "&+=;"))) ?? self
    }
}
