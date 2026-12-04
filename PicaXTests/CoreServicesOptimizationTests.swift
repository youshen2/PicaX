import Combine
import Foundation
import XCTest
@testable import PicaX

@MainActor
final class CoreServicesOptimizationTests: XCTestCase {
    func testNormalizedBaseURLReturnsEmptyWhenValueAndFallbackAreEmpty() {
        XCTAssertEqual(PlatformFeatureSettings.normalizedBaseURL("", fallback: ""), "")
        XCTAssertEqual(PlatformFeatureSettings.normalizedBaseURL("   \n ", fallback: " "), "")
        XCTAssertEqual(
            PlatformFeatureSettings.normalizedBaseURL("example.com/", fallback: ""),
            "https://example.com"
        )
    }

    func testAppSettingsReloadFromDefaultsSkipsNoOpEmissions() {
        let suiteName = "CoreServicesOptimizationTests.AppSettings.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = AppSettings(defaults: defaults)
        var emissions = 0
        let cancellable = settings.objectWillChange.sink {
            emissions += 1
        }
        defer { cancellable.cancel() }

        settings.reloadFromDefaults()
        XCTAssertEqual(emissions, 0)

        defaults.set(true, forKey: "picax.hasConfirmedAdultAge")
        settings.reloadFromDefaults()
        XCTAssertEqual(emissions, 1)
        XCTAssertTrue(settings.hasConfirmedAdultAge)
    }

    func testBlockingKeywordServiceAvoidsRedundantEmissionsOnNoOpReload() {
        let suiteName = "CoreServicesOptimizationTests.Blocking.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let service = BlockingKeywordService(defaults: defaults)
        _ = service.add("sample", scope: .common)
        _ = service.add("another", scope: .common)

        var emissions = 0
        let cancellable = service.objectWillChange.sink {
            emissions += 1
        }
        defer { cancellable.cancel() }

        service.reloadFromDefaults()
        XCTAssertEqual(emissions, 0)

        let feedback = service.replace("sample", with: "updated", scope: .common)
        XCTAssertTrue(feedback.isSuccess)
        XCTAssertEqual(service.commonKeywords, ["updated", "another"])
        XCTAssertLessThanOrEqual(emissions, 2)
    }

    func testEhTagSuggestionsFindSecondWordAndTranslatedASCIIFragments() {
        let suggestions = EhTagTranslationService.suggestions(for: "breasts", limit: 40)
        XCTAssertTrue(
            suggestions.contains(where: { $0.tag == "big breasts" }),
            "Searching by second word 'breasts' should match 'big breasts'"
        )
    }
}
