import SwiftUI

struct ReaderInlineScrubberBar: View {
    let chapterTitle: String
    let currentPageIndex: Int
    let pageCount: Int
    let canLoadPreviousChapter: Bool
    let canLoadNextChapter: Bool
    let onJumpToPage: (Int) -> Void
    let onLoadPreviousChapter: () -> Void
    let onLoadNextChapter: () -> Void

    @State private var draftPageNumber: Double
    @State private var isDragging = false

    init(
        chapterTitle: String,
        currentPageIndex: Int,
        pageCount: Int,
        canLoadPreviousChapter: Bool,
        canLoadNextChapter: Bool,
        onJumpToPage: @escaping (Int) -> Void,
        onLoadPreviousChapter: @escaping () -> Void,
        onLoadNextChapter: @escaping () -> Void
    ) {
        self.chapterTitle = chapterTitle
        self.currentPageIndex = currentPageIndex
        self.pageCount = max(pageCount, 1)
        self.canLoadPreviousChapter = canLoadPreviousChapter
        self.canLoadNextChapter = canLoadNextChapter
        self.onJumpToPage = onJumpToPage
        self.onLoadPreviousChapter = onLoadPreviousChapter
        self.onLoadNextChapter = onLoadNextChapter
        _draftPageNumber = State(initialValue: Double(min(max(currentPageIndex + 1, 1), max(pageCount, 1))))
    }

    private var displayedPageNumber: Int {
        min(max(Int(draftPageNumber.rounded()), 1), pageCount)
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                Text(chapterTitle)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white.opacity(0.75))
                    .lineLimit(1)

                Spacer(minLength: 8)

                Text("\(displayedPageNumber) / \(pageCount)")
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.white)
            }

            HStack(spacing: 10) {
                Button {
                    AppHaptics.lightImpact()
                    onLoadPreviousChapter()
                } label: {
                    Image(systemName: "backward.frame.fill")
                        .font(.footnote.weight(.semibold))
                        .frame(width: 30, height: 30)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(canLoadPreviousChapter ? .white : .white.opacity(0.32))
                .disabled(!canLoadPreviousChapter)
                .accessibilityLabel("上一章")

                Slider(
                    value: $draftPageNumber,
                    in: 1...Double(max(pageCount, 2)),
                    step: 1
                ) { editing in
                    isDragging = editing
                    if !editing {
                        let targetIndex = displayedPageNumber - 1
                        if targetIndex != currentPageIndex {
                            AppHaptics.selection()
                            onJumpToPage(targetIndex)
                        }
                    }
                }
                .tint(.white)

                Button {
                    AppHaptics.lightImpact()
                    onLoadNextChapter()
                } label: {
                    Image(systemName: "forward.frame.fill")
                        .font(.footnote.weight(.semibold))
                        .frame(width: 30, height: 30)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(canLoadNextChapter ? .white : .white.opacity(0.32))
                .disabled(!canLoadNextChapter)
                .accessibilityLabel("下一章")
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(scrubberBackground)
        .padding(.horizontal, 16)
        .picaxOnChange(of: currentPageIndex) { _, newIndex in
            guard !isDragging else { return }
            draftPageNumber = Double(min(max(newIndex + 1, 1), pageCount))
        }
        .picaxOnChange(of: pageCount) { _, newCount in
            guard !isDragging else { return }
            draftPageNumber = Double(min(max(currentPageIndex + 1, 1), max(newCount, 1)))
        }
    }

    @ViewBuilder
    private var scrubberBackground: some View {
        if #available(iOS 26, macOS 26, visionOS 26, *) {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.black.opacity(0.42))
                .glassEffect(.regular.tint(.black.opacity(0.2)), in: .rect(cornerRadius: 16))
        } else {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.black.opacity(0.76))
                .overlay {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(.white.opacity(0.14), lineWidth: 0.5)
                }
        }
    }
}
