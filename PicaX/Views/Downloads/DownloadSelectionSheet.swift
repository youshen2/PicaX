import SwiftUI

struct DownloadSelectionSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var downloadService: DownloadService
    @EnvironmentObject private var downloadTaskStore: DownloadTaskStore
    @AppStorage(DownloadSettingsKey.downloadsCommentsByDefault) private var downloadsCommentsByDefault = false

    let detail: ComicDetailInfo
    @State private var selectedIndexes: Set<Int> = []
    @State private var message: String?
    @State private var downloadsComments = false
    @State private var enhancementModel = ""
    @State private var didApplyDefaultOptions = false

    var body: some View {
        let currentDownloadedIndexes = downloadedIndexes
        let currentTask = activeTask
        let currentAvailableIndexes = Set(detail.chapters.indices.filter { !currentDownloadedIndexes.contains($0) })

        PicaxNavigationContainer {
            List {
                if detail.chapters.isEmpty {
                    ContentUnavailableView("暂无可下载章节", systemImage: "tray")
                        .listRowBackground(Color.clear)
                } else {
                    Section {
                        downloadEnhancementPicker(selection: $enhancementModel)
                            .disabled(currentTask != nil)
                        Toggle("一并下载评论区", isOn: $downloadsComments)
                            .disabled(!detail.item.supportsComments || currentTask != nil)
                    } footer: {
                        Text(detail.item.supportsComments ? "详情评论和章节评论会保存到本地。" : "当前来源不支持评论区下载。")
                    }

                    Section {
                        ForEach(Array(detail.chapters.enumerated()), id: \.element.id) { index, chapter in
                            let isDownloaded = currentDownloadedIndexes.contains(index)
                            let isDisabled = currentTask != nil
                            let isSelected = selectedIndexes.contains(index)

                            Button {
                                toggle(index)
                            } label: {
                                DownloadChapterSelectionRow(
                                    chapter: chapter,
                                    index: index,
                                    isSelected: isSelected,
                                    isDownloaded: isDownloaded,
                                    isDisabled: isDisabled
                                )
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .disabled(isDownloaded || isDisabled)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(chapter.title)
                            .accessibilityValue(
                                isDownloaded
                                    ? "已下载"
                                    : (isSelected ? "已选择" : "未选择")
                            )
                            .accessibilityHint(
                                isDisabled
                                    ? "已有下载任务，当前不可更改"
                                    : (isDownloaded ? "该章节已下载" : "轻点切换选择状态")
                            )
                            .accessibilityAddTraits(isSelected ? .isSelected : [])
                        }
                    } header: {
                        Text(detail.item.title)
                    } footer: {
                        if let task = currentTask {
                            Text(task.statusText)
                        }
                    }
                }
            }
            .picaxInsetGroupedListStyle()
            .background(AppColor.groupedBackground)
            .navigationTitle("下载漫画")
            .picaxNavigationBarTitleDisplayModeInline()
            .toolbar {
                ToolbarItem(placement: .picaxTopBarLeading) {
                    if currentTask == nil, currentAvailableIndexes.count > 1 {
                        Menu {
                            Button {
                                AppHaptics.selection()
                                selectedIndexes = currentAvailableIndexes
                            } label: {
                                Label("全选未下载（\(currentAvailableIndexes.count)）", systemImage: "checkmark.circle")
                            }
                            .disabled(selectedIndexes == currentAvailableIndexes)

                            Button {
                                AppHaptics.selection()
                                selectedIndexes = currentAvailableIndexes.subtracting(selectedIndexes)
                            } label: {
                                Label("反选", systemImage: "arrow.triangle.2.circlepath")
                            }

                            Button(role: .destructive) {
                                AppHaptics.selection()
                                selectedIndexes.removeAll()
                            } label: {
                                Label("清空选择", systemImage: "xmark.circle")
                            }
                            .disabled(selectedIndexes.isEmpty)
                        } label: {
                            Label("批量选择", systemImage: "checklist")
                        }
                    }
                }

                ToolbarItem(placement: .picaxTopBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                    }
                    .accessibilityLabel("关闭")
                }
            }
            .safeAreaInset(edge: .bottom) {
                DownloadSelectionFooter(
                    message: message,
                    selectedCount: selectedIndexes.count,
                    canDownloadAll: currentTask == nil && !currentAvailableIndexes.isEmpty,
                    canDownloadSelected: currentTask == nil && !selectedIndexes.isEmpty,
                    isActive: currentTask != nil,
                    downloadAll: {
                        enqueue(Array(currentAvailableIndexes))
                    },
                    downloadSelected: {
                        enqueue(Array(selectedIndexes))
                    }
                )
            }
            .onAppear {
                if !didApplyDefaultOptions {
                    downloadsComments = downloadsCommentsByDefault && detail.item.supportsComments
                    let model = currentTask == nil ? downloadService.defaultEnhancementModel : currentTask?.enhancementModel
                    enhancementModel = model?.rawValue ?? ""
                    didApplyDefaultOptions = true
                }

                if selectedIndexes.isEmpty,
                   currentAvailableIndexes.count == 1,
                   let onlyIndex = currentAvailableIndexes.first {
                    selectedIndexes = [onlyIndex]
                }
            }
        }
        .picaxMacSheetFrame(width: 520, height: 560)
    }

    private var downloadedIndexes: Set<Int> {
        downloadService.downloadedChapterIndexes(for: detail.item)
    }

    private var activeTask: ComicDownloadTask? {
        downloadTaskStore.task(for: detail.item)
    }

    private var availableIndexes: Set<Int> {
        Set(detail.chapters.indices.filter { !downloadedIndexes.contains($0) })
    }

    private func toggle(_ index: Int) {
        guard activeTask == nil, availableIndexes.contains(index) else { return }
        AppHaptics.selection()
        if selectedIndexes.contains(index) {
            selectedIndexes.remove(index)
        } else {
            selectedIndexes.insert(index)
        }
    }

    private func enqueue(_ indexes: [Int]) {
        let result = downloadService.enqueue(
            detail: detail,
            chapterIndexes: indexes,
            downloadsComments: downloadsComments,
            enhancementModel: ImageEnhancementModel(rawValue: enhancementModel)
        )
        switch result {
        case .queued:
            AppHaptics.success()
            dismiss()
        default:
            AppHaptics.warning()
            message = result.message
        }
    }
}

