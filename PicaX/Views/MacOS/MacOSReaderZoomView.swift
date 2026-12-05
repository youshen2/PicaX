#if os(macOS)
import AppKit
import SwiftUI

struct MacOSReaderZoomView: View {
    @AppStorage(MacOSSettingsKey.scrollWheelZoomEnabled) private var scrollWheelZoomEnabled = true

    let image: PicaXPlatformImage
    let imageID: String
    var horizontalAlignment: ReaderImageHorizontalAlignment = .center
    var backgroundColor: Color = .black
    let configuration: ReaderZoomConfiguration
    let dimsImage: Bool

    @State private var scale: CGFloat = 1
    @State private var committedScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var committedOffset: CGSize = .zero
    @State private var isHovering = false

    private var maxScale: CGFloat {
        max(4.0, configuration.normalizedDoubleTapScale, configuration.normalizedLongPressScale)
    }

    var body: some View {
        GeometryReader { geometry in
            let viewport = geometry.size
            Image(picaxImage: image)
                .resizable()
                .scaledToFit()
                .readerImageBrightnessReduction(dimsImage)
                .scaleEffect(scale)
                .offset(offset)
                .frame(
                    width: viewport.width,
                    height: viewport.height,
                    alignment: horizontalAlignment.swiftUIAlignment
                )
                .clipped()
                .contentShape(Rectangle())
                .background(backgroundColor)
                .gesture(magnificationGesture(viewport: viewport))
                .simultaneousGesture(panGesture(viewport: viewport))
                .simultaneousGesture(doubleClickGesture(viewport: viewport))
                .onHover { hovering in
                    isHovering = hovering
                }
                .background {
                    if scrollWheelZoomEnabled && configuration.isZoomEnabled {
                        MacOSScrollWheelZoomMonitor(
                            isActive: isHovering,
                            onZoomDelta: { delta in
                                let factor = delta > 0 ? 1.12 : 0.89
                                applyScale(scale * factor, viewport: viewport, animated: false)
                            }
                        )
                    }
                }
                .onReceive(NotificationCenter.default.publisher(for: .picaxMacOSReaderZoomIn)) { _ in
                    applyScale(scale * 1.25, viewport: viewport, animated: true)
                }
                .onReceive(NotificationCenter.default.publisher(for: .picaxMacOSReaderZoomOut)) { _ in
                    applyScale(scale / 1.25, viewport: viewport, animated: true)
                }
                .onReceive(NotificationCenter.default.publisher(for: .picaxMacOSReaderResetZoom)) { _ in
                    resetZoom(animated: true)
                }
                .onChange(of: imageID) { _ in
                    resetZoom(animated: false)
                }
                .onChange(of: viewport) { newViewport in
                    let clamped = clampedOffset(offset, scale: scale, viewport: newViewport)
                    offset = clamped
                    committedOffset = clamped
                }
        }
        .background(backgroundColor)
    }

    private func magnificationGesture(viewport: CGSize) -> some Gesture {
        MagnificationGesture()
            .onChanged { value in
                guard configuration.pinchEnabled else { return }
                let nextScale = min(max(committedScale * value, 1), maxScale)
                scale = nextScale
                offset = clampedOffset(committedOffset, scale: nextScale, viewport: viewport)
                ReaderZoomTapSuppressor.suppressTap(for: 0.35)
            }
            .onEnded { _ in
                guard configuration.pinchEnabled else { return }
                if scale <= 1.03 {
                    resetZoom(animated: true)
                } else {
                    committedScale = scale
                    committedOffset = clampedOffset(offset, scale: scale, viewport: viewport)
                    offset = committedOffset
                }
            }
    }

    private func panGesture(viewport: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { value in
                guard scale > 1.02 else { return }
                let proposed = CGSize(
                    width: committedOffset.width + value.translation.width,
                    height: committedOffset.height + value.translation.height
                )
                offset = clampedOffset(proposed, scale: scale, viewport: viewport)
                ReaderZoomTapSuppressor.suppressTap(for: 0.25)
            }
            .onEnded { _ in
                guard scale > 1.02 else { return }
                committedOffset = clampedOffset(offset, scale: scale, viewport: viewport)
                offset = committedOffset
            }
    }

