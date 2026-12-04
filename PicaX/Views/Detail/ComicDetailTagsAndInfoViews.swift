import SwiftUI

struct ComicInfoLine: View {
    let title: String
    let value: String
    var monospaced = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(width: 42, alignment: .leading)
            Text(value)
                .font(monospaced ? .footnote.monospaced() : .subheadline)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct ComicUploaderInfoRow: View {
    let uploader: ComicUploaderInfo
    let accentColor: Color
    let onSelect: (ComicTagReference) -> Void

    var body: some View {
        Button {
            if let tag = uploader.tag {
                onSelect(tag)
            }
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    CachedRemoteImageView(url: uploader.avatarURL, accentColor: accentColor, contentMode: .fill, maxPixelSize: 128)
                        .frame(width: 48, height: 48)
                        .clipShape(Circle())
                    if let frameURL = uploader.frameURL {
                        CachedRemoteImageView(url: frameURL, accentColor: accentColor, contentMode: .fit, maxPixelSize: 160)
                            .frame(width: 62, height: 62)
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(uploader.displayName)
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text(uploader.levelText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if let slogan = uploader.slogan, !slogan.isEmpty {
                        Text(slogan)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                }

                Spacer(minLength: 0)

                if uploader.tag != nil {
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(uploader.tag == nil)
    }
}

struct FlowTagLinks: View {
    @EnvironmentObject private var blockingKeywords: BlockingKeywordService
    let tags: [ComicTagReference]
    let color: Color
    let onSelect: (ComicTagReference) -> Void
    @State private var blockingFeedback: BlockingKeywordFeedback?
    @State private var selectedBlockingTag: ComicTagReference?

    var body: some View {
        Group {
            if tags.isEmpty {
                Text("无标签")
                    .foregroundStyle(.secondary)
            } else {
                tagCollection
            }
        }
        .confirmationDialog("标签操作", isPresented: blockingDialogBinding, titleVisibility: .visible) {
            if let selectedBlockingTag {
                Button("添加屏蔽词") {
                    let feedback = blockingKeywords.add(tag: selectedBlockingTag)
                    if feedback.isSuccess {
                        AppHaptics.success()
                    }
                    blockingFeedback = feedback
                    self.selectedBlockingTag = nil
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text(selectedBlockingTag?.displayTitle ?? "")
        }
        .alert(
            blockingFeedback?.title ?? "",
            isPresented: feedbackAlertBinding,
            presenting: blockingFeedback
        ) { _ in
            Button("好", role: .cancel) {}
        } message: { feedback in
            Text(feedback.message)
        }
    }

    @ViewBuilder
    private var tagCollection: some View {
        if #available(iOS 16.0, macOS 13.0, *) {
            TagFlowLayout(horizontalSpacing: 8, verticalSpacing: 8) {
                ForEach(tags) { tag in
                    FlowTagLinkButton(tag: tag, color: color, expandsToFill: false) {
                        onSelect(tag)
                    } onBlock: {
                        AppHaptics.mediumImpact()
                        selectedBlockingTag = tag
                    }
                }
            }
        } else {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 8)], alignment: .leading, spacing: 8) {
                ForEach(tags) { tag in
                    FlowTagLinkButton(tag: tag, color: color, expandsToFill: true) {
                        onSelect(tag)
                    } onBlock: {
                        AppHaptics.mediumImpact()
                        selectedBlockingTag = tag
                    }
                }
            }
        }
    }

    private var blockingDialogBinding: Binding<Bool> {
        Binding {
            selectedBlockingTag != nil
        } set: { isPresented in
            if !isPresented {
                selectedBlockingTag = nil
            }
        }
    }

    private var feedbackAlertBinding: Binding<Bool> {
        Binding {
            blockingFeedback != nil
        } set: { isPresented in
            if !isPresented {
                blockingFeedback = nil
            }
        }
    }
}

@available(iOS 16.0, macOS 13.0, *)
private struct TagFlowLayout: Layout {
    var horizontalSpacing: CGFloat = 8
    var verticalSpacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        var rowHeight: CGFloat = 0
        var maxRowWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(ProposedViewSize(width: maxWidth.isFinite ? maxWidth : nil, height: nil))
            if currentX > 0 && currentX + size.width > maxWidth {
                currentY += rowHeight + verticalSpacing
                currentX = 0
                rowHeight = 0
            }
            maxRowWidth = max(maxRowWidth, currentX + size.width)
            currentX += size.width + horizontalSpacing
            rowHeight = max(rowHeight, size.height)
        }

        return CGSize(
            width: maxWidth.isFinite ? maxWidth : maxRowWidth,
            height: currentY + rowHeight
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var currentX = bounds.minX
        var currentY = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
            let clampedWidth = min(size.width, bounds.width)
            if currentX > bounds.minX && currentX + clampedWidth > bounds.maxX + 0.5 {
                currentY += rowHeight + verticalSpacing
                currentX = bounds.minX
                rowHeight = 0
            }
            subview.place(
                at: CGPoint(x: currentX, y: currentY),
                proposal: ProposedViewSize(width: clampedWidth, height: size.height)
            )
            currentX += clampedWidth + horizontalSpacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

private struct FlowTagLinkButton: View {
    let tag: ComicTagReference
    let color: Color
    let expandsToFill: Bool
    let onSelect: () -> Void
    let onBlock: () -> Void

    var body: some View {
        ComicTagContentLabel(
            tag.title,
            color: color,
            font: .caption.weight(.medium),
            imageSize: 18
        )
        .frame(maxWidth: expandsToFill ? .infinity : nil)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(color.opacity(0.12), in: Capsule())
        .contentShape(Capsule())
        .gesture(
            ExclusiveGesture(LongPressGesture(minimumDuration: 0.45), TapGesture())
                .onEnded { value in
                    switch value {
                    case .first:
                        onBlock()
                    case .second:
                        onSelect()
                    }
                }
        )
        .accessibilityLabel(tag.displayTitle)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction {
            onSelect()
        }
        .accessibilityAction(named: "添加屏蔽词") {
            onBlock()
        }
    }
}
