import SwiftUI

struct ChapterListSheet: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(DetailSettingsKey.chapterSortOrder) private var chapterSortOrder = ComicDetailChapterSortOrder.ascending.rawValue
    let chapters: [ComicChapter]
    var currentChapterIndex: Int? = nil
    var readChapterIndexes: Set<Int> = []
    var downloadedChapterIndexes: Set<Int> = []
    var onSelect: ((Int) -> Void)?

    @State private var searchText = ""

    var body: some View {
        PicaxNavigationContainer {
            ScrollViewReader { proxy in
                chapterListContent(proxy: proxy)
                    .navigationTitle("章节")
                    .picaxNavigationBarTitleDisplayModeInline()
                    .toolbar {
                        if let currentChapterIndex, chapters.indices.contains(currentChapterIndex) {
                            ToolbarItem(placement: .picaxTopBarLeading) {
                                Button {
                                    AppHaptics.selection()
                                    withAnimation(.easeInOut(duration: 0.25)) {
                                        proxy.scrollTo(currentChapterIndex, anchor: .center)
                                    }
                                } label: {
                                    Label("当前章节", systemImage: "scope")
                                }
                                .accessibilityLabel("跳至当前阅读章节")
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
            }
        }
    }

    @ViewBuilder
    private func chapterListContent(proxy: ScrollViewProxy) -> some View {
        let list = List {
            Section {
                ForEach(filteredChapterDisplayItems) { item in
                    let row = ComicChapterRow(
                        chapter: item.chapter,
                        isCurrentRead: item.originalIndex == currentChapterIndex,
                        isRead: readChapterIndexes.contains(item.originalIndex),
                        isDownloaded: downloadedChapterIndexes.contains(item.originalIndex)
                    )
                    if let onSelect {
                        Button {
                            AppHaptics.selection()
                            onSelect(item.originalIndex)
                        } label: {
                            row
                        }
                        .buttonStyle(.plain)
                        .id(item.originalIndex)
                    } else {
                        row
                            .id(item.originalIndex)
                    }
                }
            } header: {
                ComicChaptersSectionHeader(
                    chapterCount: chapters.count,
                    sortOrder: $chapterSortOrder
                )
            }
        }
        .picaxInsetGroupedListStyle()
        .onAppear {
            guard let currentChapterIndex, chapters.indices.contains(currentChapterIndex) else { return }
            DispatchQueue.main.async {
                proxy.scrollTo(currentChapterIndex, anchor: .center)
            }
        }

        if chapters.count >= 16 {
            list.searchable(text: $searchText, prompt: "搜索章节")
        } else {
            list
        }
    }

    private var filteredChapterDisplayItems: [ComicChapterDisplayItem] {
        let items = ComicChapterDisplayItem.items(from: chapters, sortOrder: selectedChapterSortOrder)
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return items }
        return items.filter { item in
            item.chapter.title.localizedCaseInsensitiveContains(query)
                || (item.chapter.subtitle?.localizedCaseInsensitiveContains(query) ?? false)
                || "\(item.originalIndex + 1)".contains(query)
        }
    }

    private var selectedChapterSortOrder: ComicDetailChapterSortOrder {
        ComicDetailChapterSortOrder(rawValue: chapterSortOrder) ?? .ascending
    }
}

struct ComicChapterDisplayItem: Identifiable {
    let chapter: ComicChapter
    let originalIndex: Int

    var id: String {
        "\(originalIndex)-\(chapter.id)"
    }

    static func items(from chapters: [ComicChapter], sortOrder: ComicDetailChapterSortOrder) -> [ComicChapterDisplayItem] {
        let items = chapters.enumerated().map { index, chapter in
            ComicChapterDisplayItem(chapter: chapter, originalIndex: index)
        }

        switch sortOrder {
        case .ascending:
            return items
        case .descending:
            return Array(items.reversed())
        }
    }
}

struct ComicChaptersSectionHeader: View {
    let chapterCount: Int
    @Binding var sortOrder: String

    var body: some View {
        HStack {
            Text("章节")
            Text("\(chapterCount)")
                .foregroundStyle(.secondary)

            Spacer(minLength: 8)

            Menu {
                Picker("章节排序", selection: $sortOrder) {
                    ForEach(ComicDetailChapterSortOrder.allCases) { order in
                        Label(order.title, systemImage: order.systemImage)
                            .tag(order.rawValue)
                    }
                }
            } label: {
                Image(systemName: selectedSortOrder.systemImage)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 28, height: 24)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("章节排序")
        }
    }

    private var selectedSortOrder: ComicDetailChapterSortOrder {
        ComicDetailChapterSortOrder(rawValue: sortOrder) ?? .ascending
    }
}

struct ComicChapterRow: View {
    let chapter: ComicChapter
    var isCurrentRead = false
    var isRead = false
    var isDownloaded = false

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: isCurrentRead ? "bookmark.fill" : "doc.text")
                .foregroundStyle(isCurrentRead ? Color.accentColor : .secondary)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 3) {
                Text(chapter.title)
                    .font(isCurrentRead ? .subheadline.weight(.semibold) : .subheadline)
                    .foregroundStyle(isRead && !isCurrentRead ? .secondary : .primary)
                if let subtitle = chapter.subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 6)

            if isDownloaded {
                Image(systemName: "arrow.down.circle.fill")
                    .font(.caption)
                    .foregroundStyle(.green)
                    .accessibilityLabel("已下载")
            }

            if isCurrentRead {
                Text("上次")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.accentColor.opacity(0.14), in: Capsule())
            } else if isRead {
                Image(systemName: "checkmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(.secondary.opacity(0.7))
                    .accessibilityLabel("已读")
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }
}
