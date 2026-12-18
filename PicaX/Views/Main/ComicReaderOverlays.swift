import Foundation
import SwiftUI
#if os(iOS)
import UIKit
#endif

nonisolated enum ReaderSettingsKey {
    static let progressStyle = "settings.reader.progressStyle"
    static let progressPosition = "settings.reader.progressPosition"
    static let showsPageLabel = "settings.reader.showsPageLabel"
    static let progressFollowsUIVisibility = "settings.reader.progressFollowsUIVisibility"
    static let progressTapSelectionEnabled = "settings.reader.progressTapSelectionEnabled"
    static let progressBackgroundOpacity = "settings.reader.progressBackgroundOpacity"
    static let progressBottomInset = "settings.reader.progressBottomInset"
    static let readingMode = "settings.reader.readingMode"
    static let wholeBookContinuousReading = "settings.reader.wholeBookContinuousReading"
    static let multiBookContinuousReading = "settings.reader.multiBookContinuousReading"
    static let wholeBookContinuesReadingList = "settings.reader.wholeBookContinuesReadingList"
    static let imageSpacing = "settings.reader.imageSpacing"
    static let firstImageTopPadding = "settings.reader.firstImageTopPadding"
    static let lastImageBottomPadding = "settings.reader.lastImageBottomPadding"
    static let preloadImageCount = "settings.reader.preloadImageCount"
    static let preloadsNextChapterNearEnd = "settings.reader.preloadsNextChapterNearEnd"
    static let chapterEndPageThreshold = "settings.reader.nextChapterPreloadPageThreshold"
    static let pagedPreloadDelay = "settings.reader.pagedPreloadDelay"
    static let imageRetryCount = "settings.reader.imageRetryCount"
    static let imageRetryInterval = "settings.reader.imageRetryInterval"
    static let enhancementModel = "settings.reader.enhancementModel"
    static let waifu2xEnabled = "settings.reader.waifu2xEnabled"
    static let reducesImageBrightnessInDarkMode = "settings.reader.reducesImageBrightnessInDarkMode"
    static let darkModeImageDimmingStrength = "settings.reader.darkModeImageDimmingStrength"
    static let backgroundTheme = "settings.reader.backgroundTheme"
    static let keepsScreenAwake = "settings.reader.keepsScreenAwake"
    static let autoHidesUIOnScroll = "settings.reader.autoHidesUIOnScroll"
    static let showsInlineHUDScrubber = "settings.reader.showsInlineHUDScrubber"
    static let hidesStatusBar = "settings.reader.hidesStatusBar"
    static let uiToggleMode = "settings.reader.uiToggleMode"
    static let tapPagingEnabled = "settings.reader.tapPagingEnabled"
    static let tapPagingInverted = "settings.reader.tapPagingInverted"
    static let tapPagingEdgePercent = "settings.reader.tapPagingEdgePercent"
    static let tapPagingDistancePercent = "settings.reader.tapPagingDistancePercent"
    static let pinchZoomEnabled = "settings.reader.pinchZoomEnabled"
    static let doubleTapZoomEnabled = "settings.reader.doubleTapZoomEnabled"
    static let doubleTapZoomScale = "settings.reader.doubleTapZoomScale"
    static let longPressZoomEnabled = "settings.reader.longPressZoomEnabled"
    static let longPressZoomScale = "settings.reader.longPressZoomScale"
    static let longPressZoomTriggerDuration = "settings.reader.longPressZoomTriggerDuration"
    static let autoPagingInterval = "settings.reader.autoPagingInterval"
    static let autoPagingDistancePercent = "settings.reader.autoPagingDistancePercent"
    static let smoothContinuousAutoPaging = "settings.reader.smoothContinuousAutoPaging"
    static let autoPagingTurnsChapter = "settings.reader.autoPagingTurnsChapter"
    static let showsNextChapterButtonAtEnd = "settings.reader.showsNextChapterButtonAtEnd"
    static let chapterEndButtonPosition = "settings.reader.chapterEndButtonPosition"
    static let chapterEndButtonHorizontalInset = "settings.reader.chapterEndButtonHorizontalInset"
    static let chapterEndButtonVerticalInset = "settings.reader.chapterEndButtonVerticalInset"
    static let nextChapterButtonSwitchesBooks = "settings.reader.nextChapterButtonSwitchesBooks"
    static let showsChapterCommentsAtEnd = "settings.reader.showsChapterCommentsAtEnd"
    static let showsSystemStatus = "settings.reader.showsSystemStatus"
    static let systemStatusFollowsUIVisibility = "settings.reader.systemStatusFollowsUIVisibility"
    static let systemStatusStyle = "settings.reader.systemStatusStyle"
    static let systemStatusPosition = "settings.reader.systemStatusPosition"
    static let systemStatusBottomInset = "settings.reader.systemStatusBottomInset"
    static let usesProgressGlassBackground = "settings.reader.usesProgressGlassBackground"
    static let usesSystemStatusGlassBackground = "settings.reader.usesSystemStatusGlassBackground"
    static let showsReadingListBookToast = "settings.reader.showsReadingListBookToast"
    static let showsReadingListLoadingToast = "settings.reader.showsReadingListLoadingToast"
    static let readingListAutoAdvancesAtBoundary = "settings.reader.readingListAutoAdvancesAtBoundary"
    static let autoBurnAfterReadingSingle = "settings.reader.autoBurnAfterReadingSingle"
    static let autoBurnAfterReadingList = "settings.reader.autoBurnAfterReadingList"
    static let visibilityDefaultsVersion = "settings.reader.visibilityDefaultsVersion"
    static let dualPageMode = "settings.reader.dualPageMode"
    static let dualPageCoverSingle = "settings.reader.dualPageCoverSingle"
    static let dualPageSpineStyle = "settings.reader.dualPageSpineStyle"
    static let continuousReadingWidthMode = "settings.reader.continuousReadingWidthMode"
    static let allowsVerticalReaderToolbar = "settings.reader.allowsVerticalReaderToolbar"
}

