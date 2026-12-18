import XCTest
@testable import PicaX

@MainActor
final class SourceAuthenticationTests: XCTestCase {
    private func makeService() -> ComicContentService {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [SourceAuthenticationProtocol.self]
        return ComicContentService(session: URLSession(configuration: configuration))
    }

    func testExHentaiRouteAndThumbnailsUseTheMatchingSession() async throws {
        let account = try PlatformCookieLoginParser.buildAccount(
            for: .eHentai,
            cookies: [
                StoredHTTPCookie(name: "ipb_member_id", value: "123", domain: ".e-hentai.org"),
                StoredHTTPCookie(name: "ipb_pass_hash", value: "shared", domain: ".e-hentai.org"),
                StoredHTTPCookie(name: "igneous", value: "private", domain: ".exhentai.org"),
                StoredHTTPCookie(name: "igneous", value: "wrong", domain: ".e-hentai.org")
            ],
            baseURLString: "https://exhentai.org", userAgent: "Browser"
        )
        let service = makeService()
        let results = await service.testEhentaiSites(account: account)
        XCTAssertEqual(results.compactMap(\.milliseconds).count, 2)

        let item = try XCTUnwrap(service.ehentaiGalleryItem(
            from: #"<a href="https://exhentai.org/g/1/abc/"><img data-src="//s.exhentai.org/t/1.jpg?a=b&amp;c=d"></a>"#,
            favoriteDate: nil
        ))
        XCTAssertEqual(item.coverURLString, "https://s.exhentai.org/t/1.jpg?a=b&c=d")
        let host = try XCTUnwrap(EhentaiImageHost(XCTUnwrap(URL(string: item.coverURLString))))
        let headers = host.headers(account: account)
        XCTAssertEqual(headers["Referer"], "https://exhentai.org/")
        XCTAssertTrue(headers["Cookie"]?.contains("igneous=private") == true)
        XCTAssertFalse(host.headers(account: nil)["Cookie"]?.contains("igneous") == true)
        XCTAssertNil(EhentaiImageHost(URL(string: "https://exhentai.org.example.org/")!))
        XCTAssertNil(EhentaiImageHost(URL(string: "http://exhentai.org/")!))
        let cdn = try XCTUnwrap(EhentaiImageHost(URL(string: "https://ehgt.org/t/1.jpg")!))
        XCTAssertNil(cdn.headers(account: account)["Cookie"])
    }

    func testHtMangaLoginAndCloudFavorites() async throws {
        let form = HtMangaSession.loginForm(username: "a+b", password: " &=%")
        XCTAssertEqual(String(decoding: form, as: UTF8.self), "normal=1&login_name=a%2Bb&login_pass=%20%26%3D%25")
        XCTAssertThrowsError(try HtMangaSession.checkLoginResponse(Data(#"{"ret":0,"html":"登录失败"}"#.utf8)))
        let service = makeService()
        let account = try await service.validateLogin(platform: .htManga, username: "sample", password: "a&b")
        let folders = try await service.loadHtMangaFavoriteFolders(account: account)
        XCTAssertEqual(folders.map(\.id), ["all", "7"])
        let page = try await service.loadHtMangaFavorites(account: account, folderID: folders.last?.id)
        XCTAssertEqual(page.items.map(\.id), ["42"])
        XCTAssertEqual(page.items.first?.title, "A & B")
        XCTAssertEqual(page.items.first?.coverURLString, "https://example.org/a.jpg")
        XCTAssertEqual(page.items.first?.pageCount, 25)
        let item = try XCTUnwrap(page.items.first)
        let targets = try await service.loadPlatformFavoriteFolders(item: item, account: account)
        XCTAssertEqual(targets.map(\.id), ["7"])
    }

    func testHtMangaDistinguishesExpiredSessionsFromEmptyFolders() throws {
        XCTAssertThrowsError(try HtMangaSession.accountHTML("<div>您沒有權限，需要登錄！</div>"))
        XCTAssertThrowsError(try HtMangaSession.accountHTML(#"<form action="/users-check_login.html"></form>"#))
        XCTAssertNoThrow(try HtMangaSession.accountHTML("<div>目前沒有收藏</div>"))
    }
}

private nonisolated final class SourceAuthenticationProtocol: URLProtocol, @unchecked Sendable {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        guard let url = request.url else { return }
        let cookie = request.value(forHTTPHeaderField: "Cookie") ?? ""
        var fields = [String: String]()
        let html: String
        switch url.path {
        case "/users-check_login.html":
            XCTAssertEqual(request.value(forHTTPHeaderField: "X-Requested-With"), "XMLHttpRequest")
            fields["Set-Cookie"] = "session=valid; Path=/; HttpOnly"
            html = #"{"html":"\u767b\u9304\u6210\u529f"}"#
        case "/users-users_fav.html":
            XCTAssertTrue(cookie.contains("session=valid"))
            html = "<a href='/users-users_fav-c-7.html'>分类</a>"
        case "/users-addfav-id-42.html":
            html = "<select><option value='7'>分类</option></select>"
        case "/users-users_fav-page-1-c-7.html":
            XCTAssertTrue(cookie.contains("session=valid"))
            html = """
            <div class='asTB'><div class='asTBcell thumb'><div><img data-src='//example.org/a.jpg'></div></div>
            <div class='box_cel u_listcon'><p class='l_title'><a href='/photos-index-aid-42.html'>A &amp; B</a></p>
            <p class='l_detla'>頁數：25</p></div></div>
            """
        default:
            XCTAssertTrue(["exhentai.org", "e-hentai.org"].contains(url.host))
            XCTAssertEqual(request.value(forHTTPHeaderField: "User-Agent"), "Browser")
            XCTAssertTrue(cookie.contains("ipb_pass_hash=shared"))
            XCTAssertEqual(cookie.contains("igneous="), url.host == "exhentai.org")
            html = "<html></html>"
        }
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: fields)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(html.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}
