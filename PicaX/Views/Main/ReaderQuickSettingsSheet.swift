import SwiftUI

struct ReaderQuickSettingsSheet: View {
    @ObservedObject private var modelLibrary = EnhancementModelLibrary.shared
    @Environment(\.dismiss) private var dismiss

    @AppStorage(ReaderSettingsKey.readingMode) private var readingModeRawValue = ReaderReadingMode.topToBottomContinuous.rawValue
    @AppStorage(ReaderSettingsKey.backgroundTheme) private var backgroundThemeRawValue = ReaderBackgroundTheme.black.rawValue
    @AppStorage(ReaderSettingsKey.waifu2xEnabled) private var waifu2xEnabled = false
    @AppStorage(ReaderSettingsKey.enhancementModel) private var enhancementModel = ImageEnhancementModel.standard
    @AppStorage(ReaderSettingsKey.reducesImageBrightnessInDarkMode) private var reducesImageBrightnessInDarkMode = false
    @AppStorage(ReaderSettingsKey.darkModeImageDimmingStrength) private var darkModeImageDimmingStrength = 0.20
    @AppStorage(ReaderSettingsKey.keepsScreenAwake) private var keepsScreenAwake = false
    @AppStorage(ReaderSettingsKey.autoHidesUIOnScroll) private var autoHidesUIOnScroll = true
    @AppStorage(ReaderSettingsKey.showsInlineHUDScrubber) private var showsInlineHUDScrubber = true
    @AppStorage(ReaderSettingsKey.tapPagingEnabled) private var tapPagingEnabled = true
    @AppStorage(ReaderSettingsKey.dualPageMode) private var dualPageModeRawValue = ReaderDualPageMode.automatic.rawValue
    @AppStorage(ReaderSettingsKey.dualPageCoverSingle) private var dualPageCoverSingle = true
    @AppStorage(ReaderSettingsKey.dualPageSpineStyle) private var dualPageSpineStyleRawValue = ReaderDualPageSpineStyle.seamless.rawValue
    @AppStorage(ReaderSettingsKey.continuousReadingWidthMode) private var continuousReadingWidthModeRawValue = ReaderContinuousWidthMode.comfortable.rawValue
    @AppStorage(AppBehaviorSettingsKey.hapticsEnabled) private var hapticsEnabled = true

    private var boundedDimmingStrength: Binding<Double> {
        Binding(
            get: { min(max(darkModeImageDimmingStrength, 0.05), 0.65) },
            set: { darkModeImageDimmingStrength = min(max($0, 0.05), 0.65) }
        )
    }

    private var supportedReadingModes: [ReaderReadingMode] {
        #if os(iOS)
        ReaderReadingMode.allCases
        #else
        ReaderReadingMode.allCases.filter { $0 != .pageCurl }
        #endif
    }

    var body: some View {
        PicaxNavigationContainer {
            List {
                Section("阅读方式") {
                    Picker("阅读模式", selection: $readingModeRawValue) {
                        ForEach(supportedReadingModes) { mode in
                            Text(mode.title).tag(mode.rawValue)
                        }
                    }

                    Picker("背景主题", selection: $backgroundThemeRawValue) {
                        ForEach(ReaderBackgroundTheme.allCases) { theme in
                            Text(theme.title).tag(theme.rawValue)
                        }
                    }
                    .pickerStyle(.segmented)

                    Picker("双页跨页", selection: $dualPageModeRawValue) {
                        ForEach(ReaderDualPageMode.allCases) { mode in
                            Text(mode.title).tag(mode.rawValue)
                        }
                    }
                    .pickerStyle(.segmented)

                    if dualPageModeRawValue != ReaderDualPageMode.off.rawValue {
                        Toggle("封面单页显示", isOn: $dualPageCoverSingle)
                        Picker("双页中缝", selection: $dualPageSpineStyleRawValue) {
                            ForEach(ReaderDualPageSpineStyle.allCases) { style in
                                Text(style.title).tag(style.rawValue)
                            }
                        }
                        .pickerStyle(.segmented)
                    }

                    if readingModeRawValue == ReaderReadingMode.topToBottomContinuous.rawValue {
                        Picker("宽屏连续宽度", selection: $continuousReadingWidthModeRawValue) {
                            ForEach(ReaderContinuousWidthMode.allCases) { mode in
                                Text(mode.title).tag(mode.rawValue)
                            }
                        }
                        .pickerStyle(.segmented)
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
                    Toggle("深色模式降低图片亮度", isOn: $reducesImageBrightnessInDarkMode)

                    if reducesImageBrightnessInDarkMode {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("压暗强度")
                                Spacer()
                                Text("\(Int((boundedDimmingStrength.wrappedValue * 100).rounded()))%")
                                    .foregroundStyle(.secondary)
                                    .monospacedDigit()
                            }
                            Slider(value: boundedDimmingStrength, in: 0.05...0.65, step: 0.05)
                        }
                    }
                } header: {
                    Text("画质与亮度")
                }

                Section("操作与体验") {
                    Toggle("工具栏显示底部进度滑块", isOn: $showsInlineHUDScrubber)
                    Toggle("滚动时自动隐藏工具栏", isOn: $autoHidesUIOnScroll)
                    Toggle("点击屏幕边缘翻页", isOn: $tapPagingEnabled)
                    #if os(iOS)
                    Toggle("阅读时保持屏幕常亮", isOn: $keepsScreenAwake)
                    Toggle("触感反馈", isOn: $hapticsEnabled)
                    #elseif os(macOS)
                    Toggle("阅读时保持显示器常亮", isOn: $keepsScreenAwake)
                    #endif
                }
            }
            .picaxInsetGroupedListStyle()
            .navigationTitle("快捷阅读设置")
            .picaxNavigationBarTitleDisplayModeInline()
            .toolbar {
                ToolbarItem(placement: .picaxTopBarTrailing) {
                    Button("完成") {
                        dismiss()
                    }
                }
            }
        }
        .picaxMacSheetFrame(width: 480, height: 560)
    }
}
