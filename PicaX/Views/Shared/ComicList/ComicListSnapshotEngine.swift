import Foundation
import SwiftUI

struct ComicListSnapshotKey: Hashable, Sendable {
    nonisolated private static let sourcePrefixLimit = 64

    let comicsCount: Int
    let comicsHash: Int
    let sourcePrefix: [ComicListSourceItemIdentity]
    let readingRecordsRevision: Int
    let readLaterRevision: Int
    let blockingFingerprint: Int
    let appliesBlocking: Bool
    let appliesReadProgressFilter: Bool
    let appliesReadLaterFilter: Bool
    let hidesReadComicsInLists: Bool
    let hidesReadLaterComicsInLists: Bool
    let hiddenProgressThreshold: Int
    let showsReadingProgress: Bool
    let titleMatchingConfiguration: ComicTitleMatchingConfiguration
    let tagDisplayVersion: Int

    static let empty = ComicListSnapshotKey(
        comicsCount: 0,
        comicsHash: 0,
        sourcePrefix: [],
        readingRecordsRevision: 0,
        readLaterRevision: 0,
        blockingFingerprint: 0,
        appliesBlocking: false,
        appliesReadProgressFilter: false,
        appliesReadLaterFilter: false,
        hidesReadComicsInLists: false,
        hidesReadLaterComicsInLists: false,
        hiddenProgressThreshold: 0,
        showsReadingProgress: true,
        titleMatchingConfiguration: ComicTitleMatchingConfiguration(isEnabled: false),
        tagDisplayVersion: 0
    )

    init(
        comics: [ComicListItem],
        readingRecordsRevision: Int,
        readLaterRevision: Int,
        blockingMatcher: BlockingKeywordMatcher,
        appliesBlocking: Bool,
        appliesReadProgressFilter: Bool,
        appliesReadLaterFilter: Bool,
        hidesReadComicsInLists: Bool,
        hidesReadLaterComicsInLists: Bool,
        hiddenProgressThreshold: Int,
        showsReadingProgress: Bool,
        titleMatchingConfiguration: ComicTitleMatchingConfiguration,
        tagDisplayVersion: Int
    ) {
        let filtersReadProgress = appliesReadProgressFilter && hidesReadComicsInLists
        let filtersReadLater = appliesReadLaterFilter && hidesReadLaterComicsInLists
        comicsCount = comics.count
        comicsHash = Self.comicsHash(comics)
        sourcePrefix = Self.sourcePrefix(for: comics)
        self.readingRecordsRevision = (filtersReadProgress || showsReadingProgress) ? readingRecordsRevision : 0
        self.readLaterRevision = filtersReadLater ? readLaterRevision : 0
        blockingFingerprint = appliesBlocking ? blockingMatcher.fingerprint : 0
        self.appliesBlocking = appliesBlocking
        self.appliesReadProgressFilter = appliesReadProgressFilter
        self.appliesReadLaterFilter = appliesReadLaterFilter
        self.hidesReadComicsInLists = filtersReadProgress
        self.hidesReadLaterComicsInLists = filtersReadLater
        self.hiddenProgressThreshold = filtersReadProgress ? hiddenProgressThreshold : 0
        self.showsReadingProgress = showsReadingProgress
        self.titleMatchingConfiguration = titleMatchingConfiguration
        self.tagDisplayVersion = tagDisplayVersion
    }

    private init(
        comicsCount: Int,
        comicsHash: Int,
        sourcePrefix: [ComicListSourceItemIdentity],
        readingRecordsRevision: Int,
        readLaterRevision: Int,
        blockingFingerprint: Int,
        appliesBlocking: Bool,
        appliesReadProgressFilter: Bool,
        appliesReadLaterFilter: Bool,
        hidesReadComicsInLists: Bool,
        hidesReadLaterComicsInLists: Bool,
        hiddenProgressThreshold: Int,
        showsReadingProgress: Bool,
        titleMatchingConfiguration: ComicTitleMatchingConfiguration,
        tagDisplayVersion: Int
    ) {
        self.comicsCount = comicsCount
        self.comicsHash = comicsHash
        self.sourcePrefix = sourcePrefix
        self.readingRecordsRevision = readingRecordsRevision
        self.readLaterRevision = readLaterRevision
        self.blockingFingerprint = blockingFingerprint
        self.appliesBlocking = appliesBlocking
        self.appliesReadProgressFilter = appliesReadProgressFilter
        self.appliesReadLaterFilter = appliesReadLaterFilter
        self.hidesReadComicsInLists = hidesReadComicsInLists
        self.hidesReadLaterComicsInLists = hidesReadLaterComicsInLists
        self.hiddenProgressThreshold = hiddenProgressThreshold
        self.showsReadingProgress = showsReadingProgress
        self.titleMatchingConfiguration = titleMatchingConfiguration
        self.tagDisplayVersion = tagDisplayVersion
    }

