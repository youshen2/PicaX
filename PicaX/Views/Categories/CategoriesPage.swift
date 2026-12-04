import SwiftUI

struct CategoriesPage: View {
    @EnvironmentObject private var platformAccounts: PlatformAccountService
    @StateObject private var viewModel = CategoriesViewModel(service: ComicContentService())
    @AppStorage(ExploreSettingsKey.categoriesLastSelectedPlatform) private var lastSelectedPlatformID = ComicPlatform.picacg.rawValue
    @State private var selectedPlatform: ComicPlatform = .picacg
    @State private var didInitializePlatform = false

    var body: some View {
        List {
            Section {
                Picker("平台", selection: $selectedPlatform) {
                    ForEach(ComicPlatform.onlinePlatforms) { platform in
                        Label(platform.title, systemImage: platform.systemImage)
                            .tag(platform)
                    }
                }
                .picaxPlatformPickerStyle()
            } header: {
                Text("平台")
            }

            switch viewModel.state {
            case .idle, .loading:
                CategoryLoadingSection()
            case .loaded(let items, _):
                if items.isEmpty {
                    Section {
                        ContentUnavailableView("暂无分类", systemImage: "square.grid.2x2")
                            .listRowBackground(Color.clear)
                    }
                } else {
                    ForEach(viewModel.groupedDisplayItems) { group in
                        Section(group.title) {
                            ForEach(group.items) { item in
                                NavigationLink {
                                    ComicSearchPage(
                                        initialQuery: searchQuery(for: item),
                                        platform: item.platform,
                                        recordsInitialSearchInHistory: false
                                    )
                                } label: {
                                    CategoryListRow(item: item)
                                }
                            }
                        }
                    }

                    if viewModel.canLoadMore {
                        Section {
                            CategoryAutoLoadRow()
                                .onAppear {
                                    viewModel.loadMoreCategories()
                                }
                        }
                    }
                }
            case .failed(let message):
                Section {
                    ContentUnavailableView {
                        Label("加载失败", systemImage: "exclamationmark.triangle")
                    } description: {
                        Text(message)
                    } actions: {
                        Button("重试") {
                            Task { await loadCategories(force: true) }
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .listRowBackground(Color.clear)
                }
            }
        }
        .picaxInsetGroupedListStyle()
        .background(AppColor.groupedBackground)
        .navigationTitle("分类")
        .refreshable {
            await loadCategories(force: true)
        }
        .onAppear {
            guard !didInitializePlatform else { return }
            if let saved = ComicPlatform(rawValue: lastSelectedPlatformID),
               ComicPlatform.onlinePlatforms.contains(saved) {
                selectedPlatform = saved
            }
            didInitializePlatform = true
        }
        .picaxOnChange(of: selectedPlatform) { _, newValue in
            lastSelectedPlatformID = newValue.rawValue
        }
        .task(id: selectedPlatform) {
            await loadCategories()
        }
    }

    private func loadCategories(force: Bool = false) async {
        await viewModel.load(
            platform: selectedPlatform,
            account: platformAccounts.account(for: selectedPlatform),
            force: force
        )
    }

    private func searchQuery(for item: ComicCategoryItem) -> String {
        let categoryPrefix = "category:"
        guard item.query.hasPrefix(categoryPrefix) else {
            return item.query
        }
        return String(item.query.dropFirst(categoryPrefix.count))
    }
}
