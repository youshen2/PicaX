import Foundation
import SwiftUI

enum HomeSettingsKey {
    static let showsHistorySection = "settings.home.showsHistorySection"
    static let showsReadLaterSection = "settings.home.showsReadLaterSection"
    static let showsReadingDurationSection = "settings.home.showsReadingDurationSection"
    static let showsDownloadSection = "settings.home.showsDownloadSection"
    static let showsAccountManagementEntry = "settings.home.showsAccountManagementEntry"
    static let sectionOrder = "settings.home.sectionOrder"
}

enum HomeSectionKind: String, CaseIterable, Identifiable {
    case history
    case readLater
    case followUpdates
    case readingDuration
    case downloads
    case comicSources
    case tools

    var id: String { rawValue }

    var title: String {
        switch self {
        case .history:
            "历史记录"
        case .readLater:
            "稍后再读"
        case .followUpdates:
            "追更"
        case .readingDuration:
            "阅读时长"
        case .downloads:
            "下载"
        case .comicSources:
            "漫画源"
        case .tools:
            "快捷工具"
        }
    }

    var systemImage: String {
        switch self {
        case .history:
            "clock.arrow.circlepath"
        case .readLater:
            "bookmark"
        case .followUpdates:
            "sparkles"
        case .readingDuration:
            "timer"
        case .downloads:
            "arrow.down.circle"
        case .comicSources:
            "square.grid.2x2"
        case .tools:
            "wrench.and.screwdriver"
        }
    }

    static let defaultOrder: [HomeSectionKind] = [.history, .readLater, .followUpdates, .readingDuration, .downloads, .comicSources, .tools]

    static var defaultRawValue: String {
        rawValue(for: defaultOrder)
    }

    static func rawValue(for order: [HomeSectionKind]) -> String {
        order.map(\.rawValue).joined(separator: ",")
    }

    static func normalizedOrder(from rawValue: String) -> [HomeSectionKind] {
        var seen = Set<HomeSectionKind>()
        var result = rawValue
            .split(separator: ",")
            .compactMap { HomeSectionKind(rawValue: String($0)) }
            .filter { seen.insert($0).inserted }

        for section in defaultOrder where !seen.contains(section) {
            result.append(section)
        }
        return result
    }
}

enum AppAppearanceSettingsKey {
    static let colorScheme = "settings.appAppearance.colorScheme"
    static let usesSmoothComicDetailTransitions = "settings.appAppearance.usesSmoothNavigationTransitions"
    static let usesAdaptiveWideLayout = "settings.appAppearance.usesAdaptiveWideLayout"
    static let allowsAdaptiveVerticalBars = "settings.appAppearance.allowsAdaptiveVerticalBars"
}

enum AppBehaviorSettingsKey {
    static let checksClipboardForComicLinks = "settings.appBehavior.checksClipboardForComicLinks"
    static let checksClipboardOnlyOnLaunch = "settings.appBehavior.checksClipboardOnlyOnLaunch"
    static let checksUpdatesOnLaunch = "settings.appBehavior.checksUpdatesOnLaunch"
    static let marksImageContentAsSensitive = "settings.appBehavior.marksImageContentAsSensitive"
    static let hapticsEnabled = "settings.appBehavior.hapticsEnabled"
    static let defaultLaunchTab = "settings.appBehavior.defaultLaunchTab"
}

enum ExploreSettingsKey {
    static let defaultPlatform = "settings.explore.defaultPlatform"
    static let rememberSelectedPlatform = "settings.explore.rememberSelectedPlatform"
    static let lastSelectedPlatform = "settings.explore.lastSelectedPlatform"
    static let categoriesLastSelectedPlatform = "settings.categories.lastSelectedPlatform"
}

enum AppRecommendationSettingsKey {
    static let launchCount = "settings.appRecommendation.launchCount"
    static let hasPresentedPrompt = "settings.appRecommendation.hasPresentedPrompt"
}

enum AppRecommendationPrompt {
    static let launchThreshold = 5

    static func recordLaunch(defaults: UserDefaults = .standard) -> Bool {
        guard !defaults.bool(forKey: AppRecommendationSettingsKey.hasPresentedPrompt) else {
            return false
        }

        let currentCount = max(defaults.integer(forKey: AppRecommendationSettingsKey.launchCount), 0)
        let launchCount = min(currentCount + 1, launchThreshold)
        defaults.set(launchCount, forKey: AppRecommendationSettingsKey.launchCount)

        guard launchCount >= launchThreshold else { return false }
        defaults.set(true, forKey: AppRecommendationSettingsKey.hasPresentedPrompt)
        return true
    }
}