    nonisolated func canRetainDisplayedRows(whileRebuilding requestKey: ComicListSnapshotKey) -> Bool {
        guard comicsCount > 0 else { return false }
        if hasSameSourceContent(as: requestKey) {
            return true
        }

        guard appliesBlocking == requestKey.appliesBlocking,
              appliesReadProgressFilter == requestKey.appliesReadProgressFilter,
              appliesReadLaterFilter == requestKey.appliesReadLaterFilter,
              hidesReadComicsInLists == requestKey.hidesReadComicsInLists,
              hidesReadLaterComicsInLists == requestKey.hidesReadLaterComicsInLists,
              hiddenProgressThreshold == requestKey.hiddenProgressThreshold,
              showsReadingProgress == requestKey.showsReadingProgress,
              titleMatchingConfiguration == requestKey.titleMatchingConfiguration,
              blockingFingerprint == requestKey.blockingFingerprint else {
            return false
        }

        if appliesReadProgressFilter,
           hidesReadComicsInLists,
           readingRecordsRevision != requestKey.readingRecordsRevision {
            return false
        }

        if appliesReadLaterFilter,
           hidesReadLaterComicsInLists,
           readLaterRevision != requestKey.readLaterRevision {
            return false
        }

        let keepsAppendedContent = requestKey.comicsCount > comicsCount
            && requestKey.sourcePrefix.starts(with: sourcePrefix)
        let keepsSameContent = requestKey.comicsCount == comicsCount
            && requestKey.comicsHash == comicsHash
            && requestKey.sourcePrefix == sourcePrefix
        return keepsAppendedContent || keepsSameContent
    }

    nonisolated func canPreserveRenderedCount(afterRebuildingFor requestKey: ComicListSnapshotKey) -> Bool {
        hasSameSourceContent(as: requestKey)
    }

    private nonisolated func hasSameSourceContent(as other: ComicListSnapshotKey) -> Bool {
        comicsCount == other.comicsCount
            && comicsHash == other.comicsHash
            && sourcePrefix == other.sourcePrefix
    }

    private nonisolated static func comicsHash(_ comics: [ComicListItem]) -> Int {
        var hasher = Hasher()
        hasher.combine(comics.count)
        for comic in comics {
            hasher.combine(comic.id)
            hasher.combine(comic.platform.rawValue)
            hasher.combine(comic.title)
            hasher.combine(comic.coverURLString)
            hasher.combine(comic.tags.count)
            hasher.combine(comic.pageCount)
            hasher.combine(comic.likesCount)
            hasher.combine(comic.favoriteDate?.timeIntervalSinceReferenceDate)
        }
        return hasher.finalize()
    }

    private nonisolated static func sourcePrefix(for comics: [ComicListItem]) -> [ComicListSourceItemIdentity] {
        comics.prefix(sourcePrefixLimit).map(ComicListSourceItemIdentity.init)
    }
}

struct ComicListSourceItemIdentity: Hashable, Sendable {
    let platform: ComicPlatform
    let id: String
    let title: String
    let coverURLString: String
    let tagCount: Int

    nonisolated init(item: ComicListItem) {
        platform = item.platform
        id = item.id
        title = item.title
        coverURLString = item.coverURLString
        tagCount = item.tags.count
    }

    nonisolated static func == (lhs: ComicListSourceItemIdentity, rhs: ComicListSourceItemIdentity) -> Bool {
        lhs.platform.rawValue == rhs.platform.rawValue
            && lhs.id == rhs.id
            && lhs.title == rhs.title
            && lhs.coverURLString == rhs.coverURLString
            && lhs.tagCount == rhs.tagCount
    }

    nonisolated func hash(into hasher: inout Hasher) {
        hasher.combine(platform.rawValue)
        hasher.combine(id)
        hasher.combine(title)
        hasher.combine(coverURLString)
        hasher.combine(tagCount)
    }
}

