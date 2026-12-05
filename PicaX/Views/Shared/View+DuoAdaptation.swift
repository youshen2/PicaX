import CoreGraphics
import SwiftUI

/// Describes the orientation of a physical fold division on a foldable display such as iPhone Duo.
nonisolated enum DuoFoldAxis: Equatable, Sendable {
    /// A vertical fold splitting the viewport into leading and trailing panes (book pose).
    case vertical
    /// A horizontal fold splitting the viewport into top and bottom panes (tabletop/laptop pose).
    case horizontal
}

/// Geometry of a horizontal two-pane book split separated by a vertical fold or center divider.
nonisolated struct DuoBookSplitGeometry: Equatable, Sendable {
    let leadingWidth: CGFloat
    let dividerWidth: CGFloat
    let trailingWidth: CGFloat
    let isActivePhysicalFold: Bool

    var totalWidth: CGFloat {
        leadingWidth + dividerWidth + trailingWidth
    }
}

/// Snapshot of system-provided iPhone Duo / foldable layout metrics derived from `GeometryProxy`
/// and SwiftUI environment values. Designed as a pure value type so layout calculations remain
/// deterministic, lightweight, and unit-testable across all OS versions.
nonisolated struct DuoViewportLayoutMetrics: Equatable, Sendable {
    let containerSize: CGSize
    let containerMargins: EdgeInsets
    let occlusionFrames: [CGRect]
    let activeDivisionFrames: [CGRect]
    let allDivisionFrames: [CGRect]
    let verticalBarEdge: HorizontalEdge?

    static func standard(
        containerSize: CGSize,
        fallbackHorizontalMargin: CGFloat = 16,
        verticalBarEdge: HorizontalEdge? = nil
    ) -> DuoViewportLayoutMetrics {
        DuoViewportLayoutMetrics(
            containerSize: containerSize,
            containerMargins: EdgeInsets(
                top: 0,
                leading: fallbackHorizontalMargin,
                bottom: 0,
                trailing: fallbackHorizontalMargin
            ),
            occlusionFrames: [],
            activeDivisionFrames: [],
            allDivisionFrames: [],
            verticalBarEdge: verticalBarEdge
        )
    }

    /// Returns the active fold division frame and axis if the device is currently folded/partially open.
    var activeFoldDivision: (axis: DuoFoldAxis, frame: CGRect)? {
        firstValidDivision(in: activeDivisionFrames)
    }

    /// Returns any known fold division frame (active or flat/inactive) if present on the device.
    var knownFoldDivision: (axis: DuoFoldAxis, frame: CGRect)? {
        firstValidDivision(in: activeDivisionFrames) ?? firstValidDivision(in: allDivisionFrames)
    }

    /// Computes left/right pane widths for a book-style side-by-side split.
    /// When a vertical physical fold exists (active or flat on iPhone Duo), panes align directly
    /// to the fold centerline and clear the hinge width; otherwise splits evenly with `defaultGap`.
    func bookSplitGeometry(
        includeInactiveFold: Bool = true,
        defaultGap: CGFloat = 6,
        minimumPhysicalGap: CGFloat = 8
    ) -> DuoBookSplitGeometry? {
        let width = containerSize.width
        guard width.isFinite, width > 1 else { return nil }

        let activeVertical = activeDivisionFrames.first { isVerticalDivision($0) }
        let fallbackVertical = includeInactiveFold
            ? allDivisionFrames.first { isVerticalDivision($0) }
            : nil

        if let division = activeVertical ?? fallbackVertical {
            let isActive = activeVertical != nil
            let effectiveGap = isActive
                ? max(division.width, minimumPhysicalGap)
                : max(division.width, defaultGap)
            let centerX = min(max(division.midX, width * 0.25), width * 0.75)
            let halfGap = effectiveGap / 2
            let leadingWidth = max(centerX - halfGap, 0)
            let trailingWidth = max(width - (centerX + halfGap), 0)
            guard leadingWidth > 1, trailingWidth > 1 else { return nil }
            return DuoBookSplitGeometry(
                leadingWidth: leadingWidth,
                dividerWidth: effectiveGap,
                trailingWidth: trailingWidth,
                isActivePhysicalFold: isActive
            )
        }

        let gap = max(defaultGap, 0)
        let paneWidth = max((width - gap) / 2, 0)
        guard paneWidth > 1 else { return nil }
        return DuoBookSplitGeometry(
            leadingWidth: paneWidth,
            dividerWidth: gap,
            trailingWidth: paneWidth,
            isActivePhysicalFold: false
        )
    }

    /// Resolves asymmetric horizontal margins appropriate for custom scroll views (e.g. waterfall grids).
    /// On iPhone Duo with a vertical side bar, the edge adjacent to the bar already has bar clearance
    /// (typically 0 pt container margin), while the opposite edge receives the system margin.
    func asymmetricHorizontalMargins(fallback: CGFloat = 16) -> (leading: CGFloat, trailing: CGFloat) {
        if verticalBarEdge != nil {
            let leading = max(containerMargins.leading, verticalBarEdge == .leading ? 4 : fallback)
            let trailing = max(containerMargins.trailing, verticalBarEdge == .trailing ? 4 : fallback)
            return (leading, trailing)
        }
        return (
            containerMargins.leading > 0 ? containerMargins.leading : fallback,
            containerMargins.trailing > 0 ? containerMargins.trailing : fallback
        )
    }

    /// Computes edge insets for a corner-anchored overlay (such as reader progress, status pill, or
    /// chapter-end button) so it never collides with hardware camera occlusions or asymmetric vertical bars.
    func cornerOverlayInsets(
        for alignment: Alignment,
        baseInsets: EdgeInsets,
        occlusionSpacing: CGFloat = 10
    ) -> EdgeInsets {
        var resolved = baseInsets
        guard containerSize.width > 0, containerSize.height > 0 else {
            return resolved
        }

        let isTop = alignment == .topLeading || alignment == .topTrailing || alignment == .top
        let isBottom = alignment == .bottomLeading || alignment == .bottomTrailing || alignment == .bottom
        let isLeading = alignment == .topLeading || alignment == .bottomLeading || alignment == .leading
        let isTrailing = alignment == .topTrailing || alignment == .bottomTrailing || alignment == .trailing

        if isLeading, verticalBarEdge != .leading {
            resolved.leading = max(resolved.leading, containerMargins.leading)
        }
        if isTrailing, verticalBarEdge != .trailing {
            resolved.trailing = max(resolved.trailing, containerMargins.trailing)
        }

        let cornerRegionWidth = min(containerSize.width * 0.42, 220)
        let cornerRegionHeight = min(containerSize.height * 0.28, 140)
        let cornerBand = CGRect(
            x: isTrailing ? max(containerSize.width - cornerRegionWidth, 0) : 0,
            y: isBottom ? max(containerSize.height - cornerRegionHeight, 0) : 0,
            width: (isLeading || isTrailing) ? cornerRegionWidth : containerSize.width,
            height: (isTop || isBottom) ? cornerRegionHeight : containerSize.height
        )

        for occlusion in occlusionFrames where !occlusion.isEmpty && occlusion.intersects(cornerBand) {
            let horizontalClearance = isLeading
                ? occlusion.maxX + occlusionSpacing
                : (isTrailing ? (containerSize.width - occlusion.minX) + occlusionSpacing : 0)
            let verticalClearance = isTop
                ? occlusion.maxY + occlusionSpacing
                : (isBottom ? (containerSize.height - occlusion.minY) + occlusionSpacing : 0)

            // Prefer the smaller displacement axis so the pill hugs the corner cleanly instead of
            // jumping far into the reading area.
            if horizontalClearance > 0, (verticalClearance == 0 || horizontalClearance <= verticalClearance * 1.35) {
                if isLeading {
                    resolved.leading = max(resolved.leading, horizontalClearance)
                } else if isTrailing {
                    resolved.trailing = max(resolved.trailing, horizontalClearance)
                }
            } else if verticalClearance > 0 {
                if isTop {
                    resolved.top = max(resolved.top, verticalClearance)
                } else if isBottom {
                    resolved.bottom = max(resolved.bottom, verticalClearance)
                }
            }
        }

        return resolved
    }

    /// Computes edge clearance for bottom-centered overlays (e.g. inline scrubber bar and toasts)
    /// while respecting asymmetric container margins, bottom camera occlusions, and active folds.
    func bottomCenteredOverlayInsets(
        baseHorizontal: CGFloat = 16,
        baseBottom: CGFloat = 16,
        occlusionSpacing: CGFloat = 10
    ) -> EdgeInsets {
        let horizontal = asymmetricHorizontalMargins(fallback: baseHorizontal)
        var insets = EdgeInsets(
            top: 0,
            leading: horizontal.leading,
            bottom: baseBottom,
            trailing: horizontal.trailing
        )
        guard containerSize.width > 0, containerSize.height > 0 else {
            return insets
        }

        let bottomBand = CGRect(
            x: 0,
            y: max(containerSize.height - 140, 0),
            width: containerSize.width,
            height: min(140, containerSize.height)
        )
        for occlusion in occlusionFrames where !occlusion.isEmpty && occlusion.intersects(bottomBand) {
            let centerBandMinX = containerSize.width * 0.25
            let centerBandMaxX = containerSize.width * 0.75
            if occlusion.maxX > centerBandMinX && occlusion.minX < centerBandMaxX {
                let neededBottom = (containerSize.height - occlusion.minY) + occlusionSpacing
                insets.bottom = max(insets.bottom, neededBottom)
            }
        }

        return insets
    }

    private func firstValidDivision(in frames: [CGRect]) -> (axis: DuoFoldAxis, frame: CGRect)? {
        for frame in frames {
            if isVerticalDivision(frame) {
                return (.vertical, frame)
            }
            if isHorizontalDivision(frame) {
                return (.horizontal, frame)
            }
        }
        return nil
    }

    private func isVerticalDivision(_ frame: CGRect) -> Bool {
        guard containerSize.width > 0, containerSize.height > 0 else { return false }
        let spansMostlyVertically = frame.height >= containerSize.height * 0.45 && frame.height > frame.width
        let nearCenter = frame.midX > containerSize.width * 0.2 && frame.midX < containerSize.width * 0.8
        return spansMostlyVertically && nearCenter
    }

    private func isHorizontalDivision(_ frame: CGRect) -> Bool {
        guard containerSize.width > 0, containerSize.height > 0 else { return false }
        let spansMostlyHorizontally = frame.width >= containerSize.width * 0.45 && frame.width > frame.height
        let nearCenter = frame.midY > containerSize.height * 0.2 && frame.midY < containerSize.height * 0.8
        return spansMostlyHorizontally && nearCenter
    }
}

