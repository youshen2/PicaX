import SwiftUI
import UniformTypeIdentifiers

struct DownloadListPage: View {
    @EnvironmentObject private var downloadService: DownloadService
    @EnvironmentObject private var downloadTaskStore: DownloadTaskStore
    #if os(macOS)
    @EnvironmentObject private var macOSRouter: MacOSAppRouter
    @Environment(\.openWindow) private var openWindow
    @AppStorage(MacOSSettingsKey.opensReaderInStandaloneWindow) private var opensReaderInStandaloneWindow = true
    #endif
    let service: ComicContentService

    @State private var showsQueueSheet = false
    @State private var showsLocalImporter = false
    @State private var enhancementBatch: DownloadEnhancementBatch?
    @State private var integrityRecord: DownloadRecord?
    @State private var showsFilterSheet = false
    @State private var selectedRecord: DownloadRecord?
    @State private var readerRequest: DownloadedComicReaderRequest?
    @State private var readingListRequest: ReadingListRequest?
    @State private var searchRequest: DownloadedComicSearchRequest?
    @State private var searchText = ""
    @State private var selectedPlatform: ComicPlatform?
    @State private var completionFilter: DownloadCompletionFilter = .all
    @State private var sortOption: DownloadSortOption = .updatedAt
    @State private var sortDirection: DownloadSortDirection = .descending
    @State private var displayRecords: [DownloadRecord] = []
    @State private var exportingRecordTitle: String?
    @State private var archiveExportDocument = DownloadedComicExportDocument()
    @State private var archiveExportFileName = "漫画.zip"
    @State private var showsArchiveExporter = false
    @State private var pdfExportDocument = DownloadedComicExportDocument()
    @State private var pdfExportFileName = "漫画.pdf"
    @State private var showsPDFExporter = false
    @State private var exportFeedback: DownloadArchiveExportFeedback?
    @State private var toastMessage: PicaxToastMessage?
    #if os(iOS) || os(macOS)
    @State private var isEditingDownloads = false
    @State private var selectedRecordIDs: Set<String> = []
    @State private var showsBatchDeleteConfirmation = false
    #endif

