//
//  PicaXApp.swift
//  PicaX
//
//  Created by 洛汐聚合体 on 2026/6/26.
//

import SwiftUI

@main
struct PicaXApp: App {
    private let appDataMigrationCoordinator = AppDataMigrationCoordinator()
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var appSettings: AppSettings
    @StateObject private var releaseNotes: AppReleaseNotesStore
    @StateObject private var platformAccountService = PlatformAccountService()
    @StateObject private var readingHistoryService = ReadingHistoryService()
    @StateObject private var readLaterService = ReadLaterService()
    @StateObject private var readingDurationService = ReadingDurationService()
    @StateObject private var downloadService = DownloadService()
    @StateObject private var blockingKeywordService = BlockingKeywordService()
    @StateObject private var searchHistoryService = SearchHistoryService()
    @StateObject private var followUpdatesService = FollowUpdatesService()
    @StateObject private var webDAVSyncService = WebDAVSyncService()
    #if os(macOS)
    @StateObject private var macOSRouter = MacOSAppRouter()
    @AppStorage(AppAppearanceSettingsKey.colorScheme) private var macOSColorSchemeRaw = AppAppearanceMode.system.rawValue
    #endif
    @State private var hasCompletedInitialStartupSync = false
    #if os(iOS)
    @StateObject private var phoneWatchAccountSyncService = PhoneWatchAccountSyncService()
    @AppStorage(WatchConnectivitySettingsKey.syncsReadingHistory) private var syncsReadingHistory = true
    @AppStorage(WatchConnectivitySettingsKey.syncsLocalFavorites) private var syncsLocalFavorites = true
    @AppStorage(WatchConnectivitySettingsKey.syncsReadLater) private var syncsReadLater = true
    #endif

    init() {
        ReaderPreferencesMigration.apply()

        let appSettings = AppSettings()
        _appSettings = StateObject(wrappedValue: appSettings)
        _releaseNotes = StateObject(
            wrappedValue: AppReleaseNotesStore(
                currentVersion: Bundle.main.appVersion,
                hadCompletedOnboarding: appSettings.hasCompletedOnboarding,
                currentReleaseNotes: AppReleaseNotesLoader.load()
            )
        )
    }

    var body: some Scene {
        #if os(macOS)
        WindowGroup("PicaX") {
            rootContent
        }
        .defaultSize(width: 1180, height: 780)
        .commands {
            MacOSMenuCommands(
                router: macOSRouter,
                downloadService: downloadService,
                appLock: AppLockService.shared
            )
        }

        WindowGroup("阅读器", id: MacOSWindowID.reader, for: UUID.self) { $windowID in
            if let windowID {
                applySharedEnvironments(to: MacOSReaderWindowView(windowID: windowID))
                    .picaxAppLockProtection()
            } else {
                ContentUnavailableView(
                    "阅读会话已结束",
                    systemImage: "book.closed"
                )
            }
        }
        .defaultSize(width: 1080, height: 820)

        WindowGroup("漫画详情", id: MacOSWindowID.comicDetail, for: UUID.self) { $windowID in
            if let windowID {
                applySharedEnvironments(to: MacOSDetailWindowView(windowID: windowID))
                    .picaxAppLockProtection()
            } else {
                ContentUnavailableView(
                    "详情窗口已过期",
                    systemImage: "book.closed"
                )
            }
        }
        .defaultSize(width: 960, height: 740)

        Settings {
            applySharedEnvironments(to: MacOSSettingsView())
        }
        #else
        WindowGroup {
            rootContent
        }
        #endif
    }

    #if os(macOS)
    private var macOSAppearanceMode: AppAppearanceMode {
        AppAppearanceMode(rawValue: macOSColorSchemeRaw) ?? .system
    }

    @ViewBuilder
    private func applySharedEnvironments<Content: View>(to view: Content) -> some View {
        view
            .environmentObject(appSettings)
            .environmentObject(releaseNotes)
            .environmentObject(platformAccountService)
            .environmentObject(readingHistoryService)
            .environmentObject(readLaterService)
            .environmentObject(readingDurationService)
            .environmentObject(downloadService)
            .environmentObject(downloadService.taskStore)
            .environmentObject(blockingKeywordService)
            .environmentObject(searchHistoryService)
            .environmentObject(followUpdatesService)
            .environmentObject(webDAVSyncService)
            .environmentObject(macOSRouter)
            .preferredColorScheme(macOSAppearanceMode.colorScheme)
    }
    #endif

