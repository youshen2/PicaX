import SwiftUI

struct DownloadEnhancementSheet: View {
    @ObservedObject private var modelLibrary = EnhancementModelLibrary.shared
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var downloadService: DownloadService
    let batch: DownloadEnhancementBatch

    @State private var model = ImageEnhancementModel.standard
    @State private var progress = DownloadEnhancementProgress()
    @State private var operation: Task<Void, Never>?
    @State private var status: String?
    @State private var confirmsRemoval = false

    var body: some View {
        PicaxNavigationContainer {
            List {
                Section {
                    Text("已选 \(batch.records.count) 部漫画，共 \(batch.pageCount) 页")
                    Picker("增强模型", selection: $model) {
                        ForEach(modelLibrary.installed, id: \.self) { option in
                            Text(option.title).tag(option)
                        }
                    }
                    .disabled(operation != nil)
                    if operation == nil { enhancementModelDownloads(modelLibrary) }
                } footer: {
                    Text("在本机放大至 2 倍，原图会保留。阅读和导出时优先使用增强副本。同一模型会跳过已处理页，切换模型会替换原有副本。")
                }

                if operation != nil {
                    Section {
                        Text(progress.title).lineLimit(1)
                        ProgressView(value: Double(progress.completed), total: Double(max(batch.pageCount, 1)))
                        Text("\(progress.completed) / \(batch.pageCount) 页")
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                        Button("停止处理", role: .cancel) { operation?.cancel() }
                    } footer: {
                        Text("停止后会保留已处理的页面。")
                    }
                } else {
                    if let status {
                        Section(status) {
                            Text("已处理 \(progress.changed) 页，跳过 \(progress.unchanged) 页")
                            if progress.unsupported > 0 {
                                Text("动图或尺寸过大 \(progress.unsupported) 页")
                            }
                            if progress.failed > 0 {
                                Text("失败 \(progress.failed) 页，请检查文件完整性及可用空间。")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    Section {
                        Button("开始增强") { start(using: model) }
                            .disabled(batch.pageCount == 0)
                        Button("移除增强副本", role: .destructive) { confirmsRemoval = true }
                    } footer: {
                        Text("处理会额外占用存储空间并增加耗电。")
                    }
                }
            }
            .picaxInsetGroupedListStyle()
            .navigationTitle("画质增强")
            .picaxNavigationBarTitleDisplayModeInline()
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }.disabled(operation != nil)
                }
            }
            .alert("移除所选漫画的增强副本？", isPresented: $confirmsRemoval) {
                Button("移除", role: .destructive) { start(using: nil) }
                Button("取消", role: .cancel) {}
            } message: {
                Text("将恢复使用下载或导入的原图。")
            }
        }
        .interactiveDismissDisabled(operation != nil)
        .onAppear { model = downloadService.defaultEnhancementModel ?? .standard }
        .onDisappear { operation?.cancel() }
    }

    private func start(using model: ImageEnhancementModel?) {
        progress = DownloadEnhancementProgress()
        operation = Task {
            await downloadService.processDownloads(batch, model: model) { progress = $0 }
            status = Task.isCancelled ? "已停止" : (model == nil ? "副本清理完成" : "增强处理完成")
            operation = nil
        }
    }
}
