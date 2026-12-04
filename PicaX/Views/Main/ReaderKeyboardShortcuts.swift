import SwiftUI

struct ReaderKeyboardShortcutsModifier: ViewModifier {
    let isEnabled: Bool
    let readingMode: ReaderReadingMode
    let onToggleUI: () -> Void
    let onToggleAutoPaging: () -> Void
    let onPreviousPage: () -> Void
    let onNextPage: () -> Void
    let onPreviousChapter: () -> Void
    let onNextChapter: () -> Void

    func body(content: Content) -> some View {
        content
            .background {
                if isEnabled {
                    Group {
                        Button(action: onToggleUI) { EmptyView() }
                            .keyboardShortcut("h", modifiers: [])

                        Button(action: onToggleAutoPaging) { EmptyView() }
                            .keyboardShortcut(.space, modifiers: [])

                        Button(action: onPreviousChapter) { EmptyView() }
                            .keyboardShortcut("[", modifiers: [])

                        Button(action: onNextChapter) { EmptyView() }
                            .keyboardShortcut("]", modifiers: [])

                        Button(action: readingMode == .rightToLeft ? onNextPage : onPreviousPage) { EmptyView() }
                            .keyboardShortcut(.leftArrow, modifiers: [])

                        Button(action: readingMode == .rightToLeft ? onPreviousPage : onNextPage) { EmptyView() }
                            .keyboardShortcut(.rightArrow, modifiers: [])

                        Button(action: onPreviousPage) { EmptyView() }
                            .keyboardShortcut(.upArrow, modifiers: [])

                        Button(action: onNextPage) { EmptyView() }
                            .keyboardShortcut(.downArrow, modifiers: [])
                    }
                    .frame(width: 0, height: 0)
                    .opacity(0.001)
                    .accessibilityHidden(true)
                }
            }
    }
}
