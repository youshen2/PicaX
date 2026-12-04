import SwiftUI
#if os(iOS)
import WatchConnectivity
#endif

#if os(iOS)
struct WatchConnectivitySettingsView: View {
    @EnvironmentObject private var platformAccounts: PlatformAccountService
    @EnvironmentObject private var watchSync: PhoneWatchAccountSyncService

    @AppStorage(WatchConnectivitySettingsKey.syncsReadingHistory) private var syncsReadingHistory = true
    @AppStorage(WatchConnectivitySettingsKey.syncsLocalFavorites) private var syncsLocalFavorites = true
    @AppStorage(WatchConnectivitySettingsKey.syncsReadLater) private var syncsReadLater = true

    @State private var toastMessage: PicaxToastMessage?

    var body: some View {
        List {
            Section {
                LabeledContent("会话状态", value: activationStateTitle)
                LabeledContent("手表配对", value: watchSync.isPaired ? "已配对" : "未配对")
                LabeledContent("Watch 应用", value: watchSync.isWatchAppInstalled ? "已安装" : "未安装")
                LabeledContent("实时连接", value: watchSync.isReachable ? "已连接" : "离线（后台传输）")

                if let lastSyncedAt = watchSync.lastSyncedAt {
                    LabeledContent(
                        "最近同步",
                        value: lastSyncedAt.formatted(date: .abbreviated, time: .shortened)
                    )
                }

                if let errorMessage = watchSync.lastErrorMessage, !errorMessage.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("最近错误")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(errorMessage)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }

                Button {
                    triggerManualSync()
                } label: {
                    Label("立即同步", systemImage: "arrow.triangle.2.circlepath")
                }
                .disabled(!watchSync.isSupported || !watchSync.isPaired || !watchSync.isWatchAppInstalled)
            } header: {
                Text("连接状态")
            } footer: {
                Text("未安装 Watch 端应用或未配对 Apple Watch 时无法推送同步数据。")
            }

            Section {
                Toggle("阅读记录同步", isOn: $syncsReadingHistory)
                Toggle("本地收藏同步", isOn: $syncsLocalFavorites)
                Toggle("稍后再读同步", isOn: $syncsReadLater)
            } header: {
                Text("同步内容")
            } footer: {
                Text("平台账号始终由 iPhone 同步给手表；漫画列表和平台内容仍由手表端独立请求。关闭某项后，该内容不会继续推送给手表。")
            }
        }
        .picaxInsetGroupedListStyle()
        .navigationTitle("Watch 互联")
        .picaxHidesTabBar()
        .picaxToast($toastMessage)
        .onAppear {
            watchSync.activate()
        }
    }

    private var activationStateTitle: String {
        guard watchSync.isSupported else { return "不支持" }
        switch watchSync.activationState {
        case .activated:
            return "已激活"
        case .inactive:
            return "非活跃"
        case .notActivated:
            return "未激活"
        @unknown default:
            return "未知"
        }
    }

    private func triggerManualSync() {
        AppHaptics.lightImpact()
        watchSync.sync(
            platformAccountService: platformAccounts,
            syncsLocalFavorites: syncsLocalFavorites,
            syncsReadLater: syncsReadLater,
            syncsReadingHistory: syncsReadingHistory
        )
        toastMessage = PicaxToastMessage("已触发手表同步", systemImage: "applewatch.radiowaves.left.and.right")
    }
}
#endif

struct NetworkSettingsView: View {
    var body: some View {
        AppProxySettingsPage(settings: AppProxySettings.shared)
    }
}
