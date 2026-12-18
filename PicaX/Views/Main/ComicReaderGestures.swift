import Foundation
import SwiftUI
#if os(iOS)
import UIKit
#endif

struct ReaderZoomConfiguration: Equatable {
    static let defaultLongPressTriggerDuration: TimeInterval = 0.3
    static let longPressTriggerDurationRange: ClosedRange<TimeInterval> = 0.1...1.0

    let pinchEnabled: Bool
    let doubleTapEnabled: Bool
    let doubleTapScale: CGFloat
    let longPressEnabled: Bool
    let longPressScale: CGFloat
    let longPressTriggerDuration: TimeInterval

    var normalizedDoubleTapScale: CGFloat {
        min(max(doubleTapScale, 1.2), 5)
    }

    var normalizedLongPressScale: CGFloat {
        min(max(longPressScale, 1.2), 5)
    }

    var normalizedLongPressTriggerDuration: TimeInterval {
        min(
            max(longPressTriggerDuration, Self.longPressTriggerDurationRange.lowerBound),
            Self.longPressTriggerDurationRange.upperBound
        )
    }

    var isZoomEnabled: Bool {
        pinchEnabled || doubleTapEnabled || longPressEnabled
    }

    var interactionDisabled: ReaderZoomConfiguration {
        ReaderZoomConfiguration(
            pinchEnabled: false,
            doubleTapEnabled: false,
            doubleTapScale: doubleTapScale,
            longPressEnabled: false,
            longPressScale: longPressScale,
            longPressTriggerDuration: longPressTriggerDuration
        )
    }
}

@MainActor
private final class ReaderInteractionGestureState {
    var beganDuringScroll = false
    var delayedTapTask: Task<Void, Never>?
    var tapSuppressionUntil = Date.distantPast
}

struct ReaderInteractionGestureModifier: ViewModifier {
    private static let delayedSingleTapNanoseconds: UInt64 = 230_000_000
    private static let doubleTapSuppressionDuration: TimeInterval = 0.45
    private static let movementTapSuppressionDuration: TimeInterval = 0.25

    let size: CGSize
    let mode: ReaderUIToggleMode
    let tapPagingEnabled: Bool
    let tapPagingEdgePercent: Int
    let tapPagingInverted: Bool
    let doubleTapZoomEnabled: Bool
    let readingMode: ReaderReadingMode
    let toggleUI: () -> Void
    let turnPage: (ReaderPageTurnDirection) -> Void
    @State private var interactionState = ReaderInteractionGestureState()

    func body(content: Content) -> some View {
        let baseContent = content
            .contentShape(Rectangle())

        #if os(iOS)
        if #available(iOS 17.0, *) {
            gestureContent(baseContent.simultaneousGesture(tapMovementSuppressionGesture))
        } else {
            gestureContent(baseContent)
        }
        #else
        gestureContent(baseContent.simultaneousGesture(tapMovementSuppressionGesture))
        #endif
    }

    @ViewBuilder
    private func gestureContent<GestureContent: View>(_ content: GestureContent) -> some View {
        switch mode {
        case .single:
            if doubleTapZoomEnabled {
                singleTapContent(content)
                    .simultaneousGesture(doubleTapCancellationGesture)
            } else {
                singleTapContent(content)
            }
        case .double:
            if doubleTapZoomEnabled {
                singleTapContent(content)
                    .simultaneousGesture(doubleTapCancellationGesture)
            } else {
                singleTapContent(content)
                    .simultaneousGesture(TapGesture(count: 2).onEnded { _ in toggleUI() })
            }
        }
    }

    @ViewBuilder
    private func singleTapContent<GestureContent: View>(_ content: GestureContent) -> some View {
        #if os(iOS)
        if #available(iOS 16.0, *) {
            content.simultaneousGesture(singleTapGesture)
                .background {
                    ReaderTapGestureInstaller(interaction: interactionState, onTap: nil)
                }
        } else {
            content.background {
                ReaderTapGestureInstaller(interaction: interactionState) { location in
                    handleSingleTap(at: location)
                }
            }
        }
        #else
        content.simultaneousGesture(singleTapGesture)
        #endif
    }

    private var tapMovementSuppressionGesture: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .onChanged { value in
                if shouldSuppressTap(for: value.translation) {
                    suppressTapForCurrentMovement()
                }
            }
            .onEnded { value in
                if shouldSuppressTap(for: value.translation) {
                    suppressTapForCurrentMovement()
                }
            }
    }

    @available(iOS 16.0, macOS 13.0, *)
    private var singleTapGesture: some Gesture {
        SpatialTapGesture(count: 1, coordinateSpace: .local)
            .onEnded { value in
                handleSingleTap(at: value.location)
            }
    }

    private func handleSingleTap(at location: CGPoint) {
        guard !interactionState.beganDuringScroll else { return }
        if doubleTapZoomEnabled {
            scheduleDelayedTap(at: location)
        } else {
            handleTap(at: location)
        }
    }

    private var doubleTapCancellationGesture: some Gesture {
        TapGesture(count: 2)
            .onEnded {
                suppressTapAfterDoubleTap()
            }
    }

    private func scheduleDelayedTap(at location: CGPoint) {
        interactionState.delayedTapTask?.cancel()
        interactionState.delayedTapTask = Task { @MainActor [interactionState] in
            try? await Task.sleep(nanoseconds: Self.delayedSingleTapNanoseconds)
            guard !Task.isCancelled else { return }
            handleTap(at: location)
            interactionState.delayedTapTask = nil
        }
    }

    private func handleTap(at location: CGPoint) {
        guard !ReaderZoomTapSuppressor.shouldSuppressTap,
              Date() >= interactionState.tapSuppressionUntil else {
            return
        }

        if let direction = tapPageDirection(at: location) {
            if tapPagingEnabled {
                turnPage(tapPagingInverted ? direction.inverted : direction)
                return
            }

            // UIPageViewController's page-curl style owns its edge-tap page turns.
            // Keep the outer reader tap gesture from toggling chrome for the same tap.
            if readingMode == .pageCurl {
                return
            }
        }

        if mode == .single {
            toggleUI()
        }
    }

    private func tapPageDirection(at location: CGPoint) -> ReaderPageTurnDirection? {
        let ratio = CGFloat(min(max(tapPagingEdgePercent, 5), 45)) / 100
        guard size.width > 0, size.height > 0 else { return nil }

        switch readingMode {
        case .leftToRight, .pageCurl:
            if location.x >= size.width * (1 - ratio) { return .next }
            if location.x <= size.width * ratio { return .previous }
        case .rightToLeft:
            if location.x >= size.width * (1 - ratio) { return .previous }
            if location.x <= size.width * ratio { return .next }
        case .topToBottom, .topToBottomContinuous:
            if location.y >= size.height * (1 - ratio) { return .next }
            if location.y <= size.height * ratio { return .previous }
        }

        return nil
    }

    private func shouldSuppressTap(for translation: CGSize) -> Bool {
        let distance = hypot(translation.width, translation.height)
        return distance > 6
    }

    private func suppressTapForCurrentMovement() {
        interactionState.delayedTapTask?.cancel()
        interactionState.delayedTapTask = nil
        interactionState.tapSuppressionUntil = Date().addingTimeInterval(Self.movementTapSuppressionDuration)
    }

    private func suppressTapAfterDoubleTap() {
        interactionState.delayedTapTask?.cancel()
        interactionState.delayedTapTask = nil
        interactionState.tapSuppressionUntil = Date().addingTimeInterval(Self.doubleTapSuppressionDuration)
        ReaderZoomTapSuppressor.suppressTap(for: Self.doubleTapSuppressionDuration)
    }
}

