import SwiftUI
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

struct DownloadQueueSheet: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var downloadService: DownloadService
    @EnvironmentObject private var downloadTaskStore: DownloadTaskStore

    @State private var showsClearQueueConfirmation = false
    @State private var inspectedFailedTask: ComicDownloadTask?
    @State private var toastMessage: PicaxToastMessage?

    private var activeCount: Int {
        downloadTaskStore.tasks.filter { $0.status == .queued || $0.status == .downloading }.count
    }

    private var pausedCount: Int {
        downloadTaskStore.tasks.filter { $0.status == .paused }.count
    }

    private var failedCount: Int {
        downloadTaskStore.tasks.filter { $0.status == .failed }.count
    }

    var body: some View {
        PicaxNavigationContainer {
            List {
                if downloadTaskStore.tasks.isEmpty {
                    ContentUnavailableView(
                        "暂无下载任务",
                        systemImage: "tray",
                        description: Text("新任务会从漫画详情页加入")
                    )
                    .listRowBackground(Color.clear)
                } else {
                    Section {
                        queueBatchActions
                    } header: {
                        Text(queueSummaryText)
                    }

                    Section {
                        ForEach(downloadTaskStore.tasks) { task in
                            taskRowView(for: task)
                        }
                    } footer: {
                        Text("右滑可暂停、继续或优先下载；左滑可移除任务，点击失败任务可查看错误详情或重试。")
                    }
                }
            }
            .picaxInsetGroupedListStyle()
            .background(AppColor.groupedBackground)
            .picaxSensitiveImageContent(!downloadTaskStore.tasks.isEmpty)
            .navigationTitle("下载队列")
            .picaxNavigationBarTitleDisplayModeInline()
            .toolbar {
                ToolbarItemGroup(placement: .picaxTopBarTrailing) {
                    if !downloadTaskStore.tasks.isEmpty {
                        Button(role: .destructive) {
                            showsClearQueueConfirmation = true
                        } label: {
                            Image(systemName: "trash")
                        }
                        .accessibilityLabel("清空下载队列")
                    }

                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                    }
                    .accessibilityLabel("关闭")
                }
            }
            .alert("清空下载队列？", isPresented: $showsClearQueueConfirmation) {
                Button("清空队列", role: .destructive) {
                    AppHaptics.warning()
                    downloadService.clearTasks()
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("此操作会移除所有等待中、下载中、暂停和失败的下载任务，不会删除已经下载完成的漫画文件。")
            }
            .alert(
                inspectedFailedTask?.item.title ?? "下载出错",
                isPresented: failedTaskAlertBinding,
                presenting: inspectedFailedTask
            ) { task in
                Button("立即重试") {
                    AppHaptics.lightImpact()
                    downloadService.retry(task)
                }
                Button("复制错误信息") {
                    copyErrorMessage(task.errorMessage ?? task.statusText)
                    AppHaptics.success()
                    toastMessage = PicaxToastMessage("已复制错误信息", systemImage: "doc.on.doc")
                }
                Button("关闭", role: .cancel) {}
            } message: { task in
                Text(task.errorMessage ?? "下载过程中发生未知错误。")
            }
            .picaxToast($toastMessage)
        }
        .picaxMacSheetFrame(width: 540, height: 520)
    }

    private var queueSummaryText: String {
        var parts: [String] = ["共 \(downloadTaskStore.tasks.count) 个任务"]
        if activeCount > 0 { parts.append("进行中 \(activeCount)") }
        if pausedCount > 0 { parts.append("已暂停 \(pausedCount)") }
        if failedCount > 0 { parts.append("失败 \(failedCount)") }
        return parts.joined(separator: " · ")
    }

    @ViewBuilder
    private var queueBatchActions: some View {
        HStack(spacing: 10) {
            if activeCount > 0 {
                Button {
                    AppHaptics.lightImpact()
                    downloadService.pauseAll()
                } label: {
                    Label("暂停全部", systemImage: "pause.fill")
                        .font(.subheadline.weight(.medium))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(.orange)
            }

            if pausedCount > 0 {
                Button {
                    AppHaptics.lightImpact()
                    downloadService.resumeAll()
                } label: {
                    Label("继续全部", systemImage: "play.fill")
                        .font(.subheadline.weight(.medium))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(.green)
            }

            if failedCount > 0 {
                Button {
                    AppHaptics.lightImpact()
                    downloadService.retryAllFailed()
                } label: {
                    Label("重试失败", systemImage: "arrow.clockwise")
                        .font(.subheadline.weight(.medium))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(.vertical, 2)
    }

    @ViewBuilder
    private func taskRowView(for task: ComicDownloadTask) -> some View {
        Group {
            if task.status == .failed {
                Button {
                    inspectedFailedTask = task
                } label: {
                    DownloadTaskRow(task: task)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            } else {
                DownloadTaskRow(task: task)
            }
        }
        .contextMenu {
            if task.status == .paused {
                Button {
                    AppHaptics.lightImpact()
                    downloadService.resume(task)
                } label: {
                    Label("继续下载", systemImage: "play.fill")
                }
            } else if task.status == .queued || task.status == .downloading {
                Button {
                    AppHaptics.lightImpact()
                    downloadService.pause(task)
                } label: {
                    Label("暂停下载", systemImage: "pause.fill")
                }
            }

            if task.status == .failed {
                Button {
                    AppHaptics.lightImpact()
                    downloadService.retry(task)
                } label: {
                    Label("重试下载", systemImage: "arrow.clockwise")
                }

                Button {
                    inspectedFailedTask = task
                } label: {
                    Label("查看错误详情", systemImage: "exclamationmark.circle")
                }
            }

            Button {
                AppHaptics.selection()
                downloadService.prioritize(task)
            } label: {
                Label("优先下载", systemImage: "arrow.up.to.line")
            }

            Divider()

            Button(role: .destructive) {
                AppHaptics.warning()
                downloadService.removeTask(task)
            } label: {
                Label("移除任务", systemImage: "trash")
            }
        }
        .swipeActions(edge: .leading, allowsFullSwipe: false) {
            if task.status == .paused {
                Button {
                    AppHaptics.lightImpact()
                    downloadService.resume(task)
                } label: {
                    Label("继续", systemImage: "play.fill")
                }
                .tint(.green)
            } else if task.status == .queued || task.status == .downloading {
                Button {
                    AppHaptics.lightImpact()
                    downloadService.pause(task)
                } label: {
                    Label("暂停", systemImage: "pause.fill")
                }
                .tint(.orange)
            }

            Button {
                AppHaptics.selection()
                downloadService.prioritize(task)
            } label: {
                Label("优先", systemImage: "arrow.up.to.line")
            }
            .tint(.blue)
        }
        .swipeActions(edge: .trailing) {
            Button(role: .destructive) {
                AppHaptics.warning()
                downloadService.removeTask(task)
            } label: {
                Label("移除", systemImage: "trash")
            }

            if task.status == .failed {
                Button {
                    AppHaptics.lightImpact()
                    downloadService.retry(task)
                } label: {
                    Label("重试", systemImage: "arrow.clockwise")
                }
                .tint(.blue)
            }
        }
    }

    private var failedTaskAlertBinding: Binding<Bool> {
        Binding(
            get: { inspectedFailedTask != nil },
            set: { isPresented in
                if !isPresented {
                    inspectedFailedTask = nil
                }
            }
        )
    }

    private func copyErrorMessage(_ message: String) {
        #if os(iOS)
        UIPasteboard.general.string = message
        #elseif os(macOS)
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(message, forType: .string)
        #endif
    }
}

struct DownloadTaskRow: View {
    let task: ComicDownloadTask

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ComicCoverView(url: task.item.coverURL, accentColor: task.item.accentColor, width: 58, height: 78)

            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(task.item.title)
                        .font(.headline)
                        .lineLimit(2)

                    Spacer(minLength: 4)

                    if let percentageText = task.progressPercentageText {
                        Text(percentageText)
                            .font(.caption.monospacedDigit().weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                }

                Text(task.statusText)
                    .font(.caption)
                    .foregroundStyle(statusColor)
                    .lineLimit(2)

                if let model = task.enhancementModel {
                    Label("2× \(model.title)", systemImage: "wand.and.stars")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                ProgressView(value: task.progress)
                    .tint(progressTint)

                HStack(spacing: 8) {
                    Text(task.chapterCountText)
                    if let downloadedBytesText = task.downloadedBytesText {
                        Text("·")
                        Text(downloadedBytesText)
                    }
                    if task.status == .failed {
                        Spacer(minLength: 4)
                        Text("点击查看详情")
                            .foregroundStyle(.red)
                    }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    private var statusColor: Color {
        switch task.status {
        case .failed:
            .red
        case .paused:
            .orange
        case .queued, .downloading:
            .secondary
        }
    }

    private var progressTint: Color {
        switch task.status {
        case .failed:
            .red
        case .paused:
            .orange
        case .queued, .downloading:
            task.item.accentColor
        }
    }
}
