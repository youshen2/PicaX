import Foundation

nonisolated enum PlatformCookieLoginError: LocalizedError, Equatable, Sendable {
    case unsupportedPlatform(ComicPlatform)
    case emptyInput
    case noValidCookies
    case missingRequiredCookies(platform: ComicPlatform, names: [String])
    case invalidCredentials(String)

    var errorDescription: String? {
        switch self {
        case .unsupportedPlatform(let platform):
            "\(platform.title) 不支持 Cookie 登录。"
        case .emptyInput:
            "请输入或粘贴 Cookie 内容。"
        case .noValidCookies:
            "未能从输入内容中解析出有效的 Cookie，请确认格式为 name=value; name2=value2 或 JSON 数组。"
        case .missingRequiredCookies(let platform, let names):
            "\(platform.title) 缺少必需的 Cookie：\(names.joined(separator: "、"))。"
        case .invalidCredentials(let message):
            message
        }
    }
}

nonisolated struct ParsedCookieEntry: Equatable, Hashable, Sendable {
    var name: String
    var value: String
    var domain: String?
    var path: String?
    var expiresDate: Date?
    var isSecure: Bool?
}

/// Parses browser-exported cookies (Cookie header, multiline key=value, DevTools TSV, Netscape
/// cookies.txt, or JSON arrays) and builds normalized `StoredHTTPCookie` sets per comic platform.
nonisolated enum PlatformCookieLoginParser {
    private static let ignoredCookieAttributeNames: Set<String> = [
        "path", "domain", "expires", "max-age", "secure", "httponly",
        "samesite", "priority", "partitioned", "version"
    ]

    /// Parses raw user input in any common cookie export format into deduplicated cookie entries.
    static func parse(_ rawInput: String) -> [ParsedCookieEntry] {
        let trimmed = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        if let jsonEntries = parseJSONArray(trimmed), !jsonEntries.isEmpty {
            return deduplicated(jsonEntries)
        }

        if let netscapeEntries = parseTabSeparatedLines(trimmed), !netscapeEntries.isEmpty {
            return deduplicated(netscapeEntries)
        }

        let headerEntries = parseHeaderOrKeyValueLines(trimmed)
        return deduplicated(headerEntries)
    }

    /// Formats stored cookies into a compact `name=value; name2=value2` string suitable for
    /// displaying, editing, or copying.
    static func formatHeaderString(from cookies: [StoredHTTPCookie]) -> String {
        var uniqueByName = [String: String]()
        var orderedNames = [String]()
        for cookie in cookies where !cookie.name.isEmpty && !cookie.value.isEmpty {
            if uniqueByName[cookie.name] == nil {
                orderedNames.append(cookie.name)
            }
            uniqueByName[cookie.name] = cookie.value
        }
        return orderedNames.compactMap { name in
            uniqueByName[name].map { "\(name)=\($0)" }
        }.joined(separator: "; ")
    }

    /// Returns a masked representation of a cookie value for safe UI preview.
    static func maskedValue(_ value: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > 6 else {
            return String(repeating: "•", count: max(trimmed.count, 3))
        }
        return "\(trimmed.prefix(3))•••\(trimmed.suffix(3))"
    }

    /// Validates required cookies for a platform and expands parsed entries into properly scoped
    /// `StoredHTTPCookie` values.
    static func buildStoredCookies(
        from entries: [ParsedCookieEntry],
        for platform: ComicPlatform,
        baseURLString: String
    ) throws -> [StoredHTTPCookie] {
        guard platform.supportsCookieLogin else {
            throw PlatformCookieLoginError.unsupportedPlatform(platform)
        }
        let validEntries = deduplicated(entries)
        guard !validEntries.isEmpty else {
            throw PlatformCookieLoginError.noValidCookies
        }

        let names = Set(validEntries.map(\.name))
        let missing = missingRequiredCookieNames(for: platform, presentNames: names)
        if !missing.isEmpty {
            throw PlatformCookieLoginError.missingRequiredCookies(platform: platform, names: missing)
        }

        let defaultDomains = defaultCookieDomains(for: platform, baseURLString: baseURLString)
        var result = [StoredHTTPCookie]()
        var seenIDs = Set<String>()

        for entry in validEntries {
            let targetDomains: [String]
            if let explicitDomain = normalizedExplicitDomain(entry.domain, for: platform, defaultDomains: defaultDomains) {
                if platform == .eHentai {
                    targetDomains = Array(Set([explicitDomain] + defaultDomains)).sorted()
                } else {
                    targetDomains = [explicitDomain]
                }
            } else {
                targetDomains = defaultDomains
            }

            let path = entry.path?.trimmingCharacters(in: .whitespacesAndNewlines)
            let resolvedPath = (path?.isEmpty == false) ? path! : "/"
            let isSecure = entry.isSecure ?? true

            for domain in targetDomains {
                let stored = StoredHTTPCookie(
                    name: entry.name,
                    value: entry.value,
                    domain: domain,
                    path: resolvedPath,
                    expiresDate: entry.expiresDate,
                    isSecure: isSecure
                )
                if seenIDs.insert(stored.id).inserted {
                    result.append(stored)
                }
            }
        }

        guard !result.isEmpty else {
            throw PlatformCookieLoginError.noValidCookies
        }
        return result
    }

    /// Builds a `PlatformAccount` from validated cookies without performing network I/O.
    static func buildAccount(
        for platform: ComicPlatform,
        cookies: [StoredHTTPCookie],
        baseURLString: String,
        userAgent: String?,
        customUsername: String? = nil
    ) throws -> PlatformAccount {
        guard platform.supportsCookieLogin else {
            throw PlatformCookieLoginError.unsupportedPlatform(platform)
        }
        guard !cookies.isEmpty else {
            throw PlatformCookieLoginError.noValidCookies
        }

        let normalizedUA = PlatformWebUserAgent.normalized(userAgent)
        let trimmedCustomUsername = customUsername?.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedUsername: String
        let profileNickname: String?
        let token: String?
        let refreshToken: String?
        let tokenType: String?

        switch platform {
        case .eHentai:
            let memberID = cookies.first { $0.name == "ipb_member_id" }?.value
            resolvedUsername = (trimmedCustomUsername?.isEmpty == false ? trimmedCustomUsername : nil)
                ?? memberID
                ?? platform.title
            profileNickname = (trimmedCustomUsername?.isEmpty == false) ? trimmedCustomUsername : nil
            token = nil
            refreshToken = nil
            tokenType = nil
        case .nhentai:
            let accessToken = cookies.first { $0.name == "access_token" }?.value
            let refresh = cookies.first { $0.name == "refresh_token" }?.value
            resolvedUsername = (trimmedCustomUsername?.isEmpty == false ? trimmedCustomUsername : nil)
                ?? platform.title
            profileNickname = (trimmedCustomUsername?.isEmpty == false) ? trimmedCustomUsername : nil
            token = accessToken
            refreshToken = refresh
            tokenType = accessToken == nil ? nil : "User"
        case .htManga, .jmComic, .hitomi:
            let fallbackHost = URL(string: baseURLString)?.host
            resolvedUsername = (trimmedCustomUsername?.isEmpty == false ? trimmedCustomUsername : nil)
                ?? fallbackHost
                ?? platform.title
            profileNickname = (trimmedCustomUsername?.isEmpty == false) ? trimmedCustomUsername : nil
            token = nil
            refreshToken = nil
            tokenType = nil
        case .picacg, .local:
            throw PlatformCookieLoginError.unsupportedPlatform(platform)
        }

        return PlatformAccount(
            platform: platform,
            username: resolvedUsername,
            credential: PlatformCredential(
                token: token,
                refreshToken: refreshToken,
                tokenType: tokenType,
                password: nil,
                cookies: cookies,
                userAgent: normalizedUA,
                baseURL: baseURLString,
                source: .manual,
                profile: PlatformAccountProfile(
                    email: nil,
                    username: resolvedUsername,
                    nickname: profileNickname
                )
            )
        )
    }

    static func missingRequiredCookieNames(
        for platform: ComicPlatform,
        presentNames: Set<String>
    ) -> [String] {
        switch platform {
        case .eHentai:
            return ["ipb_member_id", "ipb_pass_hash"].filter { !presentNames.contains($0) }
        case .nhentai:
            if presentNames.contains("access_token") || presentNames.contains("sessionid") {
                return []
            }
            return ["access_token（或 sessionid）"]
        case .jmComic:
            return presentNames.contains("AVS") ? [] : ["AVS"]
        case .htManga, .hitomi:
            return []
        case .picacg, .local:
            return []
        }
    }

    static func highlightedCookieNames(for platform: ComicPlatform) -> [String] {
        switch platform {
        case .eHentai:
            ["ipb_member_id", "ipb_pass_hash", "igneous", "sk", "star"]
        case .nhentai:
            ["access_token", "refresh_token", "sessionid", "csrftoken", "cf_clearance"]
        case .jmComic:
            ["AVS"]
        case .htManga:
            ["PHPSESSID", "remember", "cf_clearance"]
        case .hitomi:
            ["cf_clearance"]
        case .picacg, .local:
            []
        }
    }

    static func defaultCookieDomains(
        for platform: ComicPlatform,
        baseURLString: String
    ) -> [String] {
        let host = URL(string: baseURLString)?.host?.lowercased()
        switch platform {
        case .eHentai:
            var domains = [".e-hentai.org", ".exhentai.org"]
            if let host, !host.contains("e-hentai.org"), !host.contains("exhentai.org") {
                domains.append(host)
            }
            return domains
        case .nhentai:
            if let host, !host.contains("nhentai.net") {
                return [".nhentai.net", host]
            }
            return [".nhentai.net"]
        case .htManga:
            if let host {
                let root = rootDotDomain(for: host)
                return root == host ? [host] : [host, root]
            }
            return [".wnacg.com"]
        case .jmComic:
            if let host {
                return [host]
            }
            return ["18comic.vip"]
        case .hitomi:
            if let host, !host.contains("hitomi.la") {
                return [".hitomi.la", host]
            }
            return [".hitomi.la"]
        case .picacg, .local:
            return host.map { [$0] } ?? []
        }
    }

    // MARK: - Private Parsing Helpers

    private static func parseJSONArray(_ text: String) -> [ParsedCookieEntry]? {
        guard text.hasPrefix("[") || text.hasPrefix("{"),
              let data = text.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) else {
            return nil
        }

        if let array = object as? [[String: Any]] {
            return array.compactMap(entry(fromJSONDictionary:))
        }

        if let dictionary = object as? [String: Any] {
            if let nested = dictionary["cookies"] as? [[String: Any]] {
                return nested.compactMap(entry(fromJSONDictionary:))
            }
            if let single = entry(fromJSONDictionary: dictionary) {
                return [single]
            }
            // Key-value JSON map: {"ipb_member_id": "123", "ipb_pass_hash": "abc"}
            var mapEntries = [ParsedCookieEntry]()
            for (rawKey, rawValue) in dictionary {
                let key = rawKey.trimmingCharacters(in: .whitespacesAndNewlines)
                let value: String
                if let str = rawValue as? String {
                    value = str.trimmingCharacters(in: .whitespacesAndNewlines)
                } else if let number = rawValue as? NSNumber {
                    value = number.stringValue
                } else {
                    continue
                }
                guard isValidCookieName(key), !value.isEmpty else { continue }
                mapEntries.append(ParsedCookieEntry(name: key, value: value))
            }
            return mapEntries.isEmpty ? nil : mapEntries
        }

        return nil
    }

    private static func entry(fromJSONDictionary dict: [String: Any]) -> ParsedCookieEntry? {
        guard let rawName = dict["name"] as? String else { return nil }
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        let value: String
        if let str = dict["value"] as? String {
            value = str.trimmingCharacters(in: .whitespacesAndNewlines)
        } else if let number = dict["value"] as? NSNumber {
            value = number.stringValue
        } else {
            return nil
        }
        guard isValidCookieName(name), !value.isEmpty else { return nil }

        let domain = (dict["domain"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let path = (dict["path"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let isSecure = dict["secure"] as? Bool ?? dict["isSecure"] as? Bool
        let expirationTimestamp = (dict["expirationDate"] as? Double)
            ?? (dict["expires"] as? Double)
            ?? (dict["expirationDate"] as? NSNumber)?.doubleValue
        let expiresDate: Date? = if let expirationTimestamp, expirationTimestamp > 0 {
            Date(timeIntervalSince1970: expirationTimestamp)
        } else {
            nil
        }

        return ParsedCookieEntry(
            name: name,
            value: value,
            domain: domain?.isEmpty == false ? domain : nil,
            path: path?.isEmpty == false ? path : nil,
            expiresDate: expiresDate,
            isSecure: isSecure
        )
    }

    private static func parseTabSeparatedLines(_ text: String) -> [ParsedCookieEntry]? {
        let lines = text.components(separatedBy: .newlines)
        guard lines.contains(where: { $0.contains("\t") }) else { return nil }

        var entries = [ParsedCookieEntry]()
        for rawLine in lines {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty, !line.hasPrefix("#") else { continue }
            let columns = rawLine.components(separatedBy: "\t").map {
                $0.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            if columns.count >= 7,
               let includeSubdomains = Bool(columns[1].lowercased()),
               let isSecure = Bool(columns[3].lowercased()) {
                // Netscape cookies.txt: domain, flag, path, secure, expiration, name, value
                _ = includeSubdomains
                let domain = columns[0]
                let path = columns[2]
                let expiration = Double(columns[4])
                let name = columns[5]
                let value = columns[6]
                guard isValidCookieName(name), !value.isEmpty else { continue }
                let expiresDate: Date? = if let expiration, expiration > 0 {
                    Date(timeIntervalSince1970: expiration)
                } else {
                    nil
                }
                entries.append(ParsedCookieEntry(
                    name: name,
                    value: value,
                    domain: domain.isEmpty ? nil : domain,
                    path: path.isEmpty ? nil : path,
                    expiresDate: expiresDate,
                    isSecure: isSecure
                ))
            } else if columns.count >= 2 {
                // Browser DevTools Application -> Cookies copy: name \t value [\t domain \t path ...]
                let name = columns[0]
                let value = columns[1]
                guard isValidCookieName(name), !value.isEmpty else { continue }
                let domain = columns.count >= 3 && !columns[2].isEmpty ? columns[2] : nil
                let path = columns.count >= 4 && columns[3].hasPrefix("/") ? columns[3] : nil
                entries.append(ParsedCookieEntry(
                    name: name,
                    value: value,
                    domain: domain,
                    path: path
                ))
            }
        }
        return entries.isEmpty ? nil : entries
    }

    private static func parseHeaderOrKeyValueLines(_ text: String) -> [ParsedCookieEntry] {
        var entries = [ParsedCookieEntry]()
        let lines = text.components(separatedBy: .newlines)

        for rawLine in lines {
            var line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty, !line.hasPrefix("#") else { continue }

            let lowercased = line.lowercased()
            if lowercased.hasPrefix("cookie:") {
                line = String(line.dropFirst("cookie:".count)).trimmingCharacters(in: .whitespacesAndNewlines)
            } else if lowercased.hasPrefix("set-cookie:") {
                line = String(line.dropFirst("set-cookie:".count)).trimmingCharacters(in: .whitespacesAndNewlines)
                if let firstSegment = line.split(separator: ";", maxSplits: 1).first {
                    line = String(firstSegment).trimmingCharacters(in: .whitespacesAndNewlines)
                }
            }

            let segments = line.split(separator: ";", omittingEmptySubsequences: true)
            for segment in segments {
                let pair = segment.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !pair.isEmpty else { continue }

                let nameAndValue: (String, String)?
                if let equalsIndex = pair.firstIndex(of: "=") {
                    let key = String(pair[..<equalsIndex]).trimmingCharacters(in: .whitespacesAndNewlines)
                    let value = String(pair[pair.index(after: equalsIndex)...]).trimmingCharacters(in: .whitespacesAndNewlines)
                    nameAndValue = (key, value)
                } else if segments.count == 1, let colonIndex = pair.firstIndex(of: ":") {
                    let key = String(pair[..<colonIndex]).trimmingCharacters(in: .whitespacesAndNewlines)
                    let value = String(pair[pair.index(after: colonIndex)...]).trimmingCharacters(in: .whitespacesAndNewlines)
                    nameAndValue = (key, value)
                } else {
                    nameAndValue = nil
                }

                guard let (rawKey, rawValue) = nameAndValue else { continue }
                let value = unquoted(rawValue)
                guard isValidCookieName(rawKey),
                      !ignoredCookieAttributeNames.contains(rawKey.lowercased()),
                      !value.isEmpty else {
                    continue
                }
                entries.append(ParsedCookieEntry(name: rawKey, value: value))
            }
        }
        return entries
    }

    private static func isValidCookieName(_ name: String) -> Bool {
        guard !name.isEmpty, name.count <= 128 else { return false }
        let disallowed = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ";=,"))
        return name.rangeOfCharacter(from: disallowed) == nil
    }

    private static func unquoted(_ value: String) -> String {
        if value.count >= 2, value.hasPrefix("\""), value.hasSuffix("\"") {
            return String(value.dropFirst().dropLast())
        }
        return value
    }

    private static func deduplicated(_ entries: [ParsedCookieEntry]) -> [ParsedCookieEntry] {
        var indexByName = [String: Int]()
        var result = [ParsedCookieEntry]()
        for entry in entries where isValidCookieName(entry.name) && !entry.value.isEmpty {
            if let existingIndex = indexByName[entry.name] {
                result[existingIndex] = entry
            } else {
                indexByName[entry.name] = result.count
                result.append(entry)
            }
        }
        return result
    }

    private static func normalizedExplicitDomain(
        _ domain: String?,
        for platform: ComicPlatform,
        defaultDomains: [String]
    ) -> String? {
        guard let domain = domain?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
              !domain.isEmpty else {
            return nil
        }
        let cleaned = domain.trimmingCharacters(in: CharacterSet(charactersIn: "."))
        let acceptedRoots = defaultDomains.map { $0.trimmingCharacters(in: CharacterSet(charactersIn: ".")).lowercased() }
        let matchesPlatform = acceptedRoots.contains { root in
            cleaned == root || cleaned.hasSuffix(".\(root)")
        }
        return matchesPlatform ? domain : nil
    }

    private static func rootDotDomain(for host: String) -> String {
        let parts = host.split(separator: ".")
        guard parts.count >= 2 else { return host }
        return ".\(parts.suffix(2).joined(separator: "."))"
    }
}
