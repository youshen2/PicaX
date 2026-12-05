import SwiftUI
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

struct ComicReaderTarget: Identifiable, Hashable {
    let chapterIndex: Int
    let ignoresProgress: Bool
    var id: String { "\(chapterIndex)-\(ignoresProgress)" }
}

struct ComicDetailHeader: View {
    @EnvironmentObject private var readingHistory: ReadingHistoryService
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @AppStorage(DetailSettingsKey.usesCoverAccent) private var usesCoverAccent = true
    let detail: ComicDetailInfo
    let isRefreshingChapters: Bool
    let showsChapterButton: Bool
    let canOpenLocalReader: Bool
    let downloadedChapterIndexes: Set<Int>
    let onOpenReader: (ComicReaderTarget) -> Void
    let onOpenLocalReader: () -> Void
    var onTitleCopied: (() -> Void)? = nil

    @State private var showsCoverPreview = false
    @State private var showsChapters = false
    @State private var coverColor: Color?

    var body: some View {
        HStack(alignment: .top, spacing: usesRegularMetrics ? 16 : 12) {
            Button {
                showsCoverPreview = true
            } label: {
                ComicCoverView(
                    url: detail.item.coverURL,
                    accentColor: detail.item.accentColor,
                    width: usesRegularMetrics ? 118 : 102,
                    height: usesRegularMetrics ? 158 : 136
                )
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(titleText)
                        .font(.title3.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)

                    if !detail.item.subtitle.isEmpty {
                        Text(detail.item.subtitle)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    HStack(spacing: 6) {
                        Text(detail.item.platformTitle)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(detail.item.accentColor)
                        if let pageText = detail.item.pageText {
                            Text("·")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                            Text(pageText)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    if let readingProgressText {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 5) {
                                Image(systemName: readingProgressSystemImage)
                                Text(readingProgressText)
                                    .lineLimit(1)
                                if let readingProgressPercentText {
                                    Text(readingProgressPercentText)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .font(.caption.weight(.medium))
                            .foregroundStyle(detail.item.accentColor)

                            if let readingProgressFraction {
                                ProgressView(value: readingProgressFraction)
                                    .tint(detail.item.accentColor)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                #if os(macOS)
                HStack(spacing: 8) {
                    let accentColor = usesCoverAccent ? (coverColor ?? detail.item.accentColor) : detail.item.accentColor

                    Button {
                        AppHaptics.lightImpact()
                        onOpenReader(ComicReaderTarget(chapterIndex: 0, ignoresProgress: false))
                    } label: {
                        Label(readButtonTitle, systemImage: "book.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(readButtonColor(accentColor))
                    .controlSize(.large)
                    .disabled(detail.chapters.isEmpty)

                    if canOpenLocalReader {
                        Button {
                            AppHaptics.lightImpact()
                            onOpenLocalReader()
                        } label: {
                            Label("本地阅读", systemImage: "internaldrive")
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.large)
                        .help("从本地已下载文件阅读")
                    }

                    if showsChapterButton {
                        Button {
                            AppHaptics.lightImpact()
                            showsChapters = true
                        } label: {
                            Label("章节", systemImage: "list.bullet")
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.large)
                        .disabled(detail.chapters.isEmpty)
                        .help("选择章节")
                    }
                }
                .padding(.top, 4)
                #else
                HStack(spacing: 8) {
                    let accentColor = usesCoverAccent ? (coverColor ?? detail.item.accentColor) : detail.item.accentColor

                    Button {
                        AppHaptics.lightImpact()
                        onOpenReader(ComicReaderTarget(chapterIndex: 0, ignoresProgress: false))
                    } label: {
                        Text(readButtonTitle)
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.white)
                    .background(readButtonColor(accentColor), in: Capsule())
                    .glassProminentIfAvailable(tint: readButtonColor(accentColor))
                    .disabled(detail.chapters.isEmpty)

                    if canOpenLocalReader {
                        Button {
                            AppHaptics.lightImpact()
                            onOpenLocalReader()
                        } label: {
                            Image(systemName: "internaldrive")
                                .font(.headline)
                                .frame(width: 44, height: 44)
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(accentColor)
                        .background(accentColor.opacity(0.16), in: Circle())
                        .accessibilityLabel("从本地阅读")
                        .help("从本地阅读")
                    }

                    if showsChapterButton {
                        Button {
                            AppHaptics.lightImpact()
                            showsChapters = true
                        } label: {
                            Image(systemName: "list.bullet")
                                .font(.headline)
                                .frame(width: 44, height: 44)
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(accentColor)
                        .background(accentColor.opacity(0.16), in: Circle())
                        .disabled(detail.chapters.isEmpty)
                        .accessibilityLabel("章节")
                    }
                }
                .frame(maxWidth: usesRegularMetrics ? 360 : .infinity, alignment: .leading)
                .padding(.top, 2)
                #endif
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .contentShape(Rectangle())
        .contextMenu {
            Button {
                copy(titleText)
            } label: {
                Label("复制标题", systemImage: "doc.on.doc")
            }

            Button {
                onOpenReader(ComicReaderTarget(chapterIndex: 0, ignoresProgress: true))
            } label: {
                Label("忽略阅读进度", systemImage: "arrow.counterclockwise")
            }
            .disabled(detail.chapters.isEmpty)
        }
        .sheet(isPresented: $showsCoverPreview) {
            ZoomableCoverPreview(url: detail.item.coverURL, accentColor: detail.item.accentColor)
                .picaxMacSheetFrame(width: 620, height: 680)
        }
        .sheet(isPresented: $showsChapters) {
            ChapterListSheet(
                chapters: detail.chapters,
                currentChapterIndex: historyProgress?.chapterIndex,
                readChapterIndexes: historyProgress?.readChapterIndexes ?? [],
                downloadedChapterIndexes: downloadedChapterIndexes
            ) { index in
                showsChapters = false
                onOpenReader(ComicReaderTarget(chapterIndex: index, ignoresProgress: true))
            }
            .picaxPresentationDetents([.medium, .large])
            .picaxMacSheetFrame(width: 480, height: 540)
        }
        .task(id: "\(detail.item.coverURLString)-\(usesCoverAccent)") {
            guard usesCoverAccent else {
                coverColor = nil
                return
            }
            coverColor = await CoverColorSampler.averageColor(url: detail.item.coverURL)
        }
    }

    private var usesRegularMetrics: Bool {
        #if os(macOS)
        true
        #else
        horizontalSizeClass == .regular
        #endif
    }

    private var historyProgress: ReadingProgress? {
        readingHistory.record(for: detail.item)?.progress
    }

    private var hasReadingProgress: Bool {
        guard let historyProgress else { return false }
        return historyProgress.status == .reading || historyProgress.status == .finished
    }

    private var readButtonTitle: String {
        if detail.chapters.isEmpty {
            return isRefreshingChapters ? "加载章节中" : "暂无章节"
        }
        return hasReadingProgress ? "继续阅读" : "阅读"
    }

    private var readingProgressText: String? {
        guard let record = readingHistory.record(for: detail.item), record.isReadingRecord else { return nil }
        return record.progressText
    }

    private var readingProgressSystemImage: String {
        historyProgress?.status == .finished ? "checkmark.circle.fill" : "book.circle"
    }

    private var readingProgressPercentText: String? {
        guard let readingProgressFraction else { return nil }
        return "\(Int((readingProgressFraction * 100).rounded()))%"
    }

    private var readingProgressFraction: Double? {
        guard let progress = historyProgress else { return nil }
        switch progress.status {
        case .viewed:
            return nil
        case .finished:
            return 1
        case .reading:
            return readingProgressFraction(for: progress)
        }
    }

    private var titleText: String {
        detail.item.title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func copy(_ value: String) {
        #if os(iOS)
        UIPasteboard.general.string = value
        #elseif os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(value, forType: .string)
        #endif
        AppHaptics.success()
        onTitleCopied?()
    }

    private func readButtonColor(_ accentColor: Color) -> Color {
        detail.chapters.isEmpty ? accentColor.opacity(0.38) : accentColor
    }

    private func readingProgressFraction(for progress: ReadingProgress) -> Double? {
        let currentPageFraction: Double
        if progress.totalPages > 0 {
            currentPageFraction = Double(min(max(progress.pageIndex + 1, 0), progress.totalPages)) / Double(progress.totalPages)
        } else {
            currentPageFraction = 0
        }

        if progress.totalChapters > 0 {
            let completedChapters = progress.readChapterIndexes.subtracting([progress.chapterIndex]).count
            return min(max((Double(completedChapters) + currentPageFraction) / Double(progress.totalChapters), 0), 1)
        }

        guard progress.totalPages > 0 else { return nil }
        return min(max(currentPageFraction, 0), 1)
    }
}
