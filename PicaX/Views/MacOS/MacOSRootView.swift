#if os(macOS)
import SwiftUI
import UniformTypeIdentifiers

struct MacOSRootView: View {
    @EnvironmentObject private var router: MacOSAppRouter
    @EnvironmentObject private var platformAccounts: PlatformAccountService
    @EnvironmentObject private var readingHistory: ReadingHistoryService
    @EnvironmentObject private var readLater: ReadLaterService
    @EnvironmentObject private var readingDuration: ReadingDurationService
    @EnvironmentObject private var downloadService: DownloadService
    @EnvironmentObject private var downloadTaskStore: DownloadTaskStore
    @EnvironmentObject private var followUpdates: FollowUpdatesService
    @EnvironmentObject private var releaseNotes: AppReleaseNotesStore
    @Environment(\.openURL) private var openURL

    @AppStorage(MacOSSettingsKey.showsLibrarySectionInSidebar) private var showsLibrarySectionInSidebar = true
    @AppStorage(MacOSSettingsKey.dockBadgeMode) private var dockBadgeModeRaw = MacOSDockBadgeMode.automatic.rawValue
    @AppStorage(MacOSSettingsKey.supportsWindowDragDrop) private var supportsWindowDragDrop = true

    private let contentService = ComicContentService()

    @State private var columnVisibility: NavigationSplitViewVisibility = .all
    @State private var isDropTargeted = false
    @State private var openedComicDetail: ComicListDetailRequest?
    @State private var showsLocalImporter = false
    @State private var showsDownloadQueueSheet = false
    @State private var toolInputTarget: HomeToolInputTarget?
    @State private var toolInputText = ""
    @State private var toolErrorMessage: String?
    @State private var presentedReleaseNotes: AppReleaseNotes?
    @State private var updateAlert: MacOSUpdateAlert?
    @State private var toastMessage: PicaxToastMessage?
    @State private var isCheckingUpdate = false

    private var activeDownloadCount: Int {
        downloadTaskStore.tasks.filter { $0.status == .downloading || $0.status == .queued }.count
    }

    private var failedDownloadCount: Int {
        downloadTaskStore.tasks.filter { $0.status == .failed }.count
    }

    private var unreadFollowCount: Int {
        followUpdates.isEnabled ? followUpdates.updatedCount : 0
    }

