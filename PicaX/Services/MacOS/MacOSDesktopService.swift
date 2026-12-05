#if os(macOS)
import AppKit
import Foundation
import SwiftUI

@MainActor
enum MacOSDesktopService {
    static func updateDockBadge(
        modeRawValue: String,
        activeDownloads: Int,
        unreadFollowUpdates: Int
    ) {
        let mode = MacOSDockBadgeMode(rawValue: modeRawValue) ?? .automatic
        NSApp.dockTile.badgeLabel = mode.badgeLabel(
            activeDownloads: activeDownloads,
            unreadFollowUpdates: unreadFollowUpdates
        )
    }

    static func revealInFinder(_ url: URL) {
        let fileManager = FileManager.default
        if fileManager.fileExists(atPath: url.path) {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } else {
            let parent = url.deletingLastPathComponent()
            if fileManager.fileExists(atPath: parent.path) {
                NSWorkspace.shared.open(parent)
            }
        }
    }

    static func openDirectoryInFinder(_ url: URL) {
        let fileManager = FileManager.default
        if !fileManager.fileExists(atPath: url.path) {
            try? fileManager.createDirectory(at: url, withIntermediateDirectories: true)
        }
        NSWorkspace.shared.open(url)
    }

    static func toggleKeyWindowFullScreen() {
        NSApp.keyWindow?.toggleFullScreen(nil)
    }

    static func setKeyWindowFloating(_ isFloating: Bool) {
        guard let window = NSApp.keyWindow else { return }
        window.level = isFloating ? .floating : .normal
    }
}

@MainActor
enum MacOSDisplaySleepKeeper {
    private static var activeTokens = Set<UUID>()
    private static var activityToken: NSObjectProtocol?

    static func acquire(token: UUID) {
        guard activeTokens.insert(token).inserted else { return }
        if activityToken == nil {
            activityToken = ProcessInfo.processInfo.beginActivity(
                options: [.idleDisplaySleepDisabled, .userInitiatedAllowingIdleSystemSleep],
                reason: "PicaX Comic Reading"
            )
        }
    }

    static func release(token: UUID) {
        guard activeTokens.remove(token) != nil else { return }
        if activeTokens.isEmpty, let token = activityToken {
            ProcessInfo.processInfo.endActivity(token)
            activityToken = nil
        }
    }
}

struct MacOSWindowAccessor: NSViewRepresentable {
    let onResolve: (NSWindow) -> Void

    func makeNSView(context: Context) -> WindowObserverView {
        let view = WindowObserverView()
        view.onResolve = onResolve
        return view
    }

    func updateNSView(_ nsView: WindowObserverView, context: Context) {
        nsView.onResolve = onResolve
        if let window = nsView.window {
            onResolve(window)
        }
    }

    final class WindowObserverView: NSView {
        var onResolve: ((NSWindow) -> Void)?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let window {
                onResolve?(window)
            }
        }
    }
}
#endif