extension GeometryProxy {
    func picaxDuoLayoutMetrics(
        verticalBarEdge: HorizontalEdge? = nil,
        fallbackHorizontalMargin: CGFloat = 16
    ) -> DuoViewportLayoutMetrics {
        #if os(iOS) && compiler(>=6.4)
        if #available(iOS 27.1, *) {
            let containerMargins = contentMargins(for: .container, edges: .all)
            let occlusions = reservedRegions(kind: .occlusion)
                .filter(\.isActive)
                .map(\.frame)
            let activeDivisions = reservedRegions(kind: .division)
                .filter(\.isActive)
                .map(\.frame)
            let allDivisions = reservedRegions(kind: .division, options: .includeInactive)
                .map(\.frame)
            return DuoViewportLayoutMetrics(
                containerSize: size,
                containerMargins: containerMargins,
                occlusionFrames: occlusions,
                activeDivisionFrames: activeDivisions,
                allDivisionFrames: allDivisions,
                verticalBarEdge: verticalBarEdge
            )
        }
        #endif
        return .standard(
            containerSize: size,
            fallbackHorizontalMargin: fallbackHorizontalMargin,
            verticalBarEdge: verticalBarEdge
        )
    }
}

enum PicaxToolbarVerticalCompression {
    case automatic
    case prefersTabBar
    case prefersToolbarItems
}

