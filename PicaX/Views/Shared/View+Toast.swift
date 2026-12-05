import SwiftUI

struct PicaxToastMessage: Equatable, Identifiable {
    let id = UUID()
    let text: String
    let systemImage: String?

    init(_ text: String, systemImage: String? = nil) {
        self.text = text
        self.systemImage = systemImage
    }
}

extension View {
    func picaxToast(
        _ message: Binding<PicaxToastMessage?>,
        bottomPadding: CGFloat = 20,
        durationSeconds: Double = 1.8
    ) -> some View {
        modifier(
            PicaxToastOverlayModifier(
                message: message,
                bottomPadding: bottomPadding,
                durationSeconds: durationSeconds
            )
        )
    }
}

private struct PicaxToastOverlayModifier: ViewModifier {
    @Binding var message: PicaxToastMessage?
    let bottomPadding: CGFloat
    let durationSeconds: Double

    func body(content: Content) -> some View {
        content
            .overlay {
                if let message {
                    PicaxDuoMetricsReader(fallbackHorizontalMargin: 20) { _, duoMetrics in
                        let insets = duoMetrics.bottomCenteredOverlayInsets(
                            baseHorizontal: 20,
                            baseBottom: bottomPadding
                        )
                        HStack(spacing: 8) {
                            if let systemImage = message.systemImage {
                                Image(systemName: systemImage)
                                    .font(.footnote.weight(.semibold))
                            }
                            Text(message.text)
                                .font(.footnote.weight(.medium))
                                .lineLimit(2)
                        }
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(toastBackground)
                        .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
                        .frame(maxWidth: 480)
                        .padding(insets)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .allowsHitTesting(false)
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(.isStaticText)
                    .id(message.id)
                }
            }
            .animation(.spring(response: 0.28, dampingFraction: 0.86), value: message)
            .task(id: message?.id) {
                guard let currentID = message?.id else { return }
                let nanoseconds = UInt64(max(durationSeconds, 0.5) * 1_000_000_000)
                try? await Task.sleep(nanoseconds: nanoseconds)
                guard !Task.isCancelled, message?.id == currentID else { return }
                withAnimation(.easeOut(duration: 0.2)) {
                    message = nil
                }
            }
    }

    @ViewBuilder
    private var toastBackground: some View {
        if #available(iOS 26, macOS 26, visionOS 26, *) {
            Capsule()
                .fill(.clear)
                .glassEffect(.regular, in: .capsule)
        } else {
            Capsule()
                .fill(.regularMaterial)
                .overlay {
                    Capsule()
                        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
                }
        }
    }
}