nonisolated enum ReaderDualPageMode: String, CaseIterable, Identifiable, Sendable {
    case off
    case automatic
    case always

    var id: String { rawValue }

    var title: String {
        switch self {
        case .off:
            "关闭"
        case .automatic:
            "大屏自动"
        case .always:
            "始终双页"
        }
    }

    var description: String {
        switch self {
        case .off:
            "横向翻页始终以单页显示。"
        case .automatic:
            "在 iPhone Duo 展开内屏、横屏或宽屏环境下自动切换为双页跨页阅读，合上外屏自动恢复单页。"
        case .always:
            "横向翻页尽可能采用双页并排显示（宽幅跨页原图仍自动单页铺满）。"
        }
    }
}

nonisolated enum ReaderDualPageSpineStyle: String, CaseIterable, Identifiable, Sendable {
    case seamless
    case avoidActiveFold
    case spaced

    var id: String { rawValue }

    var title: String {
        switch self {
        case .seamless:
            "无缝贴合"
        case .avoidActiveFold:
            "半折避让"
        case .spaced:
            "固定微缝"
        }
    }
}

nonisolated enum ReaderContinuousWidthMode: String, CaseIterable, Identifiable, Sendable {
    case fullWidth
    case comfortable
    case compact

    var id: String { rawValue }

    var title: String {
        switch self {
        case .fullWidth:
            "铺满"
        case .comfortable:
            "舒适居中"
        case .compact:
            "紧凑居中"
        }
    }

    var maxContentWidth: CGFloat? {
        switch self {
        case .fullWidth:
            nil
        case .comfortable:
            620
        case .compact:
            500
        }
    }

    func effectiveWidth(for viewportWidth: CGFloat) -> CGFloat {
        guard viewportWidth.isFinite, viewportWidth > 0 else { return 0 }
        guard let maxContentWidth else { return viewportWidth }
        return min(viewportWidth, maxContentWidth)
    }
}

enum ReaderBackgroundTheme: String, CaseIterable, Identifiable {
    case black
    case darkGray
    case warmDark
    case system

    var id: String { rawValue }

    var title: String {
        switch self {
        case .black:
            "纯黑"
        case .darkGray:
            "深灰"
        case .warmDark:
            "暖暗"
        case .system:
            "系统"
        }
    }

    var color: Color {
        switch self {
        case .black:
            .black
        case .darkGray:
            Color(red: 0.11, green: 0.11, blue: 0.12)
        case .warmDark:
            Color(red: 0.13, green: 0.11, blue: 0.09)
        case .system:
            AppColor.groupedBackground
        }
    }
}

enum ReaderProgressStyle: String, CaseIterable, Identifiable {
    case circular
    case capsule

    var id: String { rawValue }

    var title: String {
        switch self {
        case .circular:
            "圆形"
        case .capsule:
            "胶囊"
        }
    }
}

enum ReaderUIToggleMode: String, CaseIterable, Identifiable {
    case single
    case double

