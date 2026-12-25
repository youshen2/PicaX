import Combine
import CoreGraphics
import Foundation
import ImageIO
import ZIPFoundation
#if os(iOS)
import UIKit
#endif

struct DownloadedChapterRecord: Identifiable, Equatable, Codable {
    let index: Int
    let chapter: ComicChapter
    var pageCount: Int
    var bytes: Int64
    var comments: [ComicComment]
    var downloadedAt: Date

    var id: Int { index }

    init(
        index: Int,
        chapter: ComicChapter,
        pageCount: Int,
        bytes: Int64,
        comments: [ComicComment] = [],
        downloadedAt: Date
    ) {
        self.index = index
        self.chapter = chapter
        self.pageCount = pageCount
        self.bytes = bytes
        self.comments = comments
        self.downloadedAt = downloadedAt
    }

    enum CodingKeys: String, CodingKey {
        case index
        case chapter
        case pageCount
        case bytes
        case comments
        case downloadedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        index = try container.decode(Int.self, forKey: .index)
        chapter = try container.decode(ComicChapter.self, forKey: .chapter)
        pageCount = try container.decode(Int.self, forKey: .pageCount)
        bytes = try container.decode(Int64.self, forKey: .bytes)
        comments = try container.decodeIfPresent([ComicComment].self, forKey: .comments) ?? []
        downloadedAt = try container.decode(Date.self, forKey: .downloadedAt)
    }
}

struct DownloadRecord: Identifiable, Equatable, Codable {
    let item: ComicListItem
    var chapters: [DownloadedChapterRecord]
    var totalChapterCount: Int
    var totalBytes: Int64
    var directoryName: String
    var coverFileName: String?
    var detail: ComicDetailInfo?
    var comments: [ComicComment]
    var updatedAt: Date

    var id: String {
        "\(item.platform.id)-\(item.id)"
    }

    var downloadedChapterIndexes: Set<Int> {
        Set(chapters.map(\.index))
    }

    var isFullyDownloaded: Bool {
        totalChapterCount > 0 && chapters.count >= totalChapterCount
    }

    var statusText: String {
        if totalChapterCount <= 1 {
            let pages = chapters.first?.pageCount ?? item.pageCount ?? 0
            return pages > 0 ? "已下载 \(pages) 页" : "已下载"
        }
        return "已下载 \(chapters.count)/\(totalChapterCount) 章"
    }

    var detailText: String {
        let size = Self.byteFormatter.string(fromByteCount: totalBytes)
        return totalBytes > 0 ? "\(statusText) · \(size)" : statusText
    }

    var updatedAtText: String {
        Self.relativeFormatter.localizedString(for: updatedAt, relativeTo: Date())
    }

    private static let relativeFormatter: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter
    }()

    private static let byteFormatter: ByteCountFormatter = {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter
    }()
}

struct ComicDownloadTask: Identifiable, Equatable, Codable {
    let id: String
    let item: ComicListItem
    var chapters: [ComicChapter]
    var chapterIndexes: [Int]
    var detail: ComicDetailInfo?
    var downloadsComments: Bool
    var enhancementModel: ImageEnhancementModel?
    var status: ComicDownloadTaskStatus
    var createdAt: Date
    var startedAt: Date?
    var completedChapterIndexes: Set<Int>
    var currentChapterIndex: Int?
    var currentPageIndex: Int
    var currentPageCount: Int
    var downloadedBytes: Int64
    var errorMessage: String?

    init(item: ComicListItem, chapters: [ComicChapter], chapterIndexes: [Int], detail: ComicDetailInfo?, downloadsComments: Bool, enhancementModel: ImageEnhancementModel? = nil) {
        self.id = UUID().uuidString
        self.item = item
        self.chapters = chapters
        self.chapterIndexes = chapterIndexes.sorted()
        self.detail = detail
        self.downloadsComments = downloadsComments
        self.enhancementModel = enhancementModel
        self.status = .queued
        self.createdAt = Date()
        self.startedAt = nil
        self.completedChapterIndexes = []
        self.currentChapterIndex = nil
        self.currentPageIndex = 0
        self.currentPageCount = 0
        self.downloadedBytes = 0
        self.errorMessage = nil
    }

    init(item: ComicListItem, downloadsComments: Bool, enhancementModel: ImageEnhancementModel? = nil) {
        self.init(
            item: item,
            chapters: [],
            chapterIndexes: [],
            detail: nil,
            downloadsComments: downloadsComments,
            enhancementModel: enhancementModel
        )
    }

    var needsChapterResolution: Bool {
        chapters.isEmpty && chapterIndexes.isEmpty
    }

    var progress: Double {
        guard !needsChapterResolution else { return 0 }
        let totalChapters = max(chapterIndexes.count, 1)
        let completed = Double(completedChapterIndexes.count)
        guard status == .downloading, currentPageCount > 0 else {
            return min(completed / Double(totalChapters), 1)
        }
        let pageProgress = min(Double(currentPageIndex) / Double(currentPageCount), 1)
        return min((completed + pageProgress) / Double(totalChapters), 1)
    }

    var statusText: String {
        switch status {
        case .queued:
            if needsChapterResolution {
                return "等待解析章节"
            }
            return "等待下载"
        case .downloading:
            if needsChapterResolution {
                return "正在准备章节"
            }
            if let currentChapterIndex,
               chapters.indices.contains(currentChapterIndex) {
                let chapter = chapters[currentChapterIndex]
                if currentPageCount > 0 {
                    return "\(chapter.title) · \(min(currentPageIndex, currentPageCount))/\(currentPageCount) 页"
                }
                return "正在准备 \(chapter.title)"
            }
            return "正在下载"
        case .paused:
            return "已暂停"
        case .failed:
            return errorMessage ?? "下载出错"
        }
    }

    var chapterCountText: String {
        guard !needsChapterResolution else {
            return "等待章节"
        }
        return "\(completedChapterIndexes.count)/\(chapterIndexes.count) 章"
    }

    var progressPercentageText: String? {
        guard !needsChapterResolution else { return nil }
        let percent = Int((min(max(progress, 0), 1) * 100).rounded())
        return "\(percent)%"
    }

    var downloadedBytesText: String? {
        guard downloadedBytes > 0 else { return nil }
        return Self.byteFormatter.string(fromByteCount: downloadedBytes)
    }

    private static let byteFormatter: ByteCountFormatter = {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter
    }()
}

enum ComicDownloadTaskStatus: String, Codable {
    case queued
    case downloading
    case paused
    case failed

    var canRun: Bool {
        self == .queued
    }
}

enum DownloadEnqueueResult: Equatable {
    case queued(Int)
    case alreadyDownloading
    case alreadyDownloaded
    case emptySelection

    var message: String {
        switch self {
        case .queued(let count):
            guard count > 0 else { return "已加入下载队列" }
            return "已加入下载队列：\(count) 章"
        case .alreadyDownloading:
            return "下载中"
        case .alreadyDownloaded:
            return "已下载"
        case .emptySelection:
            return "请选择要下载的章节"
        }
    }
}

struct DownloadStorageUsage: Equatable, Sendable {
    let filesBytes: Int64
    let recordsBytes: Int
    let tasksBytes: Int

    var metadataBytes: Int {
        recordsBytes + tasksBytes
    }
}

struct DownloadArchiveExport {
    let fileURL: URL
    let fileName: String
}

struct DownloadPDFExport {
    let fileURL: URL
    let fileName: String
}

enum DownloadArchiveExportError: LocalizedError {
    case noImages
    case invalidArchivePath
    case tooManyEntries

    var errorDescription: String? {
        switch self {
        case .noImages:
            "没有可导出的漫画图片。"
        case .invalidArchivePath:
            "ZIP 内部文件路径无效。"
        case .tooManyEntries:
            "漫画图片数量过多，无法导出为 ZIP。"
        }
    }
}

enum DownloadPDFExportError: LocalizedError {
    case noImages
    case invalidOutput
    case unreadableImage(String)

    var errorDescription: String? {
        switch self {
        case .noImages:
            "没有可导出的漫画图片。"
        case .invalidOutput:
            "无法创建 PDF 文件。"
        case .unreadableImage(let name):
            "无法读取图片：\(name)"
        }
    }
}

