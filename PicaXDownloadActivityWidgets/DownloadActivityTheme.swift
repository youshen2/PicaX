import SwiftUI

enum DownloadActivityTheme {
    static func tintColor(
        for state: PicaXDownloadActivityAttributes.ContentState,
        isLuminanceReduced: Bool = false
    ) -> Color {
        let baseColor: Color = switch state.phase {
        case .completed:
            .green
        case .preparing, .downloading, .queued:
            color(for: state.accentTone)
        }
        return isLuminanceReduced ? baseColor.opacity(0.75) : baseColor
    }

    static func keylineTint(for state: PicaXDownloadActivityAttributes.ContentState) -> Color {
        tintColor(for: state).opacity(0.6)
    }

    static func symbolName(for phase: PicaXDownloadActivityAttributes.Phase) -> String {
        switch phase {
        case .preparing:
            "ellipsis.circle.fill"
        case .downloading:
            "arrow.down.circle.fill"
        case .queued:
            "clock.fill"
        case .completed:
            "checkmark.circle.fill"
        }
    }

    private static func color(for tone: PicaXDownloadActivityAttributes.AccentTone) -> Color {
        switch tone {
        case .system:
            .blue
        case .pink:
            .pink
        case .orange:
            .orange
        case .red:
            .red
        case .purple:
            .purple
        case .blue:
            .blue
        case .indigo:
            .indigo
        case .teal:
            .teal
        }
    }
}

extension View {
    @ViewBuilder
    func picaxActivityNumericTransition(value: Double) -> some View {
        if #available(iOS 17.0, *) {
            contentTransition(.numericText(value: value))
        } else {
            contentTransition(.numericText())
        }
    }
}
