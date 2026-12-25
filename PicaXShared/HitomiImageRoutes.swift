import Foundation

nonisolated struct HitomiImageRoutes: Sendable {
    static let domainKey = "settings.platformFeature.hitomi.dataDomain"

    let domain: String
    private let directory: String
    private let initial: Int
    private let exceptions: Set<Int>

    init?(script: String, domain: String) {
        func capture(_ pattern: String) -> String? {
            guard let regex = try? NSRegularExpression(pattern: pattern),
                  let match = regex.firstMatch(in: script, range: NSRange(script.startIndex..., in: script)),
                  let range = Range(match.range(at: 1), in: script) else { return nil }
            return String(script[range])
        }
        guard let directory = capture(#"\bb\s*:\s*['"](\d+)/"#),
              let initial = capture(#"\bvar\s+o\s*=\s*([01])"#).flatMap(Int.init) else { return nil }
        self.directory = directory
        self.initial = initial
        self.domain = domain
        let cases = try! NSRegularExpression(pattern: #"\bcase\s+(\d+)\s*:"#)
        exceptions = Set(cases.matches(in: script, range: NSRange(script.startIndex..., in: script)).compactMap {
            Range($0.range(at: 1), in: script).flatMap { Int(script[$0]) }
        })
    }

    // Both the server and the directory use the last hex digit followed by the previous two.
    private func route(_ hash: String) -> (bucket: Int, server: Int)? {
        guard hash.utf8.count == 64,
              let bucket = Int(hash.suffix(1) + hash.suffix(3).prefix(2), radix: 16) else { return nil }
        return (bucket, exceptions.contains(bucket) ? 1 - initial : initial)
    }

    func pageURL(hash: String) -> String? {
        guard let route = route(hash) else { return nil }
        return "https://w\(1 + route.server).\(domain)/\(directory)/\(route.bucket)/\(hash).webp"
    }

    func coverURL(in html: String) -> String? {
        guard let range = html.range(of: #"[a-f0-9]{64}(?=\.(?:webp|avif))"#, options: .regularExpression) else { return nil }
        let hash = String(html[range])
        guard let route = route(hash) else { return nil }
        let host = route.server == 0 ? "atn" : "btn"
        return "https://\(host).\(domain)/webpbigtn/\(hash.suffix(1))/\(hash.suffix(3).prefix(2))/\(hash).webp"
    }

    static func isImageURL(_ url: URL) -> Bool {
        guard let components = url.host?.lowercased().split(separator: ".", maxSplits: 1),
              components.count == 2, ["atn", "btn", "w1", "w2", "a1", "a2"].contains(components[0]) else { return false }
        let domain = String(components[1])
        return domain == "gold-usergeneratedcontent.net" ||
            domain == UserDefaults.standard.string(forKey: domainKey)?.lowercased()
    }
}