enum WatchConnectivitySettingsKey {
    static let syncsReadingHistory = "settings.watchConnectivity.syncsReadingHistory"
    static let syncsLocalFavorites = "settings.watchConnectivity.syncsLocalFavorites"
    static let syncsReadLater = "settings.watchConnectivity.syncsReadLater"
}

nonisolated enum WebDAVSettingsKey {
    static let serverURL = "settings.webDAV.serverURL"
    static let username = "settings.webDAV.username"
    static let remoteDirectory = "settings.webDAV.remoteDirectory"
    static let automaticSyncEnabled = "settings.webDAV.automaticSyncEnabled"
    static let syncContentSelection = "settings.webDAV.syncContentSelection"
    static let lastSuccessfulSyncAt = "settings.webDAV.lastSuccessfulSyncAt"

    static let defaultRemoteDirectory = "PicaX"
    static let syncFileName = "PicaX-Sync.picax"
}

enum WebDAVSyncContentSettings {
    static var defaultRawValue: String {
        rawValue(for: BackupContentKind.defaultSelection)
    }

    static func rawValue(for selection: Set<BackupContentKind>) -> String {
        BackupContentKind.allCases
            .filter { selection.contains($0) }
            .map(\.rawValue)
            .joined(separator: ",")
    }

    static func selection(from rawValue: String) -> Set<BackupContentKind> {
        let values = rawValue
            .split(separator: ",")
            .compactMap { BackupContentKind(rawValue: String($0)) }
        return Set(values)
    }
}

enum WatchConnectivitySettings {
    static func syncsReadingHistory(defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: WatchConnectivitySettingsKey.syncsReadingHistory) as? Bool ?? true
    }

    static func syncsLocalFavorites(defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: WatchConnectivitySettingsKey.syncsLocalFavorites) as? Bool ?? true
    }

    static func syncsReadLater(defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: WatchConnectivitySettingsKey.syncsReadLater) as? Bool ?? true
    }
}

enum AppAppearanceMode: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system:
            "跟随系统"
        case .light:
            "浅色"
        case .dark:
            "深色"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system:
            nil
        case .light:
            .light
        case .dark:
            .dark
        }
    }
}

enum DownloadSettingsKey {
    nonisolated static let records = "picax.download.records"
    static let tasks = "picax.download.tasks"
    static let homeLimit = "settings.download.homeLimit"
    static let imageRetryCount = "settings.download.imageRetryCount"
    static let concurrentDownloadCount = "settings.download.concurrentDownloadCount"
    static let concurrentImageDownloadCount = "settings.download.concurrentImageDownloadCount"
    static let chapterTitleBlockingKeywords = "settings.download.chapterTitleBlockingKeywords"
    static let speedLimitEnabled = "settings.download.speedLimitEnabled"
    static let speedLimitKBPerSecond = "settings.download.speedLimitKBPerSecond"
    static let readsImagesFromCache = "settings.download.readsImagesFromCache"
    static let recordsDownloadedReadingHistory = "settings.download.recordsDownloadedReadingHistory"
    static let enhancementModel = "settings.download.enhancementModel"
    static let downloadsCommentsByDefault = "settings.download.downloadsCommentsByDefault"
    static let archiveFileNameTemplate = "settings.download.archiveFileNameTemplate"
    static let showsProgressNotifications = "settings.download.showsProgressNotifications"
    static let showsProgressLiveActivity = "settings.download.showsProgressLiveActivity"
    static let liveActivityCompactStyle = "settings.download.liveActivityCompactStyle"
    static let liveActivityAccentStyle = "settings.download.liveActivityAccentStyle"
    static let liveActivityHidesComicTitle = "settings.download.liveActivityHidesComicTitle"
    static let progressNotificationUpdateIntervalSeconds = "settings.download.progressNotificationUpdateIntervalSeconds"

    static let defaultArchiveFileNameTemplate = "{title}"
    static let defaultProgressNotificationUpdateIntervalSeconds = 2
    static let defaultLiveActivityCompactStyle = DownloadLiveActivityCompactStyle.percentage.rawValue
    static let defaultLiveActivityAccentStyle = DownloadLiveActivityAccentStyle.system.rawValue
}

enum DownloadLiveActivityCompactStyle: String, CaseIterable, Identifiable {
    case percentage
    case unitProgress
    case queueCount

