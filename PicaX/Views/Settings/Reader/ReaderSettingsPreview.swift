import SwiftUI

struct ReaderSettingsPreview: View {
    let style: ReaderProgressStyle
    let position: ReaderProgressPosition
    let showsPageLabel: Bool
    let backgroundOpacity: Double
    let progressBottomInset: Double
    let imageSpacing: Double
    let firstImageTopPadding: Double
    let lastImageBottomPadding: Double
    let showsSystemStatus: Bool
    let systemStatusStyle: ReaderSystemStatusStyle
    let systemStatusPosition: ReaderOverlayPosition
    let systemStatusBottomInset: Double
    let usesProgressGlassBackground: Bool
    let usesSystemStatusGlassBackground: Bool
    let backgroundTheme: ReaderBackgroundTheme
    let reducesImageBrightnessInDarkMode: Bool
    let darkModeImageDimmingStrength: Double

    var body: some View {
        ZStack(alignment: position.alignment) {
            VStack(spacing: CGFloat(imageSpacing)) {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(.white.opacity(0.18))
                    .frame(height: 118)
                    .padding(.top, CGFloat(firstImageTopPadding * 0.22))
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(.white.opacity(0.12))
                    .frame(height: 86)
                    .padding(.bottom, CGFloat(lastImageBottomPadding * 0.22))
            }
            .overlay {
                if reducesImageBrightnessInDarkMode {
                    Color.black.opacity(min(max(darkModeImageDimmingStrength, 0), 0.6))
                        .allowsHitTesting(false)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity)
            .frame(height: 230)
            .clipped()

            HStack {
                Circle()
                    .fill(.white.opacity(0.24))
                    .frame(width: 22, height: 22)
                Spacer()
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(.white.opacity(0.16))
                    .frame(width: 86, height: 14)
                Spacer()
                HStack(spacing: 5) {
                    Circle()
                        .fill(.white.opacity(0.24))
                        .frame(width: 22, height: 22)
                    Circle()
                        .fill(.white.opacity(0.24))
                        .frame(width: 22, height: 22)
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .frame(maxHeight: .infinity, alignment: .top)

            ReaderProgressOverlay(
                title: "E1/3 · P12/28",
                progress: 0.42,
                style: style,
                showsPageLabel: showsPageLabel,
                backgroundOpacity: backgroundOpacity,
                usesGlassBackground: usesProgressGlassBackground
            )
            .padding(.horizontal, 16)
            .padding(.bottom, progressBottomPadding)

            if showsSystemStatus {
                ReaderSystemStatusOverlay(
                    style: systemStatusStyle,
                    backgroundOpacity: backgroundOpacity,
                    usesGlassBackground: usesSystemStatusGlassBackground
                )
                .padding(systemStatusInsets)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: systemStatusPosition.alignment)
                .allowsHitTesting(false)
            }
        }
        .frame(height: 230)
        .background(backgroundTheme.color)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var scaledProgressBottomInset: CGFloat {
        CGFloat(progressBottomInset) * 0.5
    }

    private var scaledSystemStatusBottomInset: CGFloat {
        CGFloat(systemStatusBottomInset) * 0.5
    }

    private var progressBottomPadding: CGFloat {
        let baseInset = max(scaledProgressBottomInset, 8)
        guard showsSystemStatus else { return baseInset }
        switch (position, systemStatusPosition) {
        case (.leading, .bottomLeading), (.trailing, .bottomTrailing):
            return max(baseInset, scaledSystemStatusBottomInset + systemStatusStyle.bottomClearance)
        default:
            return baseInset
        }
    }

    private var systemStatusInsets: EdgeInsets {
        var insets = systemStatusPosition.edgeInsets
        switch systemStatusPosition {
        case .topLeading, .topTrailing:
            insets.top = 48
        case .bottomLeading, .bottomTrailing:
            insets.bottom = max(scaledSystemStatusBottomInset, 8)
        }
        return insets
    }
}
