import Combine
import Foundation

@MainActor
final class ComicReaderViewModel: ObservableObject {
    @Published private(set) var state: ReaderLoadState = .idle
    @Published private(set) var currentChapterIndex: Int
    @Published private(set) var currentPageIndex: Int
    @Published private(set) var requestedPageIndex: Int
    @Published private(set) var currentChapterPageCount = 0
    @Published private(set) var loadedChapterIndex: Int

    @Published private(set) var detail: ComicDetailInfo
    private(set) var continuousBook: ReaderContinuousBook?
    private let service: ComicContentService
    private let localChapterImageProvider: ((ComicChapter, Int) async -> [ComicChapterImage])?
    private var loadedChapterID: String?
    private var bookmarkImageURLs: [Int: [String]] = [:]
    private var preloadDebounceTask: Task<Void, Never>?
    private var preloadTask: Task<Void, Never>?
    private var preloadedImageKeys = Set<String>()
    private var nextChapterPreloadTask: Task<Void, Never>?
    private var preloadingChapterID: String?
    private var preloadedChapterID: String?
    private var preloadedChapterImages: [ComicChapterImage] = []

    init(
        detail: ComicDetailInfo,
        initialChapterIndex: Int,
        initialPageIndex: Int,
        service: ComicContentService,
        localChapterImageProvider: ((ComicChapter, Int) async -> [ComicChapterImage])?,
        initialContinuousBook: ReaderContinuousBook? = nil
    ) {
        self.detail = detail
        self.continuousBook = initialContinuousBook
        self.currentChapterIndex = min(max(initialChapterIndex, 0), max(detail.chapters.count - 1, 0))
        self.loadedChapterIndex = min(max(initialChapterIndex, 0), max(detail.chapters.count - 1, 0))
        self.currentPageIndex = max(initialPageIndex, 0)
        self.requestedPageIndex = max(initialPageIndex, 0)
        self.service = service
        self.localChapterImageProvider = localChapterImageProvider
    }

    var navigationTitle: String {
        guard detail.chapters.indices.contains(currentChapterIndex) else { return detail.item.title }
        return detail.chapters[currentChapterIndex].title
    }

    var progressTitle: String {
        let page = currentPageIndex + 1
        let total = currentChapterPageCount
        return total > 0 ? "E\(currentChapterIndex + 1)/\(max(detail.chapters.count, 1)) · P\(page)/\(total)" : "正在准备"
    }

    var progress: Double {
        guard currentChapterPageCount > 0 else { return 0 }
        return Double(currentPageIndex + 1) / Double(currentChapterPageCount)
    }

    var canLoadPreviousChapter: Bool {
        currentChapterIndex > 0
    }

    var canLoadNextChapter: Bool {
        currentChapterIndex < detail.chapters.count - 1
    }

    func loadChapter(index: Int, pageIndex: Int, account: PlatformAccount?, force: Bool = false, preloadImageCount: Int = 0, preloadDelay: Double = 0) async {
        guard !detail.chapters.isEmpty else {
            state = .failed("当前漫画没有章节。")
            return
        }
        let boundedIndex = min(max(index, 0), detail.chapters.count - 1)
        let chapter = detail.chapters[boundedIndex]
        if loadedChapterID == chapter.id, case .loaded = state, !force {
            return
        }

        currentChapterIndex = boundedIndex
        loadedChapterIndex = boundedIndex
        currentPageIndex = max(pageIndex, 0)
        requestedPageIndex = max(pageIndex, 0)
        currentChapterPageCount = 0
        cancelImagePreload()
        cancelNextChapterPreload()
        state = .loading
        do {
            let images = try await chapterImages(index: boundedIndex, account: account)
            loadedChapterID = chapter.id
            state = .loaded(images)
            currentChapterPageCount = images.count
            currentPageIndex = min(currentPageIndex, max(images.count - 1, 0))
            requestedPageIndex = min(requestedPageIndex, max(images.count - 1, 0))
            scheduleImagePreload(
                aroundPage: currentPageIndex,
                count: preloadImageCount,
                delay: 0,
                targetPixelWidth: nil
            )
        } catch {
            state = .failed(error.localizedDescription)
        }
    }

