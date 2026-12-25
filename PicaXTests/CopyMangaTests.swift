import XCTest
@testable import PicaX

@MainActor
final class CopyMangaTests: XCTestCase {
    func testPublicSearchThroughChapterImages() async throws {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [CopyMangaURLProtocol.self]
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }
        let service = ComicContentService(session: session)
        let themes = try await service.loadCategories(platform: .copyManga, account: nil)
        let theme = try XCTUnwrap(themes.first)
        let filtered = try await service.searchComics(
            platform: .copyManga, query: ComicSearchClause(terms: [theme.query]), account: nil
        )
        XCTAssertEqual(filtered.items.first?.id, "sample")
        let combined = try await service.searchComics(
            platform: .copyManga, query: ComicSearchClause(terms: ["作者", theme.query, "示例"]), account: nil
        )
        XCTAssertEqual(combined.items.first?.id, "sample")
        XCTAssertFalse(combined.hasMore)
        let page = try await service.searchComics(
            platform: .copyManga, query: ComicSearchClause(terms: ["A+B & 海"]), account: nil, page: 2
        )
        let item = try XCTUnwrap(page.items.first)
        XCTAssertEqual(item.readingHistoryID, "copyManga-sample")
        XCTAssertEqual(item.subtitle, "作者")
        let detail = try await service.loadDetail(item: item, account: nil)
        XCTAssertEqual(detail.chapters.map(\.id), ["one", "two", "extra"])
        XCTAssertEqual(detail.chapters.last?.subtitle, "番外")
        let images = try await service.loadChapterImages(item: item, chapter: XCTUnwrap(detail.chapters.first), account: nil)
        XCTAssertEqual(images.map(\.urlString), ["https://example.org/b.jpg", "https://example.org/a.jpg"])
        XCTAssertFalse(service.supportsPlatformFavorite(platform: item.platform))
        XCTAssertEqual(WatchComicPlatform(rawValue: item.platform.id), .copyManga)
    }

    func testLockedChapterDoesNotExposeImages() async throws {
        let client = CopyMangaClient(baseURL: "https://example.org") { request in
            let data = Data(#"{"code":200,"results":{"is_lock":true,"chapter":{"contents":[{"url":"https://example.org/preview.jpg"}]}}}"#.utf8)
            return (data, HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!)
        }
        do {
            _ = try await client.images(id: "sample", chapterID: "locked")
            XCTFail("Expected the public reader to reject a locked chapter")
        } catch is CopyMangaError {}
    }
}

private nonisolated final class CopyMangaURLProtocol: URLProtocol, @unchecked Sendable {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        guard let url = request.url else { return }
        let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let offset = query.first { $0.name == "offset" }?.value
        let comic = #"{"path_word":"sample","name":"示例","author":[{"name":"作者","path_word":"author"}]}"#
        let result: String
        switch url.path {
        case "/api/v3/h5/filter/comic/tags":
            result = #"{"theme":[{"name":"冒险","path_word":"maoxian"}]}"#
        case "/api/v3/comics":
            XCTAssertEqual(query.first { $0.name == "theme" }?.value, "maoxian")
            result = #"{"offset":0,"total":1,"list":[\#(comic)]}"#
        case "/api/v3/search/comic":
            XCTAssertEqual(offset, "30")
            XCTAssertEqual(query.first { $0.name == "q" }?.value, "A+B & 海")
            XCTAssertTrue(url.absoluteString.contains("%2B"))
            result = #"{"offset":30,"total":31,"list":[\#(comic)]}"#
        case "/api/v3/comic2/sample":
            result = #"{"comic":\#(comic),"groups":{"side":{"path_word":"side","name":"番外"},"default":{"path_word":"default","name":"正篇"}}}"#
        case "/api/v3/comic/sample/group/default/chapters":
            result = offset == "0"
                ? #"{"offset":0,"total":2,"list":[{"uuid":"one","name":"第一话"}]}"#
                : #"{"offset":1,"total":2,"list":[{"uuid":"two","name":"第二话"}]}"#
        case "/api/v3/comic/sample/group/side/chapters":
            result = #"{"offset":0,"total":2,"list":[{"uuid":"two","name":"第二话"},{"uuid":"extra","name":"特别篇"}]}"#
        case "/api/v3/comic/sample/chapter/one":
            result = #"{"chapter":{"contents":[{"url":"https://example.org/b.jpg"},{"url":"https://example.org/a.jpg"}]}}"#
        default:
            XCTFail("Unexpected path \(url.path)")
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(#"{"code":200,"results":\#(result)}"#.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}