private enum DownloadTaskControlError: Error {
    case stopped
}

private struct DownloadedImagePageResult: Sendable {
    let pageURL: URL
    let byteCount: Int
}

private struct DownloadChapterTitleBlocker: Sendable {
    private let keywords: [String]

    init(rawKeywords: String?) {
        var seen = Set<String>()
        var values: [String] = []
        for keyword in rawKeywords?.components(separatedBy: .newlines) ?? [] {
            let trimmed = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let comparisonKeyword = Self.comparisonValue(trimmed)
            guard seen.insert(comparisonKeyword).inserted else { continue }
            values.append(comparisonKeyword)
        }
        keywords = values
    }

    var isEmpty: Bool {
        keywords.isEmpty
    }

    func allows(_ chapter: ComicChapter) -> Bool {
        blockedKeyword(for: chapter) == nil
    }

    func blockedKeyword(for chapter: ComicChapter) -> String? {
        guard !keywords.isEmpty else { return nil }
        let title = Self.comparisonValue(chapter.title)
        guard !title.isEmpty else { return nil }
        return keywords.first { title.contains($0) }
    }

    private static func comparisonValue(_ value: String) -> String {
        value.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
    }
}

#if os(iOS)
@MainActor
private final class DownloadBackgroundExecutionController {
    private let expirationHandler: () -> Void
    private var taskID: UIBackgroundTaskIdentifier = .invalid

    init(expirationHandler: @escaping () -> Void) {
        self.expirationHandler = expirationHandler
    }

    func update(keepsRunning: Bool) {
        keepsRunning ? beginIfNeeded() : end()
    }

    func end() {
        guard taskID != .invalid else { return }
        let finishedTaskID = taskID
        taskID = .invalid
        UIApplication.shared.endBackgroundTask(finishedTaskID)
    }

    private func beginIfNeeded() {
        guard taskID == .invalid else { return }
        taskID = UIApplication.shared.beginBackgroundTask(withName: "PicaX Downloads") { [weak self] in
            Task { @MainActor in
                self?.expire()
            }
        }
        if taskID == .invalid {
            expirationHandler()
        }
    }

    private func expire() {
        end()
        expirationHandler()
    }
}
#endif

private struct DownloadTaskObservationSignature: Equatable {
    let id: String
    let status: ComicDownloadTaskStatus
    let errorMessage: String?
}

@MainActor
final class DownloadTaskStore: ObservableObject {
    @Published fileprivate(set) var tasks: [ComicDownloadTask] {
        didSet {
            rebuildIndex()
        }
    }

    private var tasksByComicKey: [String: ComicDownloadTask] = [:]

    init(tasks: [ComicDownloadTask] = []) {
        self.tasks = tasks
        rebuildIndex()
    }

    func task(for item: ComicListItem) -> ComicDownloadTask? {
        tasksByComicKey[Self.comicKey(for: item)]
    }

    nonisolated static func comicKey(for item: ComicListItem) -> String {
        "\(item.platform.id)-\(item.id)"
    }

    private func rebuildIndex() {
        var map: [String: ComicDownloadTask] = [:]
        map.reserveCapacity(tasks.count)
        for task in tasks {
            let key = Self.comicKey(for: task.item)
            if map[key] == nil {
                map[key] = task
            }
        }
        tasksByComicKey = map
    }
}

@MainActor
final class DownloadService: ObservableObject {
    @Published private(set) var records: [DownloadRecord] = [] {
        didSet {
            rebuildRecordIndex()
        }
    }
    let taskStore: DownloadTaskStore

    private(set) var tasks: [ComicDownloadTask] {
        get { taskStore.tasks }
        set { taskStore.tasks = newValue }
    }

    let defaults: UserDefaults
    let contentService: ComicContentService
    let fileManager: FileManager
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    private var workerTask: Task<Void, Never>?
    private var workerTaskToken: UUID?
    private var activeChildTasks: [String: Task<Void, Never>] = [:]
    private var taskStructureCancellable: AnyCancellable?
    private var lastTaskProgressPublicationDates: [String: Date] = [:]
    private var lastProgressPresentationRefreshDate = Date.distantPast
    private var recordsByID: [String: DownloadRecord] = [:]
    private var verifiedCoverURLCache: [String: URL?] = [:]
    private var didScheduleStaleExportCleanup = false
    var accountProvider: ((ComicPlatform) -> PlatformAccount?)?
    #if os(iOS)
    private lazy var backgroundExecution = DownloadBackgroundExecutionController { [weak self] in
        self?.handleBackgroundExecutionExpired()
    }
    private var backgroundExecutionExpired = false
    #endif
    #if os(iOS)
    private lazy var progressPresentationService = DownloadProgressPresentationService(defaults: defaults)
    #endif

    init(
        defaults: UserDefaults = .standard,
        contentService: ComicContentService? = nil,
        fileManager: FileManager = .default
    ) {
        self.defaults = defaults
        self.contentService = contentService ?? ComicContentService()
        self.fileManager = fileManager
        self.taskStore = DownloadTaskStore(tasks: Self.loadTasks(defaults: defaults, decoder: decoder))
        if defaults.object(forKey: DownloadSettingsKey.homeLimit) == nil {
            defaults.set(8, forKey: DownloadSettingsKey.homeLimit)
        }
        if defaults.object(forKey: DownloadSettingsKey.imageRetryCount) == nil {
            defaults.set(2, forKey: DownloadSettingsKey.imageRetryCount)
        }
        if defaults.object(forKey: DownloadSettingsKey.concurrentDownloadCount) == nil {
            defaults.set(1, forKey: DownloadSettingsKey.concurrentDownloadCount)
        }
        if defaults.object(forKey: DownloadSettingsKey.concurrentImageDownloadCount) == nil {
            defaults.set(3, forKey: DownloadSettingsKey.concurrentImageDownloadCount)
        }
        if defaults.object(forKey: DownloadSettingsKey.speedLimitEnabled) == nil {
            defaults.set(false, forKey: DownloadSettingsKey.speedLimitEnabled)
        }
        if defaults.object(forKey: DownloadSettingsKey.speedLimitKBPerSecond) == nil {
            defaults.set(1024, forKey: DownloadSettingsKey.speedLimitKBPerSecond)
        }
        if defaults.object(forKey: DownloadSettingsKey.readsImagesFromCache) == nil {
            defaults.set(true, forKey: DownloadSettingsKey.readsImagesFromCache)
        }
        if defaults.object(forKey: DownloadSettingsKey.recordsDownloadedReadingHistory) == nil {
            defaults.set(true, forKey: DownloadSettingsKey.recordsDownloadedReadingHistory)
        }
        if defaults.object(forKey: DownloadSettingsKey.archiveFileNameTemplate) == nil {
            defaults.set(DownloadSettingsKey.defaultArchiveFileNameTemplate, forKey: DownloadSettingsKey.archiveFileNameTemplate)
        }
        if defaults.object(forKey: DownloadSettingsKey.showsProgressNotifications) == nil {
            defaults.set(true, forKey: DownloadSettingsKey.showsProgressNotifications)
        }
        if defaults.object(forKey: DownloadSettingsKey.showsProgressLiveActivity) == nil {
            defaults.set(true, forKey: DownloadSettingsKey.showsProgressLiveActivity)
        }
        if defaults.object(forKey: DownloadSettingsKey.liveActivityCompactStyle) == nil {
            defaults.set(
                DownloadSettingsKey.defaultLiveActivityCompactStyle,
                forKey: DownloadSettingsKey.liveActivityCompactStyle
            )
        }
        if defaults.object(forKey: DownloadSettingsKey.liveActivityAccentStyle) == nil {
            defaults.set(
                DownloadSettingsKey.defaultLiveActivityAccentStyle,
                forKey: DownloadSettingsKey.liveActivityAccentStyle
            )
        }
        if defaults.object(forKey: DownloadSettingsKey.liveActivityHidesComicTitle) == nil {
            defaults.set(false, forKey: DownloadSettingsKey.liveActivityHidesComicTitle)
        }
        if defaults.object(forKey: DownloadSettingsKey.progressNotificationUpdateIntervalSeconds) == nil {
            defaults.set(
                DownloadSettingsKey.defaultProgressNotificationUpdateIntervalSeconds,
                forKey: DownloadSettingsKey.progressNotificationUpdateIntervalSeconds
            )
        }
        records = PicaXSQLiteStore.loadDownloadRecords()
        rebuildRecordIndex()
        taskStructureCancellable = taskStore.$tasks
            .map { tasks in
                tasks.map {
                    DownloadTaskObservationSignature(
                        id: $0.id,
                        status: $0.status,
                        errorMessage: $0.errorMessage
                    )
                }
            }
            .removeDuplicates()
            .dropFirst()
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
    }