    func loadPreviousChapter(account: PlatformAccount?, preloadImageCount: Int = 0, preloadDelay: Double = 0) async {
        guard canLoadPreviousChapter else { return }
        await loadChapter(index: currentChapterIndex - 1, pageIndex: 0, account: account, force: true, preloadImageCount: preloadImageCount, preloadDelay: preloadDelay)
    }

    func loadNextChapter(account: PlatformAccount?, preloadImageCount: Int = 0, preloadDelay: Double = 0) async {
        guard canLoadNextChapter else { return }
        await loadChapter(index: currentChapterIndex + 1, pageIndex: 0, account: account, force: true, preloadImageCount: preloadImageCount, preloadDelay: preloadDelay)
    }

    func updateCurrentPage(_ index: Int) -> Bool {
        let boundedIndex = max(index, 0)
        guard currentPageIndex != boundedIndex || requestedPageIndex != boundedIndex else {
            return false
        }
        currentPageIndex = boundedIndex
        requestedPageIndex = boundedIndex
        return true
    }

    func updateReadingPosition(chapterIndex: Int, pageIndex: Int, pageCount: Int) -> Bool {
        guard detail.chapters.indices.contains(chapterIndex) else { return false }
        let boundedPageCount = max(pageCount, 0)
        let boundedPageIndex = min(max(pageIndex, 0), max(boundedPageCount - 1, 0))
        guard currentChapterIndex != chapterIndex
                || currentPageIndex != boundedPageIndex
                || requestedPageIndex != boundedPageIndex
                || currentChapterPageCount != boundedPageCount else {
            return false
        }
        currentChapterIndex = chapterIndex
        currentPageIndex = boundedPageIndex
        requestedPageIndex = boundedPageIndex
        currentChapterPageCount = boundedPageCount
        return true
    }

    func chapterImages(index: Int, account: PlatformAccount?) async throws -> [ComicChapterImage] {
        guard detail.chapters.indices.contains(index) else {
            throw ReaderChapterImageLoadError.invalidChapter
        }
        let chapter = detail.chapters[index]
        let images: [ComicChapterImage]
        if preloadedChapterID == chapter.id, !preloadedChapterImages.isEmpty {
            images = preloadedChapterImages
            preloadedChapterID = nil
            preloadedChapterImages = []
        } else if let continuousBook {
            images = try await continuousBook.loadImages(index)
        } else if let localChapterImageProvider {
            images = await localChapterImageProvider(chapter, index)
            guard !images.isEmpty else { throw ReaderChapterImageLoadError.chapterNotDownloaded }
        } else {
            images = try await service.loadChapterImages(item: detail.item, chapter: chapter, account: account)
        }
        bookmarkImageURLs[index] = images.map(\.urlString)
        return images
    }

    func adoptContinuousPosition(section: ReaderContinuousChapterSection, pageIndex: Int) -> Bool {
        let changesBook = continuousBook?.id != section.book.id
        let changesChapter = changesBook || loadedChapterIndex != section.chapterIndex
        if changesBook {
            cancelAllPreloads()
            bookmarkImageURLs.removeAll()
            continuousBook = section.book
            detail = section.book.detail
        }
        if changesChapter {
            loadedChapterIndex = section.chapterIndex
            loadedChapterID = section.chapter.id
            state = .loaded(section.images)
        }
        if changesChapter || bookmarkImageURLs[section.chapterIndex] == nil {
            bookmarkImageURLs[section.chapterIndex] = section.images.map(\.urlString)
        }
        let changesPosition = updateReadingPosition(
            chapterIndex: section.chapterIndex,
            pageIndex: pageIndex,
            pageCount: section.images.count
        )
        return changesBook || changesChapter || changesPosition
    }

    func bookmarkImageURL(chapterIndex: Int, pageIndex: Int) -> String? {
        guard let urls = bookmarkImageURLs[chapterIndex], urls.indices.contains(pageIndex) else { return nil }
        return URL.picaxResolved(from: urls[pageIndex])?.picaxPortableDownloadURLString ?? urls[pageIndex]
    }

