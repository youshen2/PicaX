import Foundation

nonisolated enum MacOSSettingsKey {
    static let opensReaderInStandaloneWindow = "settings.macos.opensReaderInStandaloneWindow"
    static let readerWindowFloatingByDefault = "settings.macos.readerWindowFloatingByDefault"
    static let dockBadgeMode = "settings.macos.dockBadgeMode"
    static let supportsWindowDragDrop = "settings.macos.supportsWindowDragDrop"
    static let showsLibrarySectionInSidebar = "settings.macos.showsLibrarySectionInSidebar"
    static let scrollWheelZoomEnabled = "settings.macos.scrollWheelZoomEnabled"
}

nonisolated enum MacOSDockBadgeMode: String, CaseIterable, Identifiable, Sendable {
    case automatic
    case downloads
    case followUpdates
    case off

    var id: String { rawValue }

    var title: String {
        switch self {
        case .automatic:
            "自动（下载优先）"
        case .downloads:
            "仅下载队列"
        case .followUpdates:
            "仅追更未读"
        case .off:
            "关闭"
        }
    }

    var description: String {
        switch self {
        case .automatic:
            "有正在进行或等待中的下载任务时显示任务数，空闲时显示追更未读数。"
        case .downloads:
            "仅在存在活跃下载任务时在程序坞图标显示数量角标。"
        case .followUpdates:
            "仅在追更有未读更新时在程序坞图标显示未读数量。"
        case .off:
            "不在程序坞图标上显示任何角标。"
        }
    }

    func badgeLabel(activeDownloads: Int, unreadFollowUpdates: Int) -> String? {
        let count: Int
        switch self {
        case .off:
            return nil
        case .downloads:
            count = max(activeDownloads, 0)
        case .followUpdates:
            count = max(unreadFollowUpdates, 0)
        case .automatic:
            count = activeDownloads > 0 ? activeDownloads : max(unreadFollowUpdates, 0)
        }
        guard count > 0 else { return nil }
        return count > 99 ? "99+" : "\(count)"
    }
}

nonisolated enum MacOSSidebarSection: String, CaseIterable, Identifiable, Sendable {
    case browse
    case library

    var id: String { rawValue }

    var title: String {
        switch self {
        case .browse:
            "浏览"
        case .library:
            "资料库"
        }
    }
}

nonisolated enum MacOSSidebarDestination: String, CaseIterable, Identifiable, Hashable, Sendable {
    case home
    case favorites
    case explore
    case categories
    case search
    case history
    case readLater
    case followUpdates
    case downloads
    case readingDuration

    var id: String { rawValue }

    var section: MacOSSidebarSection {
        switch self {
        case .home, .favorites, .explore, .categories, .search:
            .browse
        case .history, .readLater, .followUpdates, .downloads, .readingDuration:
            .library
        }
    }

    var title: String {
        switch self {
        case .home:
            "主页"
        case .favorites:
            "收藏"
        case .explore:
            "发现"
        case .categories:
            "分类"
        case .search:
            "搜索"
        case .history:
            "历史记录"
        case .readLater:
            "稍后再读"
        case .followUpdates:
            "追更"
        case .downloads:
            "下载"
        case .readingDuration:
            "阅读时长"
        }
    }

    var systemImage: String {
        switch self {
        case .home:
            "house"
        case .favorites:
            "heart"
        case .explore:
            "safari"
        case .categories:
            "square.grid.2x2"
        case .search:
            "magnifyingglass"
        case .history:
            "clock.arrow.circlepath"
        case .readLater:
            "bookmark"
        case .followUpdates:
            "sparkles"
        case .downloads:
            "arrow.down.circle"
        case .readingDuration:
            "timer"
        }
    }

    var shortcutDigit: Character {
        switch self {
        case .home, .history:
            "1"
        case .favorites, .readLater:
            "2"
        case .explore, .followUpdates:
            "3"
        case .categories, .downloads:
            "4"
        case .search, .readingDuration:
            "5"
        }
    }

    static var browseDestinations: [MacOSSidebarDestination] {
        allCases.filter { $0.section == .browse }
    }

    static var libraryDestinations: [MacOSSidebarDestination] {
        allCases.filter { $0.section == .library }
    }

    static func from(appTab: AppTab) -> MacOSSidebarDestination {
        switch appTab {
        case .home:
            .home
        case .favorites:
            .favorites
        case .explore:
            .explore
        case .categories:
            .categories
        }
    }
}

nonisolated enum MacOSWindowID {
    static let reader = "picax-macos-reader"
    static let comicDetail = "picax-macos-comic-detail"
}

nonisolated enum MacOSDropItemClassification: Equatable, Sendable {
    case localComicFile(URL)
    case comicLink(String)
    case unsupported
}

nonisolated enum MacOSDropPayloadClassifier {
    static let supportedArchiveExtensions: Set<String> = ["zip", "cbz", "pdf"]

    static func classify(url: URL) -> MacOSDropItemClassification {
        if url.isFileURL {
            let ext = url.pathExtension.lowercased()
            if supportedArchiveExtensions.contains(ext) {
                return .localComicFile(url)
            }
            return .unsupported
        }

        guard let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else {
            return .unsupported
        }
        return .comicLink(url.absoluteString)
    }

    static func classify(text: String) -> MacOSDropItemClassification {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .unsupported }
        if let url = URL(string: trimmed), url.isFileURL {
            return classify(url: url)
        }
        return .comicLink(trimmed)
    }
}