    var id: String { rawValue }

    var title: String {
        switch self {
        case .single:
            "单击切换 UI"
        case .double:
            "双击切换 UI"
        }
    }
}

enum ReaderReadingMode: String, CaseIterable, Identifiable {
    case topToBottomContinuous
    case topToBottom
    case leftToRight
    case rightToLeft
    case pageCurl

    var id: String { rawValue }

    var title: String {
        switch self {
        case .topToBottomContinuous:
            "从上到下（连续）"
        case .topToBottom:
            "从上到下"
        case .leftToRight:
            "从左到右"
        case .rightToLeft:
            "从右到左"
        case .pageCurl:
            "仿真翻页（左右）"
        }
    }

    var description: String {
        switch self {
        case .topToBottomContinuous:
            "竖向连续滚动，所有图片顺序排列。"
        case .topToBottom:
            "单页竖向分页，每次翻到下一张。"
        case .leftToRight:
            "单页横向分页，按左到右方向阅读。"
        case .rightToLeft:
            "单页横向分页，按右到左方向阅读。"
        case .pageCurl:
            "使用系统仿真卷页效果，左右滑动切换单页。"
        }
    }
}

enum ReaderProgressPosition: String, CaseIterable, Identifiable, Equatable {
    case leading
    case trailing

    var id: String { rawValue }

    var title: String {
        switch self {
        case .leading:
            "左下角"
        case .trailing:
            "右下角"
        }
    }

    var alignment: Alignment {
        switch self {
        case .leading:
            .bottomLeading
        case .trailing:
            .bottomTrailing
        }
    }

}

enum ReaderSystemStatusStyle: String, CaseIterable, Identifiable, Equatable {
    case compact
    case detailed
    case text

    var id: String { rawValue }

    var title: String {
        switch self {
        case .compact:
            "紧凑"
        case .detailed:
            "详细"
        case .text:
            "文字"
        }
    }

    var bottomClearance: CGFloat {
        switch self {
        case .compact:
            38
        case .detailed:
            48
        case .text:
            28
        }
    }
}

enum ReaderOverlayPosition: String, CaseIterable, Identifiable, Equatable {
    case topLeading
    case topTrailing
    case bottomLeading
    case bottomTrailing

    var id: String { rawValue }

    var title: String {
        switch self {
        case .topLeading:
            "左上角"
        case .topTrailing:
            "右上角"
        case .bottomLeading:
            "左下角"
        case .bottomTrailing:
            "右下角"
        }
    }

    var alignment: Alignment {
        switch self {
        case .topLeading:
            .topLeading
        case .topTrailing:
            .topTrailing
        case .bottomLeading:
            .bottomLeading
        case .bottomTrailing:
            .bottomTrailing
        }
    }

    var anchor: UnitPoint {
        switch self {
        case .topLeading:
            .topLeading
        case .topTrailing:
            .topTrailing
        case .bottomLeading:
            .bottomLeading
        case .bottomTrailing:
            .bottomTrailing
        }
    }

    var edgeInsets: EdgeInsets {
        switch self {
        case .topLeading:
            EdgeInsets(top: 16, leading: 16, bottom: 0, trailing: 0)
        case .topTrailing:
            EdgeInsets(top: 16, leading: 0, bottom: 0, trailing: 16)
        case .bottomLeading:
            EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 0)
        case .bottomTrailing:
            EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 16)
        }
    }

    var isBottom: Bool {
        switch self {
        case .topLeading, .topTrailing:
            false
        case .bottomLeading, .bottomTrailing:
            true
        }
    }
}

struct ReaderProgressOverlay: View {
    let title: String
    let progress: Double
    let style: ReaderProgressStyle
    let showsPageLabel: Bool
    let backgroundOpacity: Double
    let usesGlassBackground: Bool

    @ViewBuilder
    var body: some View {
        switch style {
        case .circular:
            circularBody
        case .capsule:
            capsuleBody
        }
    }

