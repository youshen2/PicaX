#if os(iOS)
import Foundation
import UserNotifications

#if canImport(ActivityKit)
import ActivityKit
#endif

@MainActor
final class DownloadProgressPresentationService {
    private static let progressNotificationID = "picax.download.progress"
    private static let notificationThreadID = "picax.downloads"
    private static let activityID = "picax.download.progress"
    private static let liveActivityMinimumUpdateInterval: TimeInterval = 0.5

    private let defaults: UserDefaults
    private let notificationCenter: UNUserNotificationCenter
    private var lastNotificationSnapshot: DownloadProgressPresentationSnapshot?
    private var lastNotificationDate = Date.distantPast
    private var pendingNotificationSnapshot: DownloadProgressPresentationSnapshot?
    private var scheduledNotificationTask: Task<Void, Never>?
    private var lastActivitySnapshot: DownloadProgressPresentationSnapshot?
    private var lastActivityUpdateDate = Date.distantPast
    private var pendingActivitySnapshot: DownloadProgressPresentationSnapshot?
    private var scheduledActivityUpdateTask: Task<Void, Never>?
    private var isRequestingActivity = false

    #if canImport(ActivityKit)
    @available(iOS 16.1, *)
    private typealias DownloadActivity = Activity<PicaXDownloadActivityAttributes>
    private var lastPublishedActivityStateStorage: Any?
    #endif

    init(
        defaults: UserDefaults = .standard,
        notificationCenter: UNUserNotificationCenter = .current()
    ) {
        self.defaults = defaults
        self.notificationCenter = notificationCenter
    }

    func update(tasks: [ComicDownloadTask]) {
        let snapshot = DownloadProgressPresentationSnapshot(tasks: tasks)

        if defaults.bool(forKey: DownloadSettingsKey.showsProgressNotifications) {
            updateNotification(snapshot: snapshot)
        } else {
            clearNotification()
        }

        if defaults.bool(forKey: DownloadSettingsKey.showsProgressLiveActivity) {
            updateLiveActivity(snapshot: snapshot)
        } else {
            endLiveActivity()
        }
    }

    private func updateNotification(snapshot: DownloadProgressPresentationSnapshot?) {
        pendingNotificationSnapshot = snapshot

        guard let snapshot else {
            clearNotification()
            return
        }

        let updateInterval = notificationUpdateInterval
        let elapsed = Date().timeIntervalSince(lastNotificationDate)
        let shouldPresentImmediately = lastNotificationSnapshot == nil
            || lastNotificationSnapshot?.activeTaskID != snapshot.activeTaskID
            || elapsed >= updateInterval

        if shouldPresentImmediately {
            scheduledNotificationTask?.cancel()
            scheduledNotificationTask = nil
            presentPendingNotification()
        } else if scheduledNotificationTask == nil {
            let delay = max(updateInterval - elapsed, 0.2)
            scheduledNotificationTask = Task { [weak self] in
                try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                self?.presentPendingNotification()
            }
        }
    }

