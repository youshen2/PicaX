import SwiftUI

struct ComicListRow: View, Equatable {
    let item: ComicListItem
    var readingProgressText: String?
    var displayTags: [String]?
    var showsFavoriteState = true
    var showsTags = true
    var maxVisibleTags = 5
    var showsPopularity = true

    static func == (lhs: ComicListRow, rhs: ComicListRow) -> Bool {
        lhs.item == rhs.item
            && lhs.readingProgressText == rhs.readingProgressText
            && lhs.displayTags == rhs.displayTags
            && lhs.showsFavoriteState == rhs.showsFavoriteState
            && lhs.showsTags == rhs.showsTags
            && lhs.maxVisibleTags == rhs.maxVisibleTags
            && lhs.showsPopularity == rhs.showsPopularity
    }

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ComicCoverView(url: item.coverURL, accentColor: item.accentColor, width: 82, height: 112)

            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(item.title)
                        .font(.headline)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)

                    Spacer(minLength: 8)

                    Text(item.platformTitle)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(item.accentColor, in: Capsule())
                }

                if !item.subtitle.isEmpty {
                    Text(item.subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                ComicListHorizontalContentRow {
                    HStack(spacing: 8) {
                        if let pageText = item.pageText {
                            ComicListMetaPill(text: pageText)
                        }
                        if let readingProgressText {
                            ComicListMetaPill(text: readingProgressText, systemImage: "book")
                        }
                        if showsPopularity, item.likesCount != nil {
                            ComicListMetaPill(text: item.metadataText)
                        }
                        if showsFavoriteState, item.favoriteDate != nil {
                            ComicListMetaPill(text: item.favoriteDateText, systemImage: "star.fill")
                        }
                    }
                }

                if showsTags, !visibleTags.isEmpty {
                    ComicListTagRow(tags: visibleTags, limit: visibleTagLimit, accentColor: item.accentColor)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 112, alignment: .topLeading)
        }
        .padding(.vertical, 4)
    }

    private var visibleTagLimit: Int {
        min(max(maxVisibleTags, 1), 10)
    }

    private var visibleTags: [String] {
        displayTags ?? item.tags
    }
}

struct ComicListWaterfallCard: View, Equatable {
    private static let cornerRadius: CGFloat = 18

    let item: ComicListItem
    var readingProgressText: String?
    var displayTags: [String]?
    var showsFavoriteState = true
    var showsTags = true
    var maxVisibleTags = 5
    var showsPopularity = true
    var usesOpaqueSurface = false
    var coverTransitionSource: ComicDetailTransitionSource? = nil
    @State private var coverTint: Color?

    static func == (lhs: ComicListWaterfallCard, rhs: ComicListWaterfallCard) -> Bool {
        lhs.item == rhs.item
            && lhs.readingProgressText == rhs.readingProgressText
            && lhs.displayTags == rhs.displayTags
            && lhs.showsFavoriteState == rhs.showsFavoriteState
            && lhs.showsTags == rhs.showsTags
            && lhs.maxVisibleTags == rhs.maxVisibleTags
            && lhs.showsPopularity == rhs.showsPopularity
            && lhs.usesOpaqueSurface == rhs.usesOpaqueSurface
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Color.clear
                .aspectRatio(82.0 / 112.0, contentMode: .fit)
                .frame(maxWidth: .infinity)
                .overlay {
                    transitionCover
                }
                .clipped()
                .overlay(alignment: .bottom) {
                    LinearGradient(
                        colors: [.clear, .black.opacity(0.52)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 72)
                    .allowsHitTesting(false)
                }
                .overlay(alignment: .bottomLeading) {
                    Text(item.platformTitle)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(.black.opacity(0.42), in: Capsule(style: .continuous))
                        .padding(10)
                }

            VStack(alignment: .leading, spacing: 8) {
                Text(item.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)

                if !item.subtitle.isEmpty {
                    Text(item.subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if hasMetadata {
                    ComicListHorizontalContentRow {
                        HStack(spacing: 10) {
                            if let pageText = item.pageText {
                                metadataLabel(pageText, systemImage: "doc.text")
                            }
                            if let readingProgressText {
                                metadataLabel(readingProgressText, systemImage: "book")
                            }
                            if showsPopularity, item.likesCount != nil {
                                metadataLabel(item.metadataText, systemImage: "heart")
                            }
                            if showsFavoriteState, item.favoriteDate != nil {
                                metadataLabel(item.favoriteDateText, systemImage: "star.fill")
                            }
                        }
                    }
                }

                if showsTags, !visibleTags.isEmpty {
                    ComicListTagRow(tags: visibleTags, limit: visibleTagLimit, accentColor: item.accentColor)
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 12)
            .padding(.bottom, 13)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .clipShape(RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous))
        .background {
            if usesOpaqueSurface {
                RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous)
                    .fill(AppColor.secondaryGroupedBackground)
                    .overlay {
                        RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous)
                            .fill(resolvedTint.opacity(0.1))
                    }
            }
        }
        .glassCardIfAvailable(
            tint: resolvedTint,
            cornerRadius: Self.cornerRadius,
            isEnabled: !usesOpaqueSurface
        )
        .contentShape(RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous))
        .task(id: item.coverURLString) {
            coverTint = nil
            let sampledColor = await CoverColorSampler.averageColor(url: item.coverURL)
            guard !Task.isCancelled else { return }
            coverTint = sampledColor
        }
    }

