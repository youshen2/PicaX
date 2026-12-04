import SwiftUI

struct HomeHistoryHeader: View {
    let service: ComicContentService

    var body: some View {
        HStack {
            Text("历史记录")
            Spacer()
            NavigationLink {
                ReadingHistoryListPage(service: service)
                    .picaxHidesTabBar()
            } label: {
                Image(systemName: "chevron.right.circle")
                    .imageScale(.medium)
            }
            .accessibilityLabel("查看全部历史记录")
        }
    }
}

struct HomeHistoryCard: View {
    let records: [ReadingHistoryRecord]
    let service: ComicContentService

    var body: some View {
        Group {
            if records.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Label("暂无历史记录", systemImage: "clock")
                        .font(.headline)
                    Text("打开漫画详情后会在这里显示最近阅读。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 10)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 12) {
                        ForEach(records) { record in
                            ComicDetailNavigationLink(item: record.item, service: service) {
                                HistoryCardItem(record: record)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 6)
                }
            }
        }
    }
}

struct HomeHistoryEntryLink: View {
    let service: ComicContentService

    var body: some View {
        NavigationLink {
            ReadingHistoryListPage(service: service)
                .picaxHidesTabBar()
        } label: {
            ToolRow(
                title: "阅读历史",
                subtitle: "查看全部阅读记录",
                systemImage: "clock.arrow.circlepath"
            )
        }
    }
}

private struct HistoryCardItem: View {
    let record: ReadingHistoryRecord

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ComicCoverView(url: record.item.coverURL, accentColor: record.item.accentColor, width: 92, height: 124)

            Text(record.item.title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(2)
                .frame(width: 92, alignment: .leading)

            Text(record.progressText)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .frame(width: 92, alignment: .leading)
        }
        .frame(width: 92, alignment: .topLeading)
    }
}

private struct ReadingHistoryListPage: View {
    @EnvironmentObject private var readingHistory: ReadingHistoryService
    let service: ComicContentService
    @State private var searchText = ""
    @State private var showsClearConfirmation = false

    private var displayedRecords: [ReadingHistoryRecord] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return readingHistory.records }
        return readingHistory.records.filter { record in
            record.item.title.localizedCaseInsensitiveContains(query)
                || record.item.subtitle.localizedCaseInsensitiveContains(query)
                || record.item.id.localizedCaseInsensitiveContains(query)
                || record.item.platformTitle.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        List {
            if readingHistory.records.isEmpty {
                ContentUnavailableView("暂无历史记录", systemImage: "clock", description: Text("打开漫画详情后会记录到这里"))
                    .listRowBackground(Color.clear)
            } else if displayedRecords.isEmpty {
                ContentUnavailableView("没有匹配记录", systemImage: "magnifyingglass", description: Text("换个关键词再试"))
                    .listRowBackground(Color.clear)
            } else {
                Section {
                    ForEach(displayedRecords) { record in
                        ComicDetailNavigationLink(item: record.item, service: service) {
                            ReadingHistoryRow(record: record)
                        }
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                AppHaptics.warning()
                                readingHistory.remove(record)
                            } label: {
                                Label("删除", systemImage: "trash")
                            }
                        }
                    }
                } footer: {
                    Text("共 \(displayedRecords.count) 条 · 左滑可删除单条记录。")
                }
            }
        }
        .picaxInsetGroupedListStyle()
        .background(AppColor.groupedBackground)
        .picaxSensitiveImageContent(!readingHistory.records.isEmpty)
        .navigationTitle("历史记录")
        .searchable(text: $searchText, placement: .picaxNavigationSearch, prompt: "搜索历史记录")
        .toolbar {
            ToolbarItem(placement: .picaxTopBarTrailing) {
                if !readingHistory.records.isEmpty {
                    Button(role: .destructive) {
                        showsClearConfirmation = true
                    } label: {
                        Image(systemName: "trash")
                    }
                    .accessibilityLabel("清空历史记录")
                }
            }
        }
        .alert("清空全部历史记录？", isPresented: $showsClearConfirmation) {
            Button("清空", role: .destructive) {
                AppHaptics.warning()
                readingHistory.clear()
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("此操作会清除所有阅读历史和进度记录，无法恢复。")
        }
    }
}

private struct ReadingHistoryRow: View {
    let record: ReadingHistoryRecord

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ComicCoverView(url: record.item.coverURL, accentColor: record.item.accentColor, width: 64, height: 86)

            VStack(alignment: .leading, spacing: 5) {
                Text(record.item.title)
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .lineLimit(2)

                if !record.item.subtitle.isEmpty {
                    Text(record.item.subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Text("\(record.item.platformTitle) · 编号 \(record.item.id)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Text(record.detailTimeText)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Text(record.progressText)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(record.isReadingRecord ? record.item.accentColor : .secondary)
            }
        }
        .padding(.vertical, 4)
    }
}
