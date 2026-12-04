import Combine
import Foundation

struct ReadingHistoryRecord: Identifiable, Equatable, Codable, Sendable {
    let item: ComicListItem
    var viewedAt: Date
    var progress: ReadingProgress?

    private enum CodingKeys: String, CodingKey {
        case item
        case viewedAt
        case progress
    }

    nonisolated init(item: ComicListItem, viewedAt: Date, progress: ReadingProgress?) {
        self.item = item
        self.viewedAt = viewedAt
        self.progress = progress
    }

    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        item = try container.decode(ComicListItem.self, forKey: .item)
        viewedAt = try container.decode(Date.self, forKey: .viewedAt)
        progress = try container.decodeIfPresent(ReadingProgress.self, forKey: .progress)
    }

    nonisolated func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(item, forKey: .item)
        try container.encode(viewedAt, forKey: .viewedAt)
        try container.encodeIfPresent(progress, forKey: .progress)
    }

    var id: String {
        item.readingHistoryID
    }

    var viewedAtText: String {
        Self.relativeFormatter.localizedString(for: viewedAt, relativeTo: Date())
    }

    var detailTimeText: String {
        Self.detailFormatter.string(from: viewedAt)
    }

    var progressText: String {
        guard let progress else { return "查看过详情" }
        switch progress.status {
        case .viewed:
            return "查看过详情"
        case .reading:
            return "读到 E\(progress.chapterIndex + 1) · P\(progress.pageIndex + 1)"
        case .finished:
            return "已读完 · \(progress.totalPages) 页"
        }
    }

    var isReadingRecord: Bool {
        guard let progress else { return false }
        return progress.status != .viewed
    }

    private static let relativeFormatter: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter
    }()

    private static let detailFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }()
}

nonisolated struct ReadingProgress: Equatable, Codable, Sendable {
    var status: ReadingProgressStatus
    var chapterIndex: Int
    var pageIndex: Int
    var totalPages: Int
    var totalChapters: Int
    var readChapterIndexes: Set<Int>
    var updatedAt: Date
}

nonisolated enum ReadingProgressStatus: String, Codable, Sendable {
    case viewed
    case reading
    case finished
}

@MainActor
final class ReadingHistoryService: ObservableObject {
    enum Key {
        nonisolated static let records = "picax.readingHistory.records"
        static let isEnabled = "settings.history.isEnabled"
        static let homeLimit = "settings.history.homeLimit"
        static let maxRecords = "settings.history.maxRecords"
    }

    @Published private(set) var records: [ReadingHistoryRecord] = [] {
        didSet {
            rebuildIndexes()
        }
    }

