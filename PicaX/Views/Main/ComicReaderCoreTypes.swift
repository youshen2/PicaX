import Foundation
import SwiftUI
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

struct ReaderScrollTargetLayoutModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 17.0, *) {
            content.scrollTargetLayout()
        } else {
            content
        }
    }
}

struct ReaderPagingScrollModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 17.0, *) {
            content.scrollTargetBehavior(.paging)
        } else {
            #if os(iOS)
            content.background(ReaderLegacyPagingScrollViewEnabler())
            #else
            content
            #endif
        }
    }
}

#if os(iOS)
private struct ReaderLegacyPagingScrollViewEnabler: UIViewRepresentable {
    func makeUIView(context: Context) -> EnablerView {
        EnablerView()
    }

    func updateUIView(_ uiView: EnablerView, context: Context) {
        uiView.enablePagingIfNeeded()
    }

    final class EnablerView: UIView {
        override func didMoveToWindow() {
            super.didMoveToWindow()
            enablePagingIfNeeded()
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            enablePagingIfNeeded()
        }

        func enablePagingIfNeeded() {
            var ancestor: UIView? = superview
            while let current = ancestor {
                if let scrollView = current as? UIScrollView {
                    if !scrollView.isPagingEnabled {
                        scrollView.isPagingEnabled = true
                    }
                    return
                }
                if let childScrollView = current.subviews.compactMap({ $0 as? UIScrollView }).first {
                    if !childScrollView.isPagingEnabled {
                        childScrollView.isPagingEnabled = true
                    }
                    return
                }
                ancestor = current.superview
            }
        }
    }
}
#endif

enum ReaderPageTurnDirection {
    case previous
    case next

    var inverted: ReaderPageTurnDirection {
        switch self {
        case .previous:
            .next
        case .next:
            .previous
        }
    }
}

struct ReaderScrollMetrics: Equatable {
    let offsetY: CGFloat
    let contentHeight: CGFloat
    let visibleHeight: CGFloat
    let isUserInteracting: Bool

    init(offsetY: CGFloat, contentHeight: CGFloat, visibleHeight: CGFloat, isUserInteracting: Bool = false) {
        self.offsetY = max(offsetY, 0)
        self.contentHeight = max(contentHeight, 0)
        self.visibleHeight = max(visibleHeight, 0)
        self.isUserInteracting = isUserInteracting
    }
}

struct ReaderContinuousScrollSnapshot {
    let chapterIndex: Int
    let sourceScrollY: CGFloat
    let scrollY: CGFloat
}

struct ReaderVisiblePageFramesPreferenceKey: PreferenceKey {
    static var defaultValue: [Int: CGRect] = [:]

    static func reduce(value: inout [Int: CGRect], nextValue: () -> [Int: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { _, newValue in newValue })
    }
}

nonisolated struct ReaderWholeBookPageID: Hashable, Sendable {
    var bookID: String = ""
    let chapterIndex: Int
    let pageIndex: Int
}

struct ReaderWholeBookVisiblePageFramesPreferenceKey: PreferenceKey {
    static var defaultValue: [ReaderWholeBookPageID: CGRect] = [:]

    static func reduce(
        value: inout [ReaderWholeBookPageID: CGRect],
        nextValue: () -> [ReaderWholeBookPageID: CGRect]
    ) {
        value.merge(nextValue(), uniquingKeysWith: { _, newValue in newValue })
    }
}

@MainActor
final class ReaderContinuousScrollBridge {
    #if os(iOS)
    private weak var scrollView: UIScrollView?
    private var pendingScroll: (y: CGFloat, animated: Bool)?
    private var pendingAdjustmentY: CGFloat = 0
    private var pendingAdjustmentExpectedY: CGFloat?

    func attach(scrollView: UIScrollView?) {
        if self.scrollView !== scrollView {
            cancelPendingScrollAdjustment()
        }
        self.scrollView = scrollView
        guard scrollView != nil, let pendingScroll else { return }
        self.pendingScroll = nil
        _ = self.scroll(toY: pendingScroll.y, animated: pendingScroll.animated)
    }
    #elseif os(macOS)
    private weak var scrollView: NSScrollView?
    private var pendingScroll: (y: CGFloat, animated: Bool)?
    private var pendingAdjustmentY: CGFloat = 0
    private var pendingAdjustmentExpectedY: CGFloat?
    private var macOSUserInteracting = false

