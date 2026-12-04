import Combine
import Foundation

@MainActor
final class AppSettings: ObservableObject {
    private enum Key {
        static let hasConfirmedAdultAge = "picax.hasConfirmedAdultAge"
        static let hasCompletedOnboarding = "picax.hasCompletedOnboarding"
        static let hasAcceptedTerms = "picax.hasAcceptedTerms"
        static let hasAcceptedDisclaimer = "picax.hasAcceptedDisclaimer"
    }

    private var isReloadingFromDefaults = false

    @Published var hasConfirmedAdultAge: Bool {
        didSet {
            guard !isReloadingFromDefaults, hasConfirmedAdultAge != oldValue else { return }
            defaults.set(hasConfirmedAdultAge, forKey: Key.hasConfirmedAdultAge)
        }
    }

    @Published var hasCompletedOnboarding: Bool {
        didSet {
            guard !isReloadingFromDefaults, hasCompletedOnboarding != oldValue else { return }
            defaults.set(hasCompletedOnboarding, forKey: Key.hasCompletedOnboarding)
        }
    }

    @Published var hasAcceptedTerms: Bool {
        didSet {
            guard !isReloadingFromDefaults, hasAcceptedTerms != oldValue else { return }
            defaults.set(hasAcceptedTerms, forKey: Key.hasAcceptedTerms)
        }
    }

    @Published var hasAcceptedDisclaimer: Bool {
        didSet {
            guard !isReloadingFromDefaults, hasAcceptedDisclaimer != oldValue else { return }
            defaults.set(hasAcceptedDisclaimer, forKey: Key.hasAcceptedDisclaimer)
        }
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        hasConfirmedAdultAge = defaults.bool(forKey: Key.hasConfirmedAdultAge)
        hasCompletedOnboarding = defaults.bool(forKey: Key.hasCompletedOnboarding)
        hasAcceptedTerms = defaults.bool(forKey: Key.hasAcceptedTerms)
        hasAcceptedDisclaimer = defaults.bool(forKey: Key.hasAcceptedDisclaimer)
    }

    var hasCompletedInitialSetup: Bool {
        hasConfirmedAdultAge
            && hasCompletedOnboarding
            && hasAcceptedTerms
            && hasAcceptedDisclaimer
    }

    func confirmAdultAge() {
        hasConfirmedAdultAge = true
    }

    func acceptTerms() {
        hasAcceptedTerms = true
    }

    func acceptDisclaimerAndCompleteOnboarding() {
        hasCompletedOnboarding = true
        hasAcceptedDisclaimer = true
    }

    func reloadFromDefaults() {
        isReloadingFromDefaults = true
        defer { isReloadingFromDefaults = false }

        let nextAdultAge = defaults.bool(forKey: Key.hasConfirmedAdultAge)
        if hasConfirmedAdultAge != nextAdultAge {
            hasConfirmedAdultAge = nextAdultAge
        }
        let nextOnboarding = defaults.bool(forKey: Key.hasCompletedOnboarding)
        if hasCompletedOnboarding != nextOnboarding {
            hasCompletedOnboarding = nextOnboarding
        }
        let nextTerms = defaults.bool(forKey: Key.hasAcceptedTerms)
        if hasAcceptedTerms != nextTerms {
            hasAcceptedTerms = nextTerms
        }
        let nextDisclaimer = defaults.bool(forKey: Key.hasAcceptedDisclaimer)
        if hasAcceptedDisclaimer != nextDisclaimer {
            hasAcceptedDisclaimer = nextDisclaimer
        }
    }
}
