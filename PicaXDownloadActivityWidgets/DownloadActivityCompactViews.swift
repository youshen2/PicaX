import SwiftUI

struct DownloadActivityCompactLeadingView: View {
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    let state: PicaXDownloadActivityAttributes.ContentState

    private var tint: Color {
        DownloadActivityTheme.tintColor(for: state, isLuminanceReduced: isLuminanceReduced)
    }

    var body: some View {
        Image(systemName: DownloadActivityTheme.symbolName(for: state.phase))
            .font(.body.weight(.semibold))
            .imageScale(.medium)
            .symbolRenderingMode(.hierarchical)
            .foregroundStyle(tint)
            .accessibilityLabel(state.statusBadgeTitle)
    }
}

struct DownloadActivityCompactTrailingView: View {
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    let state: PicaXDownloadActivityAttributes.ContentState

    private var tint: Color {
        DownloadActivityTheme.tintColor(for: state, isLuminanceReduced: isLuminanceReduced)
    }

    var body: some View {
        Text(state.compactTrailingText)
            .font(.footnote.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(tint)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .picaxActivityNumericTransition(value: state.clippedProgress)
            .accessibilityLabel("\(state.statusBadgeTitle) \(state.progressText)")
    }
}

struct DownloadActivityMinimalView: View {
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    let state: PicaXDownloadActivityAttributes.ContentState

    private var tint: Color {
        DownloadActivityTheme.tintColor(for: state, isLuminanceReduced: isLuminanceReduced)
    }

    var body: some View {
        Image(systemName: DownloadActivityTheme.symbolName(for: state.phase))
            .font(.body.weight(.semibold))
            .imageScale(.medium)
            .symbolRenderingMode(.hierarchical)
            .foregroundStyle(tint)
            .accessibilityLabel("\(state.statusBadgeTitle) \(state.progressText)")
    }
}