    func attach(scrollView: NSScrollView?) {
        if self.scrollView !== scrollView {
            cancelPendingScrollAdjustment()
        }
        self.scrollView = scrollView
        guard scrollView != nil, let pendingScroll else { return }
        self.pendingScroll = nil
        _ = self.scroll(toY: pendingScroll.y, animated: pendingScroll.animated)
    }

    func setUserInteracting(_ interacting: Bool) {
        macOSUserInteracting = interacting
    }
    #endif

    var isUserInteracting: Bool {
        #if os(iOS)
        guard let scrollView else { return false }
        return scrollView.isTracking || scrollView.isDragging || scrollView.isDecelerating
        #elseif os(macOS)
        return macOSUserInteracting
        #else
        return false
        #endif
    }

    var currentScrollY: CGFloat? {
        #if os(iOS)
        scrollView?.contentOffset.y
        #elseif os(macOS)
        guard let scrollView else { return nil }
        let clipBounds = scrollView.contentView.bounds
        let docHeight = scrollView.documentView?.bounds.height ?? clipBounds.height
        let isFlipped = scrollView.documentView?.isFlipped ?? true
        return isFlipped ? max(clipBounds.origin.y, 0) : max(docHeight - clipBounds.height - clipBounds.origin.y, 0)
        #else
        nil
        #endif
    }

    func scroll(toY y: CGFloat, animated: Bool) -> Bool {
        #if os(iOS)
        guard let scrollView else {
            pendingScroll = (y, animated)
            return false
        }
        let minY = -scrollView.adjustedContentInset.top
        let maxY = max(
            scrollView.contentSize.height - scrollView.bounds.height + scrollView.adjustedContentInset.bottom,
            minY
        )
        let targetY = min(max(y, minY), maxY)
        guard targetY.isFinite else { return false }

        scrollView.setContentOffset(
            CGPoint(x: scrollView.contentOffset.x, y: targetY),
            animated: animated
        )
        return true
        #elseif os(macOS)
        guard let scrollView else {
            pendingScroll = (y, animated)
            return false
        }
        let clipView = scrollView.contentView
        let docHeight = scrollView.documentView?.bounds.height ?? clipView.bounds.height
        let maxY = max(docHeight - clipView.bounds.height, 0)
        let clampedY = min(max(y, 0), maxY)
        guard clampedY.isFinite else { return false }

        let isFlipped = scrollView.documentView?.isFlipped ?? true
        let originY = isFlipped ? clampedY : max(docHeight - clipView.bounds.height - clampedY, 0)
        let targetPoint = NSPoint(x: clipView.bounds.origin.x, y: originY)
        if animated {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.2
                clipView.animator().setBoundsOrigin(targetPoint)
            }
            scrollView.reflectScrolledClipView(clipView)
        } else {
            clipView.scroll(to: targetPoint)
            scrollView.reflectScrolledClipView(clipView)
        }
        return true
        #else
        return false
        #endif
    }

    func scheduleScrollAdjustment(by adjustmentY: CGFloat, expectedCurrentY: CGFloat) {
        #if os(iOS) || os(macOS)
        guard adjustmentY.isFinite,
              abs(adjustmentY) > 0.5,
              expectedCurrentY.isFinite else {
            return
        }
        guard scrollView != nil, !isUserInteracting else {
            cancelPendingScrollAdjustment()
            return
        }

        let expectedY = max(expectedCurrentY, 0)
        if let pendingAdjustmentExpectedY,
           abs(pendingAdjustmentExpectedY - expectedY) > 1 {
            cancelPendingScrollAdjustment()
        }
        if pendingAdjustmentExpectedY == nil {
            pendingAdjustmentExpectedY = expectedY
        }
        pendingAdjustmentY += adjustmentY
        #endif
    }

    func applyPendingScrollAdjustmentIfNeeded() {
        #if os(iOS) || os(macOS)
        guard scrollView != nil,
              abs(pendingAdjustmentY) > 0.5,
              let expectedY = pendingAdjustmentExpectedY else {
            return
        }
        guard !isUserInteracting else {
            cancelPendingScrollAdjustment()
            return
        }

        let currentY = max(currentScrollY ?? 0, 0)
        guard abs(currentY - expectedY) <= 1 else {
            cancelPendingScrollAdjustment()
            return
        }
        let adjustmentY = pendingAdjustmentY
        pendingAdjustmentY = 0
        pendingAdjustmentExpectedY = nil
        _ = scroll(toY: currentY + adjustmentY, animated: false)
        #endif
    }

    func cancelPendingScrollAdjustment() {
        #if os(iOS) || os(macOS)
        pendingAdjustmentY = 0
        pendingAdjustmentExpectedY = nil
        #endif
    }
}