    private func presentPendingNotification() {
        scheduledNotificationTask = nil
        guard let snapshot = pendingNotificationSnapshot else {
            clearNotification()
            return
        }

        pendingNotificationSnapshot = nil
        lastNotificationSnapshot = snapshot
        lastNotificationDate = Date()

        Task {
            guard await notificationAuthorizationAllowsPresentation() else { return }
            let content = UNMutableNotificationContent()
            content.title = "下载进度 \(snapshot.progressText)"
            content.subtitle = snapshot.title
            content.body = snapshot.notificationBody
            content.threadIdentifier = Self.notificationThreadID
            content.targetContentIdentifier = Self.progressNotificationID
            content.relevanceScore = min(max(snapshot.progress, 0), 1)

            if #available(iOS 15.0, *) {
                content.interruptionLevel = .passive
            }

            let request = UNNotificationRequest(
                identifier: Self.progressNotificationID,
                content: content,
                trigger: nil
            )
            notificationCenter.removeDeliveredNotifications(withIdentifiers: [Self.progressNotificationID])
            try? await notificationCenter.add(request)
        }
    }

    private func clearNotification() {
        pendingNotificationSnapshot = nil
        scheduledNotificationTask?.cancel()
        scheduledNotificationTask = nil
        lastNotificationSnapshot = nil
        notificationCenter.removePendingNotificationRequests(withIdentifiers: [Self.progressNotificationID])
        notificationCenter.removeDeliveredNotifications(withIdentifiers: [Self.progressNotificationID])
    }

    private func notificationAuthorizationAllowsPresentation() async -> Bool {
        let settings = await notificationCenter.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined:
            return (try? await notificationCenter.requestAuthorization(options: [.alert])) == true
        case .denied:
            return false
        @unknown default:
            return false
        }
    }

    private var notificationUpdateInterval: TimeInterval {
        let storedValue = defaults.object(forKey: DownloadSettingsKey.progressNotificationUpdateIntervalSeconds) == nil
            ? DownloadSettingsKey.defaultProgressNotificationUpdateIntervalSeconds
            : defaults.integer(forKey: DownloadSettingsKey.progressNotificationUpdateIntervalSeconds)
        return TimeInterval(min(max(storedValue, 1), 60))
    }

    private func updateLiveActivity(snapshot: DownloadProgressPresentationSnapshot?) {
        #if canImport(ActivityKit)
        guard #available(iOS 16.1, *) else { return }

        pendingActivitySnapshot = snapshot

        guard let snapshot else {
            scheduledActivityUpdateTask?.cancel()
            scheduledActivityUpdateTask = nil
            Task {
                await endLiveActivityIfAvailable()
            }
            return
        }

        let nextState = makeLiveActivityContentState(from: snapshot)
        let previousState = lastPublishedActivityStateStorage as? PicaXDownloadActivityAttributes.ContentState
        let hasActiveActivity = !DownloadActivity.activities.isEmpty

        if hasActiveActivity, previousState == nextState {
            return
        }

        let elapsed = Date().timeIntervalSince(lastActivityUpdateDate)
        let shouldPresentImmediately = !hasActiveActivity
            || previousState == nil
            || lastActivitySnapshot?.activeTaskID != snapshot.activeTaskID
            || previousState?.phase != nextState.phase
            || previousState?.accentTone != nextState.accentTone
            || previousState?.compactTrailingStyle != nextState.compactTrailingStyle
            || previousState?.hidesTitleForPrivacy != nextState.hidesTitleForPrivacy
            || nextState.progressPercent >= 100
            || elapsed >= Self.liveActivityMinimumUpdateInterval

        if shouldPresentImmediately {
            scheduledActivityUpdateTask?.cancel()
            scheduledActivityUpdateTask = nil
            presentPendingLiveActivity()
        } else if scheduledActivityUpdateTask == nil {
            let delay = max(Self.liveActivityMinimumUpdateInterval - elapsed, 0.1)
            scheduledActivityUpdateTask = Task { [weak self] in
                try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                guard !Task.isCancelled else { return }
                self?.presentPendingLiveActivity()
            }
        }
        #endif
    }

    #if canImport(ActivityKit)
    @available(iOS 16.1, *)
    private func presentPendingLiveActivity() {
        scheduledActivityUpdateTask = nil
        guard let snapshot = pendingActivitySnapshot else {
            Task {
                await endLiveActivityIfAvailable()
            }
            return
        }

        let state = makeLiveActivityContentState(from: snapshot)
        let previousState = lastPublishedActivityStateStorage as? PicaXDownloadActivityAttributes.ContentState
        if !DownloadActivity.activities.isEmpty, previousState == state {
            pendingActivitySnapshot = nil
            return
        }

        pendingActivitySnapshot = nil
        lastActivitySnapshot = snapshot
        lastPublishedActivityStateStorage = state
        lastActivityUpdateDate = Date()

        Task {
            if let activity = DownloadActivity.activities.first {
                if #available(iOS 16.2, *) {
                    await activity.update(ActivityContent(state: state, staleDate: nil))
                } else {
                    await activity.update(using: state)
                }
                return
            }

            guard !isRequestingActivity else { return }
            guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }

            isRequestingActivity = true
            defer { isRequestingActivity = false }

            let attributes = PicaXDownloadActivityAttributes(activityID: Self.activityID)
            if #available(iOS 16.2, *) {
                _ = try? DownloadActivity.request(
                    attributes: attributes,
                    content: ActivityContent(state: state, staleDate: nil),
                    pushType: nil
                )
            } else {
                _ = try? DownloadActivity.request(
                    attributes: attributes,
                    contentState: state,
                    pushType: nil
                )
            }
        }
    }

    @available(iOS 16.1, *)
    private func makeLiveActivityContentState(
        from snapshot: DownloadProgressPresentationSnapshot
    ) -> PicaXDownloadActivityAttributes.ContentState {
        let phase: PicaXDownloadActivityAttributes.Phase = if snapshot.isQueuedOnly {
            .queued
        } else if snapshot.isPreparing {
            .preparing
        } else {
            .downloading
        }

        return PicaXDownloadActivityAttributes.ContentState(
            title: snapshot.title,
            detail: snapshot.statusText,
            progress: snapshot.progress,
            completedUnitCount: snapshot.completedUnitCount,
            totalUnitCount: snapshot.totalUnitCount,
            currentPageIndex: snapshot.currentPageIndex,
            currentPageCount: snapshot.currentPageCount,
            activeTaskCount: snapshot.activeTaskCount,
            queuedTaskCount: snapshot.queuedTaskCount,
            phase: phase,
            accentTone: resolvedAccentTone(for: snapshot.platform),
            compactTrailingStyle: resolvedCompactTrailingStyle(),
            hidesTitleForPrivacy: defaults.bool(forKey: DownloadSettingsKey.liveActivityHidesComicTitle)
        )
    }

    @available(iOS 16.1, *)
    private func resolvedCompactTrailingStyle() -> PicaXDownloadActivityAttributes.CompactTrailingStyle {
        let rawValue = defaults.string(forKey: DownloadSettingsKey.liveActivityCompactStyle)
            ?? DownloadSettingsKey.defaultLiveActivityCompactStyle
        let setting = DownloadLiveActivityCompactStyle(rawValue: rawValue) ?? .percentage
        switch setting {
        case .percentage:
            return .percentage
        case .unitProgress:
            return .unitProgress
        case .queueCount:
            return .queueCount
        }
    }

    @available(iOS 16.1, *)
    private func resolvedAccentTone(for platform: ComicPlatform) -> PicaXDownloadActivityAttributes.AccentTone {
        let rawValue = defaults.string(forKey: DownloadSettingsKey.liveActivityAccentStyle)
            ?? DownloadSettingsKey.defaultLiveActivityAccentStyle
        let setting = DownloadLiveActivityAccentStyle(rawValue: rawValue) ?? .system
        guard setting == .platform else {
            return .system
        }
        switch platform {
        case .picacg:
            return .pink
        case .jmComic:
            return .orange
        case .nhentai:
            return .red
        case .eHentai:
            return .purple
        case .hitomi:
            return .blue
        case .local:
            return .indigo
        case .copyManga:
            return .indigo
        case .htManga:
            return .teal
        }
    }
    #endif

    private func endLiveActivity() {
        #if canImport(ActivityKit)
        guard #available(iOS 16.1, *) else { return }
        pendingActivitySnapshot = nil
        scheduledActivityUpdateTask?.cancel()
        scheduledActivityUpdateTask = nil
        Task {
            await endLiveActivityIfAvailable()
        }
        #endif
    }

    #if canImport(ActivityKit)
    @available(iOS 16.1, *)
    private func endLiveActivityIfAvailable() async {
        let hidesTitle = defaults.bool(forKey: DownloadSettingsKey.liveActivityHidesComicTitle)
        let compactStyle = resolvedCompactTrailingStyle()
        let state: PicaXDownloadActivityAttributes.ContentState
        if let snapshot = lastActivitySnapshot {
            state = PicaXDownloadActivityAttributes.ContentState(
                title: snapshot.title,
                detail: "下载已完成",
                progress: 1,
                completedUnitCount: snapshot.totalUnitCount,
                totalUnitCount: snapshot.totalUnitCount,
                currentPageIndex: snapshot.currentPageCount,
                currentPageCount: snapshot.currentPageCount,
                activeTaskCount: 0,
                queuedTaskCount: 0,
                phase: .completed,
                accentTone: resolvedAccentTone(for: snapshot.platform),
                compactTrailingStyle: compactStyle,
                hidesTitleForPrivacy: hidesTitle
            )
        } else {
            state = PicaXDownloadActivityAttributes.ContentState(
                title: "下载已结束",
                detail: "没有正在进行的下载任务",
                progress: 1,
                completedUnitCount: 1,
                totalUnitCount: 1,
                activeTaskCount: 0,
                queuedTaskCount: 0,
                phase: .completed,
                accentTone: .system,
                compactTrailingStyle: compactStyle,
                hidesTitleForPrivacy: hidesTitle
            )
        }
        for activity in DownloadActivity.activities {
            if #available(iOS 16.2, *) {
                let content = ActivityContent(state: state, staleDate: nil)
                await activity.end(content, dismissalPolicy: .immediate)
            } else {
                await activity.end(using: state, dismissalPolicy: .immediate)
            }
        }
        lastActivitySnapshot = nil
        lastPublishedActivityStateStorage = nil
    }
    #endif
}

