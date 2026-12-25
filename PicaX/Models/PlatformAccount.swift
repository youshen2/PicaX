import Foundation
import SwiftUI

enum ComicPlatform: String, CaseIterable, Codable, Identifiable, Sendable {
    case picacg
    case jmComic
    case nhentai
    case eHentai
    case hitomi
    case htManga
    case copyManga
    case local

    nonisolated static var onlinePlatforms: [ComicPlatform] { allCases.filter { $0 != .local } }

    nonisolated var id: String { rawValue }

    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let rawValue = try container.decode(String.self)
        guard let platform = ComicPlatform(rawValue: rawValue) else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Invalid comic platform: \(rawValue)"
            )
        }
        self = platform
    }

    nonisolated func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }

    nonisolated var title: String {
        switch self {
        case .picacg:
            "PicACG"
        case .jmComic:
            "JMComic"
        case .nhentai:
            "NHentai"
        case .eHentai:
            "E-Hentai"
        case .hitomi:
            "Hitomi"
        case .local:
            "本地导入"
        case .copyManga:
            "拷贝漫画"
        case .htManga:
            "绅士漫画"
        }
    }

    var subtitle: String {
        switch self {
        case .picacg:
            "哔咔漫画账号"
        case .jmComic:
            "禁漫天堂账号"
        case .nhentai:
            "NHentai 网站账号"
        case .eHentai:
            "E-Hentai 网页登录"
        case .hitomi:
            "Hitomi 浏览状态"
        case .local:
            "设备中的漫画文件"
        case .copyManga:
            "公开漫画与章节"
        case .htManga:
            "绅士漫画账号"
        }
    }

    var loginHint: String {
        switch self {
        case .eHentai:
            "用户名 / 网页登录信息"
        case .hitomi:
            "用户名 / 浏览状态"
        default:
            "用户名"
        }
    }

    nonisolated var supportsCookieLogin: Bool {
        switch self {
        case .eHentai, .nhentai, .htManga, .jmComic, .hitomi:
            true
        case .picacg, .copyManga, .local:
            false
        }
    }

    nonisolated var supportsOnlineCookieVerification: Bool {
        switch self {
        case .eHentai, .nhentai, .htManga, .jmComic:
            true
        case .hitomi, .picacg, .copyManga, .local:
            false
        }
    }

    var loginWebsite: String? {
        switch self {
        case .picacg, .jmComic, .hitomi, .copyManga, .local:
            nil
        case .nhentai:
            "\(PlatformFeatureSettings.frontendBaseURL(for: .nhentai))/login/?next=/"
        case .eHentai:
            "https://forums.e-hentai.org/index.php?act=Login&CODE=00"
        case .htManga:
            "\(PlatformFeatureSettings.frontendBaseURL(for: .htManga))/users-login.html"
        }
    }

    var systemImage: String {
        switch self {
        case .picacg:
            "p.circle"
        case .jmComic:
            "j.circle"
        case .nhentai:
            "n.circle"
        case .eHentai:
            "e.circle"
        case .hitomi:
            "h.circle"
        case .local:
            "folder.circle"
        case .copyManga:
            "c.circle"
        case .htManga:
            "book.circle"
        }
    }

    var accentColor: Color {
        switch self {
        case .picacg:
            .pink
        case .jmComic:
            .orange
        case .nhentai:
            .red
        case .eHentai:
            .purple
        case .hitomi:
            .blue
        case .local:
            .indigo
        case .copyManga:
            .indigo
        case .htManga:
            .teal
        }
    }
}

enum PlatformWebUserAgent {
    nonisolated static let defaultBrowser = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/138.0.0.0 Safari/537.36"

    nonisolated static func normalized(_ userAgent: String?) -> String {
        let trimmed = userAgent?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? defaultBrowser : trimmed
    }
}

nonisolated struct PlatformAccount: Codable, Equatable, Identifiable, Sendable {
    var platform: ComicPlatform
    var username: String
    var credential: PlatformCredential
    var loggedInAt: Date

    var id: ComicPlatform { platform }

    var displayName: String {
        credential.profile?.displayName ?? (username.isEmpty ? platform.title : username)
    }

    var hasReusableCredential: Bool {
        !credential.isEmpty
    }

    init(platform: ComicPlatform, username: String, credential: PlatformCredential, loggedInAt: Date = Date()) {
        self.platform = platform
        self.username = username
        self.credential = credential
        self.loggedInAt = loggedInAt
    }

    private enum CodingKeys: String, CodingKey {
        case platform
        case username
        case credential
        case loggedInAt
        case password
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        platform = try container.decode(ComicPlatform.self, forKey: .platform)
        username = try container.decode(String.self, forKey: .username)
        loggedInAt = try container.decode(Date.self, forKey: .loggedInAt)
        var decodedCredential = try container.decodeIfPresent(PlatformCredential.self, forKey: .credential) ?? .empty
        if decodedCredential.password?.isEmpty ?? true,
           let legacyPassword = try container.decodeIfPresent(String.self, forKey: .password),
           !legacyPassword.isEmpty {
            decodedCredential.password = legacyPassword
        }
        credential = decodedCredential
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(platform, forKey: .platform)
        try container.encode(username, forKey: .username)
        try container.encode(credential, forKey: .credential)
        try container.encode(loggedInAt, forKey: .loggedInAt)
    }
}