    var id: String { rawValue }

    var title: String {
        switch self {
        case .percentage:
            "进度百分比"
        case .unitProgress:
            "章节 / 页数"
        case .queueCount:
            "任务数量"
        }
    }
}

enum DownloadLiveActivityAccentStyle: String, CaseIterable, Identifiable {
    case system
    case platform

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system:
            "跟随系统"
        case .platform:
            "跟随漫画平台"
        }
    }
}

enum SearchSettingsKey {
    nonisolated static let focusesSearchFieldOnOpen = "settings.search.focusesSearchFieldOnOpen"
    nonisolated static let enablesSearchSuggestions = "settings.search.enablesSearchSuggestions"
    nonisolated static let translatesChineseSearchTerms = "settings.search.translatesChineseSearchTerms"
    nonisolated static let suggestionSelectionBehavior = "settings.search.suggestionSelectionBehavior"
    nonisolated static let defaultTargetMode = "settings.search.defaultTargetMode"
    nonisolated static let defaultPlatform = "settings.search.defaultPlatform"
    nonisolated static let defaultAggregatePlatforms = "settings.search.defaultAggregatePlatforms"

    nonisolated static func translatesChineseSearchTerms(defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: translatesChineseSearchTerms) == nil
            ? true
            : defaults.bool(forKey: translatesChineseSearchTerms)
    }
}

enum EhTagTranslationSettingsKey {
    nonisolated static let downloadedVersion = "settings.search.ehTagTranslation.downloadedVersion"
    nonisolated static let lastUpdatedAt = "settings.search.ehTagTranslation.lastUpdatedAt"
}

enum SearchDefaultTargetMode: String, CaseIterable, Identifiable {
    case platform
    case aggregate

    var id: String { rawValue }

    var title: String {
        switch self {
        case .platform:
            "单平台"
        case .aggregate:
            "多平台聚合"
        }
    }
}

enum SearchSuggestionSelectionBehavior: String, CaseIterable, Identifiable {
    case fill
    case search

    var id: String { rawValue }

    var title: String {
        switch self {
        case .fill:
            "填入"
        case .search:
            "直接搜索"
        }
    }
}

enum ComicListSettingsKey {
    static let layoutMode = "settings.comicList.layoutMode"
    static let showsReadingProgress = "settings.comicList.showsReadingProgress"
    static let showsFavoriteState = "settings.comicList.showsFavoriteState"
    static let showsTags = "settings.comicList.showsTags"
    static let maxVisibleTags = "settings.comicList.maxVisibleTags"
    static let showsPopularity = "settings.comicList.showsPopularity"
}

enum ComicListLayoutMode: String, CaseIterable, Identifiable {
    case list
    case waterfall

    var id: String { rawValue }

    var title: String {
        switch self {
        case .waterfall:
            "瀑布流"
        case .list:
            "列表"
        }
    }

    var systemImage: String {
        switch self {
        case .waterfall:
            "rectangle.grid.2x2"
        case .list:
            "list.bullet"
        }
    }
}

enum DetailSettingsKey {
    static let usesCoverAccent = "settings.detail.usesCoverAccent"
    static let chapterSortOrder = "settings.detail.chapterSortOrder"
    static let showsChaptersAsSection = "settings.detail.showsChaptersAsSection"
    static let contentOrder = "settings.detail.contentOrder"
}

enum ComicDetailChapterSortOrder: String, CaseIterable, Identifiable {
    case ascending
    case descending

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ascending:
            "正序"
        case .descending:
            "倒序"
        }
    }

    var systemImage: String {
        switch self {
        case .ascending:
            "arrow.down"
        case .descending:
            "arrow.up"
        }
    }
}

enum ComicDetailContentSectionKind: String, CaseIterable, Identifiable {
    case comments
    case actions
    case chapters
    case description
    case uploader
    case information
    case tags
    case related

    var id: String { rawValue }

    var title: String {
        switch self {
        case .comments:
            "评论"
        case .actions:
            "操作"
        case .chapters:
            "章节"
        case .description:
            "简介"
        case .uploader:
            "上传者"
        case .information:
            "信息"
        case .tags:
            "标签"
        case .related:
            "相关推荐"
        }
    }