@MainActor
final class ReaderContinuousScrollTracker {
    private static let verticalPadding: CGFloat = 10
    private static let defaultAspectRatio: Double = 1.42

    private(set) var scrollY: CGFloat = 0
    private(set) var contentHeight: CGFloat = 0
    private(set) var visibleHeight: CGFloat = 0
    private(set) var isUserInteracting = false
    private(set) var hasUserScrolled = false
    private(set) var lastUserScrollY: CGFloat?
    private(set) var isReady = false
    private var aspectRatios: [Int: Double] = [:]

    var hasContentMetrics: Bool {
        contentHeight > 0 && visibleHeight > 0
    }

    func reset() {
        scrollY = 0
        contentHeight = 0
        visibleHeight = 0
        isUserInteracting = false
        hasUserScrolled = false
        lastUserScrollY = nil
        isReady = false
        aspectRatios.removeAll(keepingCapacity: true)
    }

    func setReady() {
        isReady = true
    }

    func updateMetrics(_ metrics: ReaderScrollMetrics) {
        let movedWithoutUserInteraction = !metrics.isUserInteracting
            && abs(scrollY - metrics.offsetY) > 1
        scrollY = metrics.offsetY
        contentHeight = metrics.contentHeight
        visibleHeight = metrics.visibleHeight
        isUserInteracting = metrics.isUserInteracting
        if metrics.isUserInteracting {
            hasUserScrolled = true
            lastUserScrollY = metrics.offsetY
        } else if movedWithoutUserInteraction {
            lastUserScrollY = nil
        }
    }

    func wasLastUserScrollNearTop(maximumOffset: CGFloat) -> Bool {
        guard let lastUserScrollY, maximumOffset.isFinite else { return false }
        return lastUserScrollY <= max(maximumOffset, 0) + 1
    }

    func updateScrollY(_ value: CGFloat) {
        scrollY = max(value, 0)
    }

    @discardableResult
    func effectiveScrollY(fallback: CGFloat?) -> CGFloat {
        if let fallback {
            updateScrollY(fallback)
        }
        return scrollY
    }

    @discardableResult
    func updateAspectRatio(
        _ aspectRatio: Double,
        for index: Int,
        images: [ComicChapterImage],
        displayWidth: CGFloat,
        imageSpacing: CGFloat,
        firstImageTopPadding: CGFloat,
        lastImageBottomPadding: CGFloat
    ) -> CGFloat? {
        guard images.indices.contains(index),
              displayWidth.isFinite,
              displayWidth > 0,
              aspectRatio.isFinite,
              aspectRatio > 0 else {
            if index >= 0, aspectRatio.isFinite, aspectRatio > 0 {
                aspectRatios[index] = aspectRatio
            }
            return nil
        }

        let oldAspectRatio = self.aspectRatio(for: index, image: images[index])
        guard abs(oldAspectRatio - aspectRatio) > 0.001 else {
            aspectRatios[index] = aspectRatio
            return nil
        }

        let oldPageTop = pageTop(
            for: index,
            images: images,
            displayWidth: displayWidth,
            imageSpacing: imageSpacing,
            firstImageTopPadding: firstImageTopPadding,
            lastImageBottomPadding: lastImageBottomPadding
        )
        let oldPageHeight = pageHeight(
            for: index,
            imageCount: images.count,
            displayWidth: displayWidth,
            aspectRatio: oldAspectRatio,
            firstImageTopPadding: firstImageTopPadding,
            lastImageBottomPadding: lastImageBottomPadding
        )
        aspectRatios[index] = aspectRatio
        let newPageHeight = pageHeight(
            for: index,
            imageCount: images.count,
            displayWidth: displayWidth,
            aspectRatio: aspectRatio,
            firstImageTopPadding: firstImageTopPadding,
            lastImageBottomPadding: lastImageBottomPadding
        )

        guard isReady,
              oldPageTop.isFinite,
              oldPageHeight.isFinite,
              newPageHeight.isFinite else {
            return nil
        }

        let heightDelta = newPageHeight - oldPageHeight
        guard abs(heightDelta) > 0.5 else { return nil }

        let oldPageBottom = oldPageTop + oldPageHeight
        let adjustedY: CGFloat?
        if oldPageBottom <= scrollY + 1 {
            adjustedY = scrollY + heightDelta
        } else if oldPageTop < scrollY {
            let progressInsidePage = min(max((scrollY - oldPageTop) / max(oldPageHeight, 1), 0), 1)
            adjustedY = scrollY + heightDelta * progressInsidePage
        } else {
            adjustedY = nil
        }

        guard let adjustedY else { return nil }
        return max(adjustedY, 0)
    }