struct ComicListSnapshotRequest: Sendable {
    let key: ComicListSnapshotKey
    let comics: [ComicListItem]
    let readingRecordsByID: [String: ReadingHistoryRecord]
    let readingHistoryItems: [ComicListItem]
    let readLaterIDs: Set<String>
    let readLaterItems: [ComicListItem]
    let blockingMatcher: BlockingKeywordMatcher
    let appliesBlocking: Bool
    let appliesReadProgressFilter: Bool
    let appliesReadLaterFilter: Bool
    let hidesReadComicsInLists: Bool
    let hidesReadLaterComicsInLists: Bool
    let hiddenProgressThreshold: Int
    let showsReadingProgress: Bool
    let titleMatchingConfiguration: ComicTitleMatchingConfiguration
}

struct ComicListRenderSnapshot: Sendable {
    let key: ComicListSnapshotKey
    let visibleComics: [ComicListItem]
    let blockedComics: [BlockedComicMatch]
    let readingRecordsByID: [String: ReadingHistoryRecord]
    let crossPlatformReadingIDs: Set<String>
    let displayTagsByID: [String: [String]]
    let contentIdentity: ComicListContentIdentity

    static let empty = ComicListRenderSnapshot(
        key: .empty,
        visibleComics: [],
        blockedComics: [],
        readingRecordsByID: [:],
        crossPlatformReadingIDs: [],
        displayTagsByID: [:],
        contentIdentity: .empty
    )

    nonisolated func canDisplayWhileRebuilding(for request: ComicListSnapshotRequest) -> Bool {
        key.canRetainDisplayedRows(whileRebuilding: request.key)
    }

    nonisolated static func make(for request: ComicListSnapshotRequest) throws -> ComicListRenderSnapshot {
        var visibleComics: [ComicListItem] = []
        var blockedComics: [BlockedComicMatch] = []
        visibleComics.reserveCapacity(request.comics.count)
        var crossPlatformReadingIDs = Set<String>()

        let filtersReadProgress = request.appliesReadProgressFilter && request.hidesReadComicsInLists
        let filtersReadLater = request.appliesReadLaterFilter && request.hidesReadLaterComicsInLists

        let hiddenReadItems: [ComicListItem] = if filtersReadProgress && request.titleMatchingConfiguration.isEnabled {
            request.readingRecordsByID.values.compactMap { record in
                shouldHideReadComic(
                    record.item,
                    record: record,
                    hidesReadComicsInLists: true,
                    hiddenProgressThreshold: request.hiddenProgressThreshold
                ) ? record.item : nil
            }
        } else {
            []
        }

        let hiddenReadTitleIndex = try expandedTitleIndex(
            seedItems: hiddenReadItems,
            bridgeItems: request.comics,
            configuration: request.titleMatchingConfiguration
        )
        let readLaterTitleIndex = try expandedTitleIndex(
            seedItems: (filtersReadLater && request.titleMatchingConfiguration.isEnabled) ? request.readLaterItems : [],
            bridgeItems: request.comics,
            configuration: request.titleMatchingConfiguration
        )
        let readingHistoryTitleIndex = try expandedTitleIndex(
            seedItems: (request.showsReadingProgress && request.titleMatchingConfiguration.isEnabled) ? request.readingHistoryItems : [],
            bridgeItems: request.comics,
            configuration: request.titleMatchingConfiguration
        )

        let tagResolver = ComicListTagResolver(comics: request.comics)
        for (index, comic) in request.comics.enumerated() {
            if index.isMultiple(of: 64), Task.isCancelled {
                throw CancellationError()
            }
            if request.appliesBlocking, let rule = request.blockingMatcher.blockedKeyword(for: comic, tagResolver: tagResolver) {
                blockedComics.append(BlockedComicMatch(item: comic, rule: rule))
                continue
            }
            if filtersReadProgress,
               shouldHideReadComic(
                   comic,
                   record: request.readingRecordsByID[comic.readingHistoryID],
                   hidesReadComicsInLists: true,
                   hiddenProgressThreshold: request.hiddenProgressThreshold
               ) || hiddenReadTitleIndex.containsMatch(for: comic, requiresDifferentPlatform: true) {
                continue
            }
            if filtersReadLater,
               request.readLaterIDs.contains(comic.readingHistoryID)
                    || readLaterTitleIndex.containsMatch(for: comic, requiresDifferentPlatform: true) {
                continue
            }
            visibleComics.append(comic)
            if request.showsReadingProgress,
               request.readingRecordsByID.index(forKey: comic.readingHistoryID) == nil,
               readingHistoryTitleIndex.containsMatch(for: comic, requiresDifferentPlatform: true) {
                crossPlatformReadingIDs.insert(comic.readingHistoryID)
            }
        }

        return ComicListRenderSnapshot(
            key: request.key,
            visibleComics: visibleComics,
            blockedComics: blockedComics,
            readingRecordsByID: request.readingRecordsByID,
            crossPlatformReadingIDs: crossPlatformReadingIDs,
            displayTagsByID: tagResolver.displayTagsByID(for: visibleComics),
            contentIdentity: makeContentIdentity(for: visibleComics)
        )
    }

