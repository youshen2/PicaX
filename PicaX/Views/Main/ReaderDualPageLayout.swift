import CoreGraphics
import SwiftUI

/// Represents a single display slot (either one solo page or two paired pages) in horizontal
/// dual-page reading mode.
nonisolated struct ReaderDualPageSpread: Identifiable, Equatable, Sendable {
    let spreadIndex: Int
    let pageIndices: [Int]

    var id: String {
        pageIndices.map(String.init).joined(separator: "-")
    }

    var primaryPageIndex: Int {
        pageIndices.first ?? 0
    }

    var lastPageIndex: Int {
        pageIndices.last ?? primaryPageIndex
    }

    var isSinglePage: Bool {
        pageIndices.count <= 1
    }

    func contains(pageIndex: Int) -> Bool {
        pageIndices.contains(pageIndex)
    }
}

/// Pure, deterministic layout planner for dual-page comic spreads on wide and foldable screens
/// such as iPhone Duo.
nonisolated enum ReaderDualPagePlanner {
    /// Minimum viewport width where automatic dual-page spread provides comfortable reading.
    static let automaticMinimumWidth: CGFloat = 600
    /// Minimum viewport width when the user explicitly forces dual-page mode.
    static let forcedMinimumWidth: CGFloat = 420
    /// Maximum `height / width` ratio considered a pre-composed landscape double-page spread.
    static let wideSpreadAspectRatioThreshold: Double = 0.92

    /// Determines whether dual-page spread rendering should be active for the current reading mode,
    /// viewport size, and fold state.
    static func shouldUseDualPage(
        mode: ReaderDualPageMode,
        readingMode: ReaderReadingMode,
        viewportSize: CGSize,
        hasActiveVerticalFold: Bool
    ) -> Bool {
        switch readingMode {
        case .leftToRight, .rightToLeft:
            break
        case .topToBottomContinuous, .topToBottom, .pageCurl:
            return false
        }
        guard viewportSize.width.isFinite,
              viewportSize.height.isFinite,
              viewportSize.width > 0,
              viewportSize.height > 0 else {
            return false
        }

        switch mode {
        case .off:
            return false
        case .always:
            return viewportSize.width >= forcedMinimumWidth
        case .automatic:
            if hasActiveVerticalFold && viewportSize.width >= forcedMinimumWidth {
                return true
            }
            return viewportSize.width >= automaticMinimumWidth
                && viewportSize.width >= viewportSize.height * 0.95
        }
    }

    /// Returns `true` when an image's `height / width` aspect ratio indicates it is already a
    /// landscape wide spread and should be displayed solo across the full viewport.
    static func isLandscapeSpreadImage(aspectRatio: Double?) -> Bool {
        guard let aspectRatio, aspectRatio.isFinite, aspectRatio > 0 else {
            return false
        }
        return aspectRatio < wideSpreadAspectRatioThreshold
    }

    /// Groups sequential page indices into single-page and dual-page spreads.
    static func buildSpreads(
        pageCount: Int,
        coverSingle: Bool,
        aspectRatioProvider: (Int) -> Double?
    ) -> [ReaderDualPageSpread] {
        guard pageCount > 0 else { return [] }

        var spreads: [ReaderDualPageSpread] = []
        spreads.reserveCapacity((pageCount + 1) / 2)

        var pageIndex = 0
        while pageIndex < pageCount {
            if pageIndex == 0 && coverSingle {
                spreads.append(ReaderDualPageSpread(spreadIndex: spreads.count, pageIndices: [0]))
                pageIndex += 1
                continue
            }

            if isLandscapeSpreadImage(aspectRatio: aspectRatioProvider(pageIndex)) {
                spreads.append(ReaderDualPageSpread(spreadIndex: spreads.count, pageIndices: [pageIndex]))
                pageIndex += 1
                continue
            }

            let nextIndex = pageIndex + 1
            if nextIndex < pageCount,
               !isLandscapeSpreadImage(aspectRatio: aspectRatioProvider(nextIndex)) {
                spreads.append(ReaderDualPageSpread(spreadIndex: spreads.count, pageIndices: [pageIndex, nextIndex]))
                pageIndex += 2
            } else {
                spreads.append(ReaderDualPageSpread(spreadIndex: spreads.count, pageIndices: [pageIndex]))
                pageIndex += 1
            }
        }

        return spreads
    }

    /// Finds the spread index containing `pageIndex`.
    static func spreadIndex(
        containing pageIndex: Int,
        in spreads: [ReaderDualPageSpread]
    ) -> Int {
        guard !spreads.isEmpty else { return 0 }
        if let found = spreads.firstIndex(where: { $0.contains(pageIndex: pageIndex) }) {
            return found
        }
        if pageIndex <= 0 {
            return 0
        }
        return spreads.count - 1
    }

    /// Computes the next target page index when stepping forward or backward by one spread.
    /// Returns `nil` when stepping past the chapter's first or last spread.
    static func steppedPageIndex(
        from currentPageIndex: Int,
        direction: ReaderPageTurnDirection,
        in spreads: [ReaderDualPageSpread]
    ) -> Int? {
        guard !spreads.isEmpty else { return nil }
        let currentSpreadIndex = spreadIndex(containing: currentPageIndex, in: spreads)
        let targetSpreadIndex: Int
        switch direction {
        case .next:
            targetSpreadIndex = currentSpreadIndex + 1
        case .previous:
            targetSpreadIndex = currentSpreadIndex - 1
        }
        guard spreads.indices.contains(targetSpreadIndex) else {
            return nil
        }
        return spreads[targetSpreadIndex].primaryPageIndex
    }

    /// Returns the visual `(leadingPage, trailingPage)` pair in physical left-to-right screen coordinates.
    static func physicalLeftRightPair(
        for spread: ReaderDualPageSpread,
        readingMode: ReaderReadingMode
    ) -> (left: Int, right: Int)? {
        guard spread.pageIndices.count == 2 else { return nil }
        let first = spread.pageIndices[0]
        let second = spread.pageIndices[1]
        let isRightToLeft: Bool
        switch readingMode {
        case .rightToLeft:
            isRightToLeft = true
        case .topToBottomContinuous, .topToBottom, .leftToRight, .pageCurl:
            isRightToLeft = false
        }
        if isRightToLeft {
            return (left: second, right: first)
        }
        return (left: first, right: second)
    }
}