    func maxScrollY(fallbackViewportHeight: CGFloat) -> CGFloat {
        max(contentHeight - max(visibleHeight > 0 ? visibleHeight : fallbackViewportHeight, 1), 0)
    }

    private func aspectRatio(for index: Int, image: ComicChapterImage) -> Double {
        if let aspectRatio = aspectRatios[index] {
            return aspectRatio
        }
        if let cached = ReaderImageAspectRatioCache.shared.aspectRatio(for: image.urlString) {
            aspectRatios[index] = cached
            return cached
        }
        return Self.defaultAspectRatio
    }

    private func pageTop(
        for targetIndex: Int,
        images: [ComicChapterImage],
        displayWidth: CGFloat,
        imageSpacing: CGFloat,
        firstImageTopPadding: CGFloat,
        lastImageBottomPadding: CGFloat
    ) -> CGFloat {
        var pageTop = Self.verticalPadding
        for index in images.indices {
            if index == targetIndex {
                return pageTop
            }
            let pageHeight = pageHeight(
                for: index,
                imageCount: images.count,
                displayWidth: displayWidth,
                aspectRatio: aspectRatio(for: index, image: images[index]),
                firstImageTopPadding: firstImageTopPadding,
                lastImageBottomPadding: lastImageBottomPadding
            )
            pageTop += pageHeight
            if index != images.index(before: images.endIndex) {
                pageTop += max(imageSpacing, 0)
            }
        }
        return pageTop
    }

    private func pageHeight(
        for index: Int,
        imageCount: Int,
        displayWidth: CGFloat,
        aspectRatio: Double,
        firstImageTopPadding: CGFloat,
        lastImageBottomPadding: CGFloat
    ) -> CGFloat {
        let topPadding = index == 0 ? max(firstImageTopPadding, 0) : 0
        let bottomPadding = index == imageCount - 1 ? max(lastImageBottomPadding, 0) : 0
        let imageHeight = displayWidth * CGFloat(aspectRatio)
        return topPadding + max(imageHeight, 120) + bottomPadding
    }
}

extension View {
    @ViewBuilder
    func readerContinuousScrollBridge(
        _ bridge: ReaderContinuousScrollBridge,
        onMetricsChange: ((ReaderScrollMetrics) -> Void)? = nil
    ) -> some View {
        #if os(iOS)
        background {
            ReaderScrollViewResolver(
                bridge: bridge,
                onMetricsChange: onMetricsChange,
                offsetAxis: nil,
                onOffsetChange: nil
            )
                .frame(width: 0, height: 0)
        }
        #elseif os(macOS)
        background {
            MacOSReaderScrollViewResolver(
                bridge: bridge,
                onMetricsChange: onMetricsChange,
                offsetAxis: nil,
                onOffsetChange: nil
            )
                .frame(width: 0, height: 0)
        }
        #else
        self
        #endif
    }

    @ViewBuilder
    func readerScrollOffsetObserver(
        axis: Axis,
        onChange: @escaping (_ oldValue: CGFloat, _ newValue: CGFloat) -> Void
    ) -> some View {
        #if os(iOS)
        background {
            ReaderScrollViewResolver(
                bridge: nil,
                onMetricsChange: nil,
                offsetAxis: axis,
                onOffsetChange: onChange
            )
                .frame(width: 0, height: 0)
        }
        #elseif os(macOS)
        background {
            MacOSReaderScrollViewResolver(
                bridge: nil,
                onMetricsChange: nil,
                offsetAxis: axis,
                onOffsetChange: onChange
            )
                .frame(width: 0, height: 0)
        }
        #else
        self
        #endif
    }
}

