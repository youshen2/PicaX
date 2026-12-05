#if os(macOS)
import SwiftUI

struct MacOSSettingsView: View {
    @State private var selectedRoute: SettingsRoute? = .platformAccounts
    @State private var searchText = ""

    private var normalizedSearchText: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var matchingRoutes: [SettingsRoute] {
        SettingsRoute.allCases.filter { $0.matches(normalizedSearchText) }
    }

    private var activeRoute: SettingsRoute {
        if let selectedRoute, matchingRoutes.contains(selectedRoute) {
            return selectedRoute
        }
        return matchingRoutes.first ?? .platformAccounts
    }

    var body: some View {
        NavigationSplitView {
            List(selection: $selectedRoute) {
                if matchingRoutes.isEmpty {
                    ContentUnavailableView(
                        "没有找到设置",
                        systemImage: "magnifyingglass",
                        description: Text("换个关键词再试。")
                    )
                    .listRowBackground(Color.clear)
                } else {
                    settingsSidebarSection("账号", routes: [.platformAccounts])
                    settingsSidebarSection(
                        "浏览与阅读",
                        routes: [.home, .explore, .search, .comicList, .comicDetail, .reader]
                    )
                    settingsSidebarSection(
                        "内容与数据",
                        routes: [.downloads, .history, .readingDuration, .blockingKeywords, .storage, .backup]
                    )
                    settingsSidebarSection(
                        "网络与应用",
                        routes: [.macOS, .appDisplay, .appBehavior, .network, .about]
                    )
                }
            }
            .listStyle(.sidebar)
            .searchable(text: $searchText, placement: .sidebar, prompt: "搜索设置")
            .navigationSplitViewColumnWidth(min: 200, ideal: 230, max: 280)
        } detail: {
            NavigationStack {
                SettingsDestinationView(route: activeRoute)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .id(activeRoute)
        }
        .navigationSplitViewStyle(.balanced)
        .frame(minWidth: 760, idealWidth: 840, minHeight: 540, idealHeight: 620)
        .onChange(of: searchText) { _ in
            if let current = selectedRoute, !matchingRoutes.contains(current) {
                selectedRoute = matchingRoutes.first
            }
        }
    }

    @ViewBuilder
    private func settingsSidebarSection(_ title: String, routes sectionRoutes: [SettingsRoute]) -> some View {
        let visibleRoutes = sectionRoutes.filter(matchingRoutes.contains)
        if !visibleRoutes.isEmpty {
            Section(title) {
                ForEach(visibleRoutes) { route in
                    Label(route.title, systemImage: route.systemImage)
                        .tag(route)
                }
            }
        }
    }
}
#endif
