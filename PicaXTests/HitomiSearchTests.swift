import XCTest
@testable import PicaX

final class HitomiSearchTests: XCTestCase {
    func testIntersectionIncludesOlderMatchesBeforePaging() async throws {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [HitomiIndexProtocol.self]
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }
        let service = ComicContentService(session: session)
        let search = HitomiSearch(["tag:one", "artist:two"])
        let page = try await service.hitomiSearchIndex.page(search, number: 2, size: 2, domain: "example.org", service: service)
        XCTAssertEqual(page, [2, 1])
    }
}

private nonisolated final class HitomiIndexProtocol: URLProtocol, @unchecked Sendable {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        let url = request.url!
        XCTAssertNil(request.value(forHTTPHeaderField: "Range"))
        let ids = url.path.contains("/tag/") ? Array((1...126).reversed()) : Array(1...4)
        let data = ids.map { UInt32($0).bigEndian }.withUnsafeBytes { Data($0) }
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }
}