nonisolated struct PlatformCredential: Codable, Equatable, Sendable {
    var token: String?
    var refreshToken: String?
    var tokenType: String?
    var password: String?
    var cookies: [StoredHTTPCookie]
    var userAgent: String?
    var baseURL: String?
    var source: PlatformCredentialSource
    var profile: PlatformAccountProfile?

    static let empty = PlatformCredential(
        token: nil,
        refreshToken: nil,
        tokenType: nil,
        password: nil,
        cookies: [],
        userAgent: nil,
        baseURL: nil,
        source: .manual,
        profile: nil
    )

    var isEmpty: Bool {
        (token?.isEmpty ?? true) && (refreshToken?.isEmpty ?? true) && (password?.isEmpty ?? true) && cookies.isEmpty
    }

    var summaryText: String {
        isEmpty ? "未保存" : "已保存"
    }

    var hasSensitiveData: Bool {
        !(token?.isEmpty ?? true) ||
            !(refreshToken?.isEmpty ?? true) ||
            !(password?.isEmpty ?? true) ||
            !cookies.isEmpty
    }

    var secrets: PlatformCredentialSecrets {
        PlatformCredentialSecrets(
            token: token,
            refreshToken: refreshToken,
            tokenType: tokenType,
            password: password,
            cookies: cookies
        )
    }

    func removingSecrets() -> PlatformCredential {
        var copy = self
        copy.token = nil
        copy.refreshToken = nil
        copy.tokenType = nil
        copy.password = nil
        copy.cookies = []
        return copy
    }

    func applying(_ secrets: PlatformCredentialSecrets) -> PlatformCredential {
        var copy = self
        copy.token = secrets.token
        copy.refreshToken = secrets.refreshToken
        copy.tokenType = secrets.tokenType
        copy.password = secrets.password
        copy.cookies = secrets.cookies
        return copy
    }

    func cookieStorage() -> HTTPCookieStorage {
        let storage = HTTPCookieStorage.makeEphemeral()
        for cookie in cookies.compactMap(\.httpCookie) {
            storage.setCookie(cookie)
        }
        return storage
    }
}

nonisolated struct PlatformCredentialSecrets: Codable, Equatable, Sendable {
    var token: String?
    var refreshToken: String?
    var tokenType: String?
    var password: String?
    var cookies: [StoredHTTPCookie]
}

nonisolated enum PlatformCredentialSource: String, Codable, Equatable, Sendable {
    case api
    case web
    case manual

    var title: String {
        switch self {
        case .api:
            "账号密码登录"
        case .web:
            "网页登录"
        case .manual:
            "Cookie 登录"
        }
    }
}

nonisolated struct PlatformAccountProfile: Codable, Equatable, Sendable {
    var email: String?
    var username: String?
    var nickname: String?

    var displayName: String? {
        nickname.nonEmptyValue ?? username.nonEmptyValue ?? email.nonEmptyValue
    }
}

nonisolated struct StoredHTTPCookie: Codable, Equatable, Identifiable, Sendable {
    var name: String
    var value: String
    var domain: String
    var path: String
    var expiresDate: Date?
    var isSecure: Bool

    var id: String {
        "\(domain)|\(path)|\(name)"
    }

    nonisolated init(name: String, value: String, domain: String, path: String = "/", expiresDate: Date? = nil, isSecure: Bool = false) {
        self.name = name
        self.value = value
        self.domain = domain
        self.path = path.isEmpty ? "/" : path
        self.expiresDate = expiresDate
        self.isSecure = isSecure
    }

    nonisolated init(cookie: HTTPCookie) {
        self.init(
            name: cookie.name,
            value: cookie.value,
            domain: cookie.domain,
            path: cookie.path,
            expiresDate: cookie.expiresDate,
            isSecure: cookie.isSecure
        )
    }

    var httpCookie: HTTPCookie? {
        var properties: [HTTPCookiePropertyKey: Any] = [
            .name: name,
            .value: value,
            .domain: domain,
            .path: path,
            .version: "0"
        ]
        if let expiresDate {
            properties[.expires] = expiresDate
        }
        if isSecure {
            properties[.secure] = "TRUE"
        }
        return HTTPCookie(properties: properties)
    }
}

private extension Optional where Wrapped == String {
    nonisolated var nonEmptyValue: String? {
        guard let value = self?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else {
            return nil
        }
        return value
    }
}