    private func doubleClickGesture(viewport: CGSize) -> some Gesture {
        TapGesture(count: 2)
            .onEnded {
                guard configuration.doubleTapEnabled else { return }
                ReaderZoomTapSuppressor.suppressTap(for: 0.45)
                if scale > 1.05 {
                    resetZoom(animated: true)
                } else {
                    applyScale(configuration.normalizedDoubleTapScale, viewport: viewport, animated: true)
                }
            }
    }

    private func applyScale(_ target: CGFloat, viewport: CGSize, animated: Bool) {
        let clampedScale = min(max(target, 1), maxScale)
        let updates = {
            if clampedScale <= 1.03 {
                scale = 1
                committedScale = 1
                offset = .zero
                committedOffset = .zero
            } else {
                scale = clampedScale
                committedScale = clampedScale
                let nextOffset = clampedOffset(offset, scale: clampedScale, viewport: viewport)
                offset = nextOffset
                committedOffset = nextOffset
            }
        }
        if animated {
            withAnimation(.spring(response: 0.24, dampingFraction: 0.86), updates)
        } else {
            updates()
        }
    }

    private func resetZoom(animated: Bool) {
        let updates = {
            scale = 1
            committedScale = 1
            offset = .zero
            committedOffset = .zero
        }
        if animated {
            withAnimation(.spring(response: 0.24, dampingFraction: 0.86), updates)
        } else {
            updates()
        }
    }

    private func clampedOffset(_ proposed: CGSize, scale: CGFloat, viewport: CGSize) -> CGSize {
        guard scale > 1.01, viewport.width > 0, viewport.height > 0 else {
            return .zero
        }
        let maxX = max((viewport.width * (scale - 1)) * 0.5, 0)
        let maxY = max((viewport.height * (scale - 1)) * 0.5, 0)
        return CGSize(
            width: min(max(proposed.width, -maxX), maxX),
            height: min(max(proposed.height, -maxY), maxY)
        )
    }
}

private struct MacOSScrollWheelZoomMonitor: NSViewRepresentable {
    let isActive: Bool
    let onZoomDelta: (CGFloat) -> Void

    func makeNSView(context: Context) -> MonitorView {
        let view = MonitorView()
        view.update(isActive: isActive, onZoomDelta: onZoomDelta)
        return view
    }

    func updateNSView(_ nsView: MonitorView, context: Context) {
        nsView.update(isActive: isActive, onZoomDelta: onZoomDelta)
    }

    static func dismantleNSView(_ nsView: MonitorView, coordinator: ()) {
        nsView.tearDown()
    }

    final class MonitorView: NSView {
        private var isActive = false
        private var onZoomDelta: ((CGFloat) -> Void)?
        private nonisolated(unsafe) var eventMonitor: Any?

        override func viewWillMove(toWindow newWindow: NSWindow?) {
            super.viewWillMove(toWindow: newWindow)
            if newWindow == nil {
                tearDown()
            }
        }

        func update(isActive: Bool, onZoomDelta: @escaping (CGFloat) -> Void) {
            self.isActive = isActive
            self.onZoomDelta = onZoomDelta
            installMonitorIfNeeded()
        }

        func tearDown() {
            if let eventMonitor {
                NSEvent.removeMonitor(eventMonitor)
                self.eventMonitor = nil
            }
            onZoomDelta = nil
        }

        private func installMonitorIfNeeded() {
            guard eventMonitor == nil else { return }
            eventMonitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
                guard let self,
                      self.isActive,
                      event.modifierFlags.contains(.option),
                      abs(event.scrollingDeltaY) > 0.1 else {
                    return event
                }
                let delta = event.scrollingDeltaY
                DispatchQueue.main.async { [weak self] in
                    self?.onZoomDelta?(delta)
                }
                return nil
            }
        }

        deinit {
            if let eventMonitor {
                NSEvent.removeMonitor(eventMonitor)
            }
        }
    }
}
#endif