    var systemImage: String {
        switch self {
        case .comments:
            "text.bubble"
        case .actions:
            "square.on.square"
        case .chapters:
            "list.bullet"
        case .description:
            "text.alignleft"
        case .uploader:
            "person.crop.circle"
        case .information:
            "info.circle"
        case .tags:
            "tag"
        case .related:
            "sparkles"
        }
    }

    static let defaultOrder: [ComicDetailContentSectionKind] = [
        .comments,
        .actions,
        .chapters,
        .description,
        .uploader,
        .information,
        .tags,
        .related
    ]

    static var defaultRawValue: String {
        rawValue(for: defaultOrder)
    }

    static func rawValue(for order: [ComicDetailContentSectionKind]) -> String {
        order.map(\.rawValue).joined(separator: ",")
    }

    static func normalizedOrder(from rawValue: String) -> [ComicDetailContentSectionKind] {
        var seen = Set<ComicDetailContentSectionKind>()
        var result = rawValue
            .split(separator: ",")
            .compactMap { ComicDetailContentSectionKind(rawValue: String($0)) }
            .filter { seen.insert($0).inserted }

        for section in defaultOrder where !seen.contains(section) {
            result.append(section)
        }
        return result
    }
}

enum DetailCacheSettingsKey {
    nonisolated static let isEnabled = "settings.detailCache.isEnabled"
    nonisolated static let maxDiskSizeMB = "settings.detailCache.maxDiskSizeMB"
}

enum ReadFilterSettingsKey {
    nonisolated static let hidesReadComicsInLists = "settings.readFilter.hidesReadComicsInLists"
    nonisolated static let hidesReadLaterComicsInLists = "settings.readFilter.hidesReadLaterComicsInLists"
    nonisolated static let hiddenProgressThreshold = "settings.readFilter.hiddenProgressThreshold"
}

enum ComicTitleMatchingSettingsKey {
    nonisolated static let isEnabled = "settings.comicTitleMatching.isEnabled"
    nonisolated static let similarityThreshold = "settings.comicTitleMatching.similarityThreshold"
    nonisolated static let defaultIsEnabled = true
    nonisolated static let defaultSimilarityThreshold = 95
}

enum SearchHistorySettingsKey {
    nonisolated static let records = "picax.searchHistory.records"
    nonisolated static let isEnabled = "settings.searchHistory.isEnabled"
    nonisolated static let maxRecords = "settings.searchHistory.maxRecords"
}

enum BlockingKeywordSettingsKey {
    nonisolated static let common = "picax.blockingKeywords.common"
    nonisolated static let jmComic = "picax.blockingKeywords.jmComic"
}

enum ImageCacheSettingsKey {
    static let maxDiskSizeMB = "settings.imageCache.maxDiskSizeMB"
    nonisolated static let memoryCachePreset = "settings.imageCache.memoryCachePreset"
}

nonisolated enum ImageMemoryCachePreset: String, CaseIterable, Identifiable, Sendable {
    case low
    case balanced
    case high

    var id: String { rawValue }

    var title: String {
        switch self {
        case .low:
            "省内存"
        case .balanced:
            "均衡"
        case .high:
            "高速"
        }
    }

    var description: String {
        switch self {
        case .low:
            "适合旧机型或低内存环境，减少后台被系统回收概率。"
        case .balanced:
            "在流畅翻页与内存占用间保持平衡（默认）。"
        case .high:
            "缓存更多已解码图片，长章节往返翻页更顺滑。"
        }
    }

    var remoteCountLimit: Int {
        switch self {
        case .low: 80
        case .balanced: 160
        case .high: 260
        }
    }

    var remoteCostLimitBytes: Int {
        switch self {
        case .low: 48 * 1024 * 1024
        case .balanced: 96 * 1024 * 1024
        case .high: 160 * 1024 * 1024
        }
    }

    var readerCountLimit: Int {
        switch self {
        case .low: 10
        case .balanced: 18
        case .high: 30
        }
    }

    var readerCostLimitBytes: Int {
        switch self {
        case .low: 64 * 1024 * 1024
        case .balanced: 112 * 1024 * 1024
        case .high: 192 * 1024 * 1024
        }
    }

    static func current(defaults: UserDefaults = .standard) -> ImageMemoryCachePreset {
        let rawValue = defaults.string(forKey: ImageCacheSettingsKey.memoryCachePreset) ?? ""
        return ImageMemoryCachePreset(rawValue: rawValue) ?? .balanced
    }
}

