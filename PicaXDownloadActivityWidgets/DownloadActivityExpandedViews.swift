import SwiftUI

struct DownloadActivityExpandedLeadingView: View {
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    let state: PicaXDownloadActivityAttributes.ContentState

    private var tint: Color {
        DownloadActivityTheme.tintColor(for: state, isLuminanceReduced: isLuminanceReduced)
    }

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: DownloadActivityTheme.symbolName(for: state.phase))
                .font(.headline)
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(tint)

            Text(state.statusBadgeTitle)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxHeight: .infinity, alignment: .center)
    }
}

struct DownloadActivityExpandedTrailingView: View {
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    let state: PicaXDownloadActivityAttributes.ContentState

    private var tint: Color {
        DownloadActivityTheme.tintColor(for: state, isLuminanceReduced: isLuminanceReduced)
    }

    var body: some View {
        Text(state.progressText)
            .font(.title3.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(tint)
            .lineLimit(1)
            .picaxActivityNumericTransition(value: state.clippedProgress)
            .frame(maxHeight: .infinity, alignment: .center)
    }
}

struct DownloadActivityExpandedBottomView: View {
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    let state: PicaXDownloadActivityAttributes.ContentState

    private var tint: Color {
        DownloadActivityTheme.tintColor(for: state, isLuminanceReduced: isLuminanceReduced)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                Text(state.displayTitle)
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(state.displayDetail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .layoutPriority(1)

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

            ProgressView(value: state.clippedProgress)
                .progressViewStyle(.linear)
                .tint(tint)
        }
        .padding(.top, 2)
    }
}
