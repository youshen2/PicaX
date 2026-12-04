import SwiftUI
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

struct ComicCopyActionButton: View {
    let item: ComicListItem
    @State private var didCopy = false

    var body: some View {
        Group {
            if let action = item.copyAction {
                Button {
                    copy(action)
                } label: {
                    HStack(spacing: 10) {
                        Label {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(action.title)
                                    .foregroundStyle(.primary)

                                Text(action.value)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        } icon: {
                            Image(systemName: didCopy ? "checkmark.circle.fill" : action.systemImage)
                                .foregroundStyle(didCopy ? .green : item.accentColor)
                                .frame(width: 24)
                        }

                        if didCopy {
                            Text("已复制")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.green)
                                .transition(.opacity)
                        }
                    }
                    .animation(.easeInOut(duration: 0.2), value: didCopy)
                }
                .buttonStyle(.plain)
                .task(id: didCopy) {
                    guard didCopy else { return }
                    try? await Task.sleep(nanoseconds: 1_600_000_000)
                    guard !Task.isCancelled else { return }
                    didCopy = false
                }
            }
        }
    }

    private func copy(_ action: ComicCopyAction) {
        #if os(iOS)
        UIPasteboard.general.string = action.value
        #elseif os(macOS)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(action.value, forType: .string)
        #endif
        AppHaptics.success()
        didCopy = true
    }
}
