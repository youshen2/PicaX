import SwiftUI

extension View {
    @ViewBuilder
    func picaxAppLockProtection() -> some View {
        #if os(iOS)
        modifier(AppLockProtectionModifier())
        #elseif os(macOS)
        modifier(MacOSAppLockProtectionModifier())
        #else
        self
        #endif
    }
}

#if os(iOS)
import UIKit

private struct AppLockProtectionModifier: ViewModifier {
    @ObservedObject private var lock = AppLockService.shared
    @AppStorage(AppAppearanceSettingsKey.colorScheme) private var colorScheme = AppAppearanceMode.system.rawValue

    private var appearanceMode: AppAppearanceMode {
        AppAppearanceMode(rawValue: colorScheme) ?? .system
    }

    func body(content: Content) -> some View {
        content.background(
            AppLockWindowBridge(
                lock: lock,
                isPresented: lock.shieldsContent,
                appearanceMode: appearanceMode
            )
        )
    }
}

/// A scene-owned window covers navigation and modal presentations without destroying either.
private struct AppLockWindowBridge: UIViewRepresentable {
    let lock: AppLockService
    let isPresented: Bool
    let appearanceMode: AppAppearanceMode

    func makeUIView(context: Context) -> AnchorView { AnchorView(lock: lock) }
    func updateUIView(_ view: AnchorView, context: Context) {
        view.setPresented(isPresented, appearanceMode: appearanceMode)
    }
    static func dismantleUIView(_ view: AnchorView, coordinator: Void) { view.tearDown() }

    final class AnchorView: UIView {
        private let lock: AppLockService
        private var shield: UIWindow?
        private weak var previousKeyWindow: UIWindow?
        private var isPresented = false
        private var appearanceMode: AppAppearanceMode = .system

        init(lock: AppLockService) {
            self.lock = lock
            super.init(frame: .zero)
            isUserInteractionEnabled = false
        }
        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            updateShield()
        }

        func setPresented(_ presented: Bool, appearanceMode: AppAppearanceMode) {
            isPresented = presented
            self.appearanceMode = appearanceMode
            updateShield()
        }

        func tearDown() {
            if shield?.isKeyWindow == true { previousKeyWindow?.makeKey() }
            shield?.isHidden = true
            previousKeyWindow = nil
            shield?.rootViewController = nil
            shield = nil
        }

        private func updateShield() {
            guard let scene = window?.windowScene else { tearDown(); return }
            if shield?.windowScene !== scene { tearDown() }
            if isPresented, shield == nil {
                let shield = UIWindow(windowScene: scene)
                shield.windowLevel = .alert + 1
                shield.rootViewController = UIHostingController(rootView: AppLockScreen(lock: lock))
                shield.backgroundColor = .systemBackground
                self.shield = shield
            }
            shield?.overrideUserInterfaceStyle = appearanceMode.uiInterfaceStyle
            if isPresented, shield?.isHidden == true {
                previousKeyWindow = scene.windows.first(where: \.isKeyWindow)
                shield?.makeKeyAndVisible()
            } else if !isPresented {
                if shield?.isKeyWindow == true { previousKeyWindow?.makeKey() }
                shield?.isHidden = true
                previousKeyWindow = nil
            }
        }
    }
}

private extension AppAppearanceMode {
    var uiInterfaceStyle: UIUserInterfaceStyle {
        switch self {
        case .system:
            .unspecified
        case .light:
            .light
        case .dark:
            .dark
        }
    }
}

private struct AppLockScreen: View {
    @ObservedObject var lock: AppLockService
    @AppStorage(AppAppearanceSettingsKey.colorScheme) private var colorScheme = AppAppearanceMode.system.rawValue

    private var appearanceMode: AppAppearanceMode {
        AppAppearanceMode(rawValue: colorScheme) ?? .system
    }

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "lock.fill").font(.largeTitle).accessibilityHidden(true)
            Text("PicaX 已锁定").font(.title2.bold())
            if !lock.isObscured {
                if lock.isAuthenticating {
                    ProgressView("正在验证身份")
                } else {
                    Button("解锁") { Task { await lock.unlock() } }.buttonStyle(.borderedProminent)
                }
                if let message = lock.errorMessage { Text(message).font(.footnote).foregroundStyle(.secondary) }
            }
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(uiColor: .systemBackground).ignoresSafeArea())
        .preferredColorScheme(appearanceMode.colorScheme)
        .privacySensitive()
    }
}
#elseif os(macOS)
import AppKit

private struct MacOSAppLockProtectionModifier: ViewModifier {
    @ObservedObject private var lock = AppLockService.shared
    @AppStorage(AppAppearanceSettingsKey.colorScheme) private var colorScheme = AppAppearanceMode.system.rawValue

    private var appearanceMode: AppAppearanceMode {
        AppAppearanceMode(rawValue: colorScheme) ?? .system
    }

    func body(content: Content) -> some View {
        content
            .overlay {
                if lock.shieldsContent {
                    MacOSAppLockOverlay(lock: lock, appearanceMode: appearanceMode)
                        .transition(.opacity)
                }
            }
            .animation(.easeInOut(duration: 0.18), value: lock.shieldsContent)
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in
                lock.applicationDidResignActive()
            }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                lock.applicationDidBecomeActive()
            }
    }
}

private struct MacOSAppLockOverlay: View {
    @ObservedObject var lock: AppLockService
    let appearanceMode: AppAppearanceMode

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: "lock.fill")
                .font(.system(size: 40))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)

            Text("PicaX 已锁定")
                .font(.title2.bold())

            if !lock.isObscured {
                if lock.isAuthenticating {
                    ProgressView("正在验证身份")
                } else {
                    Button("使用触控 ID 或密码解锁") {
                        Task { await lock.unlock() }
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .keyboardShortcut(.defaultAction)
                }
                if let message = lock.errorMessage {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 320)
                }
            }
        }
        .padding(36)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.ultraThickMaterial)
        .preferredColorScheme(appearanceMode.colorScheme)
        .privacySensitive()
    }
}
#endif
