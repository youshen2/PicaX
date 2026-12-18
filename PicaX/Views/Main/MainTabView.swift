import SwiftUI

struct MainTabView: View {
    private enum Selection: Hashable {
        case app(AppTab)
        case search
    }

    @EnvironmentObject private var followUpdates: FollowUpdatesService
    @AppStorage(AppAppearanceSettingsKey.allowsAdaptiveVerticalBars) private var allowsAdaptiveVerticalBars = true
    @State private var selectedTab: Selection

    init() {
        let savedTabRaw = UserDefaults.standard.string(forKey: AppBehaviorSettingsKey.defaultLaunchTab) ?? ""
        let initialTab = AppTab(rawValue: savedTabRaw) ?? .home
        _selectedTab = State(initialValue: .app(initialTab))
    }

    private var homeBadgeCount: Int {
        followUpdates.isEnabled ? followUpdates.updatedCount : 0
    }

    @ViewBuilder
    var body: some View {
        #if os(macOS)
        MacOSRootView()
        #elseif os(iOS)
        if #available(iOS 18.0, *) {
            searchIntegratedTabView
        } else {
            legacyTabView
        }
        #else
        legacyTabView
        #endif
    }

    #if os(iOS)
    @available(iOS 18.0, *)
    private var searchTabRole: TabRole {
        // Keep search visually distinct even when automatic keyboard focus is off.
        #if compiler(>=6.4)
        if #available(iOS 27.0, *) { return .prominent }
        #endif
        return .search
    }

    @available(iOS 18.0, *)
    private var searchIntegratedTabView: some View {
        TabView(selection: $selectedTab) {
            ForEach(AppTab.allCases) { tab in
                Tab(
                    tab.title,
                    systemImage: selectedTab == .app(tab) ? tab.selectedSystemImage : tab.systemImage,
                    value: Selection.app(tab)
                ) {
                    tabNavigationContainer(for: tab, includesSearchButton: false)
                }
                .badge(tab == .home ? homeBadgeCount : 0)
            }

            Tab("搜索", systemImage: "magnifyingglass", value: Selection.search, role: searchTabRole) {
                PicaxNavigationContainer {
                    ComicSearchPage(hidesTabBar: false)
                        .picaxTabBarRoot()
                }
            }
        }
        .picaxToolbarVerticalCompressionBehavior(.prefersTabBar)
        .picaxToolbarVerticalBehavior(allowsVerticalBar: allowsAdaptiveVerticalBars)
    }
    #endif

    private var legacyTabView: some View {
        TabView(selection: $selectedTab) {
            ForEach(AppTab.allCases) { tab in
                tabNavigationContainer(for: tab, includesSearchButton: true)
                    .tabItem {
                        Label(
                            tab.title,
                            systemImage: selectedTab == .app(tab) ? tab.selectedSystemImage : tab.systemImage
                        )
                    }
                    .badge(tab == .home ? homeBadgeCount : 0)
                    .tag(Selection.app(tab))
            }
        }
    }

    private func tabNavigationContainer(for tab: AppTab, includesSearchButton: Bool) -> some View {
        PicaxNavigationContainer {
            tabContent(for: tab)
                .picaxTabBarRoot()
                .navigationTitle(tab.title)
                .toolbar {
                    ToolbarItemGroup(placement: .picaxTopBarTrailing) {
                        if includesSearchButton {
                            NavigationLink {
                                ComicSearchPage()
                                    .picaxHidesTabBar()
                            } label: {
                                Label("搜索", systemImage: "magnifyingglass")
                            }
                        }

                        NavigationLink {
                            SettingsPage()
                                .picaxHidesTabBar()
                        } label: {
                            Label("设置", systemImage: "gearshape")
                        }
                    }
                }
        }
    }

    @ViewBuilder
    private func tabContent(for tab: AppTab) -> some View {
        switch tab {
        case .home:
            HomePage()
        case .favorites:
            FavoritesPage()
        case .explore:
            ExplorePage()
        case .categories:
            CategoriesPage()
        }
    }
}

struct MainTabView_Previews: PreviewProvider {
    static var previews: some View {
        let downloadService = DownloadService(defaults: .preview)

        MainTabView()
            .environmentObject(PlatformAccountService())
            .environmentObject(ReadingHistoryService(defaults: .preview))
            .environmentObject(ReadLaterService(defaults: .preview))
            .environmentObject(ReadingDurationService(defaults: .preview))
            .environmentObject(downloadService)
            .environmentObject(downloadService.taskStore)
            .environmentObject(BlockingKeywordService(defaults: .preview))
            .environmentObject(SearchHistoryService(defaults: .preview))
            .environmentObject(FollowUpdatesService(defaults: .preview))
    }
}