enum PlatformFeatureSettingsKey {
    static let picacgAppChannel = "settings.platformFeature.picacg.appChannel"
    static let picacgShowsAvatarFrame = "settings.platformFeature.picacg.showsAvatarFrame"
    static let picacgAutoPunchIn = "settings.platformFeature.picacg.autoPunchIn"
    static let picacgFavoriteSort = "settings.platformFeature.picacg.favoriteSort"
    static let picacgDefaultSort = "settings.platformFeature.picacg.defaultSort"
    static let jmAPIEndpoint = "settings.platformFeature.jm.apiEndpoint"
    static let jmCustomAPIBaseURLs = "settings.platformFeature.jm.customAPIBaseURLs"
    static let jmImageEndpoint = "settings.platformFeature.jm.imageEndpoint"
    static let jmCustomImageBaseURL = "settings.platformFeature.jm.customImageBaseURL"
    static let jmAppVersion = "settings.platformFeature.jm.appVersion"
    static let jmAutoSelectAPIEndpoint = "settings.platformFeature.jm.autoSelectAPIEndpoint"
    static let jmAutoCheckIn = "settings.platformFeature.jm.autoCheckIn"
    static let jmFavoriteSort = "settings.platformFeature.jm.favoriteSort"
    static let hitomiDataDomain = HitomiImageRoutes.domainKey
    static let ehentaiPrefersOriginalImage = "settings.platformFeature.ehentai.prefersOriginalImage"
    static let ehentaiIgnoresContentWarning = "settings.platformFeature.ehentai.ignoresContentWarning"
    static let ehentaiPrefersJapaneseTitle = "settings.platformFeature.ehentai.prefersJapaneseTitle"
    static let ehentaiProfile = "settings.platformFeature.ehentai.profile"

    static func frontendBaseURL(_ platform: ComicPlatform) -> String {
        "settings.platformFeature.\(platform.rawValue).frontendBaseURL"
    }
}

enum PlatformFeatureSettings {
    static func picacgAppChannel(defaults: UserDefaults = .standard) -> String {
        let rawValue = defaults.string(forKey: PlatformFeatureSettingsKey.picacgAppChannel) ?? "3"
        return ["1", "2", "3"].contains(rawValue) ? rawValue : "3"
    }

    static func picacgDefaultSort(defaults: UserDefaults = .standard) -> String {
        validPicacgSort(defaults.string(forKey: PlatformFeatureSettingsKey.picacgDefaultSort), fallback: "dd")
    }

    static func picacgFavoriteSort(defaults: UserDefaults = .standard) -> String {
        validPicacgSort(defaults.string(forKey: PlatformFeatureSettingsKey.picacgFavoriteSort), fallback: "da")
    }

    static func validPicacgSort(_ value: String?, fallback: String) -> String {
        guard let value, PicacgSortMode(rawValue: value) != nil else {
            return fallback
        }
        return value
    }

    static func jmFavoriteSort(defaults: UserDefaults = .standard) -> String {
        let rawValue = defaults.string(forKey: PlatformFeatureSettingsKey.jmFavoriteSort) ?? JmFavoriteSort.latest.rawValue
        return JmFavoriteSort(rawValue: rawValue)?.apiValue ?? JmFavoriteSort.latest.apiValue
    }

    static func jmAPIBaseURLs(defaults: UserDefaults = .standard) -> [String] {
        let rawValue = defaults.string(forKey: PlatformFeatureSettingsKey.jmCustomAPIBaseURLs) ?? ""
        let values = rawValue
            .components(separatedBy: .newlines)
            .map { normalizedBaseURL($0, fallback: "") }
            .filter { !$0.isEmpty && URL(string: $0)?.host != nil }
        return values.isEmpty ? JmAPIEndpoint.fallbackBaseURLs : values
    }

    static func frontendBaseURL(for platform: ComicPlatform, defaults: UserDefaults = .standard) -> String {
        let storedValue = defaults.string(forKey: PlatformFeatureSettingsKey.frontendBaseURL(platform)) ?? ""
        return normalizedBaseURL(storedValue, fallback: defaultFrontendBaseURL(for: platform))
    }

    static func defaultFrontendBaseURL(for platform: ComicPlatform) -> String {
        switch platform {
        case .picacg:
            "https://picaapi.picacomic.com"
        case .jmComic:
            "https://18comic.vip"
        case .nhentai:
            "https://nhentai.net"
        case .eHentai:
            "https://e-hentai.org"
        case .hitomi:
            "https://hitomi.la"
        case .local:
            ""
        case .copyManga:
            "https://www.2026copy.com"
        case .htManga:
            HtMangaGallery.defaultBaseURL
        }
    }