    private var circularBody: some View {
        HStack(spacing: showsPageLabel ? 7 : 0) {
            ZStack {
                Circle()
                    .stroke(.white.opacity(0.18), lineWidth: 3)
                Circle()
                    .trim(from: 0, to: CGFloat(normalizedProgress))
                    .stroke(
                        .white.opacity(0.86),
                        style: StrokeStyle(lineWidth: 3, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                Text(percentText)
                    .font(.caption2.weight(.semibold))
                    .monospacedDigit()
                    .minimumScaleFactor(0.55)
                    .lineLimit(1)
                    .padding(.horizontal, 2)
                    .foregroundStyle(.white.opacity(0.9))
            }
            .frame(width: 34, height: 34)

            if showsPageLabel {
                Text(title)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.white.opacity(0.86))
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
            }
        }
        .padding(.leading, 6)
        .padding(.trailing, showsPageLabel ? 10 : 6)
        .padding(.vertical, 5)
        .frame(minWidth: showsPageLabel ? 112 : 44, alignment: .leading)
        .statusBackground(opacity: backgroundOpacity, usesLiquidGlass: usesGlassBackground)
    }

    private var capsuleBody: some View {
        HStack(spacing: 8) {
            Image(systemName: "book")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.84))

            if showsPageLabel {
                Text(title)
                    .font(.caption.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.92))
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
            } else {
                Text(percentText)
                    .font(.caption.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.92))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(minWidth: showsPageLabel ? 140 : 78, alignment: .leading)
        .background(alignment: .leading) {
            GeometryReader { proxy in
                Capsule()
                    .fill(.white.opacity(0.14))
                    .frame(width: max(proxy.size.width * CGFloat(normalizedProgress), 8))
            }
            .clipShape(Capsule())
            .allowsHitTesting(false)
        }
        .statusBackground(opacity: backgroundOpacity, usesLiquidGlass: usesGlassBackground)
    }

    private var normalizedProgress: Double {
        min(max(progress, 0), 1)
    }

    private var percentText: String {
        "\(Int((normalizedProgress * 100).rounded()))%"
    }
}