private struct DownloadProgressPresentationSnapshot: Equatable {
    let activeTaskID: String
    let platform: ComicPlatform
    let title: String
    let statusText: String
    let progress: Double
    let completedUnitCount: Int
    let totalUnitCount: Int
    let currentPageIndex: Int
    let currentPageCount: Int
    let activeTaskCount: Int
    let queuedTaskCount: Int
    let isPreparing: Bool
    let isQueuedOnly: Bool

    init?(tasks: [ComicDownloadTask]) {
        let visibleTasks = tasks.filter { task in
            task.status == .downloading || task.status == .queued
        }
        guard !visibleTasks.isEmpty else { return nil }

        let preferredTask = visibleTasks.first(where: { $0.status == .downloading }) ?? visibleTasks[0]
        activeTaskID = preferredTask.id
        platform = preferredTask.item.platform
        title = preferredTask.item.title
        statusText = preferredTask.statusText
        currentPageIndex = preferredTask.currentPageIndex
        currentPageCount = preferredTask.currentPageCount
        activeTaskCount = visibleTasks.filter { $0.status == .downloading }.count
        queuedTaskCount = visibleTasks.filter { $0.status == .queued }.count
        isQueuedOnly = preferredTask.status == .queued
        isPreparing = preferredTask.status == .downloading
            && (preferredTask.needsChapterResolution
                || (preferredTask.currentPageCount == 0 && preferredTask.completedChapterIndexes.isEmpty))

        let completedUnits = visibleTasks.reduce(0.0) { result, task in
            result + Double(task.completedChapterIndexes.count) + Self.currentPageProgress(for: task)
        }
        let totalUnits = visibleTasks.reduce(0) { result, task in
            result + max(task.chapterIndexes.count, 1)
        }

        completedUnitCount = min(Int(floor(completedUnits)), max(totalUnits, 1))
        totalUnitCount = max(totalUnits, 1)
        progress = min(max(completedUnits / Double(max(totalUnits, 1)), 0), 1)
    }

    var queueText: String {
        var parts = queueStatusParts
        parts.append(progressText)
        return parts.joined(separator: " · ")
    }

    var queueStatusText: String {
        queueStatusParts.joined(separator: " · ")
    }

    var notificationBody: String {
        var parts = [statusText]
        if let chapterProgressText {
            parts.append(chapterProgressText)
        }
        parts.append(contentsOf: queueStatusParts)
        return parts.joined(separator: " · ")
    }

    var progressText: String {
        "\(Int((progress * 100).rounded()))%"
    }

    var chapterProgressText: String? {
        guard totalUnitCount > 1 else { return nil }
        return "\(completedUnitCount)/\(totalUnitCount) 章"
    }

    private var queueStatusParts: [String] {
        var parts: [String] = []
        if activeTaskCount > 0 {
            parts.append("\(activeTaskCount) 个下载中")
        }
        if queuedTaskCount > 0 {
            parts.append("\(queuedTaskCount) 个等待")
        }
        return parts
    }

    private static func currentPageProgress(for task: ComicDownloadTask) -> Double {
        guard task.status == .downloading, task.currentPageCount > 0 else {
            return 0
        }
        return min(max(Double(task.currentPageIndex) / Double(task.currentPageCount), 0), 1)
    }
}
#endif