    @ViewBuilder
    private var rootContent: some View {
        let baseContent = ContentView()
                .environmentObject(appSettings)
                .environmentObject(releaseNotes)
                .environmentObject(platformAccountService)
                .environmentObject(readingHistoryService)
                .environmentObject(readLaterService)
                .environmentObject(readingDurationService)
                .environmentObject(downloadService)
                .environmentObject(downloadService.taskStore)
                .environmentObject(blockingKeywordService)
                .environmentObject(searchHistoryService)
                .environmentObject(followUpdatesService)
                .environmentObject(webDAVSyncService)
                .task {
                    Task.detached(priority: .utility) {
                        EhTagTranslationService.prepare()
                        NhentaiTagSuggestionService.prepare()
                    }
                    ImageCacheService.platformAccounts = platformAccountService
                    ImageCacheService.configure()
                    ComicDetailCacheService.configure()
                    downloadService.configure { platform in
                        platformAccountService.account(for: platform)
                    }
                    followUpdatesService.configure { platform in
                        platformAccountService.account(for: platform)
                    }
                    followUpdatesService.checkAutomaticallyIfNeeded()
                    await webDAVSyncService.synchronizeAutomaticallyIfNeeded()
                    hasCompletedInitialStartupSync = true
                }
                .onChange(of: scenePhase) { newValue in
                    switch newValue {
                    case .active:
                        downloadService.applicationDidBecomeActive()
                        if hasCompletedInitialStartupSync {
                            followUpdatesService.checkAutomaticallyIfNeeded()
                            Task {
                                await webDAVSyncService.synchronizeAutomaticallyIfNeeded()
                            }
                        }
                    case .background:
                        downloadService.applicationDidEnterBackground()
                    case .inactive:
                        break
                    @unknown default:
                        break
                    }
                }
                .onReceive(NotificationCenter.default.publisher(for: .picaxLocalFavoritesDidChange)) { _ in
                    followUpdatesService.reload()
                    #if os(iOS)
                    syncAccountsToWatch()
                    #endif
                }
                .onReceive(NotificationCenter.default.publisher(for: .picaxPlatformAccountsDidChange)) { _ in
                    platformAccountService.reloadFromDefaults()
                }
                .onReceive(NotificationCenter.default.publisher(for: .picaxBackupDidImport)) { _ in
                    reloadServicesAfterBackupImport()
                }

        #if os(iOS)
        baseContent
            .environmentObject(phoneWatchAccountSyncService)
            .picaxAppLockProtection()
            .onAppear { AppLockService.shared.scenePhaseChanged(scenePhase) }
            .onChange(of: scenePhase) { AppLockService.shared.scenePhaseChanged($0) }
            .onAppear(perform: syncAccountsToWatch)
            .onChange(of: platformAccountService.accounts) { _ in
                syncAccountsToWatch()
            }
            .onReceive(NotificationCenter.default.publisher(for: .picaxReadLaterDidChange)) { notification in
                if notification.object as AnyObject? !== readLaterService {
                    readLaterService.reloadFromDefaults()
                }
                syncAccountsToWatch()
            }
            .onReceive(NotificationCenter.default.publisher(for: .picaxReadingHistoryDidChange)) { notification in
                if notification.object as AnyObject? !== readingHistoryService {
                    readingHistoryService.reloadFromDefaults()
                }
                syncAccountsToWatch()
            }
            .onChange(of: syncsLocalFavorites) { _ in
                syncAccountsToWatch()
            }
            .onChange(of: syncsReadLater) { _ in
                syncAccountsToWatch()
            }
            .onChange(of: syncsReadingHistory) { _ in
                syncAccountsToWatch()
            }
        #elseif os(macOS)
        baseContent
            .environmentObject(macOSRouter)
            .picaxAppLockProtection()
            .onAppear { AppLockService.shared.applicationDidBecomeActive() }
        #else
        baseContent
        #endif
    }

    #if os(iOS)
    private func syncAccountsToWatch() {
        phoneWatchAccountSyncService.sync(
            platformAccountService: platformAccountService,
            syncsLocalFavorites: syncsLocalFavorites,
            syncsReadLater: syncsReadLater,
            syncsReadingHistory: syncsReadingHistory
        )
    }
    #endif

    private func reloadServicesAfterBackupImport() {
        appSettings.reloadFromDefaults()
        platformAccountService.reloadFromDefaults()
        readingHistoryService.reloadFromDefaults()
        readLaterService.reloadFromDefaults()
        readingDurationService.reloadFromDefaults()
        downloadService.reloadFromDefaults()
        blockingKeywordService.reloadFromDefaults()
        searchHistoryService.reloadFromDefaults()
        followUpdatesService.reload()
        ImageCacheService.configure()
        ComicDetailCacheService.configure()
        #if os(iOS)
        syncAccountsToWatch()
        #endif
    }
}