    func scheduleImagePreload(aroundPage index: Int, count: Int, delay: Double, targetPixelWidth: Int?) {
        preloadDebounceTask?.cancel()
        guard case .loaded(let images) = state else { return }
        let boundedCount = min(max(count, 0), 15)
        guard boundedCount > 0, !images.isEmpty else {
            preloadTask?.cancel()
            return
        }

        let pageIndex = min(max(index, 0), images.count - 1)
        let orderedIndices = Self.orderedPreloadIndices(
            around: pageIndex,
            count: boundedCount,
            total: images.count
        )
        let preloadItems = orderedIndices
            .map { images[$0].urlString }
            .map { (urlString: $0, key: preloadKey(urlString: $0, targetPixelWidth: targetPixelWidth)) }
            .filter { !preloadedImageKeys.contains($0.key) }
        let urlStrings = preloadItems.map(\.urlString)
        let preloadKeys = preloadItems.map(\.key)
        guard !urlStrings.isEmpty else {
            preloadTask?.cancel()
            return
        }

        let chapterID = loadedChapterID
        let boundedDelay = min(max(delay, 0), 5)
        if boundedDelay <= 0 {
            startImagePreload(urlStrings: urlStrings, preloadKeys: preloadKeys, chapterID: chapterID, pageIndex: pageIndex, targetPixelWidth: targetPixelWidth)
            return
        }

        preloadDebounceTask = Task { [weak self, urlStrings, preloadKeys, chapterID, pageIndex, boundedDelay, targetPixelWidth] in
            let delayNanoseconds = UInt64((boundedDelay * 1_000_000_000).rounded())
            try? await Task.sleep(nanoseconds: delayNanoseconds)
            guard !Task.isCancelled else { return }
            await MainActor.run {
                guard let self, self.loadedChapterID == chapterID, self.currentPageIndex == pageIndex else { return }
                self.startImagePreload(urlStrings: urlStrings, preloadKeys: preloadKeys, chapterID: chapterID, pageIndex: pageIndex, targetPixelWidth: targetPixelWidth)
            }
        }
    }

    func scheduleNextChapterPreloadIfNeeded(
        enabled: Bool,
        pageThreshold: Int,
        account: PlatformAccount?,
        preloadImageCount: Int,
        targetPixelWidth: Int?
    ) {
        guard enabled else {
            cancelNextChapterPreload(clearCachedChapter: true)
            return
        }
        guard canLoadNextChapter,
              isCurrentPageNearChapterEnd(pageThreshold: pageThreshold) else {
            return
        }

        let nextChapterIndex = currentChapterIndex + 1
        let nextChapter = detail.chapters[nextChapterIndex]
        guard preloadedChapterID != nextChapter.id,
              preloadingChapterID != nextChapter.id else {
            return
        }

        nextChapterPreloadTask?.cancel()
        preloadingChapterID = nextChapter.id
        let service = service
        let item = detail.item
        let localChapterImageProvider = localChapterImageProvider
        let continuousBook = continuousBook
        let boundedImageCount = min(max(preloadImageCount, 0), 15)
        nextChapterPreloadTask = Task(priority: .utility) { [weak self, service, item, nextChapter, nextChapterIndex, localChapterImageProvider, account, boundedImageCount, targetPixelWidth] in
            let images: [ComicChapterImage]
            if let continuousBook {
                images = (try? await continuousBook.loadImages(nextChapterIndex)) ?? []
            } else if let localChapterImageProvider {
                images = await localChapterImageProvider(nextChapter, nextChapterIndex)
            } else {
                do {
                    images = try await service.loadChapterImages(item: item, chapter: nextChapter, account: account)
                } catch {
                    guard let self, self.preloadingChapterID == nextChapter.id else { return }
                    self.preloadingChapterID = nil
                    self.nextChapterPreloadTask = nil
                    return
                }
            }

            guard !Task.isCancelled else { return }
            guard !images.isEmpty else {
                guard let self, self.preloadingChapterID == nextChapter.id else { return }
                self.preloadingChapterID = nil
                self.nextChapterPreloadTask = nil
                return
            }
            let initialURLStrings = images.prefix(boundedImageCount).map(\.urlString)
            if !initialURLStrings.isEmpty {
                if let targetPixelWidth {
                    await ReaderImageDecoder.preload(urlStrings: initialURLStrings, targetPixelWidth: targetPixelWidth)
                } else {
                    await service.prefetchImages(urlStrings: initialURLStrings)
                }
            }
            guard !Task.isCancelled,
                  let self,
                  self.preloadingChapterID == nextChapter.id else {
                return
            }
            self.preloadedChapterID = nextChapter.id
            self.preloadedChapterImages = images
            self.preloadingChapterID = nil
            self.nextChapterPreloadTask = nil
        }
    }

