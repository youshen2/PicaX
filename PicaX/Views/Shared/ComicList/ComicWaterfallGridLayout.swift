import CoreGraphics
import Foundation

/// Computes responsive waterfall column counts, column widths, and per-gap spacings while
/// keeping cards clear of an active vertical fold crease on foldable displays like iPhone Duo.
nonisolated struct ComicWaterfallGridLayout: Equatable, Sendable {
    let columnCount: Int
    let columnWidth: CGFloat
    let standardSpacing: CGFloat
    let centerFoldGapIndex: Int?
    let centerFoldGapWidth: CGFloat

    func spacing(afterColumn index: Int) -> CGFloat {
        if centerFoldGapIndex == index {
            return centerFoldGapWidth
        }
        return standardSpacing
    }

    static func make(
        availableWidth: CGFloat,
        spacing: CGFloat,
        isAccessibilitySize: Bool,
        duoMetrics: DuoViewportLayoutMetrics,
        leadingMargin: CGFloat,
        avoidsFoldCrease: Bool
    ) -> ComicWaterfallGridLayout {
        let safeWidth = max(availableWidth.isFinite ? availableWidth : 0, 0)
        let safeSpacing = max(spacing.isFinite ? spacing : 0, 0)
        let minimumCardWidth: CGFloat = if isAccessibilitySize {
            280
        } else if safeWidth >= 720 {
            185
        } else {
            160
        }

        if avoidsFoldCrease,
           let fold = duoMetrics.activeFoldDivision,
           fold.axis == .vertical,
           let split = duoMetrics.bookSplitGeometry(
               includeInactiveFold: false,
               defaultGap: safeSpacing,
               minimumPhysicalGap: safeSpacing + 8
           ) {
            let foldGutter = max(split.dividerWidth + safeSpacing, safeSpacing)
            let localLeftWidth = max(split.leadingWidth - leadingMargin, 0)
            let localRightWidth = max(safeWidth - localLeftWidth - foldGutter, 0)
            let usableSideWidth = min(localLeftWidth, localRightWidth)
            let columnsPerSide = max(
                Int((usableSideWidth + safeSpacing) / (minimumCardWidth + safeSpacing)),
                1
            )
            let totalColumns = columnsPerSide * 2
            let totalSpacing = CGFloat(max(totalColumns - 2, 0)) * safeSpacing + foldGutter
            let width = max((safeWidth - totalSpacing) / CGFloat(totalColumns), 0)
            if width >= 120 {
                return ComicWaterfallGridLayout(
                    columnCount: totalColumns,
                    columnWidth: width,
                    standardSpacing: safeSpacing,
                    centerFoldGapIndex: columnsPerSide - 1,
                    centerFoldGapWidth: foldGutter
                )
            }
        }

        let fittingCount = Int((safeWidth + safeSpacing) / (minimumCardWidth + safeSpacing))
        let columnCount = max(fittingCount, 1)
        let totalSpacing = CGFloat(max(columnCount - 1, 0)) * safeSpacing
        let columnWidth = max((safeWidth - totalSpacing) / CGFloat(columnCount), 0)
        return ComicWaterfallGridLayout(
            columnCount: columnCount,
            columnWidth: columnWidth,
            standardSpacing: safeSpacing,
            centerFoldGapIndex: nil,
            centerFoldGapWidth: safeSpacing
        )
    }
}
