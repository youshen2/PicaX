import Foundation

nonisolated struct HitomiSearch: Equatable, Sendable {
    let terms: [String]
    let language: String

    init(_ input: [String]) {
        var terms = input.map {
            $0.lowercased().trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "_", with: " ")
        }.filter { !$0.isEmpty }
        // Hitomi publishes language-specific tag indexes, often much smaller than either full index.
        if let index = terms.firstIndex(where: { $0.hasPrefix("language:") }),
           terms.contains(where: { $0.contains(":") && !$0.hasPrefix("language:") }) {
            language = String(terms.remove(at: index).dropFirst("language:".count))
        } else {
            language = "all"
        }
        self.terms = terms
    }

    func indexPath(for term: String) -> String? {
        let parts = term.split(separator: ":", maxSplits: 1)
        guard parts.count == 2 else { return nil }
        let namespace = String(parts[0])
        let value = String(parts[1])
        switch namespace {
        case "language": return "n/index-\(value).nozomi"
        case "male", "female": return "n/tag/\(term)-\(language).nozomi"
        default: return "n/\(namespace)/\(value)-\(language).nozomi"
        }
    }
}

// Keep large binary indexes and intersections off the main actor. Reuse the last result when paging.
actor HitomiSearchIndex {
    private var previous: (domain: String, search: HitomiSearch, ids: [Int])?

    func page(_ search: HitomiSearch, number: Int, size: Int, domain: String, service: ComicContentService) async throws -> [Int] {
        let start = max(0, (number - 1) * size)
        if number > 1, let previous, previous.domain == domain, previous.search == search {
            return Array(previous.ids.dropFirst(start).prefix(size))
        }
        let limit = search.terms.count == 1 ? start + size : nil
        var ids = [Int]()
        for (index, term) in search.terms.enumerated() {
            try Task.checkCancellation()
            let matches: [Int]
            if let path = search.indexPath(for: term) {
                matches = try await service.hitomiIDsFromNozomi(path: path, maxIDs: limit)
            } else {
                matches = try await service.hitomiSearchIDs(query: term)
            }
            if index == 0 {
                ids = matches
            } else {
                let allowed = Set(matches)
                ids.removeAll { !allowed.contains($0) }
            }
            if ids.count <= start { return [] }
        }
        if limit == nil { previous = (domain, search, ids) }
        return Array(ids.dropFirst(start).prefix(size))
    }

    func decode(_ data: Data) -> [Int] {
        data.withUnsafeBytes { bytes in
            (0..<(bytes.count / 4)).map { index in
                Int(UInt32(bigEndian: bytes.loadUnaligned(fromByteOffset: index * 4, as: UInt32.self)))
            }
        }
    }
}
