import XCTest
@testable import PicaX

final class PlatformCookieLoginTests: XCTestCase {
    func testParsesCookieHeaderWithPrefixAndValuesContainingEquals() {
        let input = "Cookie: ipb_member_id=123456; ipb_pass_hash=abc123def456; igneous=xyz==; sk=secret99"
        let parsed = PlatformCookieLoginParser.parse(input)

        XCTAssertEqual(parsed.map(\.name), ["ipb_member_id", "ipb_pass_hash", "igneous", "sk"])
        XCTAssertEqual(parsed.first { $0.name == "ipb_member_id" }?.value, "123456")
        XCTAssertEqual(parsed.first { $0.name == "igneous" }?.value, "xyz==")
    }

    func testParsesSetCookieAndMultilineKeyValuesIgnoringAttributes() {
        let input = """
        Set-Cookie: ipb_member_id=98765; Path=/; Domain=.e-hentai.org; Secure; HttpOnly
        ipb_pass_hash: deadbeef01234567
        igneous=hello123
        """
        let parsed = PlatformCookieLoginParser.parse(input)

        XCTAssertEqual(parsed.map(\.name), ["ipb_member_id", "ipb_pass_hash", "igneous"])
        XCTAssertEqual(parsed.first { $0.name == "ipb_pass_hash" }?.value, "deadbeef01234567")
    }

    func testParsesJSONArrayCookieExport() {
        let json = """
        [
          {
            "name": "ipb_member_id",
            "value": "424242",
            "domain": ".exhentai.org",
            "path": "/",
            "secure": true,
            "expirationDate": 1893456000
          },
          {
            "name": "ipb_pass_hash",
            "value": "0123456789abcdef",
            "domain": ".exhentai.org",
            "path": "/",
            "secure": true
          },
          {
            "name": "igneous",
            "value": "fedcba987654",
            "domain": ".exhentai.org",
            "path": "/",
            "secure": true
          }
        ]
        """
        let parsed = PlatformCookieLoginParser.parse(json)

        XCTAssertEqual(parsed.count, 3)
        XCTAssertEqual(parsed.first { $0.name == "ipb_member_id" }?.domain, ".exhentai.org")
        XCTAssertEqual(parsed.first { $0.name == "igneous" }?.value, "fedcba987654")
    }

    func testParsesNetscapeAndDevToolsTabSeparatedCookies() {
        let netscape = """
        # Netscape HTTP Cookie File
        .e-hentai.org\tTRUE\t/\tTRUE\t1893456000\tipb_member_id\t777888
        .e-hentai.org\tTRUE\t/\tTRUE\t1893456000\tipb_pass_hash\taabbccddeeff
        """
        let parsedNetscape = PlatformCookieLoginParser.parse(netscape)
        XCTAssertEqual(parsedNetscape.map(\.name), ["ipb_member_id", "ipb_pass_hash"])
        XCTAssertEqual(parsedNetscape.first { $0.name == "ipb_member_id" }?.value, "777888")

        let devTools = "AVS\tsession_token_value\t18comic.vip\t/"
        let parsedDevTools = PlatformCookieLoginParser.parse(devTools)
        XCTAssertEqual(parsedDevTools.count, 1)
        XCTAssertEqual(parsedDevTools.first?.name, "AVS")
        XCTAssertEqual(parsedDevTools.first?.value, "session_token_value")
    }

    func testBuildsEhentaiAccountAcrossBothEhentaiAndExhentaiDomains() throws {
        let entries = PlatformCookieLoginParser.parse("ipb_member_id=12345; ipb_pass_hash=abcdef; igneous=ex123")
        let cookies = try PlatformCookieLoginParser.buildStoredCookies(
            from: entries,
            for: .eHentai,
            baseURLString: "https://exhentai.org"
        )
        let domains = Set(cookies.map(\.domain))
        XCTAssertTrue(domains.contains(".e-hentai.org"))
        XCTAssertTrue(domains.contains(".exhentai.org"))

        let account = try PlatformCookieLoginParser.buildAccount(
            for: .eHentai,
            cookies: cookies,
            baseURLString: "https://exhentai.org",
            userAgent: nil
        )
        XCTAssertEqual(account.username, "12345")
        XCTAssertEqual(account.credential.source, .manual)
        XCTAssertTrue(account.hasReusableCredential)
    }

