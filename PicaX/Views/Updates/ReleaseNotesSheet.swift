import SwiftUI

struct ReleaseNotesSheet: View {
    @Environment(\.dismiss) private var dismiss

    let releaseNotes: AppReleaseNotes

    @ViewBuilder
    var body: some View {
        #if os(macOS)
        VStack(spacing: 0) {
            ReleaseNotesView(
                releaseNotes: releaseNotes,
                currentVersion: releaseNotes.version
            )

            Divider()

            HStack {
                Spacer()
                Button("开始体验") {
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 14)
            .background(.bar)
        }
        .picaxMacSheetFrame(width: 560, height: 540, minWidth: 480, minHeight: 420)
        .interactiveDismissDisabled()
        #else
        PicaxNavigationContainer {
            ReleaseNotesView(
                releaseNotes: releaseNotes,
                currentVersion: releaseNotes.version
            )
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("开始体验") {
                        dismiss()
                    }
                }
            }
        }
        .interactiveDismissDisabled()
        #endif
    }
}
