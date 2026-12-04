import XCTest
@testable import PicaX

final class ReaderOptimizationTests: XCTestCase {
    func testOrderedPreloadIndicesPrioritizeForwardPagesBeforeBackwardPages() {
        let indices = ComicReaderViewModel.orderedPreloadIndices(around: 5, count: 3, total: 12)
        XCTAssertEqual(indices, [6, 7, 8, 4, 3, 2])
    }

    func testOrderedPreloadIndicesClampAtChapterBoundaries() {
        XCTAssertEqual(
            ComicReaderViewModel.orderedPreloadIndices(around: 0, count: 3, total: 5),
            [1, 2, 3]
        )
        XCTAssertEqual(
            ComicReaderViewModel.orderedPreloadIndices(around: 4, count: 2, total: 5),
            [3, 2]
        )
        XCTAssertEqual(
            ComicReaderViewModel.orderedPreloadIndices(around: 0, count: 3, total: 1),
            []
        )
    }

    func testAspectRatioCacheStoresValidValuesAndIgnoresInvalidValues() {
        let key = "test-ratio-\(UUID().uuidString)"
        ReaderImageAspectRatioCache.shared.store(0, for: key)
        ReaderImageAspectRatioCache.shared.store(.nan, for: key)
        XCTAssertNil(ReaderImageAspectRatioCache.shared.aspectRatio(for: key))

        ReaderImageAspectRatioCache.shared.store(1.5, for: key)
        XCTAssertEqual(ReaderImageAspectRatioCache.shared.aspectRatio(for: key), 1.5)
    }
}