    private let defaults: UserDefaults
    private var recordsByID: [String: ReadingHistoryRecord] = [:]
    private var readingRecordsByID: [String: ReadingHistoryRecord] = [:]
    private(set) var snapshotRevision = 0

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if defaults.object(forKey: Key.isEnabled) == nil {
            defaults.set(true, forKey: Key.isEnabled)
        }
        if defaults.object(forKey: Key.homeLimit) == nil {
            defaults.set(10, forKey: Key.homeLimit)
        }
        if defaults.object(forKey: Key.maxRecords) == nil {
            defaults.set(200, forKey: Key.maxRecords)
        }
        records = PicaXSQLiteStore.loadReadingHistory()
    }

    func latest(limit: Int) -> [ReadingHistoryRecord] {
        Array(records.prefix(max(limit, 0)))
    }

    var activeReadingRecordsByID: [String: ReadingHistoryRecord] {
        readingRecordsByID
    }

    var hasAnyReadingProgress: Bool {
        !readingRecordsByID.isEmpty
    }

    func record(for item: ComicListItem) -> ReadingHistoryRecord? {
        recordsByID[item.readingHistoryID]
    }

    func hasReadingProgress(for item: ComicListItem) -> Bool {
        record(for: item)?.isReadingRecord == true
    }

    func recordViewed(_ item: ComicListItem) {
        guard defaults.bool(forKey: Key.isEnabled) else { return }

        upsert(item: item) { record in
            record.viewedAt = Date()
            if record.progress == nil {
                record.progress = ReadingProgress(
                    status: .viewed,
                    chapterIndex: 0,
                    pageIndex: 0,
                    totalPages: item.pageCount ?? 0,
                    totalChapters: 0,
                    readChapterIndexes: [],
                    updatedAt: Date()
                )
            }
        }
    }

    func recordReading(item: ComicListItem, chapterIndex: Int, pageIndex: Int, totalPages: Int, totalChapters: Int) {
        guard defaults.bool(forKey: Key.isEnabled) else { return }

        upsert(item: item) { record in
            var readChapters = record.progress?.readChapterIndexes ?? []
            if pageIndex >= max(totalPages - 1, 0) {
                readChapters.insert(chapterIndex)
            }
            let finished = totalChapters > 0 && readChapters.count >= totalChapters && pageIndex >= max(totalPages - 1, 0)
            record.viewedAt = Date()
            record.progress = ReadingProgress(
                status: finished ? .finished : .reading,
                chapterIndex: chapterIndex,
                pageIndex: pageIndex,
                totalPages: totalPages,
                totalChapters: totalChapters,
                readChapterIndexes: readChapters,
                updatedAt: Date()
            )
        }
    }

    func remove(_ record: ReadingHistoryRecord) {
        records.removeAll { $0.id == record.id }
        PicaXSQLiteStore.deleteReadingHistory(id: record.id)
        NotificationCenter.default.post(name: .picaxReadingHistoryDidChange, object: self)
    }

    func clearReadingProgress() {
        records = records.map { record in
            var updated = record
            updated.progress = nil
            return updated
        }
        PicaXSQLiteStore.replaceReadingHistory(records)
        NotificationCenter.default.post(name: .picaxReadingHistoryDidChange, object: self)
    }

    private func upsert(item: ComicListItem, update: (inout ReadingHistoryRecord) -> Void) {
        let id = item.readingHistoryID
        var nextRecords = records
        if let index = nextRecords.firstIndex(where: { $0.id == id }) {
            var record = nextRecords.remove(at: index)
            update(&record)
            nextRecords.insert(record, at: 0)
        } else {
            var record = ReadingHistoryRecord(item: item, viewedAt: Date(), progress: nil)
            update(&record)
            nextRecords.insert(record, at: 0)
        }
        let maxRecords = max(defaults.integer(forKey: Key.maxRecords), 1)
        let removedIDs: Set<String>
        if nextRecords.count > maxRecords {
            removedIDs = Set(nextRecords.suffix(from: maxRecords).map(\.id))
            nextRecords = Array(nextRecords.prefix(maxRecords))
        } else {
            removedIDs = []
        }
        records = nextRecords
        if let record = nextRecords.first, record.id == id {
            PicaXSQLiteStore.upsertReadingHistory(record, deletingIDs: removedIDs)
        } else if !removedIDs.isEmpty {
            PicaXSQLiteStore.deleteReadingHistory(ids: removedIDs)
        }
        NotificationCenter.default.post(name: .picaxReadingHistoryDidChange, object: self)
    }

    func clear() {
        guard !records.isEmpty else { return }
        records.removeAll()
        PicaXSQLiteStore.clearReadingHistory()
        NotificationCenter.default.post(name: .picaxReadingHistoryDidChange, object: self)
    }

    func trimToCurrentLimit() {
        let maxRecords = max(defaults.integer(forKey: Key.maxRecords), 1)
        guard records.count > maxRecords else { return }
        let removedIDs = Set(records.suffix(from: maxRecords).map(\.id))
        records = Array(records.prefix(maxRecords))
        PicaXSQLiteStore.deleteReadingHistory(ids: removedIDs)
        NotificationCenter.default.post(name: .picaxReadingHistoryDidChange, object: self)
    }

    func reloadFromDefaults() {
        records = PicaXSQLiteStore.loadReadingHistory()
    }

    private func rebuildIndexes() {
        recordsByID = Dictionary(uniqueKeysWithValues: records.map { ($0.id, $0) })
        readingRecordsByID = recordsByID.filter { $0.value.isReadingRecord }
        snapshotRevision &+= 1
    }
}

struct ReadLaterRecord: Identifiable, Equatable, Codable, Sendable {
    let item: ComicListItem
    var addedAt: Date

    private enum CodingKeys: String, CodingKey {
        case item
        case addedAt
    }

    nonisolated init(item: ComicListItem, addedAt: Date) {
        self.item = item
        self.addedAt = addedAt
    }

