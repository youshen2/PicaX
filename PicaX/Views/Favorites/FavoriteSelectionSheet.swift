import SwiftUI

struct FavoriteSelectionSheet: View {
    @Environment(\.dismiss) private var dismiss
    let item: ComicListItem
    let service: ComicContentService
    let account: PlatformAccount?
    @State private var localFolders: [LocalFavoriteFolder] = []
    @State private var savedLocalFolderIDs = Set<String>()
    @State private var platformFolders: [PlatformFavoriteFolder] = []
    @State private var selectedTarget: FavoriteSelectionTarget?
    @State private var isLoadingPlatformFolders = false
    @State private var isSaving = false
    @State private var errorMessage: String?

    init(item: ComicListItem, service: ComicContentService, account: PlatformAccount?) {
        self.item = item
        self.service = service
        self.account = account
    }

    var body: some View {
        PicaxNavigationContainer {
            favoriteList
                .picaxInsetGroupedListStyle()
                .navigationTitle("选择收藏夹")
                .picaxNavigationBarTitleDisplayModeInline()
                .safeAreaInset(edge: .bottom) {
                    saveButton
                }
                .toolbar {
                    ToolbarItem(placement: .picaxTopBarTrailing) {
                        Button {
                            dismiss()
                        } label: {
                            Image(systemName: "xmark")
                        }
                        .accessibilityLabel("关闭")
                    }
                }
                .task {
                    await loadFolders()
                }
                .alert("操作失败", isPresented: favoriteErrorBinding) {
                    Button("好", role: .cancel) {}
                } message: {
                    Text(errorMessage ?? "")
                }
        }
        .picaxMacSheetFrame(width: 460, height: 480)
    }

    private var favoriteList: some View {
        List {
            localFoldersSection

            if service.supportsPlatformFavorite(platform: item.platform) {
                platformFoldersSection
            }
        }
    }

    private var localFoldersSection: some View {
        Section {
            ForEach(localFolders) { folder in
                localFolderRow(folder)
            }
        } header: {
            Text("本地收藏夹")
        }
    }

    private var platformFoldersSection: some View {
        Section {
            platformFoldersContent
        } header: {
            Text("平台收藏夹")
        } footer: {
            if let errorMessage {
                Text(errorMessage)
            }
        }
    }

    @ViewBuilder
    private var platformFoldersContent: some View {
        if account == nil {
            ContentUnavailableView("未登录", systemImage: "person.crop.circle.badge.exclamationmark", description: Text("登录后可添加到平台收藏"))
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
        } else if isLoadingPlatformFolders {
            HStack(spacing: 10) {
                ProgressView()
                Text("正在加载收藏夹")
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 8)
        } else {
            ForEach(platformFolders) { folder in
                platformFolderRow(folder)
            }
        }
    }

    private func localFolderRow(_ folder: LocalFavoriteFolder) -> some View {
        let target = FavoriteSelectionTarget.local(folder)
        let isSaved = savedLocalFolderIDs.contains(folder.id)
        return FavoriteTargetRow(
            title: folder.title,
            subtitle: isSaved ? "已在此收藏夹" : folder.subtitle,
            systemImage: isSaved ? "folder.fill" : "folder",
            accentColor: .orange,
            isSelected: selectedTarget?.id == target.id,
            badgeText: isSaved ? "已收藏" : nil
        ) {
            AppHaptics.selection()
            selectedTarget = target
        }
    }

    private func platformFolderRow(_ folder: PlatformFavoriteFolder) -> some View {
        let target = FavoriteSelectionTarget.platform(folder)
        return FavoriteTargetRow(
            title: folder.title,
            subtitle: folder.subtitle,
            systemImage: item.platform.systemImage,
            accentColor: item.accentColor,
            isSelected: selectedTarget?.id == target.id,
            badgeText: nil
        ) {
            AppHaptics.selection()
            selectedTarget = target
        }
    }

    private var isSelectedTargetAlreadySavedLocally: Bool {
        guard case .local(let folder) = selectedTarget else { return false }
        return savedLocalFolderIDs.contains(folder.id)
    }

    private var saveButton: some View {
        Button(role: isSelectedTargetAlreadySavedLocally ? .destructive : nil) {
            Task {
                await save()
            }
        } label: {
            if isSaving {
                ProgressView()
                    .frame(maxWidth: .infinity)
            } else {
                Text(isSelectedTargetAlreadySavedLocally ? "从本地收藏移除" : "添加到收藏")
                    .frame(maxWidth: .infinity)
            }
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .disabled(isSaving || selectedTarget == nil)
        .padding(.horizontal)
        .padding(.vertical, 10)
        .background(.bar)
    }

    private var favoriteErrorBinding: Binding<Bool> {
        Binding {
            errorMessage != nil && !isLoadingPlatformFolders
        } set: { isPresented in
            if !isPresented {
                errorMessage = nil
            }
        }
    }

    private func loadFolders() async {
        localFolders = service.localFolders
        savedLocalFolderIDs = service.localFavoriteFolderIDs(containing: item)
        if selectedTarget == nil, let first = localFolders.first {
            selectedTarget = .local(first)
        }

        guard service.supportsPlatformFavorite(platform: item.platform), account != nil else {
            return
        }

        isLoadingPlatformFolders = true
        defer { isLoadingPlatformFolders = false }

        do {
            platformFolders = try await service.loadPlatformFavoriteFolders(item: item, account: account)
        } catch {
            errorMessage = error.localizedDescription
            platformFolders = []
        }
    }

    private func save() async {
        guard let selectedTarget, !isSaving else {
            return
        }

        isSaving = true
        defer { isSaving = false }

        do {
            switch selectedTarget {
            case .local(let folder):
                if savedLocalFolderIDs.contains(folder.id) {
                    service.removeLocalFavorite(item: item, folder: folder)
                    savedLocalFolderIDs.remove(folder.id)
                } else {
                    service.addLocalFavorite(item: item, folder: folder)
                    savedLocalFolderIDs.insert(folder.id)
                }
            case .platform(let folder):
                try await service.addPlatformFavorite(item: item, folder: folder, account: account)
            }
            AppHaptics.success()
            dismiss()
        } catch {
            AppHaptics.error()
            errorMessage = error.localizedDescription
        }
    }
}

private struct FavoriteTargetRow: View {
    let title: String
    let subtitle: String
    let systemImage: String
    let accentColor: Color
    let isSelected: Bool
    let badgeText: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: systemImage)
                    .font(.title3)
                    .foregroundStyle(accentColor)
                    .frame(width: 28)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(title)
                            .font(.headline)
                        if let badgeText {
                            Text(badgeText)
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(accentColor)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(accentColor.opacity(0.14), in: Capsule())
                        }
                    }
                    Text(subtitle)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(accentColor)
                }
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private enum FavoriteSelectionTarget: Identifiable, Hashable {
    case local(LocalFavoriteFolder)
    case platform(PlatformFavoriteFolder)

    var id: String {
        switch self {
        case .local(let folder):
            "local-\(folder.id)"
        case .platform(let folder):
            "platform-\(folder.platform.id)-\(folder.id)"
        }
    }
}