#if os(iOS)
private struct ReaderTapGestureInstaller: UIViewRepresentable {
    let interaction: ReaderInteractionGestureState
    let onTap: ((CGPoint) -> Void)?

    func makeUIView(context: Context) -> ReaderTapGestureAttachmentView {
        let view = ReaderTapGestureAttachmentView()
        view.update(interaction: interaction, onTap: onTap)
        return view
    }

    func updateUIView(_ uiView: ReaderTapGestureAttachmentView, context: Context) {
        uiView.update(interaction: interaction, onTap: onTap)
    }

    static func dismantleUIView(_ uiView: ReaderTapGestureAttachmentView, coordinator: ()) {
        uiView.detachRecognizer()
    }
}

private final class ReaderTapGestureAttachmentView: UIView, UIGestureRecognizerDelegate {
    private weak var recognitionView: UIView?
    private weak var interaction: ReaderInteractionGestureState?
    private var onTap: ((CGPoint) -> Void)?

    private lazy var tapRecognizer: UITapGestureRecognizer = {
        let recognizer = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        recognizer.cancelsTouchesInView = false
        recognizer.delaysTouchesBegan = false
        recognizer.delaysTouchesEnded = false
        recognizer.delegate = self
        return recognizer
    }()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = .clear
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        isUserInteractionEnabled = false
        backgroundColor = .clear
    }

    override func didMoveToSuperview() {
        super.didMoveToSuperview()
        attachRecognizerIfNeeded()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil {
            detachRecognizer()
        } else {
            attachRecognizerIfNeeded()
        }
    }

    func update(interaction: ReaderInteractionGestureState, onTap: ((CGPoint) -> Void)?) {
        self.interaction = interaction
        self.onTap = onTap
    }

    private func attachRecognizerIfNeeded() {
        DispatchQueue.main.async { [weak self] in
            guard let self, window != nil else { return }
            let targetView = onTap == nil ? window : (nearestScrollView() ?? superview)
            guard recognitionView !== targetView else { return }
            detachRecognizer()
            targetView?.addGestureRecognizer(tapRecognizer)
            recognitionView = targetView
        }
    }

    func detachRecognizer() {
        recognitionView?.removeGestureRecognizer(tapRecognizer)
        recognitionView = nil
    }

    @objc private func handleTap(_ recognizer: UITapGestureRecognizer) {
        guard recognizer.state == .ended else { return }
        let location = recognizer.location(in: self)
        guard bounds.contains(location) else { return }
        onTap?(location)
    }

    // UIKit stops deceleration on touch-down, before SwiftUI delivers the tap.
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        guard bounds.contains(touch.location(in: self)) else { return false }
        let moving = isScrolling(from: touch.view)
        interaction?.beganDuringScroll = moving
        if moving {
            interaction?.delayedTapTask?.cancel()
            interaction?.delayedTapTask = nil
        }
        // On iOS 16+ SpatialTapGesture owns recognition. Only sample the initial touch here.
        return onTap != nil && !moving
    }

    private func isScrolling(from view: UIView?) -> Bool {
        var current = view
        while let candidate = current {
            if let scrollView = candidate as? UIScrollView {
                if scrollView.isDecelerating || scrollView.isDragging || scrollView.isZooming || scrollView.isZoomBouncing {
                    return true
                }
                if #available(iOS 17.4, *), scrollView.isScrollAnimating { return true }
            }
            current = candidate.superview
        }
        return false
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        true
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
