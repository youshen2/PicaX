import SwiftUI
import WidgetKit

struct DownloadActivityLockScreenView: View {
    let state: PicaXDownloadActivityAttributes.ContentState

    var body: some View {
        if #available(iOS 18.0, *) {
            DownloadActivityAdaptiveLockScreenView(state: state)
        } else {
            DownloadActivityMediumLockScreenView(state: state)
        }
    }
}

@available(iOS 18.0, *)
private struct DownloadActivityAdaptiveLockScreenView: View {
    @Environment(\.activityFamily) private var activityFamily

    let state: PicaXDownloadActivityAttributes.ContentState

    var body: some View {
        switch activityFamily {
        case .small:
            DownloadActivitySmallLockScreenView(state: state)
        case .medium:
            DownloadActivityMediumLockScreenView(state: state)
        @unknown default:
            DownloadActivityMediumLockScreenView(state: state)
        }
    }
}

private struct DownloadActivityMediumLockScreenView: View {
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    let state: PicaXDownloadActivityAttributes.ContentState

    private var tint: Color {
        DownloadActivityTheme.tintColor(for: state, isLuminanceReduced: isLuminanceReduced)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 10) {
                Image(systemName: DownloadActivityTheme.symbolName(for: state.phase))
                    .font(.title2)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(tint)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(state.displayTitle)
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    Text(state.displayDetail)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                Text(state.progressText)
                    .font(.title3.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(tint)
                    .lineLimit(1)
                    .picaxActivityNumericTransition(value: state.clippedProgress)
            }

            VStack(alignment: .leading, spacing: 6) {
                ProgressView(value: state.clippedProgress)
                    .progressViewStyle(.linear)
                    .tint(tint)

                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(state.statusBadgeTitle)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    if !state.secondaryMetadataText.isEmpty {
                        Spacer(minLength: 4)
                        Text(state.secondaryMetadataText)
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                }
            }
        }
        .padding(14)
    }
}

private struct DownloadActivitySmallLockScreenView: View {
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    let state: PicaXDownloadActivityAttributes.ContentState

    private var tint: Color {
        DownloadActivityTheme.tintColor(for: state, isLuminanceReduced: isLuminanceReduced)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: DownloadActivityTheme.symbolName(for: state.phase))
                    .font(.caption.weight(.semibold))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(tint)
                    .accessibilityHidden(true)

                Text(state.displayTitle)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Spacer(minLength: 4)

                Text(state.progressText)
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(tint)
                    .lineLimit(1)
                    .picaxActivityNumericTransition(value: state.clippedProgress)
            }

            ProgressView(value: state.clippedProgress)
                .progressViewStyle(.linear)
                .tint(tint)

            Text(state.displayDetail)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }
}
