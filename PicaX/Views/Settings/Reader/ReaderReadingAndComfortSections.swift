import SwiftUI

struct ReaderReadingAndComfortSections: View {
    @ObservedObject private var modelLibrary = EnhancementModelLibrary.shared
    @AppStorage(ReaderSettingsKey.hidesStatusBar) private var hidesStatusBar = false
    @AppStorage(ReaderSettingsKey.keepsScreenAwake) private var keepsScreenAwake = false
    @AppStorage(ReaderSettingsKey.readingMode) private var readingMode = ReaderReadingMode.topToBottomContinuous.rawValue
    @AppStorage(ReaderSettingsKey.wholeBookContinuousReading) private var wholeBookContinuousReading = false
    @AppStorage(ReaderSettingsKey.multiBookContinuousReading) private var multiBookContinuousReading = false
    @AppStorage(ReaderSettingsKey.wholeBookContinuesReadingList) private var wholeBookContinuesReadingList = false
    @AppStorage(ReaderSettingsKey.backgroundTheme) private var backgroundThemeRaw = ReaderBackgroundTheme.black.rawValue
    @AppStorage(ReaderSettingsKey.waifu2xEnabled) private var waifu2xEnabled = false
    @AppStorage(ReaderSettingsKey.enhancementModel) private var enhancementModel = ImageEnhancementModel.standard
    @AppStorage(ReaderSettingsKey.reducesImageBrightnessInDarkMode) private var reducesImageBrightnessInDarkMode = false
    @AppStorage(ReaderSettingsKey.darkModeImageDimmingStrength) private var darkModeImageDimmingStrength = 0.22
    @AppStorage(ReaderSettingsKey.showsReadingListBookToast) private var showsReadingListBookToast = true
    @AppStorage(ReaderSettingsKey.showsReadingListLoadingToast) private var showsReadingListLoadingToast = true
    @AppStorage(ReaderSettingsKey.readingListAutoAdvancesAtBoundary) private var readingListAutoAdvancesAtBoundary = true
    @AppStorage(ReaderSettingsKey.autoBurnAfterReadingSingle) private var autoBurnAfterReadingSingle = false
    @AppStorage(ReaderSettingsKey.autoBurnAfterReadingList) private var autoBurnAfterReadingList = false
    @AppStorage(ReaderSettingsKey.dualPageMode) private var dualPageModeRaw = ReaderDualPageMode.automatic.rawValue
    @AppStorage(ReaderSettingsKey.dualPageCoverSingle) private var dualPageCoverSingle = true
    @AppStorage(ReaderSettingsKey.dualPageSpineStyle) private var dualPageSpineStyleRaw = ReaderDualPageSpineStyle.seamless.rawValue
    @AppStorage(ReaderSettingsKey.continuousReadingWidthMode) private var continuousReadingWidthModeRaw = ReaderContinuousWidthMode.comfortable.rawValue
    @AppStorage(ReaderSettingsKey.allowsVerticalReaderToolbar) private var allowsVerticalReaderToolbar = true

    private var selectedReadingMode: ReaderReadingMode {
        ReaderReadingMode(rawValue: readingMode) ?? .topToBottomContinuous
    }

    private var selectedDualPageMode: ReaderDualPageMode {
        ReaderDualPageMode(rawValue: dualPageModeRaw) ?? .automatic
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
            #elseif os(macOS)
            Toggle("阅读时保持显示器常亮", isOn: $keepsScreenAwake)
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
            Toggle("画质增强", isOn: $waifu2xEnabled)
            if waifu2xEnabled {
                Picker("增强模型", selection: $enhancementModel) {
                    ForEach(modelLibrary.installed, id: \.self) { model in
                        Text(model.title).tag(model)
                    }
                }
                enhancementModelDownloads(modelLibrary)
            }
        } footer: {
            Text("阅读时在设备上放大至 2 倍，处理时会增加耗电。已有增强副本的页面直接使用副本，超大图片保留原图。")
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
            Picker("双页跨页阅读", selection: $dualPageModeRaw) {
                ForEach(ReaderDualPageMode.allCases) { mode in
                    Text(mode.title)
                        .tag(mode.rawValue)
                }
            }
            .pickerStyle(.segmented)

            if selectedDualPageMode != .off {
                Toggle("首页封面单页显示", isOn: $dualPageCoverSingle)
                Picker("双页中缝排布", selection: $dualPageSpineStyleRaw) {
                    ForEach(ReaderDualPageSpineStyle.allCases) { style in
                        Text(style.title)
                            .tag(style.rawValue)
                    }
                }
                .pickerStyle(.segmented)
            }

            Picker("连续滚动宽屏宽度", selection: $continuousReadingWidthModeRaw) {
                ForEach(ReaderContinuousWidthMode.allCases) { mode in
                    Text(mode.title)
                        .tag(mode.rawValue)
                }
            }
            .pickerStyle(.segmented)

            #if os(iOS)
            Toggle("允许侧边竖向工具栏", isOn: $allowsVerticalReaderToolbar)
            #endif
        } header: {
            Text("折叠屏与大屏")
        } footer: {
            Text(duoLayoutFooter)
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

    private var duoLayoutFooter: String {
        var lines = [selectedDualPageMode.description]
        lines.append("双页跨页适用于“从左到右”和“从右到左”阅读方式，检测到宽幅跨页原图时会自动单页完整呈现。")
        lines.append("在 iPhone Duo 展开内屏、半折书本姿态或大屏横屏下，阅读器浮层和工具栏会自动避让摄像头区域与折叠中缝。")
        return lines.joined(separator: "\n")
    }
}
