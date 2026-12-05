import Combine
import Foundation
import SwiftUI

enum MacOSAppCommand: Identifiable, Equatable {
    case openLink
    case openJMComicID
    case importLocalComic
    case focusSearch
    case checkForUpdates
    case showReleaseNotes

    var id: String {
        switch self {
        case .openLink: "openLink"
        case .openJMComicID: "openJMComicID"
        case .importLocalComic: "importLocalComic"
        case .focusSearch: "focusSearch"
        case .checkForUpdates: "checkForUpdates"
        case .showReleaseNotes: "showReleaseNotes"
        }
    }
}

enum MacOSReaderWindowPayload {
    case online(detail: ComicDetailInfo, chapterIndex: Int, ignoresHistoryProgress: Bool)
    case downloaded(request: DownloadedComicReaderRequest)
    case readingList(request: ReadingListRequest)

    var windowTitle: String {
        switch self {
        case .online(let detail, _, _):
            detail.item.title
        case .downloaded(let request):
            request.record.item.title
        case .readingList(let request):
            request.title
        }
    }
}

struct MacOSDetailWindowPayload {
    let item: ComicListItem
}

@MainActor
final class MacOSAppRouter: ObservableObject {
    @Published var selectedDestination: MacOSSidebarDestination
    @Published var pendingCommand: MacOSAppCommand?
    @Published var pendingComicDetailToOpen: ComicListItem?
    @Published var searchFocusNonce = 0
    @Published var readerWindowCount = 0

    private var readerPayloads: [UUID: MacOSReaderWindowPayload] = [:]
    private var detailPayloads: [UUID: MacOSDetailWindowPayload] = [:]

    init(defaults: UserDefaults = .standard) {
        let savedTabRaw = defaults.string(forKey: AppBehaviorSettingsKey.defaultLaunchTab) ?? ""
        let initialTab = AppTab(rawValue: savedTabRaw) ?? .home
        selectedDestination = MacOSSidebarDestination.from(appTab: initialTab)
    }

    func navigate(to destination: MacOSSidebarDestination) {
        selectedDestination = destination
        if destination == .search {
            searchFocusNonce += 1
        }
    }

    func trigger(_ command: MacOSAppCommand) {
        if command == .focusSearch {
            selectedDestination = .search
            searchFocusNonce += 1
            return
        }
        pendingCommand = command
    }

    func consumeCommand() -> MacOSAppCommand? {
        defer { pendingCommand = nil }
        return pendingCommand
    }

    func registerReader(_ payload: MacOSReaderWindowPayload) -> UUID {
        let id = UUID()
        readerPayloads[id] = payload
        readerWindowCount = readerPayloads.count
        return id
    }

    func readerPayload(for id: UUID) -> MacOSReaderWindowPayload? {
        readerPayloads[id]
    }

    func removeReader(_ id: UUID) {
        readerPayloads.removeValue(forKey: id)
        readerWindowCount = readerPayloads.count
    }

    func registerDetail(_ item: ComicListItem) -> UUID {
        let id = UUID()
        detailPayloads[id] = MacOSDetailWindowPayload(item: item)
        return id
    }

    func detailPayload(for id: UUID) -> MacOSDetailWindowPayload? {
        detailPayloads[id]
    }

    func removeDetail(_ id: UUID) {
        detailPayloads.removeValue(forKey: id)
    }
}

struct MacOSReaderFocusedActions {
    let title: String
    let canLoadPreviousChapter: Bool
    let canLoadNextChapter: Bool
    let isAutoPaging: Bool
    let isUIHidden: Bool
    let onPreviousPage: () -> Void
    let onNextPage: () -> Void
    let onPreviousChapter: () -> Void
    let onNextChapter: () -> Void
    let onToggleUI: () -> Void
    let onToggleAutoPaging: () -> Void
    let onShowChapters: () -> Void
    let onShowBookmarks: () -> Void
    let onShowQuickSettings: () -> Void
    let onToggleDualPage: () -> Void
    let onZoomIn: () -> Void
    let onZoomOut: () -> Void
    let onResetZoom: () -> Void
}

private struct MacOSReaderFocusedActionsKey: FocusedValueKey {
    typealias Value = MacOSReaderFocusedActions
}

extension FocusedValues {
    var macOSReaderActions: MacOSReaderFocusedActions? {
        get { self[MacOSReaderFocusedActionsKey.self] }
        set { self[MacOSReaderFocusedActionsKey.self] = newValue }
    }
}

extension Notification.Name {
    static let picaxMacOSReaderZoomIn = Notification.Name("picax.macos.reader.zoomIn")
    static let picaxMacOSReaderZoomOut = Notification.Name("picax.macos.reader.zoomOut")
    static let picaxMacOSReaderResetZoom = Notification.Name("picax.macos.reader.resetZoom")
}