    var body: some View {
        Group {
            downloadList
        }
        .picaxSensitiveImageContent(!displayRecords.isEmpty)
        .navigationTitle("下载")
        .searchable(
            text: $searchText,
            placement: .picaxNavigationSearch,
            prompt: "搜索已下载漫画、作者、标签"
        )
        .toolbar {
            ToolbarItemGroup(placement: .picaxTopBarTrailing) {
                #if os(iOS) || os(macOS)
                if !displayRecords.isEmpty {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            if isEditingDownloads {
                                exitBatchSelection()
                            } else {
                                isEditingDownloads = true
                            }
                        }
                    } label: {
                        Text(isEditingDownloads ? "完成" : "选择")
                    }
                }
                #endif

                #if os(macOS)
                Button {
                    if let url = downloadService.downloadsRootDirectoryURL() {
                        MacOSDesktopService.openDirectoryInFinder(url)
                    }
                } label: {
                    Image(systemName: "folder")
                }
                .accessibilityLabel("在访达中打开下载目录")
                .help("在访达中打开下载目录 (⇧⌘O)")
                #endif

                Button { showsLocalImporter = true } label: {
                    Image(systemName: "square.and.arrow.down")
                }
                .accessibilityLabel("导入本地漫画")
                .help("导入本地漫画")

                Button {
                    showsQueueSheet = true
                } label: {
                    queueToolbarIcon
                }
                .accessibilityLabel(queueToolbarAccessibilityLabel)
                .help(queueToolbarAccessibilityLabel)

                Button {
                    showsFilterSheet = true
                } label: {
                    Image(systemName: hasActiveFilters ? "line.3.horizontal.decrease.circle.fill" : "slider.horizontal.3")
                }
                .accessibilityLabel("高级筛选")
                .help("高级筛选")
            }
        }
        #if os(iOS) || os(macOS)
        .safeAreaInset(edge: .bottom) {
            if isEditingDownloads {
                batchSelectionBar
            }
        }
        .alert("删除选中的 \(selectedRecordIDs.count) 部漫画？", isPresented: $showsBatchDeleteConfirmation) {
            Button("删除", role: .destructive) {
                let count = selectedRecordIDs.count
                AppHaptics.warning()
                downloadService.removeRecords(withIDs: selectedRecordIDs)
                exitBatchSelection()
                toastMessage = PicaxToastMessage("已删除 \(count) 部漫画", systemImage: "trash")
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("此操作会删除所选漫画的全部本地文件，无法恢复。")
        }
        #endif
        .sheet(isPresented: $showsLocalImporter) {
            LocalComicImportSheet()
                .picaxMacSheetFrame(width: 500, height: 420)
        }
        .sheet(item: $enhancementBatch) { batch in
            DownloadEnhancementSheet(batch: batch)
                .picaxMacSheetFrame(width: 500, height: 460)
        }
        .sheet(item: $integrityRecord) {
            DownloadIntegritySheet(record: $0)
                .picaxMacSheetFrame(width: 480, height: 420)
        }
        .sheet(isPresented: $showsQueueSheet) {
            DownloadQueueSheet()
                .picaxPresentationDetents([.medium, .large])
                .picaxMacSheetFrame(width: 540, height: 520)
        }
        .sheet(isPresented: $showsFilterSheet) {
            DownloadAdvancedFilterSheet(
                selectedPlatform: $selectedPlatform,
                completionFilter: $completionFilter,
                sortOption: $sortOption,
                sortDirection: $sortDirection
            )
            .picaxPresentationDetents([.medium, .large])
            .picaxMacSheetFrame(width: 460, height: 460)
        }
        .fileExporter(
            isPresented: $showsArchiveExporter,
            document: archiveExportDocument,
            contentType: .zip,
            defaultFilename: archiveExportFileName
        ) { result in
            archiveExportDocument.removeTemporaryFile()
            archiveExportDocument = DownloadedComicExportDocument()
            handleExportResult(result)
        }
        .fileExporter(
            isPresented: $showsPDFExporter,
            document: pdfExportDocument,
            contentType: .pdf,
            defaultFilename: pdfExportFileName
        ) { result in
            pdfExportDocument.removeTemporaryFile()
            pdfExportDocument = DownloadedComicExportDocument()
            handleExportResult(result)
        }
        .alert(
            exportFeedback?.title ?? "提示",
            isPresented: exportFeedbackBinding,
            presenting: exportFeedback
        ) { _ in
            Button("好", role: .cancel) {}
        } message: { feedback in
            Text(feedback.message)
        }
        .sheet(item: $selectedRecord) { record in
            DownloadedComicInfoSheet(record: record, service: service) { request in
                selectedRecord = nil
                openDownloadedReader(request)
            } openSearch: { request in
                selectedRecord = nil
                searchRequest = request
            }
            .picaxPresentationDetents([.medium, .large])
            .picaxMacSheetFrame(width: 540, height: 580)
        }
        .picaxNavigationDestination(item: $readerRequest) { request in
            DownloadedComicReaderPage(request: request, service: service)
        }
        .picaxNavigationDestination(item: $readingListRequest) { request in
            ReadingListReaderPage(request: request, service: service)
        }
        .picaxNavigationDestination(item: $searchRequest) { request in
            ComicSearchPage(initialQuery: request.tag.query, platform: request.tag.platform, service: service)
        }
        .picaxToast($toastMessage)
        .task {
            refreshDisplayRecords()
        }
        .picaxOnChange(of: downloadService.records) { _, _ in
            refreshDisplayRecords()
        }
        .picaxOnChange(of: searchText) { _, _ in
            refreshDisplayRecords()
        }
        .picaxOnChange(of: selectedPlatform) { _, _ in
            refreshDisplayRecords()
        }
        .picaxOnChange(of: completionFilter) { _, _ in
            refreshDisplayRecords()
        }
        .picaxOnChange(of: sortOption) { _, _ in
            refreshDisplayRecords()
        }
        .picaxOnChange(of: sortDirection) { _, _ in
            refreshDisplayRecords()
        }
    }

    @ViewBuilder
    private var queueToolbarIcon: some View {
        let failedCount = downloadTaskStore.tasks.filter { $0.status == .failed }.count
        let activeCount = downloadTaskStore.tasks.filter { $0.status == .downloading || $0.status == .queued }.count
        if failedCount > 0 {
            Image(systemName: "exclamationmark.arrow.circlepath")
                .foregroundStyle(.red)
        } else if activeCount > 0 {
            Image(systemName: "tray.and.arrow.down.fill")
                .foregroundStyle(Color.accentColor)
        } else {
            Image(systemName: "tray.and.arrow.down")
        }
    }

    private var queueToolbarAccessibilityLabel: String {
        let count = downloadTaskStore.tasks.count
        return count > 0 ? "下载队列（\(count) 个任务）" : "下载队列"
    }

    private var exportFeedbackBinding: Binding<Bool> {
        Binding(
            get: { exportFeedback != nil },
            set: { isPresented in
                if !isPresented {
                    exportFeedback = nil
                }
            }
        )
    }

    private func handleExportResult(_ result: Result<URL, Error>) {
        switch result {
        case .success:
            AppHaptics.success()
            toastMessage = PicaxToastMessage("导出成功", systemImage: "checkmark.circle.fill")
        case .failure(let error):
            if !error.isTaskCancellation {
                AppHaptics.error()
                exportFeedback = DownloadArchiveExportFeedback(title: "导出失败", message: error.localizedDescription)
            }
        }
    }

    @ViewBuilder
    private var downloadList: some View {
        #if os(iOS)
        List(selection: isEditingDownloads ? $selectedRecordIDs : nil) {
            downloadListContent
        }
        .environment(\.editMode, .constant(isEditingDownloads ? .active : .inactive))
        .picaxInsetGroupedListStyle()
        .background(AppColor.groupedBackground)
        #elseif os(macOS)
        List(selection: isEditingDownloads ? $selectedRecordIDs : nil) {
            downloadListContent
        }
        .picaxInsetGroupedListStyle()
        .background(AppColor.groupedBackground)
        #else
        List {
            downloadListContent
        }
        .picaxInsetGroupedListStyle()
        .background(AppColor.groupedBackground)
        #endif
    }

    @ViewBuilder
    private var downloadListContent: some View {
        if let exportingRecordTitle {
            Section {
                HStack(spacing: 12) {
                    ProgressView()
                    VStack(alignment: .leading, spacing: 2) {
                        Text("正在导出文件…")
                            .font(.subheadline.weight(.medium))
                        Text(exportingRecordTitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                .padding(.vertical, 2)
            }
        }

        if !downloadTaskStore.tasks.isEmpty {
            Section {
                Button {
                    showsQueueSheet = true
                } label: {
                    DownloadQueueSummaryBanner(tasks: downloadTaskStore.tasks)
                }
                .buttonStyle(.plain)
            }
        }

        if displayRecords.isEmpty {
            ContentUnavailableView(
                emptyTitle,
                systemImage: hasActiveFilters || !trimmedSearchText.isEmpty ? "magnifyingglass" : "arrow.down.circle",
                description: Text(emptyDescription)
            )
            .listRowBackground(Color.clear)
        } else {
            Section {
                if !readableDisplayRecords.isEmpty && !isBatchEditingActive {
                    Button {
                        Task { @MainActor in
                            let request = ReadingListRequest(
                                title: "已下载",
                                entries: readableDisplayRecords.map { record in
                                    ReadingListEntry.downloaded(
                                        record,
                                        coverURL: downloadService.localCoverURL(for: record) ?? record.item.coverURL
                                    )
                                }
                            )
                            openReadingList(request)
                        }
                    } label: {
                        Label("阅读全部（\(readableDisplayRecords.count)）", systemImage: "play.circle")
                    }
                }

                ForEach(displayRecords) { record in
                    recordRow(for: record)
                }
            } header: {
                Text(downloadedSectionHeaderTitle)
            }
        }
    }

    @ViewBuilder
    private func recordRow(for record: DownloadRecord) -> some View {
        let rowContent = DownloadRecordRow(
            record: record,
            coverURL: downloadService.localCoverURL(for: record) ?? record.item.coverURL
        )

        Group {
            if isBatchEditingActive {
                rowContent
            } else {
                Button {
                    selectedRecord = record
                } label: {
                    rowContent
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .tag(record.id)
        .contextMenu {
            #if os(macOS)
            if let localDirectoryURL = downloadService.localComicDirectoryURL(for: record) {
                Button {
                    MacOSDesktopService.revealInFinder(localDirectoryURL)
                } label: {
                    Label("在访达中显示", systemImage: "folder")
                }

                Divider()
            }
            #endif

            Button {
                enhancementBatch = DownloadEnhancementBatch(records: [record])
            } label: {
                Label("画质增强", systemImage: "wand.and.stars")
            }

            Button {
                integrityRecord = record
            } label: {
                Label("检查完整性与修复", systemImage: "checkmark.shield")
            }

            Button {
                prepareArchiveExport(for: record)
            } label: {
                Label("以 ZIP 导出", systemImage: "archivebox")
            }
            .disabled(exportingRecordTitle != nil)

            Button {
                preparePDFExport(for: record)
            } label: {
                Label("以 PDF 导出", systemImage: "doc.richtext")
            }
            .disabled(exportingRecordTitle != nil)

            Divider()

            Button(role: .destructive) {
                AppHaptics.warning()
                downloadService.removeRecord(record)
            } label: {
                Label("删除", systemImage: "trash")
            }
        }
        .swipeActions(edge: .trailing) {
            Button(role: .destructive) {
                AppHaptics.warning()
                downloadService.removeRecord(record)
            } label: {
                Label("删除", systemImage: "trash")
            }
        }
    }

    private var isBatchEditingActive: Bool {
        #if os(iOS) || os(macOS)
        isEditingDownloads
        #else
        false
        #endif
    }

    private func openDownloadedReader(_ request: DownloadedComicReaderRequest) {
        #if os(macOS)
        if opensReaderInStandaloneWindow {
            let windowID = macOSRouter.registerReader(.downloaded(request: request))
            openWindow(id: MacOSWindowID.reader, value: windowID)
            return
        }
        #endif
        readerRequest = request
    }

    private func openReadingList(_ request: ReadingListRequest) {
        #if os(macOS)
        if opensReaderInStandaloneWindow {
            let windowID = macOSRouter.registerReader(.readingList(request: request))
            openWindow(id: MacOSWindowID.reader, value: windowID)
            return
        }
        #endif
        readingListRequest = request
    }

    #if os(iOS) || os(macOS)
    private var batchSelectionBar: some View {
        VStack(spacing: 0) {
            Divider()
            HStack(spacing: 12) {
                let allSelected = !displayRecords.isEmpty && selectedRecordIDs.count == displayRecords.count
                Button(allSelected ? "取消全选" : "全选") {
                    AppHaptics.selection()
                    if allSelected {
                        selectedRecordIDs.removeAll()
                    } else {
                        selectedRecordIDs = Set(displayRecords.map(\.id))
                    }
                }
                .buttonStyle(.bordered)

                Spacer()

                Button("增强") {
                    enhancementBatch = DownloadEnhancementBatch(records: displayRecords.filter { selectedRecordIDs.contains($0.id) })
                    exitBatchSelection()
                }
                .buttonStyle(.bordered)
                .disabled(selectedRecordIDs.isEmpty)
                .accessibilityLabel("批量画质增强")

                Button(role: .destructive) {
                    showsBatchDeleteConfirmation = true
                } label: {
                    Label(
                        selectedRecordIDs.isEmpty ? "删除选中" : "删除选中 (\(selectedRecordIDs.count))",
                        systemImage: "trash"
                    )
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .disabled(selectedRecordIDs.isEmpty)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .background(.regularMaterial)
    }

    private func exitBatchSelection() {
        isEditingDownloads = false
        selectedRecordIDs.removeAll()
    }
    #endif

    private var downloadedSectionHeaderTitle: String {
        let totalBytes = displayRecords.reduce(Int64(0)) { $0 + $1.totalBytes }
        if totalBytes > 0 {
            let formattedSize = Self.byteFormatter.string(fromByteCount: totalBytes)
            return "已下载 · \(displayRecords.count) 部 · \(formattedSize)"
        }
        return "已下载 · \(displayRecords.count) 部"
    }

    private var readableDisplayRecords: [DownloadRecord] {
        displayRecords.filter { !$0.chapters.isEmpty }
    }

    private func prepareArchiveExport(for record: DownloadRecord) {
        guard exportingRecordTitle == nil else { return }
        exportingRecordTitle = record.item.title

        Task { @MainActor in
            do {
                let export = try await downloadService.makeArchiveExport(for: record)
                archiveExportDocument.removeTemporaryFile()
                archiveExportDocument = DownloadedComicExportDocument(fileURL: export.fileURL, fileName: export.fileName)
                archiveExportFileName = export.fileName
                showsArchiveExporter = true
            } catch {
                AppHaptics.error()
                exportFeedback = DownloadArchiveExportFeedback(title: "导出失败", message: error.localizedDescription)
            }
            exportingRecordTitle = nil
        }
    }

    private func preparePDFExport(for record: DownloadRecord) {
        guard exportingRecordTitle == nil else { return }
        exportingRecordTitle = record.item.title

        Task { @MainActor in
            do {
                let export = try await downloadService.makePDFExport(for: record)
                pdfExportDocument.removeTemporaryFile()
                pdfExportDocument = DownloadedComicExportDocument(fileURL: export.fileURL, fileName: export.fileName)
                pdfExportFileName = export.fileName
                showsPDFExporter = true
            } catch {
                AppHaptics.error()
                exportFeedback = DownloadArchiveExportFeedback(title: "导出失败", message: error.localizedDescription)
            }
            exportingRecordTitle = nil
        }
    }

    private var trimmedSearchText: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func refreshDisplayRecords() {
        var records = downloadService.records

        if let selectedPlatform {
            records = records.filter { $0.item.platform == selectedPlatform }
        }

        switch completionFilter {
        case .all:
            break
        case .complete:
            records = records.filter { $0.chapters.count >= max($0.totalChapterCount, 1) }
        case .partial:
            records = records.filter { $0.chapters.count < max($0.totalChapterCount, 1) }
        }

        let query = trimmedSearchText
        if !query.isEmpty {
            records = records.filter { record in
                record.item.title.localizedCaseInsensitiveContains(query)
                    || record.item.subtitle.localizedCaseInsensitiveContains(query)
                    || record.item.platformTitle.localizedCaseInsensitiveContains(query)
                    || record.item.tags.contains { $0.localizedCaseInsensitiveContains(query) }
            }
        }

        records.sort { lhs, rhs in
            switch sortDirection {
            case .ascending:
                return isOrdered(lhs, before: rhs)
            case .descending:
                return isOrdered(rhs, before: lhs)
            }
        }

        if displayRecords != records {
            displayRecords = records
        }

        #if os(iOS)
        if !selectedRecordIDs.isEmpty {
            let validIDs = Set(records.map(\.id))
            selectedRecordIDs.formIntersection(validIDs)
        }
        if records.isEmpty, isEditingDownloads {
            isEditingDownloads = false
        }
        #endif
    }

    private func isOrdered(_ lhs: DownloadRecord, before rhs: DownloadRecord) -> Bool {
        switch sortOption {
        case .updatedAt:
            if lhs.updatedAt == rhs.updatedAt {
                return lhs.item.title.localizedStandardCompare(rhs.item.title) == .orderedAscending
            }
            return lhs.updatedAt < rhs.updatedAt
        case .title:
            let result = lhs.item.title.localizedStandardCompare(rhs.item.title)
            if result == .orderedSame {
                return lhs.updatedAt < rhs.updatedAt
            }
            return result == .orderedAscending
        case .size:
            if lhs.totalBytes == rhs.totalBytes {
                return lhs.updatedAt < rhs.updatedAt
            }
            return lhs.totalBytes < rhs.totalBytes
        case .chapters:
            if lhs.chapters.count == rhs.chapters.count {
                return lhs.updatedAt < rhs.updatedAt
            }
            return lhs.chapters.count < rhs.chapters.count
        }
    }

    private var hasActiveFilters: Bool {
        selectedPlatform != nil || completionFilter != .all
    }

    private var emptyTitle: String {
        if !trimmedSearchText.isEmpty || hasActiveFilters {
            return "没有匹配的下载"
        }
        return "暂无已下载"
    }

    private var emptyDescription: String {
        if !trimmedSearchText.isEmpty {
            return "换个关键词试试，或清空搜索条件。"
        }
        if hasActiveFilters {
            return "调整右上角高级筛选后再试。"
        }
        if downloadTaskStore.tasks.isEmpty {
            return "在漫画详情页选择章节后会加入下载队列。"
        }
        return "下载队列中有 \(downloadTaskStore.tasks.count) 个任务。"
    }

    private static let byteFormatter: ByteCountFormatter = {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        return formatter
    }()
}

private struct DownloadQueueSummaryBanner: View {
    let tasks: [ComicDownloadTask]

    private var downloadingTask: ComicDownloadTask? {
        tasks.first { $0.status == .downloading }
    }

    private var failedCount: Int {
        tasks.filter { $0.status == .failed }.count
    }

    private var activeCount: Int {
        tasks.filter { $0.status == .downloading || $0.status == .queued }.count
    }

    private var pausedCount: Int {
        tasks.filter { $0.status == .paused }.count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: iconName)
                    .foregroundStyle(iconColor)

                Text(titleText)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)

                Spacer()

                if let task = downloadingTask, let percentage = task.progressPercentageText {
                    Text(percentage)
                        .font(.caption.monospacedDigit().weight(.medium))
                        .foregroundStyle(.secondary)
                }

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }

            if let task = downloadingTask {
                Text("\(task.item.title) · \(task.statusText)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                ProgressView(value: task.progress)
                    .tint(task.item.accentColor)
            } else {
                Text(subtitleText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 2)
        .contentShape(Rectangle())
    }

    private var iconName: String {
        if failedCount > 0 && activeCount == 0 {
            return "exclamationmark.triangle.fill"
        }
        if activeCount > 0 {
            return "arrow.down.circle.fill"
        }
        return "pause.circle.fill"
    }

    private var iconColor: Color {
        if failedCount > 0 && activeCount == 0 {
            return .red
        }
        if activeCount > 0 {
            return .accentColor
        }
        return .orange
    }

    private var titleText: String {
        if activeCount > 0 {
            return "下载队列进行中（\(activeCount)）"
        }
        if failedCount > 0 {
            return "有 \(failedCount) 个下载任务失败"
        }
        return "下载队列已暂停（\(pausedCount)）"
    }

    private var subtitleText: String {
        var parts: [String] = ["共 \(tasks.count) 个任务"]
        if pausedCount > 0 { parts.append("已暂停 \(pausedCount)") }
        if failedCount > 0 { parts.append("失败 \(failedCount)") }
        parts.append("轻点管理队列")
        return parts.joined(separator: " · ")
    }
}

private struct DownloadedComicExportDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.zip, .pdf] }
    static var writableContentTypes: [UTType] { [.zip, .pdf] }

    var fileURL: URL?
    var fileName: String?

    init(fileURL: URL? = nil, fileName: String? = nil) {
        self.fileURL = fileURL
        self.fileName = fileName
    }

    init(configuration: ReadConfiguration) throws {
        fileURL = nil
        fileName = nil
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        guard let fileURL else {
            throw DownloadedComicExportDocumentError.missingFile
        }
        let wrapper = try FileWrapper(url: fileURL, options: .immediate)
        wrapper.preferredFilename = fileName ?? fileURL.lastPathComponent
        return wrapper
    }

    func removeTemporaryFile() {
        guard let fileURL else { return }
        let directoryURL = fileURL.deletingLastPathComponent()
        if directoryURL.lastPathComponent.hasPrefix("PicaX-") {
            try? FileManager.default.removeItem(at: directoryURL)
        } else {
            try? FileManager.default.removeItem(at: fileURL)
        }
    }
}

private enum DownloadedComicExportDocumentError: LocalizedError {
    case missingFile

    var errorDescription: String? {
        "导出文件尚未生成。"
    }
}

private struct DownloadArchiveExportFeedback: Identifiable {
    let id = UUID()
    let title: String
    let message: String
}

private struct DownloadAdvancedFilterSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var selectedPlatform: ComicPlatform?
    @Binding var completionFilter: DownloadCompletionFilter
    @Binding var sortOption: DownloadSortOption
    @Binding var sortDirection: DownloadSortDirection

    var body: some View {
        PicaxNavigationContainer {
            List {
                Section("平台") {
                    Picker("平台", selection: $selectedPlatform) {
                        Text("全部").tag(nil as ComicPlatform?)
                        ForEach(ComicPlatform.allCases) { platform in
                            Text(platform.title)
                                .tag(platform as ComicPlatform?)
                        }
                    }
                }

                Section("状态") {
                    Picker("完成状态", selection: $completionFilter) {
                        ForEach(DownloadCompletionFilter.allCases) { option in
                            Text(option.title)
                                .tag(option)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section("排序") {
                    Picker("排序方式", selection: $sortOption) {
                        ForEach(DownloadSortOption.allCases) { option in
                            Text(option.title)
                                .tag(option)
                        }
                    }

                    Picker("排序方向", selection: $sortDirection) {
                        ForEach(DownloadSortDirection.allCases) { option in
                            Text(option.title)
                                .tag(option)
                        }
                    }
                    .pickerStyle(.segmented)
                }
            }
            .picaxInsetGroupedListStyle()
            .background(AppColor.groupedBackground)
            .navigationTitle("高级筛选")
            .picaxNavigationBarTitleDisplayModeInline()
            .toolbar {
                ToolbarItem(placement: .picaxTopBarLeading) {
                    Button("重置") {
                        reset()
                    }
                }

                ToolbarItem(placement: .picaxTopBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "checkmark")
                    }
                    .accessibilityLabel("完成")
                }
            }
        }
    }

    private func reset() {
        selectedPlatform = nil
        completionFilter = .all
        sortOption = .updatedAt
        sortDirection = .descending
    }
}

private struct DownloadRecordRow: View {
    let record: DownloadRecord
    let coverURL: URL?

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ComicCoverView(url: coverURL, accentColor: record.item.accentColor, width: 58, height: 78)

            VStack(alignment: .leading, spacing: 5) {
                Text(record.item.title)
                    .font(.headline)
                    .lineLimit(2)

                Text(record.detailText)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(record.item.accentColor)
                    .lineLimit(1)

                Text("\(record.item.platformTitle) · \(record.updatedAtText)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 4)
    }
}

private enum DownloadCompletionFilter: String, CaseIterable, Identifiable {
    case all
    case complete
    case partial

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all:
            "全部"
        case .complete:
            "完整"
        case .partial:
            "部分"
        }
    }
}

private enum DownloadSortOption: String, CaseIterable, Identifiable {
    case updatedAt
    case title
    case size
    case chapters

    var id: String { rawValue }

    var title: String {
        switch self {
        case .updatedAt:
            "最近更新"
        case .title:
            "标题"
        case .size:
            "大小"
        case .chapters:
            "章节数"
        }
    }
}

private enum DownloadSortDirection: String, CaseIterable, Identifiable {
    case descending
    case ascending

    var id: String { rawValue }

    var title: String {
        switch self {
        case .descending:
            "降序"
        case .ascending:
            "升序"
        }
    }
}
