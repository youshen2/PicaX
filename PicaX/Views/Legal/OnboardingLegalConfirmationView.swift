import SwiftUI

enum OnboardingLegalStep: String, Identifiable, Hashable {
    case userAgreement
    case disclaimer

    var id: String { rawValue }

    var document: LegalDocument {
        switch self {
        case .userAgreement:
            .userAgreement
        case .disclaimer:
            .contentDisclaimer
        }
    }
}

struct OnboardingLegalConfirmationView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var appSettings: AppSettings
    @State private var step: OnboardingLegalStep

    init(initialStep: OnboardingLegalStep) {
        _step = State(initialValue: initialStep)
    }

    @ViewBuilder
    var body: some View {
        #if os(macOS)
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("协议确认")
                        .font(.headline)
                    Text(step.document.title)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)

            Divider()

            documentScrollView
                .id(step)

            Divider()

            HStack(spacing: 12) {
                Text("同意后仍可在“设置 > 关于”中查看这些文档。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)

                Spacer(minLength: 16)

                Button("不同意") {
                    dismiss()
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .keyboardShortcut(.cancelAction)

                Button(primaryButtonTitle, action: acceptCurrentStep)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
            .background(.bar)
        }
        .background(AppColor.systemBackground)
        .picaxMacSheetFrame(width: 600, height: 560, minWidth: 520, minHeight: 460)
        #else
        PicaxNavigationContainer {
            ZStack {
                AppColor.systemBackground
                    .ignoresSafeArea()

                documentScrollView
                    .id(step)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                confirmationBar
            }
            .navigationTitle("协议确认")
            .picaxNavigationBarTitleDisplayModeInline()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                    }
                    .accessibilityLabel("关闭")
                }
            }
        }
        .picaxPresentationDetents([.large])
        #endif
    }

    private var documentScrollView: some View {
        ScrollView {
            LegalDocumentContent(document: step.document)
                .frame(maxWidth: 720)
                .padding(.horizontal, 24)
                .padding(.vertical, 32)
                .frame(maxWidth: .infinity)
        }
    }

    private var confirmationBar: some View {
        VStack(spacing: 12) {
            Button(action: acceptCurrentStep) {
                Text(primaryButtonTitle)
                    .font(.headline)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 54)
                    .padding(.vertical, 2)
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .foregroundStyle(.white)
            .background(.blue, in: Capsule())
            .glassProminentIfAvailable()

            Button("不同意") {
                dismiss()
            }
            .buttonStyle(.plain)
            .font(.headline)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 44)
            .fixedSize(horizontal: false, vertical: true)

            Text("同意后仍可在“设置 > 关于”中查看这些文档。")
                .font(.caption)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 30)
        .padding(.top, 22)
        .padding(.bottom, 14)
        .background {
            LinearGradient(
                colors: [.clear, AppColor.systemBackground.opacity(0.96), AppColor.systemBackground],
                startPoint: .top,
                endPoint: .center
            )
            .ignoresSafeArea()
        }
    }

    private var primaryButtonTitle: String {
        switch step {
        case .userAgreement:
            "同意并查看免责声明"
        case .disclaimer:
            "同意并继续"
        }
    }

    private func acceptCurrentStep() {
        switch step {
        case .userAgreement:
            appSettings.acceptTerms()
            step = .disclaimer
        case .disclaimer:
            appSettings.acceptDisclaimerAndCompleteOnboarding()
            dismiss()
        }
    }
}

struct OnboardingLegalConfirmationView_Previews: PreviewProvider {
    static var previews: some View {
        OnboardingLegalConfirmationView(initialStep: .disclaimer)
            .environmentObject(AppSettings(defaults: .preview))
    }
}
