import SwiftUI

struct ReaderSettingsView: View {
    @AppStorage(ReaderSettingsKey.progressStyle) private var progressStyle = ReaderProgressStyle.circular.rawValue
    @AppStorage(ReaderSettingsKey.progressPosition) private var progressPosition = ReaderProgressPosition.trailing.rawValue
    @AppStorage(ReaderSettingsKey.showsPageLabel) private var showsPageLabel = true
    @AppStorage(ReaderSettingsKey.progressBackgroundOpacity) private var progressBackgroundOpacity = 0.78
    @AppStorage(ReaderSettingsKey.progressBottomInset) private var progressBottomInset = 0.0
    @AppStorage(ReaderSettingsKey.imageSpacing) private var imageSpacing = 0.0
    @AppStorage(ReaderSettingsKey.firstImageTopPadding) private var firstImageTopPadding = 115.0
    @AppStorage(ReaderSettingsKey.lastImageBottomPadding) private var lastImageBottomPadding = 0.0
    @AppStorage(ReaderSettingsKey.showsSystemStatus) private var showsSystemStatus = false
    @AppStorage(ReaderSettingsKey.systemStatusStyle) private var systemStatusStyle = ReaderSystemStatusStyle.compact.rawValue
    @AppStorage(ReaderSettingsKey.systemStatusPosition) private var systemStatusPosition = ReaderOverlayPosition.bottomLeading.rawValue
    @AppStorage(ReaderSettingsKey.systemStatusBottomInset) private var systemStatusBottomInset = 0.0
    @AppStorage(ReaderSettingsKey.usesProgressGlassBackground) private var usesProgressGlassBackground = false
    @AppStorage(ReaderSettingsKey.usesSystemStatusGlassBackground) private var usesSystemStatusGlassBackground = false
    @AppStorage(ReaderSettingsKey.backgroundTheme) private var backgroundThemeRaw = ReaderBackgroundTheme.black.rawValue
    @AppStorage(ReaderSettingsKey.reducesImageBrightnessInDarkMode) private var reducesImageBrightnessInDarkMode = false
    @AppStorage(ReaderSettingsKey.darkModeImageDimmingStrength) private var darkModeImageDimmingStrength = 0.22

    var body: some View {
        List {
            Section("预览") {
                ReaderSettingsPreview(
                    style: ReaderProgressStyle(rawValue: progressStyle) ?? .circular,
                    position: ReaderProgressPosition(rawValue: progressPosition) ?? .trailing,
                    showsPageLabel: showsPageLabel,
                    backgroundOpacity: progressBackgroundOpacity,
                    progressBottomInset: progressBottomInset,
                    imageSpacing: imageSpacing,
                    firstImageTopPadding: firstImageTopPadding,
                    lastImageBottomPadding: lastImageBottomPadding,
                    showsSystemStatus: showsSystemStatus,
                    systemStatusStyle: ReaderSystemStatusStyle(rawValue: systemStatusStyle) ?? .compact,
                    systemStatusPosition: ReaderOverlayPosition(rawValue: systemStatusPosition) ?? .bottomLeading,
                    systemStatusBottomInset: systemStatusBottomInset,
                    usesProgressGlassBackground: supportsLiquidGlassBackground && usesProgressGlassBackground,
                    usesSystemStatusGlassBackground: supportsLiquidGlassBackground && usesSystemStatusGlassBackground,
                    backgroundTheme: ReaderBackgroundTheme(rawValue: backgroundThemeRaw) ?? .black,
                    reducesImageBrightnessInDarkMode: reducesImageBrightnessInDarkMode,
                    darkModeImageDimmingStrength: darkModeImageDimmingStrength
                )
                .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16))
            }

            ReaderReadingAndComfortSections()
            ReaderInteractionAndOverlaySections()
            ReaderPreloadAndAutoPagingSections()
        }
        .picaxInsetGroupedListStyle()
        .navigationTitle("阅读器")
        .picaxHidesTabBar()
    }

    private var supportsLiquidGlassBackground: Bool {
        if #available(iOS 26, macOS 26, visionOS 26, *) {
            return true
        } else {
            return false
        }
    }
}
