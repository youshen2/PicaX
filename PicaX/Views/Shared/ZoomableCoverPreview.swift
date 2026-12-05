import SwiftUI

struct ZoomableCoverPreview: View {
    @Environment(\.dismiss) private var dismiss
    let url: URL?
    let accentColor: Color
    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero
    @State private var dismissDragY: CGFloat = 0

    var body: some View {
        PicaxNavigationContainer {
            ZStack {
                Color.black
                    .opacity(max(1 - abs(dismissDragY) / 360, 0.35))
                    .ignoresSafeArea()
                CachedRemoteImageView(url: url, accentColor: accentColor, contentMode: .fit)
                    .scaleEffect(scale)
                    .offset(
                        x: offset.width,
                        y: offset.height + (scale == 1 ? dismissDragY : 0)
                    )
                    .gesture(zoomGesture.simultaneously(with: dragGesture))
                    .onTapGesture(count: 2) {
                        toggleDoubleTapZoom()
                    }
                    .padding()
            }
            .picaxSensitiveImageContent(url != nil)
            .toolbar {
                ToolbarItemGroup(placement: .picaxTopBarTrailing) {
                    #if os(macOS)
                    Button {
                        adjustZoom(by: 0.8)
                    } label: {
                        Image(systemName: "minus.magnifyingglass")
                    }
                    .keyboardShortcut("-", modifiers: .command)
                    .help("缩小 (⌘-)")

                    Button {
                        resetZoom(animated: true)
                    } label: {
                        Image(systemName: "1.magnifyingglass")
                    }
                    .keyboardShortcut("0", modifiers: .command)
                    .help("实际大小 (⌘0)")

                    Button {
                        adjustZoom(by: 1.25)
                    } label: {
                        Image(systemName: "plus.magnifyingglass")
                    }
                    .keyboardShortcut("+", modifiers: .command)
                    .help("放大 (⌘+)")
                    #endif

                    if let url, #available(iOS 16.0, macOS 13.0, *) {
                        ShareLink(item: url) {
                            Image(systemName: "square.and.arrow.up")
                        }
                        .foregroundStyle(.white)
                        .accessibilityLabel("分享封面链接")
                        .help("分享封面链接")
                    }

                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                    }
                    .foregroundStyle(.white)
                    .keyboardShortcut(.cancelAction)
                    .accessibilityLabel("关闭")
                    .help("关闭 (Esc)")
                }
            }
        }
        .picaxMacSheetFrame(width: 620, height: 680)
    }

    private var zoomGesture: some Gesture {
        MagnificationGesture()
            .onChanged { value in
                scale = min(max(lastScale * value, 1), 5)
            }
            .onEnded { _ in
                lastScale = scale
                if scale <= 1.02 {
                    resetZoom(animated: true)
                }
            }
    }

    private var dragGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                if scale > 1 {
                    offset = CGSize(
                        width: lastOffset.width + value.translation.width,
                        height: lastOffset.height + value.translation.height
                    )
                } else {
                    dismissDragY = value.translation.height
                }
            }
            .onEnded { value in
                if scale > 1 {
                    lastOffset = offset
                } else if value.translation.height > 110 || value.predictedEndTranslation.height > 200 {
                    dismiss()
                } else {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                        dismissDragY = 0
                    }
                }
            }
    }

    private func toggleDoubleTapZoom() {
        AppHaptics.lightImpact()
        if scale > 1.05 {
            resetZoom(animated: true)
        } else {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                scale = 2.5
                lastScale = 2.5
                offset = .zero
                lastOffset = .zero
            }
        }
    }

    private func adjustZoom(by multiplier: CGFloat) {
        let next = min(max(scale * multiplier, 1), 5)
        if next <= 1.03 {
            resetZoom(animated: true)
        } else {
            withAnimation(.spring(response: 0.24, dampingFraction: 0.86)) {
                scale = next
                lastScale = next
            }
        }
    }

    private func resetZoom(animated: Bool) {
        let updates = {
            scale = 1
            lastScale = 1
            offset = .zero
            lastOffset = .zero
            dismissDragY = 0
        }
        if animated {
            withAnimation(.spring(response: 0.26, dampingFraction: 0.86), updates)
        } else {
            updates()
        }
    }
}