    @ViewBuilder
    private var transitionCover: some View {
        let cover = ComicCoverView(
            url: item.coverURL,
            accentColor: item.accentColor,
            cornerRadius: 0,
            showsBorder: false
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)

        if let coverTransitionSource {
            cover.picaxComicDetailTransitionSource(
                id: coverTransitionSource.id,
                in: coverTransitionSource.namespace
            )
        } else {
            cover
        }
    }

    private func metadataLabel(_ text: String, systemImage: String) -> some View {
        Label(text, systemImage: systemImage)
            .font(.caption2)
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
    }

    private var hasMetadata: Bool {
        item.pageText != nil
            || readingProgressText != nil
            || (showsPopularity && item.likesCount != nil)
            || (showsFavoriteState && item.favoriteDate != nil)
    }

    private var visibleTagLimit: Int {
        min(max(maxVisibleTags, 1), 10)
    }

    private var visibleTags: [String] {
        displayTags ?? item.tags
    }

    private var resolvedTint: Color {
        coverTint ?? item.accentColor
    }
}

private struct ComicListHorizontalContentRow<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            content
                .fixedSize(horizontal: true, vertical: false)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct ComicListTagRow: View {
    let tags: [String]
    let limit: Int
    let accentColor: Color

    var body: some View {
        ComicListHorizontalContentRow {
            tagRow(limit: visibleLimit)
        }
    }

    private var visibleLimit: Int {
        min(max(limit, 1), tags.count)
    }

    private func tagRow(limit: Int) -> some View {
        HStack(spacing: 6) {
            ForEach(0..<min(tags.count, limit), id: \.self) { index in
                ComicTagContentLabel(tags[index], color: accentColor)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .background(accentColor.opacity(0.12), in: Capsule())
            }
        }
    }
}

private struct ComicListMetaPill: View {
    let text: String
    var systemImage: String?

    var body: some View {
        HStack(spacing: 4) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.caption2.weight(.semibold))
            }
            Text(text)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
        }
        .font(.caption2)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .background(.quaternary.opacity(0.55), in: Capsule())
    }
}

struct ComicCoverView: View {
    @Environment(\.displayScale) private var displayScale

    let url: URL?
    let accentColor: Color
    var width: CGFloat?
    var height: CGFloat?
    var cornerRadius: CGFloat = 8
    var showsBorder = true
    var storesInCache = true

    private var targetPixelSize: Int {
        let maxDimension = max(width ?? 0, height ?? 0)
        guard maxDimension > 0 else { return 512 }
        let scaled = Int((maxDimension * max(displayScale, 2)).rounded(.up))
        return min(max(scaled, 128), 512)
    }

    var body: some View {
        CachedRemoteImageView(
            url: url,
            accentColor: accentColor,
            contentMode: .fill,
            storesInCache: storesInCache,
            maxPixelSize: targetPixelSize
        )
        .frame(width: width, height: height)
        .frame(
            maxWidth: width == nil ? .infinity : nil,
            maxHeight: height == nil ? .infinity : nil
        )
        .clipped()
        .background(AppColor.secondaryGroupedBackground)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay {
            if showsBorder {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(.quaternary, lineWidth: 0.5)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .clipped()
        .picaxSensitiveImageContent(url != nil)
    }
}

struct LoadingComicListView: View {
    let accentColor: Color

    var body: some View {
        LoadingStateView(title: "正在加载漫画", showsBackground: false)
    }
}

struct ComicListLayoutToggleButton: View {
    @AppStorage(ComicListSettingsKey.layoutMode) private var layoutModeRawValue = ComicListLayoutMode.list.rawValue

    private var currentMode: ComicListLayoutMode {
        ComicListLayoutMode(rawValue: layoutModeRawValue) ?? .list
    }

    private var nextMode: ComicListLayoutMode {
        currentMode == .list ? .waterfall : .list
    }

    var body: some View {
        Button {
            AppHaptics.selection()
            layoutModeRawValue = nextMode.rawValue
        } label: {
            Label("切换为\(nextMode.title)", systemImage: nextMode.systemImage)
        }
        .accessibilityLabel("切换列表布局")
        .accessibilityValue(currentMode.title)
    }
}
