import Foundation

enum ComicListItemIdentity: Sendable {
    case id
    case readingHistoryID
    case platformAndID
}

struct ComicListUniqueResult: Sendable {
    let items: [ComicListItem]
    let loadedIDs: Set<String>
}

enum ComicListBackgroundProcessing {
    nonisolated static func localFavorites(folderID: String) async throws -> [ComicListItem] {
        try await run {
            try Task.checkCancellation()
            return LocalFavoritesStore().items(folderID: folderID)
        }
    }

    nonisolated static func filteredFavorites(from comics: [ComicListItem], keyword rawKeyword: String) async throws -> [ComicListItem] {
        let keyword = rawKeyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !keyword.isEmpty else { return comics }

        return try await run {
            var result: [ComicListItem] = []
            result.reserveCapacity(comics.count)
            let tagResolver = ComicListTagResolver(comics: comics)
            for (index, comic) in comics.enumerated() {
                if index.isMultiple(of: 64) {
                    try Task.checkCancellation()
                }
                if comicMatches(comic, keyword: keyword, tagResolver: tagResolver) {
                    result.append(comic)
                }
            }
            return result
        }
    }

    nonisolated static func loadedIDs(from items: [ComicListItem], identity: ComicListItemIdentity) async throws -> Set<String> {
        try await run {
            var ids = Set<String>()
            ids.reserveCapacity(items.count)
            for (index, item) in items.enumerated() {
                if index.isMultiple(of: 128) {
                    try Task.checkCancellation()
                }
                ids.insert(key(for: item, identity: identity))
            }
            return ids
        }
    }

    nonisolated static func uniqueItems(
        from items: [ComicListItem],
        loadedIDs: Set<String>,
        identity: ComicListItemIdentity
    ) async throws -> ComicListUniqueResult {
        try await run {
            var nextIDs = loadedIDs
            var uniqueItems: [ComicListItem] = []
            uniqueItems.reserveCapacity(items.count)
            for (index, item) in items.enumerated() {
                if index.isMultiple(of: 64) {
                    try Task.checkCancellation()
                }
                guard nextIDs.insert(key(for: item, identity: identity)).inserted else { continue }
                uniqueItems.append(item)
            }
            return ComicListUniqueResult(items: uniqueItems, loadedIDs: nextIDs)
        }
    }

    nonisolated static func interleavedUniqueItems(
        from groups: [[ComicListItem]],
        loadedIDs: Set<String>,
        identity: ComicListItemIdentity
    ) async throws -> ComicListUniqueResult {
        try await run {
            let maxCount = groups.map(\.count).max() ?? 0
            guard maxCount > 0 else {
                return ComicListUniqueResult(items: [], loadedIDs: loadedIDs)
            }

            var nextIDs = loadedIDs
            var uniqueItems: [ComicListItem] = []
            uniqueItems.reserveCapacity(groups.reduce(0) { $0 + $1.count })

            for index in 0..<maxCount {
                if index.isMultiple(of: 16) {
                    try Task.checkCancellation()
                }
                for group in groups where group.indices.contains(index) {
                    let item = group[index]
                    guard nextIDs.insert(key(for: item, identity: identity)).inserted else { continue }
                    uniqueItems.append(item)
                }
            }

            return ComicListUniqueResult(items: uniqueItems, loadedIDs: nextIDs)
        }
    }

    private nonisolated static func run<T: Sendable>(_ operation: @escaping @Sendable () throws -> T) async throws -> T {
        let task = Task.detached(priority: .userInitiated) {
            try operation()
        }
        return try await withTaskCancellationHandler {
            try await task.value
        } onCancel: {
            task.cancel()
        }
    }

    private nonisolated static func key(for item: ComicListItem, identity: ComicListItemIdentity) -> String {
        switch identity {
        case .id:
            item.id
        case .readingHistoryID:
            item.readingHistoryID
        case .platformAndID:
            "\(item.platform.id)-\(item.id)"
        }
    }

    private nonisolated static func comicMatches(
        _ comic: ComicListItem,
        keyword: String,
        tagResolver: ComicListTagResolver
    ) -> Bool {
        comic.title.localizedCaseInsensitiveContains(keyword)
            || comic.subtitle.localizedCaseInsensitiveContains(keyword)
            || comic.id.localizedCaseInsensitiveContains(keyword)
            || comic.platformTitle.localizedCaseInsensitiveContains(keyword)
            || (comic.pageText?.localizedCaseInsensitiveContains(keyword) ?? false)
            || comic.metadataText.localizedCaseInsensitiveContains(keyword)
            || tagResolver.matchingTags(for: comic).contains { $0.localizedCaseInsensitiveContains(keyword) }
    }
}
