#if os(iOS) && canImport(ActivityKit)
import Foundation
import XCTest
@testable import PicaX

final class DownloadActivityAttributesTests: XCTestCase {
    func testDecodesLegacyPayloadWithDefaults() throws {
        guard #available(iOS 16.1, *) else { return }

        let legacyJSON = """
        {
          "title": "测试漫画",
          "detail": "第 1 话 · 4/10 页",
          "progress": 0.4,
          "completedUnitCount": 1,
          "totalUnitCount": 5,
          "activeTaskCount": 1,
          "queuedTaskCount": 2
        }
        """

        let state = try JSONDecoder().decode(
            PicaXDownloadActivityAttributes.ContentState.self,
            from: Data(legacyJSON.utf8)
        )

        XCTAssertEqual(state.title, "测试漫画")
        XCTAssertEqual(state.phase, .downloading)
        XCTAssertEqual(state.accentTone, .system)
        XCTAssertEqual(state.compactTrailingStyle, .percentage)
        XCTAssertFalse(state.hidesTitleForPrivacy)
        XCTAssertEqual(state.progressText, "40%")
        XCTAssertEqual(state.secondaryMetadataText, "1/5 章 · 2 个等待")
    }

    func testCompactTrailingStylesAndPhases() {
        guard #available(iOS 16.1, *) else { return }

        var state = PicaXDownloadActivityAttributes.ContentState(
            title: "测试漫画",
            detail: "第 2 话 · 12/24 页",
            progress: 0.68,
            completedUnitCount: 3,
            totalUnitCount: 12,
            currentPageIndex: 12,
            currentPageCount: 24,
            activeTaskCount: 1,
            queuedTaskCount: 2,
            phase: .downloading,
            accentTone: .pink,
            compactTrailingStyle: .percentage,
            hidesTitleForPrivacy: false
        )

        XCTAssertEqual(state.compactTrailingText, "68%")

        state.compactTrailingStyle = .unitProgress
        XCTAssertEqual(state.compactTrailingText, "3/12")

        state.totalUnitCount = 1
        XCTAssertEqual(state.compactTrailingText, "12/24")

        state.compactTrailingStyle = .queueCount
        XCTAssertEqual(state.compactTrailingText, "3项")

        state.phase = .queued
        state.progress = 0
        XCTAssertEqual(state.compactTrailingText, "3项")

        state.queuedTaskCount = 0
        XCTAssertEqual(state.compactTrailingText, "等待")

        state.phase = .completed
        XCTAssertEqual(state.compactTrailingText, "完成")
    }

    func testPrivacyModeMasksTitleAndChapterDetail() {
        guard #available(iOS 16.1, *) else { return }

        let state = PicaXDownloadActivityAttributes.ContentState(
            title: "私密标题",
            detail: "第 5 话 · 8/20 页",
            progress: 0.5,
            completedUnitCount: 1,
            totalUnitCount: 2,
            currentPageIndex: 8,
            currentPageCount: 20,
            activeTaskCount: 1,
            queuedTaskCount: 0,
            phase: .downloading,
            accentTone: .system,
            compactTrailingStyle: .percentage,
            hidesTitleForPrivacy: true
        )

        XCTAssertEqual(state.displayTitle, "漫画下载任务")
        XCTAssertEqual(state.displayDetail, "第 8/20 页")
        XCTAssertEqual(state.secondaryMetadataText, "1/2 章")
    }
}
#endif
