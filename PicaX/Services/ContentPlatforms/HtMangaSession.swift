import Foundation

extension ComicContentService {
    func htMangaLogin(username: String, password: String, baseURL: String, cookies: HTTPCookieStorage) async throws {
        guard let url = URL(string: "\(baseURL)/users-check_login.html") else {
            throw ComicContentError.invalidURL("htmanga login")
        }
        var headers = webHeaders(referer: baseURL + "/users-login.html")
        headers["Content-Type"] = "application/x-www-form-urlencoded; charset=UTF-8"
        headers["X-Requested-With"] = "XMLHttpRequest"
        headers["Origin"] = baseURL
        let data = try await requestData(
            url: url, method: "POST", headers: headers,
            body: HtMangaSession.loginForm(username: username, password: password), cookies: cookies
        )
        try HtMangaSession.checkLoginResponse(data)
    }

    func htMangaAccountPage(_ path: String, account: PlatformAccount) async throws -> String {
        let base = htMangaBaseURL
        guard let url = URL(string: base + path) else { throw ComicContentError.invalidURL(path) }
        let html = try await requestString(
            url: url, headers: webHeaders(referer: base, userAgent: account.credential.userAgent),
            cookies: htMangaCookieStorage(account: account)
        )
        return try HtMangaSession.accountHTML(html)
    }

    func htMangaCookieStorage(account: PlatformAccount) throws -> HTTPCookieStorage {
        guard !account.credential.cookies.isEmpty else {
            throw ComicContentError.loginRequired("绅士漫画登录状态无效，请重新登录。")
        }
        return account.credential.cookieStorage()
    }
}

nonisolated enum HtMangaSession {
    static func loginForm(username: String, password: String) -> Data {
        func encode(_ value: String) -> String {
            value.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
        }
        return Data("normal=1&login_name=\(encode(username))&login_pass=\(encode(password))".utf8)
    }

    static func checkLoginResponse(_ data: Data) throws {
        let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        let message = json?["html"] as? String ?? String(decoding: data, as: UTF8.self)
        let success: Bool
        if let result = json?["ret"] as? NSNumber {
            success = result.boolValue
        } else if let result = json?["ret"] as? String {
            success = result == "1" || result == "true"
        } else {
            success = message.contains("登錄成功") || message.contains("登录成功")
        }
        guard success else {
            let reason = (json?["html"] as? String)?.htmlDecoded.nilIfEmpty
            throw ComicContentError.loginRequired(reason ?? "绅士漫画登录失败，请检查账号密码或使用网页登录。")
        }
    }

    static func accountHTML(_ response: String) throws -> String {
        var html = response
        if response.first(where: { !$0.isWhitespace }) == "{" {
            let json = try JSONSerialization.jsonObject(with: Data(response.utf8)) as? [String: Any]
            html = json?["html"] as? String ?? ""
        }
        guard !html.isEmpty else {
            throw ComicContentError.invalidResponse("绅士漫画没有返回收藏页面。")
        }
        guard !html.contains("users-check_login.html"), !html.contains("login_name"),
              !html.contains("需要登錄"), !html.contains("需要登录"),
              !html.contains("請先登錄"), !html.contains("请先登录") else {
            throw ComicContentError.loginRequired("绅士漫画登录已失效，请重新登录后查看收藏。")
        }
        return html
    }
}