    deinit {
        workerTask?.cancel()
        for childTask in activeChildTasks.values {
            childTask.cancel()
        }
    }

    func configure(accountProvider: @escaping (ComicPlatform) -> PlatformAccount?) {
        self.accountProvider = accountProvider
        if !didScheduleStaleExportCleanup {
            didScheduleStaleExportCleanup = true
            Self.cleanupStaleExportDirectories()
        }
        startIfNeeded()
        refreshProgressPresentation()
        refreshBackgroundExecution()
    }

    func applicationDidEnterBackground() {
        #if os(iOS)
        backgroundExecutionExpired = false
        refreshBackgroundExecution()
        #endif
    }

    func applicationDidBecomeActive() {
        #if os(iOS)
        backgroundExecutionExpired = false
        backgroundExecution.end()
        #endif
        startIfNeeded()
    }

    func latest(limit: Int) -> [DownloadRecord] {
        Array(records.prefix(max(limit, 0)))
    }

    func record(for item: ComicListItem) -> DownloadRecord? {
        recordsByID[downloadID(for: item)]
    }

    func task(for item: ComicListItem) -> ComicDownloadTask? {
        taskStore.task(for: item)
    }

    func downloadedChapterIndexes(for item: ComicListItem) -> Set<Int> {
        record(for: item)?.downloadedChapterIndexes ?? []
    }

    func localCoverURL(for record: DownloadRecord) -> URL? {
        guard let coverFileName = record.coverFileName, !coverFileName.isEmpty else {
            return nil
        }
        let cacheKey = "\(record.id)|\(coverFileName)"
        if let cached = verifiedCoverURLCache[cacheKey] {
            return cached
        }
        guard let directoryURL = comicDirectoryURLIfAvailable(for: record.item) else {
            verifiedCoverURLCache[cacheKey] = nil
            return nil
        }
        let url = directoryURL.appendingPathComponent(coverFileName)
        let resolved: URL? = fileManager.fileExists(atPath: url.path) ? url : nil
        verifiedCoverURLCache[cacheKey] = resolved
        return resolved
    }

    private func rebuildRecordIndex() {
        var map: [String: DownloadRecord] = [:]
        map.reserveCapacity(records.count)
        for record in records {
            if map[record.id] == nil {
                map[record.id] = record
            }
        }
        recordsByID = map
        verifiedCoverURLCache.removeAll(keepingCapacity: true)
    }

    func localChapterImages(for record: DownloadRecord, chapterIndex: Int) async -> [ComicChapterImage] {
        let chapters = record.detail?.chapters ?? record.chapters.map(\.chapter)
        guard chapters.indices.contains(chapterIndex) else {
            return []
        }

        return await Self.localChapterImages(
            item: record.item,
            chapter: chapters[chapterIndex],
            chapterIndex: chapterIndex
        )
    }

    func localChapterComments(for record: DownloadRecord, chapterIndex: Int) async -> [ComicComment] {
        if let chapter = record.chapters.first(where: { $0.index == chapterIndex }),
           !chapter.comments.isEmpty {
            return chapter.comments
        }
        return record.comments
    }

    var defaultEnhancementModel: ImageEnhancementModel? {
        let name = defaults.string(forKey: DownloadSettingsKey.enhancementModel)
        return EnhancementModelLibrary.shared.installed.first { $0.rawValue == name }
    }

    func enqueue(detail: ComicDetailInfo, chapterIndexes: [Int], downloadsComments: Bool = false,
                 enhancementModel: ImageEnhancementModel? = nil) -> DownloadEnqueueResult {
        guard task(for: detail.item) == nil else {
            return .alreadyDownloading
        }

        let downloaded = downloadedChapterIndexes(for: detail.item)
        let validIndexes = chapterIndexes
            .filter { detail.chapters.indices.contains($0) }
            .filter { !downloaded.contains($0) }
        let filteredIndexes = filteredChapterIndexes(validIndexes, chapters: detail.chapters)
        let uniqueIndexes = Array(Set(filteredIndexes)).sorted()
        guard !uniqueIndexes.isEmpty else {
            return downloaded.count >= detail.chapters.count ? .alreadyDownloaded : .emptySelection
        }

        tasks.append(ComicDownloadTask(
            item: detail.item,
            chapters: detail.chapters,
            chapterIndexes: uniqueIndexes,
            detail: detail,
            downloadsComments: downloadsComments,
            enhancementModel: enhancementModel
        ))
        saveTasks()
        startIfNeeded()
        return .queued(uniqueIndexes.count)
    }

    func enqueue(item: ComicListItem, downloadsComments: Bool = false) -> DownloadEnqueueResult {
        guard task(for: item) == nil else {
            return .alreadyDownloading
        }

        if let record = record(for: item), record.isFullyDownloaded {
            return .alreadyDownloaded
        }

        tasks.append(ComicDownloadTask(
            item: item,
            downloadsComments: downloadsComments,
            enhancementModel: defaultEnhancementModel
        ))
        saveTasks()
        startIfNeeded()
        return .queued(0)
    }

    func enqueue(
        items: [ComicListItem],
        enhancementModel: ImageEnhancementModel?,
        downloadsComments: (ComicListItem) -> Bool
    ) -> [DownloadEnqueueResult] {
        guard !items.isEmpty else { return [] }

        var taskIDs = Set(tasks.map { downloadID(for: $0.item) })
        let completedRecordIDs = Set(records.lazy.filter(\.isFullyDownloaded).map(\.id))
        var queuedTasks: [ComicDownloadTask] = []
        queuedTasks.reserveCapacity(items.count)

        let results = items.map { item -> DownloadEnqueueResult in
            let id = downloadID(for: item)
            guard !taskIDs.contains(id) else {
                return .alreadyDownloading
            }
            guard !completedRecordIDs.contains(id) else {
                return .alreadyDownloaded
            }

            taskIDs.insert(id)
            queuedTasks.append(ComicDownloadTask(
                item: item,
                downloadsComments: downloadsComments(item),
                enhancementModel: enhancementModel
            ))
            return .queued(0)
        }

        guard !queuedTasks.isEmpty else { return results }
        tasks.append(contentsOf: queuedTasks)
        saveTasks()
        startIfNeeded()
        return results
    }

    func retry(_ task: ComicDownloadTask) {
        updateTask(task.id) { value in
            value.status = .queued
            value.errorMessage = nil
            value.currentChapterIndex = nil
            value.currentPageIndex = 0
            value.currentPageCount = 0
        }
        saveTasks()
        startIfNeeded()
    }

    func pause(_ task: ComicDownloadTask) {
        updateTask(task.id) { value in
            guard value.status == .queued || value.status == .downloading else { return }
            value.status = .paused
            value.errorMessage = nil
        }
        activeChildTasks[task.id]?.cancel()
        saveTasks()
    }

    func resume(_ task: ComicDownloadTask) {
        updateTask(task.id) { value in
            guard value.status == .paused else { return }
            value.status = .queued
            value.errorMessage = nil
            value.currentChapterIndex = nil
            value.currentPageIndex = 0
            value.currentPageCount = 0
        }
        saveTasks()
        startIfNeeded()
    }

    func pauseAll() {
        var didChange = false
        for index in tasks.indices where tasks[index].status == .queued || tasks[index].status == .downloading {
            tasks[index].status = .paused
            tasks[index].errorMessage = nil
            activeChildTasks[tasks[index].id]?.cancel()
            didChange = true
        }
        guard didChange else { return }
        saveTasks()
    }