private struct DownloadChapterSelectionRow: View {
    let chapter: ComicChapter
    let index: Int
    let isSelected: Bool
    let isDownloaded: Bool
    let isDisabled: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: selectionImage)
                .font(.title3)
                .foregroundStyle(selectionColor)

            VStack(alignment: .leading, spacing: 3) {
                Text(chapter.title)
                    .foregroundStyle(isUnavailable ? .secondary : .primary)
                    .lineLimit(2)

                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            Spacer()
        }
        .padding(.vertical, 4)
    }

    private var isUnavailable: Bool {
        isDownloaded || isDisabled
    }

    private var selectionImage: String {
        if isDownloaded { return "checkmark.circle.fill" }
        return isSelected ? "checkmark.circle.fill" : "circle"
    }

    private var selectionColor: Color {
        if isDownloaded { return .secondary }
        return isSelected ? .accentColor : .secondary
    }

    private var subtitle: String {
        if isDownloaded { return "已下载" }
        if isDisabled { return "已有下载任务" }
        return chapter.subtitle ?? "第 \(index + 1) 章"
    }
}

private struct DownloadSelectionFooter: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let message: String?
    let selectedCount: Int
    let canDownloadAll: Bool
    let canDownloadSelected: Bool
    let isActive: Bool
    let downloadAll: () -> Void
    let downloadSelected: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Divider()

            VStack(spacing: 10) {
                if let message {
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                buttons
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 14)
        }
        .frame(maxWidth: .infinity)
        .background(.regularMaterial)
    }

    @ViewBuilder
    private var buttons: some View {
        if #available(iOS 26, macOS 26, visionOS 26, *) {
            GlassEffectContainer(spacing: 12) {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(spacing: 12) {
                        glassButtons
                    }
                } else {
                    HStack(spacing: 12) {
                        glassButtons
                    }
                }
            }
        } else if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: 12) {
                fallbackButtons
            }
        } else {
            HStack(spacing: 12) {
                fallbackButtons
            }
        }
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @ViewBuilder
    private var glassButtons: some View {
        glassButton(
            title: isActive ? "下载中" : "下载全部",
            isProminent: false,
            isEnabled: canDownloadAll,
            action: downloadAll
        )

        glassButton(
            title: selectedCount > 0 ? "下载选中 \(selectedCount)" : "下载选中",
            isProminent: true,
            isEnabled: canDownloadSelected,
            action: downloadSelected
        )
    }

    @ViewBuilder
    private var fallbackButtons: some View {
        fallbackButton(
            title: isActive ? "下载中" : "下载全部",
            isProminent: false,
            isEnabled: canDownloadAll,
            action: downloadAll
        )

        fallbackButton(
            title: selectedCount > 0 ? "下载选中 \(selectedCount)" : "下载选中",
            isProminent: true,
            isEnabled: canDownloadSelected,
            action: downloadSelected
        )
    }

    @available(iOS 26, macOS 26, visionOS 26, *)
    @ViewBuilder
    private func glassButton(title: String, isProminent: Bool, isEnabled: Bool, action: @escaping () -> Void) -> some View {
        if isProminent {
            Button(action: action) {
                buttonLabel(title)
            }
            .buttonStyle(.glassProminent)
            .disabled(!isEnabled)
        } else {
            Button(action: action) {
                buttonLabel(title)
            }
            .buttonStyle(.glass)
            .disabled(!isEnabled)
        }
    }

    @ViewBuilder
    private func fallbackButton(title: String, isProminent: Bool, isEnabled: Bool, action: @escaping () -> Void) -> some View {
        if isProminent {
            Button(action: action) {
                buttonLabel(title)
            }
            .buttonStyle(.borderedProminent)
            .disabled(!isEnabled)
        } else {
            Button(action: action) {
                buttonLabel(title)
            }
            .buttonStyle(.bordered)
            .disabled(!isEnabled)
        }
    }

    private func buttonLabel(_ title: String) -> some View {
        Text(title)
            .font(.subheadline.weight(.semibold))
            .frame(maxWidth: .infinity)
            .frame(height: 42)
    }
}
