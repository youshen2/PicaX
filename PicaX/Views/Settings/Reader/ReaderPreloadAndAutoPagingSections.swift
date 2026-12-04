import SwiftUI

struct ReaderPreloadAndAutoPagingSections: View {
    @AppStorage(ReaderSettingsKey.readingMode) private var readingMode = ReaderReadingMode.topToBottomContinuous.rawValue
    @AppStorage(ReaderSettingsKey.wholeBookContinuousReading) private var wholeBookContinuousReading = false
    @AppStorage(ReaderSettingsKey.preloadImageCount) private var preloadImageCount = 3
    @AppStorage(ReaderSettingsKey.preloadsNextChapterNearEnd) private var preloadsNextChapterNearEnd = false
    @AppStorage(ReaderSettingsKey.chapterEndPageThreshold) private var chapterEndPageThreshold = 3
    @AppStorage(ReaderSettingsKey.pagedPreloadDelay) private var pagedPreloadDelay = 1.2
    @AppStorage(ReaderSettingsKey.autoPagingInterval) private var autoPagingInterval = 6.0
    @AppStorage(ReaderSettingsKey.autoPagingDistancePercent) private var autoPagingDistancePercent = 85
    @AppStorage(ReaderSettingsKey.smoothContinuousAutoPaging) private var smoothContinuousAutoPaging = false
    @AppStorage(ReaderSettingsKey.autoPagingTurnsChapter) private var autoPagingTurnsChapter = true
    @AppStorage(ReaderSettingsKey.showsNextChapterButtonAtEnd) private var showsNextChapterButtonAtEnd = false
    @AppStorage(ReaderSettingsKey.chapterEndButtonPosition) private var chapterEndButtonPosition = ReaderOverlayPosition.bottomTrailing.rawValue
    @AppStorage(ReaderSettingsKey.chapterEndButtonHorizontalInset) private var chapterEndButtonHorizontalInset = 20.0
    @AppStorage(ReaderSettingsKey.chapterEndButtonVerticalInset) private var chapterEndButtonVerticalInset = 24.0
    @AppStorage(ReaderSettingsKey.nextChapterButtonSwitchesBooks) private var nextChapterButtonSwitchesBooks = false
    @AppStorage(ReaderSettingsKey.showsChapterCommentsAtEnd) private var showsChapterCommentsAtEnd = false
    @AppStorage(ReaderSettingsKey.imageSpacing) private var imageSpacing = 0.0
    @AppStorage(ReaderSettingsKey.firstImageTopPadding) private var firstImageTopPadding = 115.0
    @AppStorage(ReaderSettingsKey.lastImageBottomPadding) private var lastImageBottomPadding = 0.0
    @AppStorage(ReaderSettingsKey.imageRetryCount) private var imageRetryCount = 2
    @AppStorage(ReaderSettingsKey.imageRetryInterval) private var imageRetryInterval = 1.0

    private var selectedReadingMode: ReaderReadingMode {
        ReaderReadingMode(rawValue: readingMode) ?? .topToBottomContinuous
    }

    private var boundedChapterEndPageThreshold: Int {
        min(max(chapterEndPageThreshold, 1), 30)
    }

    private var autoPagingDistancePercentBinding: Binding<Double> {
        Binding {
            Double(autoPagingDistancePercent)
        } set: { value in
            autoPagingDistancePercent = min(max(Int(value.rounded()), 10), 120)
        }
    }