    func resumeAll() {
        var didChange = false
        for index in tasks.indices where tasks[index].status == .paused {
            tasks[index].status = .queued
            tasks[index].errorMessage = nil
            tasks[index].currentChapterIndex = nil
            tasks[index].currentPageIndex = 0
            tasks[index].currentPageCount = 0
            didChange = true
        }
        guard didChange else { return }
        saveTasks()
        startIfNeeded()
    }

    func retryAllFailed() {
        var didChange = false
        for index in tasks.indices where tasks[index].status == .failed {
            tasks[index].status = .queued
            tasks[index].errorMessage = nil
            tasks[index].currentChapterIndex = nil
            tasks[index].currentPageIndex = 0
            tasks[index].currentPageCount = 0
            didChange = true
        }
        guard didChange else { return }
        saveTasks()
        startIfNeeded()
    }

    func prioritize(_ task: ComicDownloadTask) {
        guard let index = tasks.firstIndex(where: { $0.id == task.id }) else { return }
        var value = tasks.remove(at: index)
        let shouldRestartWorker = value.status != .downloading && workerTask != nil
        if value.status != .downloading {
            value.status = .queued
            value.errorMessage = nil
            value.currentChapterIndex = nil
            value.currentPageIndex = 0
            value.currentPageCount = 0
        }
        tasks.insert(value, at: 0)

        if shouldRestartWorker {
            for index in tasks.indices where tasks[index].status == .downloading {
                tasks[index].status = .queued
                tasks[index].errorMessage = nil
            }
        }

        saveTasks()
        if shouldRestartWorker {
            workerTask?.cancel()
        } else {
            startIfNeeded()
        }
    }

    func removeTask(_ task: ComicDownloadTask) {
        tasks.removeAll { $0.id == task.id }
        activeChildTasks[task.id]?.cancel()
        lastTaskProgressPublicationDates.removeValue(forKey: task.id)
        saveTasks()
    }

    func clearTasks() {
        guard !tasks.isEmpty else { return }
        tasks.removeAll()
        for childTask in activeChildTasks.values {
            childTask.cancel()
        }
        activeChildTasks.removeAll()
        lastTaskProgressPublicationDates.removeAll()
        saveTasks()
    }

    func removeRecord(_ record: DownloadRecord) {
        let directoryURL = comicDirectoryURLIfAvailable(for: record.item)
        records.removeAll { $0.id == record.id }
        PicaXSQLiteStore.deleteDownloadRecord(id: record.id)
        Self.removeDownloadDirectories([directoryURL].compactMap { $0 })
    }

    func removeRecords(withIDs ids: Set<String>) {
        guard !ids.isEmpty else { return }
        let removingRecords = records.filter { ids.contains($0.id) }
        guard !removingRecords.isEmpty else { return }
        let removingIDs = Set(removingRecords.map(\.id))
        let directoryURLs = removingRecords.compactMap { comicDirectoryURLIfAvailable(for: $0.item) }
        records.removeAll { removingIDs.contains($0.id) }
        PicaXSQLiteStore.deleteDownloadRecords(ids: removingIDs)
        Self.removeDownloadDirectories(directoryURLs)
    }

    func clearFinishedDownloads() {
        let directoryURLs = records.compactMap { comicDirectoryURLIfAvailable(for: $0.item) }
        records.removeAll()
        PicaXSQLiteStore.clearDownloadRecords()
        Self.removeDownloadDirectories(directoryURLs)
    }

    func reloadFromDefaults() {
        records = PicaXSQLiteStore.loadDownloadRecords()
        rebuildRecordIndex()
        tasks = Self.loadTasks(defaults: defaults, decoder: decoder)
        startIfNeeded()
        refreshProgressPresentation()
    }

    func refreshProgressPresentation() {
        #if os(iOS)
        lastProgressPresentationRefreshDate = Date()
        progressPresentationService.update(tasks: tasks)
        #endif
    }

    private func refreshProgressPresentationIfNeeded() {
        #if os(iOS)
        guard Date().timeIntervalSince(lastProgressPresentationRefreshDate) >= 1 else { return }
        refreshProgressPresentation()
        #endif
    }

    func storageUsage() async -> DownloadStorageUsage {
        let filesBytes = await Self.downloadsDirectorySize()
        let recordsBytes = await Task.detached(priority: .utility) {
            PicaXSQLiteStore.bytes(for: .downloadRecords)
        }.value
        return DownloadStorageUsage(
            filesBytes: filesBytes,
            recordsBytes: recordsBytes,
            tasksBytes: defaults.data(forKey: DownloadSettingsKey.tasks)?.count ?? 0
        )
    }

    func makeArchiveExport(for record: DownloadRecord) async throws -> DownloadArchiveExport {
        let storedFileNameTemplate = defaults.string(forKey: DownloadSettingsKey.archiveFileNameTemplate)
            ?? DownloadSettingsKey.defaultArchiveFileNameTemplate
        let fileNameTemplate = storedFileNameTemplate.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? DownloadSettingsKey.defaultArchiveFileNameTemplate
            : storedFileNameTemplate
        return try await Self.makeArchiveExport(for: record, fileNameTemplate: fileNameTemplate)
    }

    func makePDFExport(for record: DownloadRecord) async throws -> DownloadPDFExport {
        let storedFileNameTemplate = defaults.string(forKey: DownloadSettingsKey.archiveFileNameTemplate)
            ?? DownloadSettingsKey.defaultArchiveFileNameTemplate
        let fileNameTemplate = storedFileNameTemplate.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? DownloadSettingsKey.defaultArchiveFileNameTemplate
            : storedFileNameTemplate
        return try await Self.makePDFExport(for: record, fileNameTemplate: fileNameTemplate)
    }

    private func startIfNeeded() {
        #if os(iOS)
        if backgroundExecutionExpired, UIApplication.shared.applicationState != .active {
            return
        }
        #endif
        guard workerTask == nil else { return }
        guard tasks.contains(where: { $0.status.canRun }) else { return }
        let token = UUID()
        workerTaskToken = token
        workerTask = Task { [weak self] in
            await self?.processQueue(token: token)
        }
    }

    private func processQueue(token: UUID) async {
        defer {
            if workerTaskToken == token {
                workerTask = nil
                workerTaskToken = nil
                if tasks.contains(where: { $0.status.canRun }) {
                    startIfNeeded()
                }
            }
        }

        await withTaskGroup(of: String.self) { group in
            var activeTaskIDs = Set<String>()

            @MainActor
            func launchTask(_ taskID: String) {
                activeTaskIDs.insert(taskID)
                let child = Task<Void, Never> { [weak self] in
                    await self?.runTask(id: taskID)
                }
                activeChildTasks[taskID] = child
                group.addTask {
                    await withTaskCancellationHandler {
                        await child.value
                    } onCancel: {
                        child.cancel()
                    }
                    return taskID
                }
            }

            while activeTaskIDs.count < maxConcurrentDownloads,
                  let taskID = nextQueuedDownloadTaskID(excluding: activeTaskIDs) {
                launchTask(taskID)
            }

            while let completedTaskID = await group.next() {
                activeTaskIDs.remove(completedTaskID)
                activeChildTasks.removeValue(forKey: completedTaskID)
                lastTaskProgressPublicationDates.removeValue(forKey: completedTaskID)

                if Task.isCancelled {
                    group.cancelAll()
                    continue
                }

                while activeTaskIDs.count < maxConcurrentDownloads,
                      let taskID = nextQueuedDownloadTaskID(excluding: activeTaskIDs) {
                    launchTask(taskID)
                }
            }
        }
    }

    private func nextQueuedDownloadTaskID(excluding activeTaskIDs: Set<String>) -> String? {
        tasks.first { $0.status.canRun && !activeTaskIDs.contains($0.id) }?.id
    }

    private func refreshBackgroundExecution() {
        #if os(iOS)
        guard UIApplication.shared.applicationState != .active,
              !backgroundExecutionExpired else {
            backgroundExecution.end()
            return
        }
        backgroundExecution.update(keepsRunning: tasks.contains(where: { $0.status == .queued || $0.status == .downloading }))
        #endif
    }