private struct PicaxToolbarVerticalEdgeReader<Content: View>: View {
    let content: (HorizontalEdge?) -> Content

    var body: some View {
        #if os(iOS) && compiler(>=6.4)
        if #available(iOS 27.1, *) {
            PicaxToolbarVerticalEdgeReader27(content: content)
        } else {
            content(nil)
        }
        #else
        content(nil)
        #endif
    }
}

#if os(iOS) && compiler(>=6.4)
@available(iOS 27.1, *)
private struct PicaxToolbarVerticalEdgeReader27<Content: View>: View {
    @Environment(\.toolbarVerticalEdge) private var toolbarVerticalEdge
    let content: (HorizontalEdge?) -> Content

    var body: some View {
        content(toolbarVerticalEdge)
    }
}
#endif

/// Exposes `DuoViewportLayoutMetrics` (including iOS 27.1+ reserved regions, asymmetric container
/// margins, and vertical bar edge) to child views without duplicating availability checks.
struct PicaxDuoMetricsReader<Content: View>: View {
    private let fallbackHorizontalMargin: CGFloat
    private let content: (GeometryProxy, DuoViewportLayoutMetrics) -> Content

    init(
        fallbackHorizontalMargin: CGFloat = 16,
        @ViewBuilder content: @escaping (GeometryProxy, DuoViewportLayoutMetrics) -> Content
    ) {
        self.fallbackHorizontalMargin = fallbackHorizontalMargin
        self.content = content
    }

    var body: some View {
        PicaxToolbarVerticalEdgeReader { verticalBarEdge in
            GeometryReader { proxy in
                content(
                    proxy,
                    proxy.picaxDuoLayoutMetrics(
                        verticalBarEdge: verticalBarEdge,
                        fallbackHorizontalMargin: fallbackHorizontalMargin
                    )
                )
            }
        }
    }
}

extension View {
    @ViewBuilder
    func picaxToolbarVerticalCompressionBehavior(
        _ preference: PicaxToolbarVerticalCompression
    ) -> some View {
        #if os(iOS) && compiler(>=6.4)
        if #available(iOS 27.1, *) {
            switch preference {
            case .automatic:
                toolbarVerticalCompressionBehavior(.automatic)
            case .prefersTabBar:
                toolbarVerticalCompressionBehavior(.prefersTabBar)
            case .prefersToolbarItems:
                toolbarVerticalCompressionBehavior(.prefersToolbarItems)
            }
        } else {
            self
        }
        #else
        self
        #endif
    }

    @ViewBuilder
    func picaxToolbarVerticalBehavior(allowsVerticalBar: Bool) -> some View {
        #if os(iOS) && compiler(>=6.4)
        if #available(iOS 27.1, *) {
            toolbarVerticalBehavior(allowsVerticalBar ? .automatic : .disabled)
        } else {
            self
        }
        #else
        self
        #endif
    }
}
