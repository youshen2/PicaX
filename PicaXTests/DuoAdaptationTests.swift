import CoreGraphics
import SwiftUI
import XCTest
@testable import PicaX

final class DuoAdaptationTests: XCTestCase {
    func testBookSplitGeometryAlignsToActiveVerticalFold() {
        let foldFrame = CGRect(x: 438, y: 0, width: 14, height: 626)
        let metrics = DuoViewportLayoutMetrics(
            containerSize: CGSize(width: 890, height: 626),
            containerMargins: EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20),
            occlusionFrames: [],
            activeDivisionFrames: [foldFrame],
            allDivisionFrames: [foldFrame],
            verticalBarEdge: nil
        )

        let split = metrics.bookSplitGeometry(includeInactiveFold: true, defaultGap: 6, minimumPhysicalGap: 10)
        XCTAssertNotNil(split)
        XCTAssertEqual(split?.isActivePhysicalFold, true)
        XCTAssertEqual(split?.dividerWidth ?? 0, 14, accuracy: 0.01)
        XCTAssertEqual(split?.leadingWidth ?? 0, 438, accuracy: 0.01)
        XCTAssertEqual(split?.trailingWidth ?? 0, 438, accuracy: 0.01)
    }

    func testBookSplitGeometryUsesZeroGapWhenUnfoldedFlat() {
        let inactiveFoldFrame = CGRect(x: 425, y: 0, width: 40, height: 626)
        let metrics = DuoViewportLayoutMetrics(
            containerSize: CGSize(width: 890, height: 626),
            containerMargins: EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20),
            occlusionFrames: [],
            activeDivisionFrames: [],
            allDivisionFrames: [inactiveFoldFrame],
            verticalBarEdge: nil
        )

        let split = metrics.bookSplitGeometry(includeInactiveFold: true, defaultGap: 0, minimumPhysicalGap: 10)
        XCTAssertNotNil(split)
        XCTAssertEqual(split?.isActivePhysicalFold, false)
        XCTAssertEqual(split?.dividerWidth ?? -1, 0, accuracy: 0.01)
        XCTAssertEqual(split?.leadingWidth ?? 0, 445, accuracy: 0.01)
        XCTAssertEqual(split?.trailingWidth ?? 0, 445, accuracy: 0.01)
    }

    func testAsymmetricHorizontalMarginsRespectVerticalBarEdge() {
        let metrics = DuoViewportLayoutMetrics(
            containerSize: CGSize(width: 678, height: 466),
            containerMargins: EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 20),
            occlusionFrames: [],
            activeDivisionFrames: [],
            allDivisionFrames: [],
            verticalBarEdge: .leading
        )

        let margins = metrics.asymmetricHorizontalMargins(fallback: 16)
        XCTAssertEqual(margins.leading, 4, accuracy: 0.01)
        XCTAssertEqual(margins.trailing, 20, accuracy: 0.01)
    }

    func testCornerOverlayInsetsAvoidTopTrailingCameraOcclusion() {
        let cameraCutout = CGRect(x: 830, y: 12, width: 32, height: 32)
        let metrics = DuoViewportLayoutMetrics(
            containerSize: CGSize(width: 890, height: 626),
            containerMargins: EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20),
            occlusionFrames: [cameraCutout],
            activeDivisionFrames: [],
            allDivisionFrames: [],
            verticalBarEdge: nil
        )

        let insets = metrics.cornerOverlayInsets(
            for: .topTrailing,
            baseInsets: EdgeInsets(top: 16, leading: 0, bottom: 0, trailing: 16),
            occlusionSpacing: 10
        )
        XCTAssertTrue(insets.trailing >= 70 || insets.top >= 54)
    }

    func testActiveFoldDivisionDetectsHorizontalTabletopPose() {
        let horizontalHinge = CGRect(x: 0, y: 440, width: 626, height: 10)
        let metrics = DuoViewportLayoutMetrics(
            containerSize: CGSize(width: 626, height: 890),
            containerMargins: EdgeInsets(),
            occlusionFrames: [],
            activeDivisionFrames: [horizontalHinge],
            allDivisionFrames: [horizontalHinge],
            verticalBarEdge: nil
        )

        XCTAssertEqual(metrics.activeFoldDivision?.axis, .horizontal)
    }

    func testDualPagePlannerAdaptsToIphoneDuoOuterAndInnerDimensions() {
        // Outer display portrait (466x678): single page in automatic mode
        XCTAssertFalse(
            ReaderDualPagePlanner.shouldUseDualPage(
                mode: .automatic,
                readingMode: .rightToLeft,
                viewportSize: CGSize(width: 466, height: 678),
                hasActiveVerticalFold: false
            )
        )

        // Inner display portrait (626x890): single page in automatic mode, dual in always mode
        XCTAssertFalse(
            ReaderDualPagePlanner.shouldUseDualPage(
                mode: .automatic,
                readingMode: .rightToLeft,
                viewportSize: CGSize(width: 626, height: 890),
                hasActiveVerticalFold: false
            )
        )
        XCTAssertTrue(
            ReaderDualPagePlanner.shouldUseDualPage(
                mode: .always,
                readingMode: .rightToLeft,
                viewportSize: CGSize(width: 626, height: 890),
                hasActiveVerticalFold: false
            )
        )

        // Inner display landscape (890x626): automatic dual page
        XCTAssertTrue(
            ReaderDualPagePlanner.shouldUseDualPage(
                mode: .automatic,
                readingMode: .rightToLeft,
                viewportSize: CGSize(width: 890, height: 626),
                hasActiveVerticalFold: false
            )
        )

        // Active vertical book fold always triggers dual page in automatic mode
        XCTAssertTrue(
            ReaderDualPagePlanner.shouldUseDualPage(
                mode: .automatic,
                readingMode: .leftToRight,
                viewportSize: CGSize(width: 626, height: 890),
                hasActiveVerticalFold: true
            )
        )

        // Continuous vertical mode never enables dual page
        XCTAssertFalse(
            ReaderDualPagePlanner.shouldUseDualPage(
                mode: .always,
                readingMode: .topToBottomContinuous,
                viewportSize: CGSize(width: 890, height: 626),
                hasActiveVerticalFold: true
            )
        )
    }

    func testDualPagePlannerRespectsCoverSingleAndWideLandscapeSpreads() {
        // Page 0: portrait cover
        // Page 1, 2: portrait pair
        // Page 3: wide landscape spread (height/width = 0.68) -> must stay solo
        // Page 4, 5: portrait pair
        let ratios: [Int: Double] = [
            0: 1.42,
            1: 1.42,
            2: 1.42,
            3: 0.68,
            4: 1.42,
            5: 1.42
        ]

        let spreads = ReaderDualPagePlanner.buildSpreads(
            pageCount: 6,
            coverSingle: true
        ) { ratios[$0] }

        XCTAssertEqual(spreads.map(\.pageIndices), [[0], [1, 2], [3], [4, 5]])
        XCTAssertEqual(ReaderDualPagePlanner.spreadIndex(containing: 2, in: spreads), 1)
        XCTAssertEqual(ReaderDualPagePlanner.steppedPageIndex(from: 1, direction: .next, in: spreads), 3)
        XCTAssertEqual(ReaderDualPagePlanner.steppedPageIndex(from: 4, direction: .previous, in: spreads), 3)
        XCTAssertNil(ReaderDualPagePlanner.steppedPageIndex(from: 5, direction: .next, in: spreads))
        XCTAssertNil(ReaderDualPagePlanner.steppedPageIndex(from: 0, direction: .previous, in: spreads))
    }

    func testDualPagePlannerPhysicalLeftRightOrderingForRTLAndLTR() {
        let spread = ReaderDualPageSpread(spreadIndex: 1, pageIndices: [1, 2])
        let ltr = ReaderDualPagePlanner.physicalLeftRightPair(for: spread, readingMode: .leftToRight)
        let rtl = ReaderDualPagePlanner.physicalLeftRightPair(for: spread, readingMode: .rightToLeft)

        XCTAssertEqual(ltr?.left, 1)
        XCTAssertEqual(ltr?.right, 2)
        XCTAssertEqual(rtl?.left, 2)
        XCTAssertEqual(rtl?.right, 1)
    }

    func testContinuousReadingWidthModesClampOnWideInnerScreen() {
        XCTAssertEqual(ReaderContinuousWidthMode.fullWidth.effectiveWidth(for: 890), 890)
        XCTAssertEqual(ReaderContinuousWidthMode.comfortable.effectiveWidth(for: 890), 620)
        XCTAssertEqual(ReaderContinuousWidthMode.compact.effectiveWidth(for: 890), 500)
        XCTAssertEqual(ReaderContinuousWidthMode.comfortable.effectiveWidth(for: 466), 466)
    }

    func testWaterfallGridLayoutClearsVerticalFoldWithEvenColumns() {
        let foldFrame = CGRect(x: 438, y: 0, width: 14, height: 626)
        let metrics = DuoViewportLayoutMetrics(
            containerSize: CGSize(width: 890, height: 626),
            containerMargins: EdgeInsets(top: 0, leading: 20, bottom: 0, trailing: 20),
            occlusionFrames: [],
            activeDivisionFrames: [foldFrame],
            allDivisionFrames: [foldFrame],
            verticalBarEdge: nil
        )

        let layout = ComicWaterfallGridLayout.make(
            availableWidth: 850,
            spacing: 12,
            isAccessibilitySize: false,
            duoMetrics: metrics,
            leadingMargin: 20,
            avoidsFoldCrease: true
        )

        XCTAssertEqual(layout.columnCount % 2, 0)
        XCTAssertEqual(layout.centerFoldGapIndex, layout.columnCount / 2 - 1)
        XCTAssertGreaterThan(layout.centerFoldGapWidth, 12)
    }

    @MainActor
    func testDuoSettingsSearchKeywordsMatchExpectedRoutes() {
        XCTAssertTrue(SettingsRoute.reader.matches("双页"))
        XCTAssertTrue(SettingsRoute.reader.matches("iPhone Duo"))
        XCTAssertTrue(SettingsRoute.appDisplay.matches("折叠屏"))
        XCTAssertTrue(SettingsRoute.appDisplay.matches("iPhone Duo"))
    }
}