    #if os(iOS)
    private func handleBackgroundExecutionExpired() {
        backgroundExecutionExpired = true
        workerTask?.cancel()
        workerTask = nil
        workerTaskToken = nil
        for childTask in activeChildTasks.values {
            childTask.cancel()
        }
        activeChildTasks.removeAll()
        for index in tasks.indices where tasks[index].status == .downloading {
            tasks[index].status = .queued
            tasks[index].currentChapterIndex = nil
            tasks[index].currentPageIndex = 0
            tasks[index].currentPageCount = 0
        }
        saveTasks()
    }
    #endif

    private var maxConcurrentDownloads: Int {
        let storedValue = defaults.object(forKey: DownloadSettingsKey.concurrentDownloadCount) == nil
            ? 1
            : defaults.integer(forKey: DownloadSettingsKey.concurrentDownloadCount)
        return min(max(storedValue, 1), 20)
    }

    private var maxConcurrentImageDownloads: Int {
        let storedValue = defaults.object(forKey: DownloadSettingsKey.concurrentImageDownloadCount) == nil
            ? 3
            : defaults.integer(forKey: DownloadSettingsKey.concurrentImageDownloadCount)
        return min(max(storedValue, 1), 20)
    }

    private var downloadChapterTitleBlocker: DownloadChapterTitleBlocker {
        DownloadChapterTitleBlocker(rawKeywords: defaults.string(forKey: DownloadSettingsKey.chapterTitleBlockingKeywords))
    }

    private func filteredChapterIndexes<S: Sequence>(_ indexes: S, chapters: [ComicChapter]) -> [Int] where S.Element == Int {
        let blocker = downloadChapterTitleBlocker
        return indexes.filter { index in
            guard chapters.indices.contains(index) else { return false }
            return blocker.allows(chapters[index])
        }
    }

    private func runTask(id: String) async {
        guard let task = tasks.first(where: { $0.id == id }) else { return }
        guard task.status.canRun else { return }
        updateTask(id) { value in
            value.status = .downloading
            value.startedAt = Date()
            value.errorMessage = nil
        }
        saveTasks()

        do {
            let account = accountProvider?(task.item.platform)
            guard let preparedTask = try await prepareTaskForDownload(id: id, account: account) else { return }
            let metadata = await loadMetadata(for: preparedTask, account: account)
            let runnableChapterIndexes = filteredChapterIndexes(preparedTask.chapterIndexes, chapters: preparedTask.chapters)
            guard !runnableChapterIndexes.isEmpty else {
                tasks.removeAll { $0.id == id }
                saveTasks()
                return
            }
            if runnableChapterIndexes != preparedTask.chapterIndexes {
                updateTask(id) { value in
                    value.chapterIndexes = runnableChapterIndexes
                    value.completedChapterIndexes.formIntersection(runnableChapterIndexes)
                }
                saveTasks()
            }

            for chapterIndex in runnableChapterIndexes {
                try Task.checkCancellation()
                try checkTaskCanContinue(id)
                guard preparedTask.chapters.indices.contains(chapterIndex) else { continue }
                if tasks.first(where: { $0.id == id })?.completedChapterIndexes.contains(chapterIndex) == true {
                    continue
                }

                let chapter = preparedTask.chapters[chapterIndex]
                updateTask(id) { value in
                    value.currentChapterIndex = chapterIndex
                    value.currentPageIndex = 0
                    value.currentPageCount = 0
                }
                saveTasks()

                let images = try await contentService.loadChapterImages(
                    item: preparedTask.item,
                    chapter: chapter,
                    account: account
                )
                let chapterComments = preparedTask.downloadsComments
                    ? await loadChapterCommentsIfPossible(item: preparedTask.item, chapter: chapter, account: account)
                    : []
                let downloadedChapter = try await downloadChapter(
                    item: preparedTask.item,
                    chapter: chapter,
                    chapterIndex: chapterIndex,
                    images: images,
                    comments: chapterComments,
                    enhancementModel: preparedTask.enhancementModel,
                    taskID: id
                )
                appendDownloadedChapter(
                    item: preparedTask.item,
                    totalChapterCount: preparedTask.chapters.count,
                    chapter: downloadedChapter,
                    detail: metadata.detail,
                    comments: metadata.comments,
                    coverFileName: metadata.coverFileName
                )
                updateTask(id) { value in
                    value.completedChapterIndexes.insert(chapterIndex)
                    value.currentPageIndex = images.count
                    value.currentPageCount = images.count
                }
                saveTasks()
            }

            tasks.removeAll { $0.id == id }
            saveTasks()
        } catch where error.isTaskCancellation {
            if tasks.first(where: { $0.id == id })?.status == .downloading {
                updateTask(id) { value in
                    value.status = .queued
                    value.errorMessage = nil
                }
                saveTasks()
            }
        } catch DownloadTaskControlError.stopped {
            saveTasks()
        } catch {
            updateTask(id) { value in
                value.status = .failed
                value.errorMessage = error.localizedDescription
            }
            saveTasks()
        }
    }

    private func prepareTaskForDownload(id: String, account: PlatformAccount?) async throws -> ComicDownloadTask? {
        guard let task = tasks.first(where: { $0.id == id }) else { return nil }
        guard task.needsChapterResolution else { return task }

        try checkTaskCanContinue(id)
        let detail = try await contentService.loadDetail(item: task.item, account: account)
        try checkTaskCanContinue(id)

        let downloaded = downloadedChapterIndexes(for: detail.item)
        let indexes = filteredChapterIndexes(
            detail.chapters.indices.filter { !downloaded.contains($0) },
            chapters: detail.chapters
        )
        guard !indexes.isEmpty else {
            tasks.removeAll { $0.id == id }
            saveTasks()
            return nil
        }

        updateTask(id) { value in
            value.chapters = detail.chapters
            value.chapterIndexes = indexes
            value.detail = detail
        }
        saveTasks()
        return tasks.first { $0.id == id }
    }

    private func loadMetadata(
        for task: ComicDownloadTask,
        account: PlatformAccount?
    ) async -> (detail: ComicDetailInfo?, comments: [ComicComment], coverFileName: String?) {
        let detail: ComicDetailInfo?
        if let storedDetail = task.detail {
            detail = storedDetail
        } else {
            detail = try? await contentService.loadDetail(item: task.item, account: account)
        }
        let coverFileName = await downloadCoverIfNeeded(item: task.item)
        let comments = task.downloadsComments ? await loadCommentsIfPossible(item: task.item, account: account) : []
        return (detail, comments, coverFileName)
    }

    private func loadCommentsIfPossible(item: ComicListItem, account: PlatformAccount?) async -> [ComicComment] {
        guard item.supportsComments else { return [] }
        return (try? await contentService.loadComments(item: item, account: account)) ?? []
    }

    private func loadChapterCommentsIfPossible(
        item: ComicListItem,
        chapter: ComicChapter,
        account: PlatformAccount?
    ) async -> [ComicComment] {
        guard item.supportsComments, contentService.supportsChapterComments(platform: item.platform) else {
            return []
        }
        var comments: [ComicComment] = []
        var seenIDs = Set<String>()
        let supportsPagination = item.platform == .picacg || item.platform == .jmComic
        let maxPages = supportsPagination ? 20 : 1

        for page in 1...maxPages {
            guard !Task.isCancelled else { break }
            guard let pageComments = try? await contentService.loadChapterComments(
                item: item,
                chapter: chapter,
                account: account,
                page: page
            ), !pageComments.isEmpty else {
                break
            }

            let newComments = pageComments.filter { seenIDs.insert($0.id).inserted }
            comments.append(contentsOf: newComments)
            guard supportsPagination, !newComments.isEmpty else { break }
        }

        return comments
    }

