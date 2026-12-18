import Foundation

struct DownloadEnhancementBatch: Identifiable {
    let id = UUID()
    let records: [DownloadRecord]

    let pageCount: Int

    init(records: [DownloadRecord]) {
        self.records = records
        pageCount = records.reduce(0) { count, record in
            count + record.chapters.reduce(0) { $0 + $1.pageCount }
        }
    }
}

struct DownloadEnhancementProgress {
    var title = ""
    var changed = 0
    var unchanged = 0
    var unsupported = 0
    var failed = 0

    var completed: Int { changed + unchanged + unsupported + failed }

    mutating func add(_ result: ReaderImageEnhancer.PageResult) {
        switch result {
        case .changed: changed += 1
        case .unchanged: unchanged += 1
        case .unsupported: unsupported += 1
        case .failed: failed += 1
        }
    }
}

extension DownloadService {
    func processDownloads(
        _ batch: DownloadEnhancementBatch,
        model: ImageEnhancementModel?,
        onProgress: (DownloadEnhancementProgress) -> Void
    ) async {
        var progress = DownloadEnhancementProgress()
        for book in batch.records {
            guard !Task.isCancelled else { break }
            progress.title = book.item.title
            onProgress(progress)
            var sizes: [Int: Int64] = [:]
            for chapter in book.chapters {
                guard !Task.isCancelled, record(for: book.item) != nil else { break }
                do {
                    let directory = try Self.chapterDirectoryURL(item: book.item, chapter: chapter.chapter, index: chapter.index)
                    let pages = try await Task.detached(priority: .utility) {
                        try EnhancedPageStore.originals(in: directory)
                    }.value
                    progress.failed += max(0, chapter.pageCount - pages.count)
                    let previousCount = progress.changed
                    for page in pages {
                        guard !Task.isCancelled else { break }
                        let result = await ReaderImageEnhancer.shared.processPage(page, model: model)
                        if Task.isCancelled, result != .changed { break }
                        progress.add(result)
                        onProgress(progress)
                    }
                    if progress.changed != previousCount {
                        sizes[chapter.index] = await Task.detached(priority: .utility) {
                            Self.directorySize(at: directory)
                        }.value
                    }
                } catch {
                    progress.failed += chapter.pageCount
                }
            }
            updateEnhancedChapterSizes(sizes, recordID: book.id)
            onProgress(progress)
        }
    }
}