    private var sidebarSelectionBinding: Binding<MacOSSidebarDestination?> {
        Binding(
            get: { router.selectedDestination },
            set: { newValue in
                if let newValue {
                    router.selectedDestination = newValue
                }
            }
        )
    }

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            sidebarContent
        } detail: {
            detailContent
        }
        .navigationSplitViewStyle(.balanced)
        .picaxMacWindowMinSize(width: 920, height: 620)
        .onDrop(
            of: [UTType.fileURL, UTType.url, UTType.utf8PlainText],
            isTargeted: Binding(
                get: { supportsWindowDragDrop && isDropTargeted },
                set: { isDropTargeted = supportsWindowDragDrop ? $0 : false }
            ),
            perform: handleWindowDrop(providers:)
        )
        .overlay {
            if supportsWindowDragDrop && isDropTargeted {
                dropOverlay
            }
        }
        .picaxToast($toastMessage)
        .sheet(isPresented: $showsLocalImporter) {
            LocalComicImportSheet()
                .picaxMacSheetFrame(width: 520, height: 420)
        }
        .sheet(isPresented: $showsDownloadQueueSheet) {
            DownloadQueueSheet()
                .picaxMacSheetFrame(width: 540, height: 520)
        }
        .sheet(item: $presentedReleaseNotes) { notes in
            ReleaseNotesSheet(releaseNotes: notes)
                .picaxMacSheetFrame(width: 560, height: 540)
        }
        .alert(toolInputTarget?.title ?? "", isPresented: toolInputDialogBinding) {
            if let target = toolInputTarget {
                TextField(target.placeholder, text: $toolInputText)
                    .autocorrectionDisabled()

                Button("打开") {
                    submitToolInput(target: target)
                }
                .disabled(toolInputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                Button("取消", role: .cancel) {
                    resetToolInput()
                }
            }
        } message: {
            if let target = toolInputTarget {
                Text(target.prompt)
            }
        }
        .alert("提示", isPresented: toolErrorBinding) {
            Button("好", role: .cancel) {}
        } message: {
            Text(toolErrorMessage ?? "")
        }
        .alert(
            updateAlert?.title ?? "",
            isPresented: updateAlertBinding,
            presenting: updateAlert
        ) { alert in
            if let releaseURL = alert.releaseURL {
                Button("打开发布页") {
                    openURL(releaseURL)
                }
            }
            Button("好", role: .cancel) {}
        } message: { alert in
            Text(alert.message)
        }
        .onAppear {
            syncDockBadge()
        }
        .onChange(of: activeDownloadCount) { _ in
            syncDockBadge()
        }
        .onChange(of: unreadFollowCount) { _ in
            syncDockBadge()
        }
        .onChange(of: dockBadgeModeRaw) { _ in
            syncDockBadge()
        }
        .onChange(of: router.pendingCommand) { command in
            guard command != nil else { return }
            handleRouterCommand()
        }
        .onChange(of: router.pendingComicDetailToOpen) { item in
            guard let item else { return }
            router.pendingComicDetailToOpen = nil
            openedComicDetail = ComicListDetailRequest(item: item)
        }
        .onChange(of: showsLibrarySectionInSidebar) { isShown in
            if !isShown, router.selectedDestination.section == .library {
                router.selectedDestination = .home
            }
        }
    }

    private var sidebarContent: some View {
        List(selection: sidebarSelectionBinding) {
            Section(MacOSSidebarSection.browse.title) {
                ForEach(MacOSSidebarDestination.browseDestinations) { destination in
                    sidebarRow(for: destination)
                }
            }

            if showsLibrarySectionInSidebar {
                Section(MacOSSidebarSection.library.title) {
                    ForEach(MacOSSidebarDestination.libraryDestinations) { destination in
                        sidebarRow(for: destination)
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .navigationSplitViewColumnWidth(min: 196, ideal: 224, max: 280)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            sidebarFooter
        }
    }

    private func sidebarRow(for destination: MacOSSidebarDestination) -> some View {
        Label(destination.title, systemImage: destination.systemImage)
            .badge(badgeCount(for: destination))
            .tag(destination)
    }

    private func badgeCount(for destination: MacOSSidebarDestination) -> Int {
        switch destination {
        case .home:
            showsLibrarySectionInSidebar ? 0 : unreadFollowCount
        case .readLater:
            readLater.records.count
        case .followUpdates:
            unreadFollowCount
        case .downloads:
            activeDownloadCount > 0 ? activeDownloadCount : failedDownloadCount
        case .favorites, .explore, .categories, .search, .history, .readingDuration:
            0
        }
    }

    private var sidebarFooter: some View {
        VStack(spacing: 0) {
            Divider()
            VStack(spacing: 6) {
                if activeDownloadCount > 0 || failedDownloadCount > 0 {
                    Button {
                        showsDownloadQueueSheet = true
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: failedDownloadCount > 0 ? "exclamationmark.arrow.circlepath" : "arrow.down.circle.fill")
                                .foregroundStyle(failedDownloadCount > 0 ? .red : Color.accentColor)
                            Text(
                                activeDownloadCount > 0
                                    ? "下载中：\(activeDownloadCount) 个任务"
                                    : "下载失败：\(failedDownloadCount) 个任务"
                            )
                            .font(.caption.weight(.medium))
                            .lineLimit(1)
                            Spacer()
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(
                            (failedDownloadCount > 0 ? Color.red : Color.accentColor).opacity(0.12),
                            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                        )
                    }
                    .buttonStyle(.plain)
                    .help("打开下载队列")
                }

                HStack(spacing: 6) {
                    SettingsLink {
                        Label("设置", systemImage: "gearshape")
                            .font(.subheadline)
                    }
                    .buttonStyle(.borderless)
                    .help("打开应用设置 (⌘,)")

                    Spacer()

                    Button {
                        toolInputText = ""
                        toolInputTarget = .openLink
                    } label: {
                        Image(systemName: "link")
                    }
                    .buttonStyle(.borderless)
                    .help("打开漫画链接 (⌘L)")

                    Button {
                        showsLocalImporter = true
                    } label: {
                        Image(systemName: "square.and.arrow.down")
                    }
                    .buttonStyle(.borderless)
                    .help("导入本地漫画 (⌘I)")
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
        }
    }

    private var detailContent: some View {
        NavigationStack {
            destinationRootView(for: router.selectedDestination)
                .picaxNavigationDestination(item: $openedComicDetail) { request in
                    ComicDetailPage(item: request.item, service: contentService)
                }
        }
        .id(router.selectedDestination)
    }

    @ViewBuilder
    private func destinationRootView(for destination: MacOSSidebarDestination) -> some View {
        switch destination {
        case .home:
            HomePage()
                .navigationTitle("主页")
        case .favorites:
            FavoritesPage()
                .navigationTitle("收藏")
        case .explore:
            ExplorePage()
                .navigationTitle("发现")
        case .categories:
            CategoriesPage()
                .navigationTitle("分类")
        case .search:
            ComicSearchPage(hidesTabBar: false)
                .id(router.searchFocusNonce)
        case .history:
            ReadingHistoryListPage(service: contentService)
        case .readLater:
            ReadLaterListPage(service: contentService)
        case .followUpdates:
            FollowUpdatesPage(service: contentService)
        case .downloads:
            DownloadListPage(service: contentService)
        case .readingDuration:
            ReadingDurationListPage(service: contentService)
        }
    }

    private var dropOverlay: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(Color.accentColor, style: StrokeStyle(lineWidth: 2, dash: [8, 6]))
                }

            VStack(spacing: 12) {
                Image(systemName: "tray.and.arrow.down.fill")
                    .font(.system(size: 36))
                    .foregroundStyle(Color.accentColor)
                Text("松开以导入或打开")
                    .font(.title3.weight(.semibold))
                Text("支持拖入 ZIP / CBZ / PDF 本地漫画，或拖入受支持的漫画网址")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(28)
        }
        .padding(16)
        .allowsHitTesting(false)
        .transition(.opacity)
    }

    private func syncDockBadge() {
        MacOSDesktopService.updateDockBadge(
            modeRawValue: dockBadgeModeRaw,
            activeDownloads: activeDownloadCount,
            unreadFollowUpdates: unreadFollowCount
        )
    }

    private func handleRouterCommand() {
        guard let command = router.consumeCommand() else { return }
        switch command {
        case .openLink:
            toolInputText = ""
            toolInputTarget = .openLink
        case .openJMComicID:
            toolInputText = ""
            toolInputTarget = .jmComicID
        case .importLocalComic:
            showsLocalImporter = true
        case .focusSearch:
            router.navigate(to: .search)
        case .checkForUpdates:
            Task { await checkForUpdates() }
        case .showReleaseNotes:
            if let currentNotes = releaseNotes.currentReleaseNotes {
                presentedReleaseNotes = currentNotes
            } else {
                toastMessage = PicaxToastMessage("当前版本没有附带更新日志", systemImage: "doc.text")
            }
        }
    }

    private func handleWindowDrop(providers: [NSItemProvider]) -> Bool {
        guard supportsWindowDragDrop, !providers.isEmpty else { return false }

        Task { @MainActor in
            var localFiles: [URL] = []
            var firstLinkText: String?

            for provider in providers {
                if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier),
                   let url = await loadDroppedURL(from: provider, typeIdentifier: UTType.fileURL.identifier) {
                    switch MacOSDropPayloadClassifier.classify(url: url) {
                    case .localComicFile(let fileURL):
                        localFiles.append(fileURL)
                    case .comicLink(let text):
                        firstLinkText = firstLinkText ?? text
                    case .unsupported:
                        break
                    }
                    continue
                }

                if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier),
                   let url = await loadDroppedURL(from: provider, typeIdentifier: UTType.url.identifier) {
                    switch MacOSDropPayloadClassifier.classify(url: url) {
                    case .localComicFile(let fileURL):
                        localFiles.append(fileURL)
                    case .comicLink(let text):
                        firstLinkText = firstLinkText ?? text
                    case .unsupported:
                        break
                    }
                    continue
                }

                if provider.hasItemConformingToTypeIdentifier(UTType.utf8PlainText.identifier),
                   let text = await loadDroppedText(from: provider) {
                    switch MacOSDropPayloadClassifier.classify(text: text) {
                    case .localComicFile(let fileURL):
                        localFiles.append(fileURL)
                    case .comicLink(let link):
                        firstLinkText = firstLinkText ?? link
                    case .unsupported:
                        break
                    }
                }
            }

            if !localFiles.isEmpty {
                await importDroppedFiles(localFiles)
            } else if let firstLinkText {
                switch HomeToolLinkParser.item(from: firstLinkText) {
                case .success(let item):
                    openedComicDetail = ComicListDetailRequest(item: item)
                case .failure(let error):
                    toastMessage = PicaxToastMessage(error.message, systemImage: "exclamationmark.triangle")
                }
            } else {
                toastMessage = PicaxToastMessage("仅支持拖入 ZIP / CBZ / PDF 文件或受支持的漫画链接", systemImage: "exclamationmark.triangle")
            }
        }

        return true
    }

    private func importDroppedFiles(_ urls: [URL]) async {
        var successCount = 0
        var lastError: String?

        toastMessage = PicaxToastMessage("正在导入 \(urls.count) 个本地漫画…", systemImage: "square.and.arrow.down")

        for url in urls {
            do {
                try await downloadService.importComic(from: url)
                successCount += 1
            } catch {
                lastError = error.localizedDescription
            }
        }

        if successCount > 0 {
            toastMessage = PicaxToastMessage(
                "已导入 \(successCount) 部本地漫画",
                systemImage: "checkmark.circle.fill"
            )
            router.selectedDestination = .downloads
        } else if let lastError {
            toolErrorMessage = lastError
        }
    }

    private func loadDroppedURL(from provider: NSItemProvider, typeIdentifier: String) async -> URL? {
        await withCheckedContinuation { continuation in
            provider.loadItem(forTypeIdentifier: typeIdentifier, options: nil) { item, _ in
                if let url = item as? URL {
                    continuation.resume(returning: url)
                } else if let data = item as? Data,
                          let url = URL(dataRepresentation: data, relativeTo: nil) {
                    continuation.resume(returning: url)
                } else if let string = item as? String,
                          let url = URL(string: string) {
                    continuation.resume(returning: url)
                } else {
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    private func loadDroppedText(from provider: NSItemProvider) async -> String? {
        await withCheckedContinuation { continuation in
            provider.loadItem(forTypeIdentifier: UTType.utf8PlainText.identifier, options: nil) { item, _ in
                if let text = item as? String {
                    continuation.resume(returning: text)
                } else if let data = item as? Data,
                          let text = String(data: data, encoding: .utf8) {
                    continuation.resume(returning: text)
                } else {
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    private func submitToolInput(target: HomeToolInputTarget) {
        let value = toolInputText
        resetToolInput()
        switch target {
        case .openLink:
            switch HomeToolLinkParser.item(from: value) {
            case .success(let item):
                openedComicDetail = ComicListDetailRequest(item: item)
            case .failure(let error):
                toolErrorMessage = error.message
            }
        case .jmComicID:
            guard let id = HomeToolLinkParser.jmComicID(from: value) else {
                toolErrorMessage = "请输入 jm123 或纯数字车牌号"
                return
            }
            openedComicDetail = ComicListDetailRequest(item: HomeToolLinkParser.jmComicItem(id: id))
        }
    }

    private func resetToolInput() {
        toolInputTarget = nil
        toolInputText = ""
    }

    @MainActor
    private func checkForUpdates() async {
        guard !isCheckingUpdate else { return }
        isCheckingUpdate = true
        defer { isCheckingUpdate = false }

        let currentVersion = Bundle.main.appVersion
        do {
            let result = try await AppUpdateService.checkLatestRelease(currentVersion: currentVersion)
            if result.hasUpdate {
                updateAlert = MacOSUpdateAlert(
                    title: "发现新版本",
                    message: "当前版本 \(result.currentVersion)，最新版本 \(result.latestVersion)。可以前往发布页查看更新内容。",
                    releaseURL: result.releaseURL
                )
            } else {
                updateAlert = MacOSUpdateAlert(
                    title: "已是最新版本",
                    message: "当前版本 \(result.currentVersion) 已是最新版本。",
                    releaseURL: nil
                )
            }
        } catch {
            updateAlert = MacOSUpdateAlert(
                title: "检查更新失败",
                message: error.localizedDescription,
                releaseURL: nil
            )
        }
    }

    private var toolInputDialogBinding: Binding<Bool> {
        Binding(
            get: { toolInputTarget != nil },
            set: { if !$0 { resetToolInput() } }
        )
    }

    private var toolErrorBinding: Binding<Bool> {
        Binding(
            get: { toolErrorMessage != nil },
            set: { if !$0 { toolErrorMessage = nil } }
        )
    }

    private var updateAlertBinding: Binding<Bool> {
        Binding(
            get: { updateAlert != nil },
            set: { if !$0 { updateAlert = nil } }
        )
    }
}

private struct MacOSUpdateAlert: Identifiable {
    let id = UUID()
    let title: String
    let message: String
    let releaseURL: URL?
}
#endif
