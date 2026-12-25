import Foundation

nonisolated struct CopyMangaClient: Sendable {
    static let defaultAPI = "https://api.copy202602.com"
    static let apiSetting = "settings.platformFeature.copyManga.apiBaseURL"

    let baseURL: String
    let fetch: @Sendable (URLRequest) async throws -> (Data, URLResponse)

    init(baseURL: String? = nil, fetch: @escaping @Sendable (URLRequest) async throws -> (Data, URLResponse)) {
        let configured = baseURL ?? UserDefaults.standard.string(forKey: Self.apiSetting) ?? ""
        var address = configured.trimmingCharacters(in: .whitespacesAndNewlines)
        while address.hasSuffix("/") { address.removeLast() }
        if !address.isEmpty && !address.contains("://") { address = "https://" + address }
        self.baseURL = address.isEmpty ? Self.defaultAPI : address
        self.fetch = fetch
    }

    enum Listing: Sendable {
        case latest
        case popular
        case search(String)
        case theme(String)

        static func fromQuery(_ query: String) -> Listing {
            query.hasPrefix("theme:") ? .theme(String(query.dropFirst(6))) : .search(query)
        }
    }

    func comics(_ listing: Listing, page: Int) async throws -> [CopyMangaComic] {
        try await comicPage(listing, page: page).list
    }

    func comicPage(_ listing: Listing, page: Int) async throws -> CopyMangaPage<CopyMangaComic> {
        let limit = 30
        var query = ["limit": String(limit), "offset": String((max(page, 1) - 1) * limit)]
        let path: String
        switch listing {
        case .latest:
            path = "comics"
            query["ordering"] = "-datetime_updated"
        case .popular:
            path = "comics"
            query["ordering"] = "-popular"
        case .search(let keyword):
            path = "search/comic"
            query["q"] = keyword
            query["q_type"] = ""
        case .theme(let theme):
            path = "comics"
            query["theme"] = theme
            query["ordering"] = "-datetime_updated"
        }
        return try await get(path, query: query)
    }

    func themes() async throws -> [CopyMangaTag] {
        let result: [String: [CopyMangaTag]] = try await get("h5/filter/comic/tags")
        return result["theme"] ?? []
    }

    func detail(id: String) async throws -> (CopyMangaComic, [CopyMangaChapterEntry]) {
        let slug = try pathComponent(id)
        let result: CopyMangaDetail = try await get("comic2/\(slug)", query: ["platform": "1"])
        let groups = result.groups.values.sorted {
            if $0.pathWord == "default" || $1.pathWord == "default" { return $1.pathWord != "default" }
            return $0.pathWord < $1.pathWord
        }
        var chapters = [CopyMangaChapterEntry]()
        var seen = Set<String>()
        for group in groups {
            let path = "comic/\(slug)/group/\(try pathComponent(group.pathWord))/chapters"
            var offset = 0
            while true {
                let page: CopyMangaPage<CopyMangaChapter> = try await get(path, query: ["limit": "100", "offset": String(offset)])
                guard page.offset == offset, !page.list.isEmpty else { break }
                for chapter in page.list where seen.insert(chapter.uuid).inserted {
                    chapters.append(CopyMangaChapterEntry(chapter: chapter, group: groups.count > 1 ? group.name : nil))
                }
                offset += page.list.count
                if offset >= page.total { break }
            }
        }
        return (result.comic, chapters)
    }

    func images(id: String, chapterID: String) async throws -> [String] {
        let path = "comic/\(try pathComponent(id))/chapter/\(try pathComponent(chapterID))"
        let result: CopyMangaReader = try await get(path, query: ["platform": "1"])
        guard result.isLock != true, result.isBanned != true,
              let pages = result.chapter?.contents, !pages.isEmpty else {
            throw CopyMangaError("拷贝漫画未提供此章节的公开阅读图片。")
        }
        return try pages.map { page in
            guard let url = URL(string: page.url), url.scheme == "https", url.host != nil else {
                throw CopyMangaError("拷贝漫画返回了无效的图片地址。")
            }
            return page.url
        }
    }

    private func pathComponent(_ value: String) throws -> String {
        guard !value.isEmpty, value != ".", value != "..",
              let encoded = value.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "-._~"))) else {
            throw CopyMangaError("拷贝漫画的作品或章节标识无效。")
        }
        return encoded
    }

    private func get<T: Decodable>(_ path: String, query: [String: String] = [:]) async throws -> T {
        guard var parts = URLComponents(string: "\(baseURL)/api/v3/\(path)"), parts.host != nil else {
            throw CopyMangaError("请检查拷贝漫画 API 地址。")
        }
        if !query.isEmpty {
            parts.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) }
            parts.percentEncodedQuery = parts.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        }
        guard let url = parts.url else { throw CopyMangaError("拷贝漫画请求地址无效。") }
        var request = URLRequest(url: url)
        request.httpShouldHandleCookies = false
        request.allHTTPHeaderFields = ["Accept": "application/json", "platform": "1", "version": "3.1.1"]
        let (data, response) = try await fetch(request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw CopyMangaError("拷贝漫画 HTTP \(http.statusCode)")
        }
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let envelope = try decoder.decode(CopyMangaResponse<T>.self, from: data)
        guard envelope.code == 200, let result = envelope.results else {
            throw CopyMangaError(envelope.message ?? "拷贝漫画请求失败。")
        }
        return result
    }
}

nonisolated struct CopyMangaError: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}