    var body: some View {
        Section {
            IntegerSettingsInputRow(
                title: "预加载图片",
                value: $preloadImageCount,
                unit: "张",
                lowerBound: 0,
                upperBound: 15
            )

            VStack(alignment: .leading, spacing: 8) {
                Text("预加载延迟 \(pagedPreloadDelay, specifier: "%.1f") 秒")
                Slider(value: $pagedPreloadDelay, in: 0...5, step: 0.1)
            }

            Toggle("接近章节末尾时预加载下一章", isOn: $preloadsNextChapterNearEnd)
        } header: {
            Text("预加载")
        } footer: {
            Text("将预加载图片设为 0 可关闭图片预加载。开启下一章预加载后，会按照“章节末尾”分区设置的范围提前获取下一章图片列表，并按设置数量加载开头图片。")
        }

        Section {
            VStack(alignment: .leading, spacing: 8) {
                Text("翻页间隔 \(autoPagingInterval, specifier: "%.0f") 秒")
                Slider(value: $autoPagingInterval, in: 1...30, step: 1)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("翻页距离 \(autoPagingDistancePercent)% 屏幕高度")
                Slider(value: autoPagingDistancePercentBinding, in: 10...120, step: 5)
            }
            .disabled(selectedReadingMode != .topToBottomContinuous)

            Toggle("平滑持续滚动", isOn: $smoothContinuousAutoPaging)
                .disabled(selectedReadingMode != .topToBottomContinuous)

            Toggle("自动进入下一章", isOn: $autoPagingTurnsChapter)
                .disabled(wholeBookContinuousReading && selectedReadingMode != .pageCurl)
        } header: {
            Text("自动翻页")
        } footer: {
            Text(autoPagingFooter)
        }

        Section {
            IntegerSettingsInputRow(
                title: "章节末尾范围",
                value: $chapterEndPageThreshold,
                unit: "页",
                lowerBound: 1,
                upperBound: 30
            )

            Toggle("显示下一章浮动按钮", isOn: $showsNextChapterButtonAtEnd)

            if showsNextChapterButtonAtEnd {
                Picker("浮动按钮位置", selection: $chapterEndButtonPosition) {
                    ForEach(ReaderOverlayPosition.allCases) { position in
                        Text(position.title)
                            .tag(position.rawValue)
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("水平边距 \(Int(chapterEndButtonHorizontalInset))")
                    Slider(value: $chapterEndButtonHorizontalInset, in: 0...120, step: 2)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("垂直边距 \(Int(chapterEndButtonVerticalInset))")
                    Slider(value: $chapterEndButtonVerticalInset, in: 0...120, step: 2)
                }

                Toggle("批量阅读时用于切换书籍", isOn: $nextChapterButtonSwitchesBooks)
            }

            Toggle("章节末尾显示评论", isOn: $showsChapterCommentsAtEnd)
        } header: {
            Text("章节末尾")
        } footer: {
            Text("最后 \(boundedChapterEndPageThreshold) 页会视为章节末尾，并同时用于下一章预加载和浮动按钮。按钮边距从所选角落的屏幕边缘开始计算，控制栏显示时会自动避让。存在下一章时显示“下一章”；开启批量阅读切换后，最后一章存在下一本书时显示“下一本”。")
        }

        Section {
            VStack(alignment: .leading, spacing: 8) {
                Text("图片间距 \(Int(imageSpacing))")
                Slider(value: $imageSpacing, in: 0...24, step: 2)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("首图顶部留白 \(Int(firstImageTopPadding))")
                Slider(value: $firstImageTopPadding, in: 0...160, step: 4)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("末图底部留白 \(Int(lastImageBottomPadding))")
                Slider(value: $lastImageBottomPadding, in: 0...160, step: 4)
            }

            IntegerSettingsInputRow(title: "图片重试次数", value: $imageRetryCount, unit: "次", lowerBound: 0, upperBound: 8)

            VStack(alignment: .leading, spacing: 8) {
                Text("重试间隔 \(imageRetryInterval, specifier: "%.1f") 秒")
                Slider(value: $imageRetryInterval, in: 0.2...10, step: 0.2)
            }
        } header: {
            Text("图片")
        }
    }

    private var autoPagingFooter: String {
        guard selectedReadingMode == .topToBottomContinuous else {
            return "当前阅读方式会按页切换；自动翻页距离和平滑持续滚动只在连续滚动中生效。"
        }
        guard smoothContinuousAutoPaging else {
            return "翻页距离决定每次自动滚动的距离。"
        }
        return "翻页距离会均匀分布在翻页间隔内，以恒定速度持续滚动。"
    }
}