    private func downloadCoverIfNeeded(item: ComicListItem) async -> String? {
        guard !item.coverURLString.isEmpty,
              let directoryURL = try? comicDirectory(for: item) else {
            return nil
        }

        let fileName = "cover.jpg"
        let url = directoryURL.appendingPathComponent(fileName)
        if fileManager.fileExists(atPath: url.path) {
            return fileName
        }

        guard let data = try? await loadImageDataWithRetry(urlString: item.coverURLString) else {
            return nil
        }

        do {
            try await Self.write(data, to: url)
            return fileName
        } catch {
            return nil
        }
    }

    private func downloadChapter(
        item: ComicListItem,
        chapter: ComicChapter,
        chapterIndex: Int,
        images: [ComicChapterImage],
        comments: [ComicComment],
        enhancementModel: ImageEnhancementModel?,
        taskID: String
    ) async throws -> DownloadedChapterRecord {
        let directoryURL = try chapterDirectory(for: item, chapter: chapter, index: chapterIndex)
        var totalBytes: Int64 = 0
        let imageConcurrency = min(maxConcurrentImageDownloads, max(images.count, 1))
        var nextPageIndex = 0
        var completedPageCount = 0
        var pendingDownloadedBytes: Int64 = 0

        try await withThrowingTaskGroup(of: DownloadedImagePageResult.self) { group in
            func enqueueNextPage() {
                guard nextPageIndex < images.count else { return }
                let pageIndex = nextPageIndex
                let urlString = images[pageIndex].urlString
                nextPageIndex += 1

                group.addTask { [weak self] in
                    guard let self else { throw CancellationError() }
                    return try await self.downloadChapterImage(
                        urlString: urlString,
                        pageIndex: pageIndex,
                        directoryURL: directoryURL,
                        taskID: taskID
                    )
                }
            }

            for _ in 0..<imageConcurrency {
                enqueueNextPage()
            }

            while let result = try await group.next() {
                // Release network buffers before inference and queue only one page per book.
                if let enhancementModel {
                    _ = await ReaderImageEnhancer.shared.processPage(result.pageURL, model: enhancementModel)
                    try Task.checkCancellation()
                    try checkTaskCanContinue(taskID)
                }
                totalBytes += Int64(result.byteCount)
                completedPageCount += 1
                pendingDownloadedBytes += Int64(result.byteCount)
                let now = Date()
                let lastPublished = lastTaskProgressPublicationDates[taskID] ?? .distantPast
                let shouldPublishProgress = completedPageCount == images.count
                    || now.timeIntervalSince(lastPublished) >= 0.25
                if shouldPublishProgress {
                    updateTask(taskID) { value in
                        value.currentPageIndex = completedPageCount
                        value.currentPageCount = images.count
                        value.downloadedBytes += pendingDownloadedBytes
                    }
                    pendingDownloadedBytes = 0
                    lastTaskProgressPublicationDates[taskID] = now
                    refreshProgressPresentationIfNeeded()
                }
                enqueueNextPage()
            }
        }

        if enhancementModel != nil {
            totalBytes = await Task.detached(priority: .utility) { Self.directorySize(at: directoryURL) }.value
            try Task.checkCancellation()
            try checkTaskCanContinue(taskID)
        }
        return DownloadedChapterRecord(
            index: chapterIndex,
            chapter: chapter,
            pageCount: images.count,
            bytes: totalBytes,
            comments: comments,
            downloadedAt: Date()
        )
    }

    private func downloadChapterImage(
        urlString: String,
        pageIndex: Int,
        directoryURL: URL,
        taskID: String
    ) async throws -> DownloadedImagePageResult {
        try Task.checkCancellation()
        try checkTaskCanContinue(taskID)
        let startedAt = Date()
        let downloadedData = try await loadImageDataWithRetry(urlString: urlString)
        try Task.checkCancellation()
        try checkTaskCanContinue(taskID)
        let storageImage: JmImageScrambler.DecodedStorageImage
        if tasks.first(where: { $0.id == taskID })?.item.platform == .jmComic,
           let imageURL = URL.picaxResolved(from: urlString) {
            storageImage = try await Self.decodeJmImageForStorage(data: downloadedData, url: imageURL)
        } else {
            storageImage = JmImageScrambler.DecodedStorageImage(data: downloadedData, fileExtension: nil)
        }
        try Task.checkCancellation()
        try checkTaskCanContinue(taskID)
        let pageURL = directoryURL.appendingPathComponent(
            fileName(
                for: urlString,
                pageIndex: pageIndex,
                preferredExtension: storageImage.fileExtension
            )
        )
        try await Self.write(storageImage.data, to: pageURL)
        try await throttleIfNeeded(downloadedBytes: downloadedData.count, startedAt: startedAt)
        return DownloadedImagePageResult(pageURL: pageURL, byteCount: storageImage.data.count)
    }

    private func checkTaskCanContinue(_ id: String) throws {
        guard tasks.first(where: { $0.id == id })?.status == .downloading else {
            throw DownloadTaskControlError.stopped
        }
    }

    func loadImageDataWithRetry(urlString: String, bypassesCache: Bool = false) async throws -> Data {
        let storedRetryCount = defaults.object(forKey: DownloadSettingsKey.imageRetryCount) == nil
            ? 2
            : defaults.integer(forKey: DownloadSettingsKey.imageRetryCount)
        let attempts = min(max(storedRetryCount, 0), 8) + 1
        var lastError: Error?

        for attempt in 0..<attempts {
            do {
                return try await contentService.loadImageData(
                    urlString: urlString,
                    storesInCache: !bypassesCache && readsImagesFromCache
                )
            } catch {
                if error.isTaskCancellation {
                    throw error
                }
                lastError = error
                guard attempt < attempts - 1 else { break }
                try await Task.sleep(nanoseconds: 500_000_000)
            }
        }

        throw lastError ?? ComicContentError.invalidResponse("图片下载失败。")
    }

    private var readsImagesFromCache: Bool {
        defaults.object(forKey: DownloadSettingsKey.readsImagesFromCache) == nil
            ? true
            : defaults.bool(forKey: DownloadSettingsKey.readsImagesFromCache)
    }

    func throttleIfNeeded(downloadedBytes: Int, startedAt: Date) async throws {
        guard defaults.bool(forKey: DownloadSettingsKey.speedLimitEnabled) else { return }
        let storedLimit = defaults.object(forKey: DownloadSettingsKey.speedLimitKBPerSecond) == nil
            ? 1024
            : defaults.integer(forKey: DownloadSettingsKey.speedLimitKBPerSecond)
        let limit = min(max(storedLimit, 64), 10240)
        let expectedDuration = Double(downloadedBytes) / Double(limit * 1024)
        let elapsed = Date().timeIntervalSince(startedAt)
        guard expectedDuration > elapsed else { return }
        try await Task.sleep(nanoseconds: UInt64((expectedDuration - elapsed) * 1_000_000_000))
    }

    func updateEnhancedChapterSizes(_ sizes: [Int: Int64], recordID: String) {
        guard !sizes.isEmpty, let index = records.firstIndex(where: { $0.id == recordID }) else { return }
        var record = records[index]
        for i in record.chapters.indices {
            if let bytes = sizes[record.chapters[i].index] {
                record.chapters[i].bytes = bytes
            }
        }
        record.totalBytes = record.chapters.reduce(0) { $0 + $1.bytes }
        records[index] = record
        PicaXSQLiteStore.upsertDownloadRecord(record)
    }

    func appendDownloadedChapter(
        item: ComicListItem,
        totalChapterCount: Int,
        chapter: DownloadedChapterRecord,
        detail: ComicDetailInfo?,
        comments: [ComicComment],
        coverFileName: String?
    ) {
        let id = downloadID(for: item)
        var record = records.first { $0.id == id } ?? DownloadRecord(
            item: item,
            chapters: [],
            totalChapterCount: totalChapterCount,
            totalBytes: 0,
            directoryName: directoryName(for: item),
            coverFileName: nil,
            detail: nil,
            comments: [],
            updatedAt: Date()
        )
        record.totalChapterCount = totalChapterCount
        record.directoryName = directoryName(for: item)
        record.chapters.removeAll { $0.index == chapter.index }
        record.chapters.append(chapter)
        record.chapters.sort { $0.index < $1.index }
        record.totalBytes = record.chapters.reduce(0) { $0 + $1.bytes }
        if let detail {
            record.detail = detail
        }
        if !comments.isEmpty {
            record.comments = comments
        }
        if let coverFileName {
            record.coverFileName = coverFileName
        }
        record.updatedAt = Date()

        var nextRecords = records
        nextRecords.removeAll { $0.id == id }
        nextRecords.insert(record, at: 0)
        nextRecords.sort { $0.updatedAt > $1.updatedAt }
        records = nextRecords
        PicaXSQLiteStore.upsertDownloadRecord(record)
    }