    static func normalizedBaseURL(_ value: String, fallback: String) -> String {
        var trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            trimmed = fallback.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard !trimmed.isEmpty else { return "" }
        if !trimmed.lowercased().hasPrefix("http://"),
           !trimmed.lowercased().hasPrefix("https://") {
            trimmed = "https://\(trimmed)"
        }
        while trimmed.hasSuffix("/") {
            trimmed.removeLast()
        }
        return trimmed
    }

    static func normalizedDomain(_ value: String, fallback: String) -> String {
        let base = normalizedBaseURL(value, fallback: "https://\(fallback)")
        guard let host = URL(string: base)?.host, !host.isEmpty else {
            return fallback
        }
        return host
    }
}

enum JmAPIEndpoint: String, CaseIterable, Identifiable {
    case auto
    case cdnTwice
    case cdnSha
    case cdnAspa
    case cdnNtr
    case cdnUtc

    var id: String { rawValue }

    var title: String {
        switch self {
        case .auto:
            "自动"
        case .cdnTwice:
            "分流 1"
        case .cdnSha:
            "分流 2"
        case .cdnAspa:
            "分流 3"
        case .cdnNtr:
            "分流 4"
        case .cdnUtc:
            "分流 5"
        }
    }

    var baseURLString: String? {
        guard let index = dynamicIndex, Self.fallbackBaseURLs.indices.contains(index) else { return nil }
        return Self.fallbackBaseURLs[index]
    }

    static var availableEndpoints: [Self] {
        let count = max(PlatformFeatureSettings.jmAPIBaseURLs().count, fallbackBaseURLs.count)
        return Array(allCases.prefix(count + 1))
    }

    var dynamicIndex: Int? {
        switch self {
        case .auto:
            nil
        case .cdnTwice:
            0
        case .cdnSha:
            1
        case .cdnAspa:
            2
        case .cdnNtr:
            3
        case .cdnUtc:
            4
        }
    }

    static var fallbackBaseURLs: [String] {
        JmAPIConfiguration.defaultBaseURLs
    }
}

enum PicacgSortMode: String, CaseIterable, Identifiable {
    case newest = "dd"
    case oldest = "da"
    case mostLiked = "ld"
    case mostViewed = "vd"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .newest:
            "新到旧"
        case .oldest:
            "旧到新"
        case .mostLiked:
            "最多喜欢"
        case .mostViewed:
            "最多指名"
        }
    }
}

enum PicacgFavoriteSort: String, CaseIterable, Identifiable {
    case oldest = "da"
    case newest = "dd"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .oldest:
            "旧到新"
        case .newest:
            "新到旧"
        }
    }
}

enum JmFavoriteSort: String, CaseIterable, Identifiable {
    case latest
    case updated

    var id: String { rawValue }

    var title: String {
        switch self {
        case .latest:
            "最新收藏"
        case .updated:
            "最新更新"
        }
    }

    var apiValue: String {
        switch self {
        case .latest:
            "mr"
        case .updated:
            "mp"
        }
    }
}

enum EhentaiSite: String, CaseIterable, Identifiable {
    case eHentai = "https://e-hentai.org"
    case exhentai = "https://exhentai.org"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .eHentai:
            "e-hentai.org"
        case .exhentai:
            "exhentai.org"
        }
    }
}

enum JmImageEndpoint: String, CaseIterable, Identifiable {
    case mspProxy1
    case mspProxy3
    case mspProxy2
    case mspProxy3Backup
    case custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .mspProxy1:
            "分流 1"
        case .mspProxy3:
            "分流 2"
        case .mspProxy2:
            "分流 3"
        case .mspProxy3Backup:
            "分流 4"
        case .custom:
            "自定义"
        }
    }

    var baseURLString: String? {
        switch self {
        case .mspProxy1:
            "https://cdn-msp3.jmapiproxy1.cc"
        case .mspProxy3:
            "https://cdn-msp.jmapiproxy3.cc"
        case .mspProxy2:
            "https://cdn-msp2.jmapiproxy2.cc"
        case .mspProxy3Backup:
            "https://cdn-msp3.jmapiproxy3.cc"
        case .custom:
            nil
        }
    }

    static var defaultBaseURL: String {
        JmImageEndpoint.mspProxy3.baseURLString ?? "https://cdn-msp.jmapiproxy3.cc"
    }
}