    func testEhentaiRejectsMissingRequiredCookies() {
        let entries = PlatformCookieLoginParser.parse("ipb_member_id=12345; igneous=onlyigneous")
        XCTAssertThrowsError(
            try PlatformCookieLoginParser.buildStoredCookies(
                from: entries,
                for: .eHentai,
                baseURLString: "https://e-hentai.org"
            )
        ) { error in
            XCTAssertEqual(
                error as? PlatformCookieLoginError,
                .missingRequiredCookies(platform: .eHentai, names: ["ipb_pass_hash"])
            )
        }
    }

    func testNhentaiExtractsAccessAndRefreshTokensFromCookies() throws {
        let entries = PlatformCookieLoginParser.parse("access_token=tok_abc; refresh_token=ref_xyz; cf_clearance=cf_1")
        let cookies = try PlatformCookieLoginParser.buildStoredCookies(
            from: entries,
            for: .nhentai,
            baseURLString: "https://nhentai.net"
        )
        let account = try PlatformCookieLoginParser.buildAccount(
            for: .nhentai,
            cookies: cookies,
            baseURLString: "https://nhentai.net",
            userAgent: "CustomAgent/1.0",
            customUsername: "MyNH"
        )

        XCTAssertEqual(account.credential.token, "tok_abc")
        XCTAssertEqual(account.credential.refreshToken, "ref_xyz")
        XCTAssertEqual(account.credential.tokenType, "User")
        XCTAssertEqual(account.credential.userAgent, "CustomAgent/1.0")
        XCTAssertEqual(account.displayName, "MyNH")
    }

    func testJmComicRequiresAVSCookieAndPicacgIsRejected() {
        let invalidJm = PlatformCookieLoginParser.parse("other=123")
        XCTAssertThrowsError(
            try PlatformCookieLoginParser.buildStoredCookies(
                from: invalidJm,
                for: .jmComic,
                baseURLString: "https://18comic.vip"
            )
        ) { error in
            XCTAssertEqual(
                error as? PlatformCookieLoginError,
                .missingRequiredCookies(platform: .jmComic, names: ["AVS"])
            )
        }

        let picacgEntries = PlatformCookieLoginParser.parse("token=abc")
        XCTAssertThrowsError(
            try PlatformCookieLoginParser.buildStoredCookies(
                from: picacgEntries,
                for: .picacg,
                baseURLString: "https://picaapi.picacomic.com"
            )
        ) { error in
            XCTAssertEqual(
                error as? PlatformCookieLoginError,
                .unsupportedPlatform(.picacg)
            )
        }
    }

    func testFormatHeaderAndMaskValue() {
        let cookies = [
            StoredHTTPCookie(name: "ipb_member_id", value: "12345", domain: ".e-hentai.org"),
            StoredHTTPCookie(name: "ipb_member_id", value: "12345", domain: ".exhentai.org"),
            StoredHTTPCookie(name: "ipb_pass_hash", value: "abcdef123456", domain: ".e-hentai.org")
        ]
        XCTAssertEqual(
            PlatformCookieLoginParser.formatHeaderString(from: cookies),
            "ipb_member_id=12345; ipb_pass_hash=abcdef123456"
        )
        XCTAssertEqual(PlatformCookieLoginParser.maskedValue("abcdef123456"), "abc•••456")
        XCTAssertEqual(PlatformCookieLoginParser.maskedValue("12345"), "•••••")
    }

    @MainActor
    func testSettingsRouteMatchesCookieKeywords() {
        XCTAssertTrue(SettingsRoute.platformAccounts.matches("Cookies"))
        XCTAssertTrue(SettingsRoute.platformAccounts.matches("ExHentai"))
        XCTAssertTrue(SettingsRoute.platformAccounts.matches("igneous"))
    }
}