/// Renders one `ReaderDualPageSpread` aligned to the viewport or to an iPhone Duo vertical fold.
struct ReaderDualPageSpreadView: View {
    let spread: ReaderDualPageSpread
    let images: [ComicChapterImage]
    let readingMode: ReaderReadingMode
    let containerSize: CGSize
    let duoMetrics: DuoViewportLayoutMetrics
    let spineStyle: ReaderDualPageSpineStyle
    let retryCount: Int
    let retryInterval: Double
    let displayScale: CGFloat
    let isLoadAllowed: (Int) -> Bool
    let zoomConfiguration: ReaderZoomConfiguration
    let dimsImages: Bool
    let backgroundColor: Color
    let onAspectRatioResolved: (Int, Double) -> Void

    var body: some View {
        if let pair = ReaderDualPagePlanner.physicalLeftRightPair(for: spread, readingMode: readingMode),
           images.indices.contains(pair.left),
           images.indices.contains(pair.right),
           let split = resolvedSplitGeometry {
            HStack(spacing: 0) {
                pageSlot(
                    pageIndex: pair.left,
                    slotSize: CGSize(width: split.leadingWidth, height: containerSize.height),
                    horizontalAlignment: .trailing
                )

                if split.dividerWidth > 0 {
                    backgroundColor
                        .frame(width: split.dividerWidth, height: containerSize.height)
                }

                pageSlot(
                    pageIndex: pair.right,
                    slotSize: CGSize(width: split.trailingWidth, height: containerSize.height),
                    horizontalAlignment: .leading
                )
            }
            .environment(\.layoutDirection, .leftToRight)
            .frame(width: containerSize.width, height: containerSize.height)
            .background(backgroundColor)
        } else if images.indices.contains(spread.primaryPageIndex) {
            pageSlot(
                pageIndex: spread.primaryPageIndex,
                slotSize: containerSize,
                horizontalAlignment: .center
            )
            .frame(width: containerSize.width, height: containerSize.height)
            .background(backgroundColor)
        }
    }

    private var resolvedSplitGeometry: DuoBookSplitGeometry? {
        switch spineStyle {
        case .seamless:
            return duoMetrics.bookSplitGeometry(
                includeInactiveFold: true,
                defaultGap: 0,
                minimumPhysicalGap: 0
            ).map { split in
                // Even when half-folded on continuous OLED, seamless book mode joins both pages at the crease.
                let halfTotal = split.totalWidth
                let centerX = split.leadingWidth + split.dividerWidth / 2
                let leadingWidth = max(centerX, 0)
                let trailingWidth = max(halfTotal - leadingWidth, 0)
                return DuoBookSplitGeometry(
                    leadingWidth: leadingWidth,
                    dividerWidth: 0,
                    trailingWidth: trailingWidth,
                    isActivePhysicalFold: split.isActivePhysicalFold
                )
            }
        case .avoidActiveFold:
            return duoMetrics.bookSplitGeometry(
                includeInactiveFold: true,
                defaultGap: 0,
                minimumPhysicalGap: 10
            )
        case .spaced:
            let gap: CGFloat = 8
            let paneWidth = max((containerSize.width - gap) / 2, 0)
            guard paneWidth > 1 else { return nil }
            return DuoBookSplitGeometry(
                leadingWidth: paneWidth,
                dividerWidth: gap,
                trailingWidth: paneWidth,
                isActivePhysicalFold: false
            )
        }
    }

    private func pageSlot(
        pageIndex: Int,
        slotSize: CGSize,
        horizontalAlignment: ReaderImageHorizontalAlignment
    ) -> some View {
        let targetPixelWidth: Int? = if slotSize.width.isFinite, slotSize.width > 0, displayScale > 0 {
            max(Int((slotSize.width * displayScale).rounded(.up)), 1)
        } else {
            nil
        }

        return ReaderImageView(
            image: images[pageIndex],
            retryCount: retryCount,
            retryInterval: retryInterval,
            targetPixelWidth: targetPixelWidth,
            containerSize: slotSize,
            horizontalAlignment: horizontalAlignment,
            backgroundColor: backgroundColor,
            isLoadAllowed: isLoadAllowed(pageIndex),
            zoomConfiguration: zoomConfiguration,
            dimsImage: dimsImages,
            pageNumber: pageIndex + 1,
            onAspectRatioResolved: { aspectRatio in
                onAspectRatioResolved(pageIndex, aspectRatio)
            }
        )
        .frame(width: slotSize.width, height: slotSize.height)
    }
}