    private nonisolated static func expandedTitleIndex(
        seedItems: [ComicListItem],
        bridgeItems: [ComicListItem],
        configuration: ComicTitleMatchingConfiguration
    ) throws -> ComicTitleMatchIndex {
        var index = ComicTitleMatchIndex(items: seedItems, configuration: configuration)
        guard configuration.isEnabled, !seedItems.isEmpty else { return index }

        var remainingItems = bridgeItems
        var insertedBridge = true
        while insertedBridge, !remainingItems.isEmpty {
            insertedBridge = false
            var unmatchedItems: [ComicListItem] = []
            unmatchedItems.reserveCapacity(remainingItems.count)

            for (itemIndex, item) in remainingItems.enumerated() {
                if itemIndex.isMultiple(of: 64), Task.isCancelled {
                    throw CancellationError()
                }
                guard index.containsMatch(for: item, requiresDifferentPlatform: true),
                      index.insertBridge(item) else {
                    unmatchedItems.append(item)
                    continue
                }
                insertedBridge = true
            }
            remainingItems = unmatchedItems
        }
        return index
    }

    private nonisolated static func makeContentIdentity(for visibleComics: [ComicListItem]) -> ComicListContentIdentity {
        let prefixCount = min(48, visibleComics.count)
        var hasher = Hasher()
        hasher.combine(prefixCount)
        for comic in visibleComics.prefix(prefixCount) {
            hasher.combine(comic.readingHistoryID)
        }
        return ComicListContentIdentity(
            totalCount: visibleComics.count,
            leadingCount: prefixCount,
            leadingHash: hasher.finalize()
        )
    }

    private nonisolated static func shouldHideReadComic(
        _ comic: ComicListItem,
        record: ReadingHistoryRecord?,
        hidesReadComicsInLists: Bool,
        hiddenProgressThreshold: Int
    ) -> Bool {
        guard hidesReadComicsInLists else { return false }
        guard let progress = record?.progress,
              progress.status != .viewed else {
            return false
        }

        let threshold = min(max(hiddenProgressThreshold, 0), 100)
        let progressPercent: Int
        if progress.status == .finished {
            progressPercent = 100
        } else if progress.totalPages > 0 {
            let currentPage = min(max(progress.pageIndex + 1, 0), progress.totalPages)
            progressPercent = min(max(Int((Double(currentPage) / Double(progress.totalPages) * 100).rounded()), 0), 100)
        } else {
            progressPercent = progress.pageIndex > 0 ? 100 : 0
        }
        return progressPercent >= threshold
    }
}

struct ComicListDisplayedRow: Identifiable {
    let item: ComicListItem
    let hasReadingProgress: Bool
    let readingProgressText: String?
    let displayTags: [String]?
    let isReadLater: Bool

    var id: String {
        item.readingHistoryID
    }
}

struct ComicWaterfallBottomPreferenceKey: PreferenceKey {
    static var defaultValue = CGFloat.greatestFiniteMagnitude

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

struct ComicWaterfallPaginationTrigger: Equatable {
    enum Action: Equatable {
        case revealLocal
        case loadRemote
    }

    let action: Action
    let firstComicID: String?
    let lastComicID: String?
    let displayedCount: Int
    let totalVisibleCount: Int
}

struct ComicWaterfallColumn: Identifiable {
    let id: Int
    var entries: [ComicWaterfallEntry]
}

struct ComicWaterfallEntry: Identifiable {
    let row: ComicListDisplayedRow
    let sourceIndex: Int

    var id: String {
        row.id
    }
}

struct ComicListContentIdentity: Equatable, Sendable {
    let totalCount: Int
    let leadingCount: Int
    let leadingHash: Int

    static let empty = ComicListContentIdentity(totalCount: 0, leadingCount: 0, leadingHash: 0)
}
