import SwiftUI

struct ReaderInteractionAndOverlaySections: View {
    @AppStorage(ReaderSettingsKey.readingMode) private var readingMode = ReaderReadingMode.topToBottomContinuous.rawValue
    @AppStorage(ReaderSettingsKey.uiToggleMode) private var uiToggleMode = ReaderUIToggleMode.single.rawValue
    @AppStorage(ReaderSettingsKey.autoHidesUIOnScroll) private var autoHidesUIOnScroll = true
    @AppStorage(ReaderSettingsKey.showsInlineHUDScrubber) private var showsInlineHUDScrubber = true
    @AppStorage(ReaderSettingsKey.tapPagingEnabled) private var tapPagingEnabled = false
    @AppStorage(ReaderSettingsKey.tapPagingInverted) private var tapPagingInverted = false
    @AppStorage(ReaderSettingsKey.tapPagingEdgePercent) private var tapPagingEdgePercent = 28
    @AppStorage(ReaderSettingsKey.tapPagingDistancePercent) private var tapPagingDistancePercent = 85
    @AppStorage(ReaderSettingsKey.progressFollowsUIVisibility) private var progressFollowsUIVisibility = false
    @AppStorage(ReaderSettingsKey.systemStatusFollowsUIVisibility) private var systemStatusFollowsUIVisibility = false
    @AppStorage(ReaderSettingsKey.pinchZoomEnabled) private var pinchZoomEnabled = true
    @AppStorage(ReaderSettingsKey.doubleTapZoomEnabled) private var doubleTapZoomEnabled = true
    @AppStorage(ReaderSettingsKey.doubleTapZoomScale) private var doubleTapZoomScale = 1.75
    @AppStorage(ReaderSettingsKey.longPressZoomEnabled) private var longPressZoomEnabled = true
    @AppStorage(ReaderSettingsKey.longPressZoomScale) private var longPressZoomScale = 1.75
    @AppStorage(ReaderSettingsKey.longPressZoomTriggerDuration) private var longPressZoomTriggerDuration = ReaderZoomConfiguration.defaultLongPressTriggerDuration
    @AppStorage(ReaderSettingsKey.showsSystemStatus) private var showsSystemStatus = false
    @AppStorage(ReaderSettingsKey.systemStatusStyle) private var systemStatusStyle = ReaderSystemStatusStyle.compact.rawValue
    @AppStorage(ReaderSettingsKey.systemStatusPosition) private var systemStatusPosition = ReaderOverlayPosition.bottomLeading.rawValue
    @AppStorage(ReaderSettingsKey.systemStatusBottomInset) private var systemStatusBottomInset = 0.0
    @AppStorage(ReaderSettingsKey.usesSystemStatusGlassBackground) private var usesSystemStatusGlassBackground = false
    @AppStorage(ReaderSettingsKey.progressStyle) private var progressStyle = ReaderProgressStyle.circular.rawValue
    @AppStorage(ReaderSettingsKey.progressPosition) private var progressPosition = ReaderProgressPosition.trailing.rawValue
    @AppStorage(ReaderSettingsKey.showsPageLabel) private var showsPageLabel = true
    @AppStorage(ReaderSettingsKey.progressTapSelectionEnabled) private var progressTapSelectionEnabled = false
    @AppStorage(ReaderSettingsKey.progressBackgroundOpacity) private var progressBackgroundOpacity = 0.78
    @AppStorage(ReaderSettingsKey.progressBottomInset) private var progressBottomInset = 0.0
    @AppStorage(ReaderSettingsKey.usesProgressGlassBackground) private var usesProgressGlassBackground = false

    private var selectedReadingMode: ReaderReadingMode {
        ReaderReadingMode(rawValue: readingMode) ?? .topToBottomContinuous
    }

    private var selectedUIToggleMode: ReaderUIToggleMode {
        ReaderUIToggleMode(rawValue: uiToggleMode) ?? .single
    }

    private var selectedSystemStatusStyle: ReaderSystemStatusStyle {
        ReaderSystemStatusStyle(rawValue: systemStatusStyle) ?? .compact
    }

    private var selectedSystemStatusPosition: ReaderOverlayPosition {
        ReaderOverlayPosition(rawValue: systemStatusPosition) ?? .bottomLeading
    }