#if os(iOS)
private struct ReaderScrollViewResolver: UIViewRepresentable {
    let bridge: ReaderContinuousScrollBridge?
    let onMetricsChange: ((ReaderScrollMetrics) -> Void)?
    let offsetAxis: Axis?
    let onOffsetChange: ((_ oldValue: CGFloat, _ newValue: CGFloat) -> Void)?

    func makeUIView(context: Context) -> ReaderScrollViewResolverView {
        let view = ReaderScrollViewResolverView()
        view.update(
            bridge: bridge,
            onMetricsChange: onMetricsChange,
            offsetAxis: offsetAxis,
            onOffsetChange: onOffsetChange
        )
        return view
    }

    func updateUIView(_ uiView: ReaderScrollViewResolverView, context: Context) {
        uiView.update(
            bridge: bridge,
            onMetricsChange: onMetricsChange,
            offsetAxis: offsetAxis,
            onOffsetChange: onOffsetChange
        )
    }

    static func dismantleUIView(_ uiView: ReaderScrollViewResolverView, coordinator: ()) {
        uiView.update(bridge: nil, onMetricsChange: nil, offsetAxis: nil, onOffsetChange: nil)
    }
}

private final class ReaderScrollViewResolverView: UIView {
    private weak var bridge: ReaderContinuousScrollBridge?
    private weak var observedScrollView: UIScrollView?
    private var observations: [NSKeyValueObservation] = []
    private var onMetricsChange: ((ReaderScrollMetrics) -> Void)?
    private var offsetAxis: Axis?
    private var onOffsetChange: ((_ oldValue: CGFloat, _ newValue: CGFloat) -> Void)?
    private var lastMetrics: ReaderScrollMetrics?
    private var lastOffset: CGFloat?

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

    override func didMoveToSuperview() {
        super.didMoveToSuperview()
        resolveScrollView()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        resolveScrollView()
    }

    private func resolveScrollView() {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            attach(to: nearestScrollView())
        }
    }

    private func attach(to scrollView: UIScrollView?) {
        if observedScrollView === scrollView {
            reportScrollState()
            return
        }

        observations.removeAll()
        observedScrollView = scrollView
        lastMetrics = nil
        lastOffset = nil
        bridge?.attach(scrollView: scrollView)

        guard let scrollView else { return }
        observations = [
            scrollView.observe(\.contentOffset, options: [.initial, .new]) { [weak self] _, _ in
                MainActor.assumeIsolated {
                    self?.reportScrollState()
                }
            },
            scrollView.observe(\.contentSize, options: [.initial, .new]) { [weak self] _, _ in
                MainActor.assumeIsolated {
                    self?.bridge?.applyPendingScrollAdjustmentIfNeeded()
                    self?.reportScrollState()
                }
            },
            scrollView.observe(\.bounds, options: [.initial, .new]) { [weak self] _, _ in
                MainActor.assumeIsolated {
                    self?.reportScrollState()
                }
            }
        ]
    }

    private func reportScrollState() {
        guard let scrollView = observedScrollView else { return }

        let metrics = ReaderScrollMetrics(
            offsetY: scrollView.contentOffset.y,
            contentHeight: scrollView.contentSize.height,
            visibleHeight: scrollView.bounds.height,
            isUserInteracting: scrollView.isTracking || scrollView.isDragging || scrollView.isDecelerating
        )
        if metrics != lastMetrics {
            lastMetrics = metrics
            onMetricsChange?(metrics)
        }

        guard let offsetAxis, let onOffsetChange else { return }
        let offset = offsetAxis == .horizontal ? scrollView.contentOffset.x : scrollView.contentOffset.y
        if let lastOffset, abs(lastOffset - offset) > 0.25 {
            onOffsetChange(lastOffset, offset)
        }
        lastOffset = offset
    }

    private func nearestScrollView() -> UIScrollView? {
        var view = superview
        while let current = view {
            if let scrollView = current as? UIScrollView {
                return scrollView
            }
            view = current.superview
        }
        return nil
    }
}
#endif
