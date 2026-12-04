import SwiftUI

struct ReaderReadingAndComfortSections: View {
    @AppStorage(ReaderSettingsKey.hidesStatusBar) private var hidesStatusBar = false
    @AppStorage(ReaderSettingsKey.keepsScreenAwake) private var keepsScreenAwake = false
    @AppStorage(ReaderSettingsKey.readingMode) private var readingMode = ReaderReadingMode.topToBottomContinuous.rawValue
    @AppStorage(ReaderSettingsKey.wholeBookContinuousReading) private var wholeBookContinuousReading = false
    @AppStorage(ReaderSettingsKey.multiBookContinuousReading) private var multiBookContinuousReading = false
    @AppStorage(ReaderSettingsKey.wholeBookContinuesReadingList) private var wholeBookContinuesReadingList = false
    @AppStorage(ReaderSettingsKey.backgroundTheme) private var backgroundThemeRaw = ReaderBackgroundTheme.black.rawValue
    @AppStorage(ReaderSettingsKey.reducesImageBrightnessInDarkMode) private var reducesImageBrightnessInDarkMode = false
    @AppStorage(ReaderSettingsKey.darkModeImageDimmingStrength) private var darkModeImageDimmingStrength = 0.22
    @AppStorage(ReaderSettingsKey.showsReadingListBookToast) private var showsReadingListBookToast = true
    @AppStorage(ReaderSettingsKey.showsReadingListLoadingToast) private var showsReadingListLoadingToast = true
    @AppStorage(ReaderSettingsKey.readingListAutoAdvancesAtBoundary) private var readingListAutoAdvancesAtBoundary = true
    @AppStorage(ReaderSettingsKey.autoBurnAfterReadingSingle) private var autoBurnAfterReadingSingle = false
    @AppStorage(ReaderSettingsKey.autoBurnAfterReadingList) private var autoBurnAfterReadingList = false

    private var selectedReadingMode: ReaderReadingMode {
        ReaderReadingMode(rawValue: readingMode) ?? .topToBottomContinuous
    }

    private var availableReadingModes: [ReaderReadingMode] {
        #if os(macOS)
        ReaderReadingMode.allCases.filter { $0 != .pageCurl }
        #else
        ReaderReadingMode.allCases
        #endif
    }

    var body: some View {
        Section("显示与屏幕") {
            #if os(iOS)
            Toggle("隐藏状态栏", isOn: $hidesStatusBar)
            Toggle("阅读时保持屏幕常亮", isOn: $keepsScreenAwake)
            #else
            Toggle("隐藏状态栏", isOn: $hidesStatusBar)
            #endif

            Picker("阅读背景", selection: $backgroundThemeRaw) {
                ForEach(ReaderBackgroundTheme.allCases) { theme in
                    Text(theme.title)
                        .tag(theme.rawValue)
                }
            }
            .pickerStyle(.segmented)

            Toggle("深色模式下降低图片亮度", isOn: $reducesImageBrightnessInDarkMode)

            if reducesImageBrightnessInDarkMode {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("压暗强度")
                        Spacer()
                        Text("\(Int((darkModeImageDimmingStrength * 100).rounded()))%")
                            .foregroundStyle(.secondary)
                    }
                    Slider(value: $darkModeImageDimmingStrength, in: 0.05...0.55, step: 0.05)
                }
            }
        }

        Section {
            Picker("阅读方式", selection: $readingMode) {
                ForEach(availableReadingModes) { mode in
                    Text(mode.title)
                        .tag(mode.rawValue)
                }
            }

            Toggle("整卷连续阅读", isOn: $wholeBookContinuousReading)
                .disabled(selectedReadingMode == .pageCurl)
            Toggle("多书连续阅读", isOn: $multiBookContinuousReading)
                .disabled(selectedReadingMode != .topToBottomContinuous)
            Toggle("自动连续下一本书", isOn: $wholeBookContinuesReadingList)
                .disabled(!wholeBookContinuousReading || selectedReadingMode == .pageCurl || (multiBookContinuousReading && selectedReadingMode == .topToBottomContinuous))
        } header: {
            Text("阅读")
        } footer: {
            Text(readingFooter)
        }

        Section {
            Toggle("切换时显示加载提示", isOn: $showsReadingListLoadingToast)
            Toggle("切换完成后显示书名", isOn: $showsReadingListBookToast)
            Toggle("按章节阅读时自动切换书籍", isOn: $readingListAutoAdvancesAtBoundary)
        } header: {
            Text("批量阅读")
        } footer: {
            Text("批量阅读切换书籍时会保留当前阅读器并显示加载提示，加载完成后再切换内容。此开关用于按章节阅读；整卷连续阅读使用“阅读”分区中的独立开关。关闭后，底栏上一章/下一章按钮仍可在书籍边界手动切换。")
        }

        Section {
            Toggle("阅读单本时自动开启", isOn: $autoBurnAfterReadingSingle)
            Toggle("阅读全部时自动开启", isOn: $autoBurnAfterReadingList)
        } header: {
            Text("本地阅读 · 阅后即焚")
        } footer: {
            Text("仅在开始新的本地阅读时自动开启，可在阅读器的“更多”菜单中关闭本次阅后即焚。\n单本：退出阅读器时删除本地文件和下载记录。\n阅读全部：读完当前书并成功进入后续书籍后，删除上一部的本地文件、下载记录和阅读列表项。收藏与阅读历史会保留。")
        }
    }

    private var readingFooter: String {
        var descriptions = [selectedReadingMode.description]
        if selectedReadingMode == .pageCurl {
            descriptions.append("仿真翻页按章节阅读，不支持整卷连续阅读。")
        } else if multiBookContinuousReading && selectedReadingMode == .topToBottomContinuous {
            descriptions.append("从阅读列表进入时，章节与下一本书会追加到当前内容末尾，可以连续滑动并返回上一部。书籍交界处会显示书名。")
        } else if wholeBookContinuousReading {
            descriptions.append("下一章会提前追加到当前章节末尾，直到全书结束。")
            if wholeBookContinuesReadingList {
                descriptions.append("从阅读列表进入时，读完全书后会自动打开下一本书。")
            }
        }
        return descriptions.joined(separator: "\n")
    }
}