    private func updateTask(_ id: String, update: (inout ComicDownloadTask) -> Void) {
        guard let index = tasks.firstIndex(where: { $0.id == id }) else { return }
        update(&tasks[index])
    }

    private func saveTasks() {
        let persistedTasks = tasks.map { task -> ComicDownloadTask in
            var value = task
            if value.status == .downloading {
                value.status = .queued
                value.currentChapterIndex = nil
                value.currentPageIndex = 0
                value.currentPageCount = 0
            }
            return value
        }
        guard let data = try? encoder.encode(persistedTasks) else { return }
        defaults.set(data, forKey: DownloadSettingsKey.tasks)
        refreshProgressPresentation()
        refreshBackgroundExecution()
    }

    private static func loadTasks(defaults: UserDefaults, decoder: JSONDecoder) -> [ComicDownloadTask] {
        guard let data = defaults.data(forKey: DownloadSettingsKey.tasks),
              let tasks = try? decoder.decode([ComicDownloadTask].self, from: data) else {
            return []
        }
        return tasks.map { task in
            var value = task
            if value.status == .downloading {
                value.status = .queued
                value.currentChapterIndex = nil
                value.currentPageIndex = 0
                value.currentPageCount = 0
            }
            return value
        }
    }

    func comicDirectory(for item: ComicListItem) throws -> URL {
        let directoryURL = try downloadsRootURL()
            .appendingPathComponent(item.platform.id, isDirectory: true)
            .appendingPathComponent(Self.safeFileName("\(item.id)-\(item.title)"), isDirectory: true)
        try fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        return directoryURL
    }

    func localComicDirectoryURL(for record: DownloadRecord) -> URL? {
        comicDirectoryURLIfAvailable(for: record.item)
    }

    func downloadsRootDirectoryURL() -> URL? {
        try? downloadsRootURL()
    }

    private func comicDirectoryURLIfAvailable(for item: ComicListItem) -> URL? {
        guard let rootURL = Self.downloadsRootURLIfAvailable(fileManager: fileManager) else {
            return nil
        }
        return rootURL
            .appendingPathComponent(item.platform.id, isDirectory: true)
            .appendingPathComponent(Self.safeFileName("\(item.id)-\(item.title)"), isDirectory: true)
    }

    func chapterDirectory(for item: ComicListItem, chapter: ComicChapter, index: Int) throws -> URL {
        let chapterURL = try comicDirectory(for: item)
            .appendingPathComponent(String(format: "%03d-%@", index + 1, Self.safeFileName(chapter.title)), isDirectory: true)
        try fileManager.createDirectory(at: chapterURL, withIntermediateDirectories: true)
        return chapterURL
    }

    private func downloadsRootURL() throws -> URL {
        try Self.downloadsRootURL(fileManager: fileManager)
    }