    nonisolated init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        item = try container.decode(ComicListItem.self, forKey: .item)
        addedAt = try container.decode(Date.self, forKey: .addedAt)
    }

    nonisolated func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(item, forKey: .item)
        try container.encode(addedAt, forKey: .addedAt)
    }

    var id: String {
        item.readingHistoryID
    }

    var addedAtText: String {
        Self.relativeFormatter.localizedString(for: addedAt, relativeTo: Date())
    }

    var detailTimeText: String {
        Self.detailFormatter.string(from: addedAt)
    }

    private static let relativeFormatter: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter
    }()

    private static let detailFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }()
}

@MainActor
final class ReadLaterService: ObservableObject {
    enum Key {
        nonisolated static let records = "picax.readLater.records"
        static let homeLimit = "settings.readLater.homeLimit"
        static let maxRecords = "settings.readLater.maxRecords"
    }

    @Published private(set) var records: [ReadLaterRecord] = [] {
        didSet {
            rebuildIndexes()
        }
    }

    private let defaults: UserDefaults
    private var recordsByID: [String: ReadLaterRecord] = [:]
    private var recordIDs: Set<String> = []
    private(set) var snapshotRevision = 0

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if defaults.object(forKey: Key.homeLimit) == nil {
            defaults.set(10, forKey: Key.homeLimit)
        }
        if defaults.object(forKey: Key.maxRecords) == nil {
            defaults.set(300, forKey: Key.maxRecords)
        }
        records = PicaXSQLiteStore.loadReadLater()
    }

    func latest(limit: Int) -> [ReadLaterRecord] {
        Array(records.prefix(max(limit, 0)))
    }

    func record(for item: ComicListItem) -> ReadLaterRecord? {
        recordsByID[item.readingHistoryID]
    }

    func contains(_ item: ComicListItem) -> Bool {
        record(for: item) != nil
    }

    var allRecordIDs: Set<String> {
        recordIDs
    }

    func add(_ item: ComicListItem) {
        let id = item.readingHistoryID
        let record = ReadLaterRecord(item: item, addedAt: Date())
        var nextRecords = records
        if let index = nextRecords.firstIndex(where: { $0.id == id }) {
            nextRecords.remove(at: index)
        }
        nextRecords.insert(record, at: 0)
        let maxRecords = max(defaults.integer(forKey: Key.maxRecords), 1)
        let removedIDs: Set<String>
        if nextRecords.count > maxRecords {
            removedIDs = Set(nextRecords.suffix(from: maxRecords).map(\.id))
            nextRecords = Array(nextRecords.prefix(maxRecords))
        } else {
            removedIDs = []
        }
        records = nextRecords
        PicaXSQLiteStore.upsertReadLater(record, deletingIDs: removedIDs, notificationObject: self)
    }

    func toggle(_ item: ComicListItem) {
        if let record = record(for: item) {
            remove(record)
        } else {
            add(item)
        }
    }

    func remove(_ record: ReadLaterRecord) {
        records.removeAll { $0.id == record.id }
        PicaXSQLiteStore.deleteReadLater(id: record.id, notificationObject: self)
    }

    func remove(_ item: ComicListItem) {
        let id = item.readingHistoryID
        records.removeAll { $0.id == id }
        PicaXSQLiteStore.deleteReadLater(id: id, notificationObject: self)
    }

    func removeAll(withIDs ids: Set<String>) {
        let removedIDs = recordIDs.intersection(ids)
        guard !removedIDs.isEmpty else { return }
        records.removeAll { removedIDs.contains($0.id) }
        PicaXSQLiteStore.deleteReadLater(ids: removedIDs, notificationObject: self)
    }

    func clear() {
        guard !records.isEmpty else { return }
        records.removeAll()
        PicaXSQLiteStore.clearReadLater(notificationObject: self)
    }

    func trimToCurrentLimit() {
        let maxRecords = max(defaults.integer(forKey: Key.maxRecords), 1)
        guard records.count > maxRecords else { return }
        let removedIDs = Set(records.suffix(from: maxRecords).map(\.id))
        records = Array(records.prefix(maxRecords))
        PicaXSQLiteStore.deleteReadLater(ids: removedIDs, notificationObject: self)
    }

    func reloadFromDefaults() {
        records = PicaXSQLiteStore.loadReadLater()
    }

    private func rebuildIndexes() {
        recordsByID = Dictionary(uniqueKeysWithValues: records.map { ($0.id, $0) })
        recordIDs = Set(recordsByID.keys)
        snapshotRevision &+= 1
    }
}