    func cancelNextChapterPreload(clearCachedChapter: Bool = false) {
        nextChapterPreloadTask?.cancel()
        nextChapterPreloadTask = nil
        preloadingChapterID = nil
        if clearCachedChapter {
            preloadedChapterID = nil
            preloadedChapterImages = []
        }
    }

    func cancelAllPreloads() {
        cancelImagePreload()
        cancelNextChapterPreload(clearCachedChapter: true)
        preloadedImageKeys.removeAll(keepingCapacity: false)
    }

    func isCurrentPageNearChapterEnd(pageThreshold: Int) -> Bool {
        Self.isPageNearChapterEnd(
            currentPageIndex,
            totalPages: currentChapterPageCount,
            pageThreshold: pageThreshold
        )
    }

    private static func isPageNearChapterEnd(_ pageIndex: Int, totalPages: Int, pageThreshold: Int) -> Bool {
        guard totalPages > 0 else { return false }
        let boundedPageIndex = min(max(pageIndex, 0), totalPages - 1)
        let boundedPageThreshold = min(max(pageThreshold, 1), 30)
        return boundedPageIndex >= max(totalPages - boundedPageThreshold, 0)
    }

    private func startImagePreload(urlStrings: [String], preloadKeys: [String], chapterID: String?, pageIndex: Int, targetPixelWidth: Int?) {
        preloadTask?.cancel()
        let service = service
        preloadTask = Task(priority: .background) { [weak self, service, urlStrings, preloadKeys, chapterID, pageIndex, targetPixelWidth] in
            let shouldStart = await MainActor.run {
                guard let self else { return false }
                return self.loadedChapterID == chapterID && self.currentPageIndex == pageIndex
            }
            guard shouldStart, !Task.isCancelled else { return }
            if targetPixelWidth == nil {
                await service.prefetchImages(urlStrings: urlStrings)
            } else {
                await ReaderImageDecoder.preload(urlStrings: urlStrings, targetPixelWidth: targetPixelWidth)
            }
            guard !Task.isCancelled else { return }
            await MainActor.run {
                guard let self, self.loadedChapterID == chapterID, self.currentPageIndex == pageIndex else { return }
                self.preloadedImageKeys.formUnion(preloadKeys)
            }
        }
    }

    nonisolated static func orderedPreloadIndices(around pageIndex: Int, count: Int, total: Int) -> [Int] {
        guard total > 1, count > 0 else { return [] }
        let center = min(max(pageIndex, 0), total - 1)
        let maxOffset = min(count, total - 1)
        var result: [Int] = []
        result.reserveCapacity(min(count * 2, total - 1))

        let forwardEnd = min(center + maxOffset, total - 1)
        if center + 1 <= forwardEnd {
            for index in (center + 1)...forwardEnd {
                result.append(index)
            }
        }
        let backwardStart = max(center - maxOffset, 0)
        if backwardStart < center {
            for index in stride(from: center - 1, through: backwardStart, by: -1) {
                result.append(index)
            }
        }
        return result
    }

    private func preloadKey(urlString: String, targetPixelWidth: Int?) -> String {
        "\(urlString)#\(targetPixelWidth ?? 0)"
    }

    private func cancelImagePreload() {
        preloadDebounceTask?.cancel()
        preloadDebounceTask = nil
        preloadTask?.cancel()
        preloadTask = nil
    }
}

private enum ReaderChapterImageLoadError: LocalizedError {
    case invalidChapter
    case chapterNotDownloaded

    var errorDescription: String? {
        switch self {
        case .invalidChapter:
            "章节不存在。"
        case .chapterNotDownloaded:
            "当前章节尚未下载。"
        }
    }
}

enum ReaderLoadState {
    case idle
    case loading
    case loaded([ComicChapterImage])
    case failed(String)
}
