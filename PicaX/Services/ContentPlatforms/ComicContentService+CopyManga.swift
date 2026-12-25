import Foundation

extension ComicContentService {
    var copyManga: CopyMangaClient {
        CopyMangaClient { request in
            try await dataResponseWithRetry(for: request, cookies: nil)
        }
    }

    func copyMangaItems(_ listing: CopyMangaClient.Listing, page: Int) async throws -> [ComicListItem] {
        try await copyManga.comics(listing, page: page).map { $0.listItem() }
    }

    func searchCopyManga(terms: [String], page: Int) async throws -> ComicSearchResultPage {
        // The API accepts one theme or keyword. Apply the rest to the returned metadata.
        var filters = terms
        let anchor = filters.remove(at: filters.firstIndex { $0.hasPrefix("theme:") } ?? 0)
        let result = try await copyManga.comicPage(.fromQuery(anchor), page: page)
        let matches = result.list.filter { comic in
            filters.allSatisfy { term in
                if let theme = term.removingPrefix("theme:") {
                    return comic.theme?.contains { $0.pathWord == theme } == true
                }
                return ([comic.name] + comic.authors + comic.themes).contains { $0.localizedCaseInsensitiveContains(term) }
            }
        }
        return ComicSearchResultPage(matches.map { $0.listItem() },
                                     hasMore: !result.list.isEmpty && result.offset + result.list.count < result.total)
    }

    func loadCopyMangaDetail(item: ComicListItem) async throws -> ComicDetailInfo {
        let (comic, entries) = try await copyManga.detail(id: item.id)
        let themes = (comic.theme ?? []).map {
            ComicTagReference(title: $0.name, query: "theme:\($0.pathWord)", platform: .copyManga, urlString: nil)
        }
        let groups = [
            ComicTagGroup(title: "作者", tags: tagRefs(comic.authors, platform: .copyManga)),
            ComicTagGroup(title: "题材", tags: themes)
        ].filter { !$0.tags.isEmpty }
        return ComicDetailInfo(
            item: comic.listItem(favoriteDate: item.favoriteDate),
            description: comic.brief ?? "",
            tagGroups: groups,
            chapters: entries.map { ComicChapter(id: $0.chapter.uuid, title: $0.chapter.name, subtitle: $0.group) },
            related: [],
            updatedText: comic.datetimeUpdated
        )
    }

    func loadCopyMangaCategories() async throws -> [ComicCategoryItem] {
        try await copyManga.themes().map {
            ComicCategoryItem(title: $0.name, query: "theme:\($0.pathWord)", platform: .copyManga,
                              subtitle: "拷贝漫画", coverURLString: nil, groupTitle: "题材")
        }
    }
}

private extension CopyMangaComic {
    func listItem(favoriteDate: Date? = nil) -> ComicListItem {
        ComicListItem(
            id: pathWord, platform: .copyManga, title: name,
            subtitle: authors.joined(separator: "、"), coverURLString: cover ?? "",
            tags: themes, pageCount: nil, likesCount: nil, favoriteDate: favoriteDate
        )
    }
}