struct ReaderSystemStatusOverlay: View {
    let style: ReaderSystemStatusStyle
    let backgroundOpacity: Double
    let usesGlassBackground: Bool

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            content(date: context.date, battery: ReaderBatterySnapshot.current)
        }
        .onAppear {
            ReaderBatterySnapshot.retainMonitoring()
        }
        .onDisappear {
            ReaderBatterySnapshot.releaseMonitoring()
        }
    }

    @ViewBuilder
    private func content(date: Date, battery: ReaderBatterySnapshot) -> some View {
        switch style {
        case .compact:
            HStack(spacing: 7) {
                Text(timeText(date))
                    .font(.caption2.weight(.semibold))
                    .monospacedDigit()
                Image(systemName: batteryIcon(battery))
                    .font(.caption2.weight(.semibold))
                Text(batteryText(battery))
                    .font(.caption2.weight(.medium))
                    .monospacedDigit()
            }
            .foregroundStyle(.white.opacity(0.86))
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .statusBackground(opacity: backgroundOpacity, usesLiquidGlass: usesGlassBackground)
        case .detailed:
            HStack(spacing: 7) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(timeText(date))
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                    Text(batteryStateText(battery))
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.62))
                }

                batteryRing(battery)
            }
            .fixedSize(horizontal: true, vertical: false)
            .foregroundStyle(.white.opacity(0.88))
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .statusBackground(opacity: backgroundOpacity, usesLiquidGlass: usesGlassBackground)
        case .text:
            Text("\(timeText(date))  \(batteryText(battery))")
                .font(.caption2.weight(.medium))
                .monospacedDigit()
                .foregroundStyle(.white.opacity(0.74))
                .padding(.horizontal, 2)
                .shadow(color: .black.opacity(0.7), radius: 3, y: 1)
        }
    }

    private func batteryRing(_ battery: ReaderBatterySnapshot) -> some View {
        ZStack {
            Circle()
                .stroke(.white.opacity(0.18), lineWidth: 3)
            Circle()
                .trim(from: 0, to: CGFloat(battery.isKnown ? battery.level : 0))
                .stroke(
                    battery.isKnown && battery.level <= 0.2 ? .red.opacity(0.88) : .white.opacity(0.82),
                    style: StrokeStyle(lineWidth: 3, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
            Text(battery.isKnown ? "\(Int((battery.level * 100).rounded()))" : "--")
                .font(.caption2.weight(.semibold))
                .monospacedDigit()
                .minimumScaleFactor(0.55)
                .lineLimit(1)
                .padding(.horizontal, 3)
        }
        .frame(width: 28, height: 28)
    }

    private func timeText(_ date: Date) -> String {
        date.formatted(.dateTime.hour().minute())
    }

    private func batteryText(_ battery: ReaderBatterySnapshot) -> String {
        guard battery.isKnown else { return "--%" }
        return "\(Int((battery.level * 100).rounded()))%"
    }

    private func batteryIcon(_ battery: ReaderBatterySnapshot) -> String {
        if battery.state == .charging || battery.state == .full {
            return "battery.100.bolt"
        }
        guard battery.isKnown else {
            return "battery.100"
        }
        switch battery.level {
        case ..<0.18:
            return "battery.0"
        case ..<0.42:
            return "battery.25"
        case ..<0.68:
            return "battery.50"
        case ..<0.9:
            return "battery.75"
        default:
            return "battery.100"
        }
    }

    private func batteryStateText(_ battery: ReaderBatterySnapshot) -> String {
        switch battery.state {
        case .charging:
            return "充电中"
        case .full:
            return "已充满"
        default:
            return "电量"
        }
    }
}

struct ReaderBatterySnapshot {
    let level: Double
    let state: BatteryState
    let isKnown: Bool

    enum BatteryState: Equatable {
        case unplugged
        case charging
        case full
        case unknown
    }

    @MainActor
    private static var monitoringRefCount = 0

    @MainActor
    static func retainMonitoring() {
        #if os(iOS)
        monitoringRefCount += 1
        UIDevice.current.isBatteryMonitoringEnabled = true
        #endif
    }

    @MainActor
    static func releaseMonitoring() {
        #if os(iOS)
        monitoringRefCount = max(monitoringRefCount - 1, 0)
        if monitoringRefCount == 0 {
            UIDevice.current.isBatteryMonitoringEnabled = false
        }
        #endif
    }

    @MainActor
    static var current: ReaderBatterySnapshot {
        #if os(iOS)
        if !UIDevice.current.isBatteryMonitoringEnabled {
            UIDevice.current.isBatteryMonitoringEnabled = true
        }
        let rawLevel = UIDevice.current.batteryLevel
        let isKnown = rawLevel >= 0
        let level = isKnown ? Double(rawLevel) : 0
        let state: BatteryState
        switch UIDevice.current.batteryState {
        case .charging:
            state = .charging
        case .full:
            state = .full
        case .unplugged:
            state = .unplugged
        default:
            state = .unknown
        }
        return ReaderBatterySnapshot(level: min(max(level, 0), 1), state: state, isKnown: isKnown)
        #else
        return ReaderBatterySnapshot(level: 1, state: .unknown, isKnown: false)
        #endif
    }
}

@MainActor
enum ReaderIdleTimerKeeper {
    private static var activeTokens = Set<UUID>()

    static func acquire(token: UUID) {
        guard activeTokens.insert(token).inserted else { return }
        #if os(iOS)
        UIApplication.shared.isIdleTimerDisabled = true
        #elseif os(macOS)
        MacOSDisplaySleepKeeper.acquire(token: token)
        #endif
    }

    static func release(token: UUID) {
        guard activeTokens.remove(token) != nil else { return }
        #if os(iOS)
        if activeTokens.isEmpty {
            UIApplication.shared.isIdleTimerDisabled = false
        }
        #elseif os(macOS)
        MacOSDisplaySleepKeeper.release(token: token)
        #endif
    }
}

struct ReaderAutoPagingModifier: ViewModifier {
    let isEnabled: Bool
    let interval: Double
    let onTick: () -> Void
    @State private var idleTimerToken = UUID()

    func body(content: Content) -> some View {
        content
            .task(id: ReaderAutoPagingSchedule(isEnabled: isEnabled, interval: interval)) {
                guard isEnabled else {
                    ReaderIdleTimerKeeper.release(token: idleTimerToken)
                    return
                }
                ReaderIdleTimerKeeper.acquire(token: idleTimerToken)
                defer { ReaderIdleTimerKeeper.release(token: idleTimerToken) }

                let boundedInterval = interval.isFinite ? min(max(interval, 0.1), 60) : 1
                let delay = UInt64(boundedInterval * 1_000_000_000)
                while !Task.isCancelled {
                    do {
                        try await Task.sleep(nanoseconds: delay)
                    } catch {
                        return
                    }
                    guard !Task.isCancelled else { return }
                    onTick()
                }
            }
            .onDisappear {
                ReaderIdleTimerKeeper.release(token: idleTimerToken)
            }
    }
}

private struct ReaderAutoPagingSchedule: Equatable {
    let isEnabled: Bool
    let interval: Double
}

#if os(iOS)
@MainActor
private final class ReaderDisplayLinkDriver: NSObject {
    private var displayLink: CADisplayLink?
    private var lastTimestamp: CFTimeInterval?
    private var pointsPerSecond: CGFloat = 0
    private var onStep: ((CGFloat) -> Void)?

    func update(isEnabled: Bool, pointsPerSecond: CGFloat, onStep: @escaping (CGFloat) -> Void) {
        self.pointsPerSecond = pointsPerSecond
        self.onStep = onStep
        if isEnabled, pointsPerSecond.isFinite, pointsPerSecond > 0 {
            startIfNeeded()
        } else {
            stop()
        }
    }

    private func startIfNeeded() {
        guard displayLink == nil else { return }
        lastTimestamp = nil
        let link = CADisplayLink(target: self, selector: #selector(handleFrame(_:)))
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    func stop() {
        displayLink?.invalidate()
        displayLink = nil
        lastTimestamp = nil
    }

    @objc
    private func handleFrame(_ link: CADisplayLink) {
        defer { lastTimestamp = link.timestamp }
        guard let lastTimestamp else { return }
        let elapsed = min(max(link.timestamp - lastTimestamp, 0), 1.0 / 15.0)
        guard elapsed > 0, pointsPerSecond.isFinite, pointsPerSecond > 0 else { return }
        onStep?(pointsPerSecond * CGFloat(elapsed))
    }
}
#endif

struct ReaderSmoothAutoPagingModifier: ViewModifier {
    let isEnabled: Bool
    let pointsPerSecond: CGFloat
    let onStep: (CGFloat) -> Void
    @State private var idleTimerToken = UUID()
    #if os(iOS)
    @State private var displayLinkDriver = ReaderDisplayLinkDriver()
    #endif

    func body(content: Content) -> some View {
        #if os(iOS)
        content
            .onAppear {
                syncDisplayLink()
            }
            .onChange(of: ReaderSmoothAutoPagingSchedule(
                isEnabled: isEnabled,
                pointsPerSecond: Double(pointsPerSecond)
            )) { _ in
                syncDisplayLink()
            }
            .onDisappear {
                displayLinkDriver.stop()
                ReaderIdleTimerKeeper.release(token: idleTimerToken)
            }
        #else
        content
            .task(id: ReaderSmoothAutoPagingSchedule(
                isEnabled: isEnabled,
                pointsPerSecond: Double(pointsPerSecond)
            )) {
                guard isEnabled,
                      pointsPerSecond.isFinite,
                      pointsPerSecond > 0 else {
                    ReaderIdleTimerKeeper.release(token: idleTimerToken)
                    return
                }
                ReaderIdleTimerKeeper.acquire(token: idleTimerToken)
                defer { ReaderIdleTimerKeeper.release(token: idleTimerToken) }

                let frameDelay: UInt64 = 16_666_667
                var previousTimestamp = ProcessInfo.processInfo.systemUptime
                while !Task.isCancelled {
                    do {
                        try await Task.sleep(nanoseconds: frameDelay)
                    } catch {
                        return
                    }
                    guard !Task.isCancelled else { return }

                    let timestamp = ProcessInfo.processInfo.systemUptime
                    let elapsed = min(max(timestamp - previousTimestamp, 0), 1.0 / 15.0)
                    previousTimestamp = timestamp
                    guard elapsed > 0 else { continue }
                    onStep(pointsPerSecond * CGFloat(elapsed))
                }
            }
        #endif
    }

    #if os(iOS)
    private func syncDisplayLink() {
        let shouldRun = isEnabled && pointsPerSecond.isFinite && pointsPerSecond > 0
        if shouldRun {
            ReaderIdleTimerKeeper.acquire(token: idleTimerToken)
        } else {
            ReaderIdleTimerKeeper.release(token: idleTimerToken)
        }
        displayLinkDriver.update(isEnabled: shouldRun, pointsPerSecond: pointsPerSecond, onStep: onStep)
    }
    #endif
}

private struct ReaderSmoothAutoPagingSchedule: Equatable {
    let isEnabled: Bool
    let pointsPerSecond: Double
}

struct ReaderProgressSelectionDialog: View {
    @Environment(\.dismiss) private var dismiss

    let context: ReaderProgressSelectionContext
    let onSelect: (Int) -> Void
    @State private var selectedPage: Int

    init(context: ReaderProgressSelectionContext, onSelect: @escaping (Int) -> Void) {
        self.context = context
        self.onSelect = onSelect
        _selectedPage = State(initialValue: min(max(context.pageIndex + 1, 1), max(context.pageCount, 1)))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Label("选择阅读进度", systemImage: "slider.horizontal.3")
                        .font(.headline)
                    Text(context.chapterTitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                Spacer(minLength: 16)

                Text("\(selectedPage)/\(max(context.pageCount, 1))")
                    .font(.title3.weight(.semibold))
                    .monospacedDigit()
            }

            if context.pageCount > 1 {
                Slider(value: selectedPageValue, in: 1...Double(context.pageCount), step: 1)
            }

            Stepper(value: $selectedPage, in: 1...max(context.pageCount, 1)) {
                Text("第 \(selectedPage) 页")
                    .font(.body.weight(.medium))
                    .monospacedDigit()
            }

            HStack {
                Button("取消") {
                    dismiss()
                }
                .buttonStyle(.bordered)

                Spacer()

                Button("跳转") {
                    onSelect(selectedPage - 1)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
    }

    private var selectedPageValue: Binding<Double> {
        Binding {
            Double(selectedPage)
        } set: { value in
            selectedPage = min(max(Int(value.rounded()), 1), max(context.pageCount, 1))
        }
    }
}

struct ReaderToastView: View {
    let message: String

    var body: some View {
        Text(message)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
            .lineLimit(2)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .readerToastGlassBackground()
            .overlay {
                Capsule(style: .continuous)
                    .stroke(.white.opacity(0.24), lineWidth: 0.5)
            }
            .shadow(color: .black.opacity(0.28), radius: 12, x: 0, y: 6)
    }
}

struct ReaderChapterEndActionButton: View {
    let title: String
    let systemImage: String
    let isLoading: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if isLoading {
                    ProgressView()
                        .tint(.white)
                } else {
                    Image(systemName: systemImage)
                }
                Text(title)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .background(.blue, in: Capsule(style: .continuous))
            .shadow(color: .black.opacity(0.3), radius: 12, x: 0, y: 6)
        }
        .buttonStyle(.plain)
        .glassProminentIfAvailable(tint: .blue)
        .disabled(isLoading)
        .accessibilityLabel(title)
    }
}

extension View {
    @ViewBuilder
    func readerToastGlassBackground() -> some View {
        if #available(iOS 26, macOS 26, visionOS 26, *) {
            self
                .background(.black.opacity(0.34), in: Capsule(style: .continuous))
                .glassEffect(.regular.tint(.black.opacity(0.28)), in: .capsule)
        } else {
            self
                .background(.ultraThinMaterial, in: Capsule(style: .continuous))
                .background(.black.opacity(0.38), in: Capsule(style: .continuous))
        }
    }

    func readerAutoPaging(isEnabled: Bool, interval: Double, onTick: @escaping () -> Void) -> some View {
        modifier(ReaderAutoPagingModifier(isEnabled: isEnabled, interval: interval, onTick: onTick))
    }

    func readerSmoothAutoPaging(
        isEnabled: Bool,
        pointsPerSecond: CGFloat,
        onStep: @escaping (CGFloat) -> Void
    ) -> some View {
        modifier(ReaderSmoothAutoPagingModifier(
            isEnabled: isEnabled,
            pointsPerSecond: pointsPerSecond,
            onStep: onStep
        ))
    }

    @ViewBuilder
    func readerContinuousZoom(
        configuration: ReaderZoomConfiguration,
        resetID: String,
        allowsInteraction: Bool = true
    ) -> some View {
        #if os(iOS)
        if configuration.isZoomEnabled {
            ReaderContinuousZoomHost(
                configuration: allowsInteraction ? configuration : configuration.interactionDisabled,
                resetID: resetID
            ) {
                self
            }
        } else {
            self
        }
        #else
        self
        #endif
    }

    func readerInteractionGesture(
        size: CGSize,
        mode: ReaderUIToggleMode,
        tapPagingEnabled: Bool,
        tapPagingEdgePercent: Int,
        tapPagingInverted: Bool,
        doubleTapZoomEnabled: Bool,
        readingMode: ReaderReadingMode,
        toggleUI: @escaping () -> Void,
        turnPage: @escaping (ReaderPageTurnDirection) -> Void
    ) -> some View {
        modifier(ReaderInteractionGestureModifier(
            size: size,
            mode: mode,
            tapPagingEnabled: tapPagingEnabled,
            tapPagingEdgePercent: tapPagingEdgePercent,
            tapPagingInverted: tapPagingInverted,
            doubleTapZoomEnabled: doubleTapZoomEnabled,
            readingMode: readingMode,
            toggleUI: toggleUI,
            turnPage: turnPage
        ))
    }

    @ViewBuilder
    func readerConditionalSimultaneousGesture<G: Gesture>(_ gesture: G, enabled: Bool) -> some View {
        if enabled {
            self.simultaneousGesture(gesture)
        } else {
            self
        }
    }

    @ViewBuilder
    func readerConditionalHighPriorityGesture<G: Gesture>(_ gesture: G, enabled: Bool) -> some View {
        if enabled {
            self.highPriorityGesture(gesture)
        } else {
            self
        }
    }

    @ViewBuilder
    func statusBackground(opacity: Double, usesLiquidGlass: Bool, appliesWhenDisabled: Bool = true) -> some View {
        if appliesWhenDisabled || usesLiquidGlass {
            self
                .readerCapsuleSurface(
                    opacity: opacity,
                    usesLiquidGlass: usesLiquidGlass,
                    fillScale: appliesWhenDisabled ? 0.38 : 0,
                    minimumOpacity: appliesWhenDisabled ? 0.18 : 0,
                    strokeOpacity: appliesWhenDisabled ? 0.14 : 0
                )
        } else {
            self
        }
    }

    @ViewBuilder
    func readerCapsuleSurface(
        opacity: Double,
        usesLiquidGlass: Bool,
        fillScale: Double,
        minimumOpacity: Double = 0.18,
        strokeOpacity: Double = 0.16
    ) -> some View {
        if usesLiquidGlass {
            if #available(iOS 26, macOS 26, visionOS 26, *) {
                self
                    .background {
                        Capsule(style: .continuous)
                            .fill(.black.opacity(max(opacity * 0.18, 0.08)))
                    }
                    .glassEffect(.regular, in: .capsule)
                    .overlay {
                        Capsule(style: .continuous)
                            .stroke(.white.opacity(0.18), lineWidth: 0.5)
                    }
                    .shadow(color: .black.opacity(0.16), radius: 12, y: 6)
            } else {
                self
                    .readerCapsuleFallbackSurface(
                        opacity: opacity,
                        fillScale: fillScale,
                        minimumOpacity: minimumOpacity,
                        strokeOpacity: strokeOpacity
                    )
            }
        } else {
            self
                .readerCapsuleFallbackSurface(
                    opacity: opacity,
                    fillScale: fillScale,
                    minimumOpacity: minimumOpacity,
                    strokeOpacity: strokeOpacity
                )
        }
    }

    func readerCapsuleFallbackSurface(
        opacity: Double,
        fillScale: Double,
        minimumOpacity: Double,
        strokeOpacity: Double
    ) -> some View {
        self
            .background {
                Capsule(style: .continuous)
                    .fill(.black.opacity(max(opacity * fillScale, minimumOpacity)))
            }
            .background(.ultraThinMaterial, in: Capsule(style: .continuous))
            .overlay {
                Capsule(style: .continuous)
                    .stroke(.white.opacity(strokeOpacity), lineWidth: 0.5)
            }
            .shadow(color: .black.opacity(0.16), radius: 10, y: 5)
    }

    @ViewBuilder
    func readerLightCapsuleSurface(opacity: Double, usesLiquidGlass: Bool) -> some View {
        let fillOpacity = max(opacity * 0.72, 0.48)
        if usesLiquidGlass {
            if #available(iOS 26, macOS 26, visionOS 26, *) {
                self
                    .background {
                        Capsule(style: .continuous)
                            .fill(.white.opacity(max(opacity * 0.2, 0.1)))
                    }
                    .glassEffect(.regular.tint(.white.opacity(max(opacity * 0.34, 0.2))), in: .capsule)
                    .overlay {
                        Capsule(style: .continuous)
                            .stroke(.white.opacity(0.58), lineWidth: 0.5)
                    }
                    .shadow(color: .black.opacity(0.12), radius: 14, y: 7)
            } else {
                self
                    .readerLightCapsuleFallbackSurface(fillOpacity: fillOpacity)
            }
        } else {
            self
                .readerLightCapsuleFallbackSurface(fillOpacity: fillOpacity)
        }
    }

    func readerLightCapsuleFallbackSurface(fillOpacity: Double) -> some View {
        self
            .background(.ultraThinMaterial, in: Capsule(style: .continuous))
            .background {
                Capsule(style: .continuous)
                    .fill(.white.opacity(fillOpacity))
            }
            .overlay {
                Capsule(style: .continuous)
                    .stroke(.white.opacity(0.68), lineWidth: 0.5)
            }
            .shadow(color: .black.opacity(0.13), radius: 13, y: 6)
    }

}
