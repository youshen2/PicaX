#if os(macOS)
import AppKit
import SwiftUI

struct MacOSReaderScrollViewResolver: NSViewRepresentable {
    let bridge: ReaderContinuousScrollBridge?
    let onMetricsChange: ((ReaderScrollMetrics) -> Void)?
    let offsetAxis: Axis?
    let onOffsetChange: ((_ oldValue: CGFloat, _ newValue: CGFloat) -> Void)?

    func makeNSView(context: Context) -> MacOSReaderScrollViewResolverView {
        let view = MacOSReaderScrollViewResolverView()
        view.update(
            bridge: bridge,
            onMetricsChange: onMetricsChange,
            offsetAxis: offsetAxis,
            onOffsetChange: onOffsetChange
        )
        return view
    }

    func updateNSView(_ nsView: MacOSReaderScrollViewResolverView, context: Context) {
        nsView.update(
            bridge: bridge,
            onMetricsChange: onMetricsChange,
            offsetAxis: offsetAxis,
            onOffsetChange: onOffsetChange
        )
    }

    static func dismantleNSView(_ nsView: MacOSReaderScrollViewResolverView, coordinator: ()) {
        nsView.update(bridge: nil, onMetricsChange: nil, offsetAxis: nil, onOffsetChange: nil)
    }
}

final class MacOSReaderScrollViewResolverView: NSView {
    private weak var bridge: ReaderContinuousScrollBridge?
    private weak var observedScrollView: NSScrollView?
    private nonisolated(unsafe) var observerTokens: [NSObjectProtocol] = []
    private var onMetricsChange: ((ReaderScrollMetrics) -> Void)?
    private var offsetAxis: Axis?
    private var onOffsetChange: ((_ oldValue: CGFloat, _ newValue: CGFloat) -> Void)?
    private var lastMetrics: ReaderScrollMetrics?
    private var lastOffset: CGFloat?
    private var isLiveScrolling = false

    func update(
        bridge: ReaderContinuousScrollBridge?,
        onMetricsChange: ((ReaderScrollMetrics) -> Void)?,
        offsetAxis: Axis?,
        onOffsetChange: ((_ oldValue: CGFloat, _ newValue: CGFloat) -> Void)?
    ) {
        self.bridge = bridge
        self.onMetricsChange = onMetricsChange
        self.offsetAxis = offsetAxis
        self.onOffsetChange = onOffsetChange
        resolveScrollView()
    }

    override func viewDidMoveToSuperview() {
        super.viewDidMoveToSuperview()
        resolveScrollView()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        resolveScrollView()
    }

    private func resolveScrollView() {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.attach(to: self.nearestScrollView())
        }
    }

    private func attach(to scrollView: NSScrollView?) {
        if observedScrollView === scrollView {
            reportScrollState()
            return
        }

        removeObservers()
        observedScrollView = scrollView
        lastMetrics = nil
        lastOffset = nil
        isLiveScrolling = false
        bridge?.attach(scrollView: scrollView)

        guard let scrollView else { return }
        let clipView = scrollView.contentView
        clipView.postsBoundsChangedNotifications = true
        scrollView.documentView?.postsFrameChangedNotifications = true

        let center = NotificationCenter.default
        observerTokens.append(
            center.addObserver(
                forName: NSView.boundsDidChangeNotification,
                object: clipView,
                queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.reportScrollState()
                }
            }
        )
        observerTokens.append(
            center.addObserver(
                forName: NSScrollView.willStartLiveScrollNotification,
                object: scrollView,
                queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.isLiveScrolling = true
                    self?.bridge?.setUserInteracting(true)
                    self?.reportScrollState()
                }
            }
        )
        observerTokens.append(
            center.addObserver(
                forName: NSScrollView.didEndLiveScrollNotification,
                object: scrollView,
                queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.isLiveScrolling = false
                    self?.bridge?.setUserInteracting(false)
                    self?.reportScrollState()
                }
            }
        )
        if let documentView = scrollView.documentView {
            observerTokens.append(
                center.addObserver(
                    forName: NSView.frameDidChangeNotification,
                    object: documentView,
                    queue: .main
                ) { [weak self] _ in
                    MainActor.assumeIsolated {
                        self?.bridge?.applyPendingScrollAdjustmentIfNeeded()
                        self?.reportScrollState()
                    }
                }
            )
        }
        reportScrollState()
    }

    private func reportScrollState() {
        guard let scrollView = observedScrollView else { return }
        let clipBounds = scrollView.contentView.bounds
        let docSize = scrollView.documentView?.bounds.size ?? clipBounds.size
        let isFlipped = scrollView.documentView?.isFlipped ?? true
        let offsetY: CGFloat
        if isFlipped {
            offsetY = max(clipBounds.origin.y, 0)
        } else {
            offsetY = max(docSize.height - clipBounds.height - clipBounds.origin.y, 0)
        }

        let metrics = ReaderScrollMetrics(
            offsetY: offsetY,
            contentHeight: docSize.height,
            visibleHeight: clipBounds.height,
            isUserInteracting: isLiveScrolling
        )
        if metrics != lastMetrics {
            lastMetrics = metrics
            onMetricsChange?(metrics)
        }

        guard let offsetAxis, let onOffsetChange else { return }
        let offset = offsetAxis == .horizontal ? clipBounds.origin.x : offsetY
        if let lastOffset, abs(lastOffset - offset) > 0.25 {
            onOffsetChange(lastOffset, offset)
        }
        lastOffset = offset
    }

    private func removeObservers() {
        let center = NotificationCenter.default
        for token in observerTokens {
            center.removeObserver(token)
        }
        observerTokens.removeAll()
    }

    private func nearestScrollView() -> NSScrollView? {
        var view = superview
        while let current = view {
            if let scrollView = current as? NSScrollView {
                return scrollView
            }
            view = current.superview
        }
        return nil
    }

    deinit {
        let center = NotificationCenter.default
        for token in observerTokens {
            center.removeObserver(token)
        }
    }
}
#endif
