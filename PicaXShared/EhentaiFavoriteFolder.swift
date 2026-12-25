#if canImport(SwiftSoup)
import Foundation
import SwiftSoup

nonisolated struct EhentaiFavoriteFolder: Equatable, Sendable {
    let id: String
    let name: String
    let count: String

    var subtitle: String {
        count.isEmpty ? "E-Hentai 收藏夹" : "\(count) 部漫画"
    }

    static func parse(_ html: String) throws -> [Self] {
        let document = try SwiftSoup.parse(html)
        var folders = [Int: Self]()
        // The ten color slots precede the "All" row. Keep each original slot even if a name is blank.
        for (slot, row) in try document.select(".fp").prefix(10).enumerated() {
            let fields = row.children()
            guard fields.count >= 3 else { continue }
            let target = try row.attr("onclick") + row.attr("href")
            if target.contains("favcat=all") { continue }
            let id = target.range(of: #"(?<=favcat=)[0-9]\b"#, options: .regularExpression)
                .flatMap { Int(target[$0]) } ?? slot
            let name = try fields[2].text()
            guard !name.isEmpty else { continue }
            folders[id] = Self(id: String(id), name: name, count: try fields[0].text())
        }
        if folders.count < 10 {
            for option in try document.select("select[name=favcat] option[value]") {
                guard let id = Int(try option.val()), (0...9).contains(id), folders[id] == nil else { continue }
                let name = try option.text()
                if !name.isEmpty { folders[id] = Self(id: String(id), name: name, count: "") }
            }
        }
        return (0...9).compactMap { folders[$0] }
    }
}
#endif
