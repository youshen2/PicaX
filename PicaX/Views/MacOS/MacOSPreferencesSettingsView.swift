#if os(macOS)
import SwiftUI

struct MacOSPreferencesSettingsView: View {
    @EnvironmentObject private var downloadService: DownloadService
    @EnvironmentObject private var downloadTaskStore: DownloadTaskStore
    @EnvironmentObject private var followUpdates: FollowUpdatesService

    @AppStorage(MacOSSettingsKey.opensReaderInStandaloneWindow) private var opensReaderInStandaloneWindow = true
    @AppStorage(MacOSSettingsKey.readerWindowFloatingByDefault) private var readerWindowFloatingByDefault = false
    @AppStorage(MacOSSettingsKey.scrollWheelZoomEnabled) private var scrollWheelZoomEnabled = true
    @AppStorage(MacOSSettingsKey.showsLibrarySectionInSidebar) private var showsLibrarySectionInSidebar = true
    @AppStorage(MacOSSettingsKey.dockBadgeMode) private var dockBadgeModeRaw = MacOSDockBadgeMode.automatic.rawValue
    @AppStorage(MacOSSettingsKey.supportsWindowDragDrop) private var supportsWindowDragDrop = true
    @AppStorage(ReaderSettingsKey.keepsScreenAwake) private var keepsScreenAwake = false

    private var selectedDockBadgeMode: MacOSDockBadgeMode {
        MacOSDockBadgeMode(rawValue: dockBadgeModeRaw) ?? .automatic
    }

    var body: some View {
        List {
            Section {
                Toggle("在独立窗口中打开阅读器", isOn: $opensReaderInStandaloneWindow)
                Toggle("阅读器独立窗口默认置顶", isOn: $readerWindowFloatingByDefault)
                    .disabled(!opensReaderInStandaloneWindow)
                Toggle("阅读器支持 Option + 滚轮缩放", isOn: $scrollWheelZoomEnabled)
                Toggle("阅读时保持显示器常亮", isOn: $keepsScreenAwake)
            } header: {
                Text("窗口与阅读器")
            } footer: {
                Text("开启独立阅读窗口后，可以同时并排阅读多部漫画，并在阅读器工具栏中随时切换窗口置顶或进入原生全屏。阅读器内还支持触控板捏合、双击与 ⌘+ / ⌘- / ⌘0 缩放。")
            }

            Section {
                Toggle("侧边栏显示“资料库”快捷分组", isOn: $showsLibrarySectionInSidebar)

                Picker("程序坞图标角标", selection: $dockBadgeModeRaw) {
                    ForEach(MacOSDockBadgeMode.allCases) { mode in
                        Text(mode.title).tag(mode.rawValue)
                    }
                }

                Toggle("拖放文件或链接到窗口自动处理", isOn: $supportsWindowDragDrop)
            } header: {
                Text("侧边栏与桌面集成")
            } footer: {
                Text("\(selectedDockBadgeMode.description) 拖放支持直接将 ZIP、CBZ、PDF 文件导入本地书库，或拖入受支持的漫画网址直接打开详情。")
            }

            Section {
                Button {
                    if let downloadsURL = downloadService.downloadsRootDirectoryURL() {
                        MacOSDesktopService.openDirectoryInFinder(downloadsURL)
                    }
                } label: {
                    Label("在访达中打开下载目录", systemImage: "folder")
                }

                Button {
                    MacOSDesktopService.openDirectoryInFinder(ImageCacheService.cacheDirectoryURL)
                } label: {
                    Label("在访达中打开图片缓存目录", systemImage: "photo.stack")
                }
            } header: {
                Text("本地目录")
            } footer: {
                Text("可直接在访达中浏览离线漫画文件或检查磁盘缓存占用。")
            }

            Section {
                SettingsValueRow(title: "切换浏览页", value: "⌘1 – ⌘5")
                SettingsValueRow(title: "切换资料库页", value: "⌥⌘1 – ⌥⌘5")
                SettingsValueRow(title: "聚焦搜索", value: "⌘F")
                SettingsValueRow(title: "打开漫画链接 / JM 车牌号", value: "⌘L / ⇧⌘L")
                SettingsValueRow(title: "导入本地漫画", value: "⌘I")
                SettingsValueRow(title: "阅读翻页与翻章", value: "方向键 / [ / ]")
                SettingsValueRow(title: "阅读缩放与重置", value: "⌘+ / ⌘- / ⌘0")
                SettingsValueRow(title: "应用设置 / 立即锁定", value: "⌘, / ⌃⌘L")
            } header: {
                Text("常用快捷键")
            }
        }
        .picaxInsetGroupedListStyle()
        .navigationTitle("macOS 专属")
        .onChange(of: dockBadgeModeRaw) { newValue in
            let activeDownloads = downloadTaskStore.tasks.filter {
                $0.status == .downloading || $0.status == .queued
            }.count
            let unreadUpdates = followUpdates.isEnabled ? followUpdates.updatedCount : 0
            MacOSDesktopService.updateDockBadge(
                modeRawValue: newValue,
                activeDownloads: activeDownloads,
                unreadFollowUpdates: unreadUpdates
            )
        }
    }
}
#endif