    private nonisolated static func downloadsRootURL(fileManager: FileManager = .default) throws -> URL {
        guard let baseURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            throw ComicContentError.invalidResponse("无法访问应用支持目录。")
        }
        let rootURL = baseURL
            .appendingPathComponent("PicaX", isDirectory: true)
            .appendingPathComponent("Downloads", isDirectory: true)
        try fileManager.createDirectory(at: rootURL, withIntermediateDirectories: true)
        return rootURL
    }

    private nonisolated static func downloadsRootURLIfAvailable(fileManager: FileManager = .default) -> URL? {
        guard let baseURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        return baseURL
            .appendingPathComponent("PicaX", isDirectory: true)
            .appendingPathComponent("Downloads", isDirectory: true)
    }

    private nonisolated static func removeDownloadDirectories(_ directoryURLs: [URL]) {
        guard !directoryURLs.isEmpty else { return }
        Task.detached(priority: .utility) {
            for directoryURL in directoryURLs {
                try? FileManager.default.removeItem(at: directoryURL)
            }
        }
    }

    private nonisolated static func downloadsDirectorySize() async -> Int64 {
        await Task.detached(priority: .utility) {
            guard let rootURL = try? downloadsRootURL() else { return 0 }
            return directorySize(at: rootURL)
        }.value
    }

    nonisolated static func directorySize(at rootURL: URL, fileManager: FileManager = .default) -> Int64 {
        guard let enumerator = fileManager.enumerator(
            at: rootURL,
            includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else {
            return 0
        }

        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            let values = try? fileURL.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
            guard values?.isRegularFile == true else { continue }
            total += Int64(values?.fileSize ?? 0)
        }
        return total
    }

    func directoryName(for item: ComicListItem) -> String {
        Self.directoryName(for: item)
    }

    nonisolated static func directoryName(for item: ComicListItem) -> String {
        "\(item.platform.rawValue)/\(safeFileName("\(item.id)-\(item.title)"))"
    }

    func fileName(
        for urlString: String,
        pageIndex: Int,
        preferredExtension: String? = nil
    ) -> String {
        let ext = preferredExtension ?? URL.picaxResolved(from: urlString)?.pathExtension
        let normalizedExt = ext?.isEmpty == false ? ext! : "jpg"
        return String(format: "%04d.%@", pageIndex + 1, normalizedExt)
    }

    nonisolated static func isImageFile(_ url: URL) -> Bool {
        switch url.pathExtension.lowercased() {
        case "jpg", "jpeg", "png", "webp", "gif":
            true
        default:
            false
        }
    }

    private func downloadID(for item: ComicListItem) -> String {
        "\(item.platform.id)-\(item.id)"
    }

    nonisolated static func localChapterImages(
        item: ComicListItem,
        chapter: ComicChapter,
        chapterIndex: Int
    ) async -> [ComicChapterImage] {
        await Task.detached(priority: .utility) {
            guard let directoryURL = try? chapterDirectoryURL(item: item, chapter: chapter, index: chapterIndex),
                  let pages = try? EnhancedPageStore.pages(in: directoryURL) else { return [] }
            return pages
                .enumerated()
                .map { pageIndex, url in
                    ComicChapterImage(id: "\(chapter.id)-local-\(pageIndex + 1)", urlString: url.absoluteString)
                }
        }.value
    }

    nonisolated static func chapterDirectoryURL(item: ComicListItem, chapter: ComicChapter, index: Int) throws -> URL {
        try downloadsRootURL()
            .appendingPathComponent(item.platform.rawValue, isDirectory: true)
            .appendingPathComponent(safeFileName("\(item.id)-\(item.title)"), isDirectory: true)
            .appendingPathComponent(String(format: "%03d-%@", index + 1, safeFileName(chapter.title)), isDirectory: true)
    }

    nonisolated static func write(_ data: Data, to url: URL) async throws {
        let task = Task.detached(priority: .utility) {
            try Task.checkCancellation()
            try data.write(to: url, options: .atomic)
            if EnhancedPageStore.hasCopies(in: url.deletingLastPathComponent()) {
                try EnhancedPageStore.removeCopies(for: url)
            }
            try Task.checkCancellation()
        }
        try await withTaskCancellationHandler {
            try await task.value
        } onCancel: {
            task.cancel()
        }
    }

    nonisolated static func decodeJmImageForStorage(
        data: Data,
        url: URL
    ) async throws -> JmImageScrambler.DecodedStorageImage {
        let task = Task.detached(priority: .utility) {
            try Task.checkCancellation()
            let decoded = try JmImageScrambler.decodedDataForStorage(data: data, url: url)
            try Task.checkCancellation()
            return decoded
        }
        return try await withTaskCancellationHandler {
            try await task.value
        } onCancel: {
            task.cancel()
        }
    }

    private nonisolated static func makeArchiveExport(for record: DownloadRecord, fileNameTemplate: String) async throws -> DownloadArchiveExport {
        try await Task.detached(priority: .utility) {
            let imageURLs = try exportImageURLs(for: record)
            let entries = imageURLs.enumerated().map { pageIndex, fileURL in
                StreamingZipEntry(sourceURL: fileURL, archivePath: archiveFileName(pageNumber: pageIndex + 1, sourceURL: fileURL))
            }
            guard !entries.isEmpty else { throw DownloadArchiveExportError.noImages }

            let fileName = archiveFileName(for: record, template: fileNameTemplate)
            let temporaryDirectoryURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("PicaX-\(UUID().uuidString)", isDirectory: true)
            try FileManager.default.createDirectory(at: temporaryDirectoryURL, withIntermediateDirectories: true)
            let outputURL = temporaryDirectoryURL.appendingPathComponent(fileName)
            try StreamingZipArchive.write(entries: entries, to: outputURL)
            return DownloadArchiveExport(fileURL: outputURL, fileName: fileName)
        }.value
    }

    private nonisolated static func makePDFExport(for record: DownloadRecord, fileNameTemplate: String) async throws -> DownloadPDFExport {
        try await Task.detached(priority: .utility) {
            let imageURLs = try exportImageURLs(for: record)
            guard !imageURLs.isEmpty else { throw DownloadPDFExportError.noImages }

            let fileName = pdfFileName(for: record, template: fileNameTemplate)
            let temporaryDirectoryURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("PicaX-\(UUID().uuidString)", isDirectory: true)
            try FileManager.default.createDirectory(at: temporaryDirectoryURL, withIntermediateDirectories: true)
            let outputURL = temporaryDirectoryURL.appendingPathComponent(fileName)
            try writePDF(imageURLs: imageURLs, to: outputURL)
            return DownloadPDFExport(fileURL: outputURL, fileName: fileName)
        }.value
    }

    private nonisolated static func exportImageURLs(for record: DownloadRecord) throws -> [URL] {
        var imageURLs: [URL] = []

        for chapter in record.chapters.sorted(by: { $0.index < $1.index }) {
            let directory = try chapterDirectoryURL(item: record.item, chapter: chapter.chapter, index: chapter.index)
            if let pages = try? EnhancedPageStore.pages(in: directory) {
                imageURLs.append(contentsOf: pages)
            }
        }

        return imageURLs
    }

    private nonisolated static func writePDF(imageURLs: [URL], to outputURL: URL) throws {
        try? FileManager.default.removeItem(at: outputURL)
        guard let consumer = CGDataConsumer(url: outputURL as CFURL),
              let context = CGContext(consumer: consumer, mediaBox: nil, nil) else {
            throw DownloadPDFExportError.invalidOutput
        }

        var pageCount = 0
        do {
            for imageURL in imageURLs {
                try Task.checkCancellation()
                try autoreleasepool {
                    guard let imageSource = CGImageSourceCreateWithURL(imageURL as CFURL, nil),
                          let image = CGImageSourceCreateImageAtIndex(imageSource, 0, nil) else {
                        throw DownloadPDFExportError.unreadableImage(imageURL.lastPathComponent)
                    }

                    let pageWidth = max(CGFloat(image.width), 1)
                    let pageHeight = max(CGFloat(image.height), 1)
                    var mediaBox = CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight)
                    context.beginPage(mediaBox: &mediaBox)
                    context.draw(image, in: mediaBox)
                    context.endPage()
                    pageCount += 1
                }
            }
        } catch {
            context.closePDF()
            try? FileManager.default.removeItem(at: outputURL)
            throw error
        }

        context.closePDF()
        guard pageCount > 0 else {
            try? FileManager.default.removeItem(at: outputURL)
            throw DownloadPDFExportError.noImages
        }
    }

    private nonisolated static func cleanupStaleExportDirectories(maxAge: TimeInterval = 2 * 60 * 60) {
        Task.detached(priority: .utility) {
            let fileManager = FileManager.default
            let tempRoot = fileManager.temporaryDirectory
            guard let items = try? fileManager.contentsOfDirectory(
                at: tempRoot,
                includingPropertiesForKeys: [.contentModificationDateKey, .isDirectoryKey],
                options: [.skipsHiddenFiles]
            ) else {
                return
            }

            let cutoff = Date().addingTimeInterval(-maxAge)
            for url in items where url.lastPathComponent.hasPrefix("PicaX-") {
                let values = try? url.resourceValues(forKeys: [.contentModificationDateKey, .isDirectoryKey])
                guard values?.isDirectory == true,
                      let modifiedAt = values?.contentModificationDate,
                      modifiedAt < cutoff else {
                    continue
                }
                try? fileManager.removeItem(at: url)
            }
        }
    }

    private nonisolated static func archiveFileName(pageNumber: Int, sourceURL: URL) -> String {
        let ext = sourceURL.pathExtension.trimmingCharacters(in: .whitespacesAndNewlines)
        return ext.isEmpty ? "\(pageNumber)" : "\(pageNumber).\(ext.lowercased())"
    }

    private nonisolated static func archiveFileName(for record: DownloadRecord, template: String) -> String {
        exportFileName(for: record, template: template, pathExtension: "zip")
    }

    private nonisolated static func pdfFileName(for record: DownloadRecord, template: String) -> String {
        exportFileName(for: record, template: template, pathExtension: "pdf")
    }

    private nonisolated static func exportFileName(for record: DownloadRecord, template: String, pathExtension: String) -> String {
        let trimmedTemplate = template.trimmingCharacters(in: .whitespacesAndNewlines)
        let effectiveTemplate = trimmedTemplate.isEmpty ? "{title}" : trimmedTemplate
        let renderedName = effectiveTemplate
            .replacingOccurrences(of: "{title}", with: record.item.title)
            .replacingOccurrences(of: "{id}", with: record.item.id)
            .replacingOccurrences(of: "{platform}", with: archivePlatformTitle(for: record.item.platform))
            .replacingOccurrences(of: "{date}", with: archiveExportDateString())

        var baseName = safeFileName(renderedName)
        for knownExtension in ["zip", "pdf"] {
            let suffix = ".\(knownExtension)"
            if baseName.lowercased().hasSuffix(suffix) {
                baseName.removeLast(suffix.count)
                baseName = safeFileName(baseName)
                break
            }
        }
        return "\(baseName).\(pathExtension)"
    }

    private nonisolated static func archiveExportDateString() -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd"
        return formatter.string(from: Date())
    }

    private nonisolated static func archivePlatformTitle(for platform: ComicPlatform) -> String {
        platform.title
    }

    nonisolated static func safeFileName(_ value: String) -> String {
        let invalidCharacters = CharacterSet(charactersIn: "/\\?%*|\"<>:")
            .union(.newlines)
            .union(.controlCharacters)
        let cleaned = value
            .components(separatedBy: invalidCharacters)
            .joined(separator: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? "untitled" : String(cleaned.prefix(80))
    }
}

private struct StreamingZipEntry {
    let sourceURL: URL
    let archivePath: String
}

private enum StreamingZipArchive {
    nonisolated static func write(entries: [StreamingZipEntry], to outputURL: URL) throws {
        guard entries.count <= Int(UInt16.max) else {
            throw DownloadArchiveExportError.tooManyEntries
        }

        try? FileManager.default.removeItem(at: outputURL)
        let archive = try Archive(url: outputURL, accessMode: .create)
        do {
            for entry in entries {
                try Task.checkCancellation()
                try validate(path: entry.archivePath)
                try archive.addEntry(
                    with: entry.archivePath,
                    fileURL: entry.sourceURL,
                    compressionMethod: .deflate,
                    bufferSize: 64 * 1024
                )
            }
        } catch {
            try? FileManager.default.removeItem(at: outputURL)
            throw error
        }
    }

    private nonisolated static func validate(path: String) throws {
        guard !path.isEmpty,
              !path.hasPrefix("/"),
              !path.contains("\\"),
              !path.split(separator: "/", omittingEmptySubsequences: false).contains(where: {
                  $0.isEmpty || $0 == "." || $0 == ".."
              }) else {
            throw DownloadArchiveExportError.invalidArchivePath
        }
    }
}
