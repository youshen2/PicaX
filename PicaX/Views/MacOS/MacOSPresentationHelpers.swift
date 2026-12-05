import SwiftUI

extension View {
    @ViewBuilder
    func picaxMacSheetFrame(
        width: CGFloat = 520,
        height: CGFloat = 560,
        minWidth: CGFloat? = nil,
        minHeight: CGFloat? = nil
    ) -> some View {
        #if os(macOS)
        frame(
            minWidth: minWidth ?? min(width, 420),
            idealWidth: width,
            minHeight: minHeight ?? min(height, 360),
            idealHeight: height
        )
        #else
        self
        #endif
    }

    @ViewBuilder
    func picaxMacWindowMinSize(width: CGFloat = 900, height: CGFloat = 620) -> some View {
        #if os(macOS)
        frame(minWidth: width, minHeight: height)
        #else
        self
        #endif
    }
}
