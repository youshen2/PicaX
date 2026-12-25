import XCTest
@testable import PicaX

final class HitomiImageRoutesTests: XCTestCase {
    func testReaderAndCoverShareRotatedBucketAndServer() throws {
        let routes = try XCTUnwrap(HitomiImageRoutes(
            script: "var o = 0; switch(g) {case 1992: o = 1; break;} b: '1234/'",
            domain: "example.com"
        ))
        let hash = String(repeating: "a", count: 61) + "c87"
        let html = #"<source data-srcset="//tn.example.com/avifbigtn/7/c8/\#(hash).avif 2x, other.avif 1x">"#
        XCTAssertEqual(routes.coverURL(in: html), "https://btn.example.com/webpbigtn/7/c8/\(hash).webp")
        XCTAssertEqual(routes.pageURL(hash: hash), "https://w2.example.com/1234/1992/\(hash).webp")
        let other = String(repeating: "0", count: 64)
        XCTAssertEqual(routes.pageURL(hash: other), "https://w1.example.com/1234/0/\(other).webp")
    }
}
