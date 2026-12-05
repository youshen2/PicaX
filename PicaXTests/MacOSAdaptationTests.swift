import Foundation
import XCTest
@testable import PicaX

final class MacOSAdaptationTests: XCTestCase {
    func testDockBadgeModeLabels() {
        XCTAssertEqual(
            MacOSDockBadgeMode.automatic.badgeLabel(activeDownloads: 3, unreadFollowUpdates: 5),
            "3"
        )
        XCTAssertEqual(
            MacOSDockBadgeMode.automatic.badgeLabel(activeDownloads: 0, unreadFollowUpdates: 5),
            "5"
        )
        XCTAssertNil(
            MacOSDockBadgeMode.automatic.badgeLabel(activeDownloads: 0, unreadFollowUpdates: 0)
        )
        XCTAssertEqual(
            MacOSDockBadgeMode.downloads.badgeLabel(activeDownloads: 2, unreadFollowUpdates: 12),
            "2"
        )
        XCTAssertNil(
            MacOSDockBadgeMode.downloads.badgeLabel(activeDownloads: 0, unreadFollowUpdates: 12)
        )
        XCTAssertEqual(
            MacOSDockBadgeMode.followUpdates.badgeLabel(activeDownloads: 4, unreadFollowUpdates: 7),
            "7"
        )
        XCTAssertNil(
            MacOSDockBadgeMode.off.badgeLabel(activeDownloads: 4, unreadFollowUpdates: 7)
        )
        XCTAssertEqual(
            MacOSDockBadgeMode.automatic.badgeLabel(activeDownloads: 140, unreadFollowUpdates: 0),
            "99+"
        )
    }

    func testSidebarDestinationGroupingAndAppTabMapping() {
        XCTAssertEqual(
            MacOSSidebarDestination.browseDestinations,
            [.home, .favorites, .explore, .categories, .search]
        )
        XCTAssertEqual(
            MacOSSidebarDestination.libraryDestinations,
            [.history, .readLater, .followUpdates, .downloads, .readingDuration]
        )
        XCTAssertEqual(MacOSSidebarDestination.from(appTab: .home), .home)
        XCTAssertEqual(MacOSSidebarDestination.from(appTab: .favorites), .favorites)
        XCTAssertEqual(MacOSSidebarDestination.from(appTab: .explore), .explore)
        XCTAssertEqual(MacOSSidebarDestination.from(appTab: .categories), .categories)
    }

    func testDropPayloadClassifierHandlesArchivesAndLinks() {
        let cbzURL = URL(fileURLWithPath: "/tmp/sample.cbz")
        let zipURL = URL(fileURLWithPath: "/tmp/sample.ZIP")
        let pdfURL = URL(fileURLWithPath: "/tmp/book.pdf")
        let txtURL = URL(fileURLWithPath: "/tmp/notes.txt")
        let webURL = URL(string: "https://e-hentai.org/g/12345/abcdef/")!

        XCTAssertEqual(MacOSDropPayloadClassifier.classify(url: cbzURL), .localComicFile(cbzURL))
        XCTAssertEqual(MacOSDropPayloadClassifier.classify(url: zipURL), .localComicFile(zipURL))
        XCTAssertEqual(MacOSDropPayloadClassifier.classify(url: pdfURL), .localComicFile(pdfURL))
        XCTAssertEqual(MacOSDropPayloadClassifier.classify(url: txtURL), .unsupported)
        XCTAssertEqual(
            MacOSDropPayloadClassifier.classify(url: webURL),
            .comicLink("https://e-hentai.org/g/12345/abcdef/")
        )
        XCTAssertEqual(MacOSDropPayloadClassifier.classify(text: "  jm123456  "), .comicLink("jm123456"))
        XCTAssertEqual(MacOSDropPayloadClassifier.classify(text: "   "), .unsupported)
    }

    @MainActor
    func testMacOSAppRouterNavigationCommandsAndWindowPayloads() throws {
        let suiteName = "MacOSAdaptationTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        defaults.set(AppTab.explore.rawValue, forKey: AppBehaviorSettingsKey.defaultLaunchTab)
        let router = MacOSAppRouter(defaults: defaults)
        XCTAssertEqual(router.selectedDestination, .explore)

        router.trigger(.focusSearch)
        XCTAssertEqual(router.selectedDestination, .search)
        XCTAssertEqual(router.searchFocusNonce, 1)
        XCTAssertNil(router.pendingCommand)

        router.trigger(.openLink)
        XCTAssertEqual(router.consumeCommand(), .openLink)
        XCTAssertNil(router.consumeCommand())

        let item = ComicListItem(
            id: "42",
            platform: .picacg,
            title: "Sample",
            subtitle: "Author",
            coverURLString: "",
            tags: [],
            pageCount: 20,
            likesCount: 10,
            favoriteDate: nil
        )
        let detail = ComicDetailInfo(
            item: item,
            description: "Desc",
            tagGroups: [],
            chapters: [ComicChapter(id: "c1", title: "Ch 1", subtitle: nil)],
            related: [],
            updatedText: nil
        )

        let readerID = router.registerReader(.online(detail: detail, chapterIndex: 0, ignoresHistoryProgress: false))
        XCTAssertEqual(router.readerWindowCount, 1)
        XCTAssertEqual(router.readerPayload(for: readerID)?.windowTitle, "Sample")
        router.removeReader(readerID)
        XCTAssertEqual(router.readerWindowCount, 0)
        XCTAssertNil(router.readerPayload(for: readerID))

        let detailID = router.registerDetail(item)
        XCTAssertEqual(router.detailPayload(for: detailID)?.item.id, "42")
        router.removeDetail(detailID)
        XCTAssertNil(router.detailPayload(for: detailID))
    }

    #if os(macOS)
    func testMacOSSettingsRouteMatchesDesktopKeywords() {
        XCTAssertTrue(SettingsRoute.macOS.matches("macOS"))
        XCTAssertTrue(SettingsRoute.macOS.matches("独立窗口"))
        XCTAssertTrue(SettingsRoute.macOS.matches("程序坞"))
        XCTAssertTrue(SettingsRoute.macOS.matches("访达"))
        XCTAssertTrue(SettingsRoute.macOS.matches("快捷键"))
    }
    #endif
}