    private var supportsLiquidGlassBackground: Bool {
        if #available(iOS 26, macOS 26, visionOS 26, *) {
            return true
        } else {
            return false
        }
    }

    private var tapPagingEdgePercentBinding: Binding<Double> {
        Binding {
            Double(tapPagingEdgePercent)
        } set: { value in
            tapPagingEdgePercent = min(max(Int(value.rounded()), 5), 45)
        }
    }

    private var tapPagingDistancePercentBinding: Binding<Double> {
        Binding {
            Double(tapPagingDistancePercent)
        } set: { value in
            tapPagingDistancePercent = min(max(Int(value.rounded()), 10), 120)
        }
    }

    var body: some View {
        Section {
            Picker("切换 UI 显隐方式", selection: $uiToggleMode) {
                ForEach(ReaderUIToggleMode.allCases) { mode in
                    Text(mode.title)
                        .tag(mode.rawValue)
                }
            }
            .pickerStyle(.segmented)

            Toggle("滚动时自动隐藏控制栏", isOn: $autoHidesUIOnScroll)
            Toggle("控制栏显示页码滑块", isOn: $showsInlineHUDScrubber)
            Toggle("点按翻页", isOn: $tapPagingEnabled)

            if tapPagingEnabled {
                VStack(alignment: .leading, spacing: 8) {
                    Text("点按识别范围 \(tapPagingEdgePercent)%")
                    Slider(value: tapPagingEdgePercentBinding, in: 5...45, step: 1)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("翻页距离 \(tapPagingDistancePercent)% 屏幕高度")
                    Slider(value: tapPagingDistancePercentBinding, in: 10...120, step: 5)
                }
                .disabled(selectedReadingMode != .topToBottomContinuous)

                Toggle("反转点按翻页", isOn: $tapPagingInverted)
            }

            Toggle("阅读进度跟随控制栏隐藏", isOn: $progressFollowsUIVisibility)

            Toggle("时间电量跟随控制栏隐藏", isOn: $systemStatusFollowsUIVisibility)
                .disabled(!showsSystemStatus)
        } header: {
            Text("交互")
        } footer: {
            Text(interactionFooter)
        }

        Section {
            Toggle("两指缩放", isOn: $pinchZoomEnabled)

            Toggle("双击缩放", isOn: $doubleTapZoomEnabled)
                .disabled(selectedUIToggleMode == .double)

            if doubleTapZoomEnabled && selectedUIToggleMode != .double {
                VStack(alignment: .leading, spacing: 8) {
                    Text("双击放大 \(doubleTapZoomScale, specifier: "%.1f")x")
                    Slider(value: $doubleTapZoomScale, in: 1.2...5, step: 0.1)
                }
            }

            Toggle("长按缩放", isOn: $longPressZoomEnabled)

            if longPressZoomEnabled {
                VStack(alignment: .leading, spacing: 8) {
                    Text("长按触发时间 \(longPressZoomTriggerDuration, specifier: "%.1f") 秒")
                    Slider(
                        value: $longPressZoomTriggerDuration,
                        in: ReaderZoomConfiguration.longPressTriggerDurationRange,
                        step: 0.1
                    )
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("长按放大 \(longPressZoomScale, specifier: "%.1f")x")
                    Slider(value: $longPressZoomScale, in: 1.2...5, step: 0.1)
                }
            }
        } header: {
            Text("缩放")
        } footer: {
            Text("长按缩放为按住临时放大，松开恢复。双击缩放与“双击切换 UI”互斥。")
        }

        Section("时间与电量") {
            Toggle("显示时间与电量", isOn: $showsSystemStatus)

            if showsSystemStatus {
                Picker("状态样式", selection: $systemStatusStyle) {
                    ForEach(ReaderSystemStatusStyle.allCases) { style in
                        Text(style.title)
                            .tag(style.rawValue)
                    }
                }
                .pickerStyle(.segmented)

                Picker("状态位置", selection: $systemStatusPosition) {
                    ForEach(ReaderOverlayPosition.allCases) { position in
                        Text(position.title)
                            .tag(position.rawValue)
                    }
                }

                if supportsLiquidGlassBackground, selectedSystemStatusStyle != .text {
                    Toggle("液体玻璃背景", isOn: $usesSystemStatusGlassBackground)
                }

                if selectedSystemStatusPosition.isBottom {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("底部距离 \(Int(systemStatusBottomInset))")
                        Slider(value: $systemStatusBottomInset, in: 0...96, step: 2)
                    }
                }
            }
        }

        Section("进度") {
            Picker("样式", selection: $progressStyle) {
                ForEach(ReaderProgressStyle.allCases) { style in
                    Text(style.title)
                        .tag(style.rawValue)
                }
            }
            .pickerStyle(.segmented)

            Picker("显示位置", selection: $progressPosition) {
                ForEach(ReaderProgressPosition.allCases) { position in
                    Text(position.title)
                        .tag(position.rawValue)
                }
            }
            .pickerStyle(.segmented)

            Toggle("显示页码", isOn: $showsPageLabel)
            Toggle("点击进度选择页码", isOn: $progressTapSelectionEnabled)

            if supportsLiquidGlassBackground {
                Toggle("液体玻璃背景", isOn: $usesProgressGlassBackground)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("底部距离 \(Int(progressBottomInset))")
                Slider(value: $progressBottomInset, in: 0...120, step: 2)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("浮层透明度 \(Int(progressBackgroundOpacity * 100))%")
                Slider(value: $progressBackgroundOpacity, in: 0.45...0.95, step: 0.05)
            }
        }
    }

    private var interactionFooter: String {
        var description = "“单击切换 UI”或“双击切换 UI”只控制阅读器顶部与底部控制栏的显示或隐藏，不影响“隐藏状态栏”设置。点按翻页开启后，边缘区域翻页，中间区域按所选方式切换 UI。关闭跟随后，对应浮层会在控制栏隐藏时继续显示。"
        if tapPagingEnabled, selectedReadingMode != .topToBottomContinuous {
            description += " 当前阅读方式会直接切页，点按翻页距离不生效。"
        }
        return description
    }
}
