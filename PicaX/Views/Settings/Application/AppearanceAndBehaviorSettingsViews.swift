import SwiftUI

struct AppDisplaySettingsView: View {
    @AppStorage(AppAppearanceSettingsKey.colorScheme) private var colorScheme = AppAppearanceMode.system.rawValue
    @AppStorage(AppAppearanceSettingsKey.usesSmoothComicDetailTransitions) private var usesSmoothComicDetailTransitions = true
    @AppStorage(AppAppearanceSettingsKey.usesAdaptiveWideLayout) private var usesAdaptiveWideLayout = true
    @AppStorage(AppAppearanceSettingsKey.allowsAdaptiveVerticalBars) private var allowsAdaptiveVerticalBars = true

    #if os(iOS)
    private var supportsSmoothComicDetailTransitions: Bool {
        if #available(iOS 18.0, *) {
            true
        } else {
            false
        }
    }
    #endif

    var body: some View {
        List {
            Section {
                Picker("显示模式", selection: $colorScheme) {
                    ForEach(AppAppearanceMode.allCases) { mode in
                        Text(mode.title)
                            .tag(mode.rawValue)
                    }
                }
                .pickerStyle(.segmented)
            } footer: {
                Text("选择后会应用到整个应用。")
            }

            #if os(iOS)
            Section {
                Toggle("漫画详情平滑过渡", isOn: $usesSmoothComicDetailTransitions)
                    .disabled(!supportsSmoothComicDetailTransitions)
            } header: {
                Text("页面过渡")
            } footer: {
                Text("开启后，打开漫画详情时会从所选内容平滑缩放。此设置仅影响漫画详情，且需要 iOS 18 或更高版本。")
            }

            Section {
                Toggle("折叠屏与大屏分栏布局", isOn: $usesAdaptiveWideLayout)
                Toggle("允许系统侧边竖向导航栏", isOn: $allowsAdaptiveVerticalBars)
            } header: {
                Text("折叠屏与大屏（iPhone Duo）")
            } footer: {
                Text("展开 iPhone Duo 内屏或处于横屏/书本折叠姿态时，自动在漫画详情启用双栏布局、瀑布流避让折痕，并配合系统将导航栏与标签栏移至侧边以释放纵向阅读空间。")
            }
            #elseif os(macOS)
            Section {
                Toggle("宽屏双栏详情布局", isOn: $usesAdaptiveWideLayout)
            } header: {
                Text("窗口布局")
            } footer: {
                Text("开启后，当窗口宽度足够时，漫画详情页会自动以左右双栏展示基本信息与章节、标签、相关推荐。")
            }
            #endif
        }
        .picaxInsetGroupedListStyle()
        .navigationTitle("显示")
        .picaxHidesTabBar()
    }
}

struct AppBehaviorSettingsView: View {
    @AppStorage(AppBehaviorSettingsKey.defaultLaunchTab) private var defaultLaunchTabRaw = AppTab.home.rawValue
    @AppStorage(AppBehaviorSettingsKey.checksClipboardForComicLinks) private var checksClipboardForComicLinks = false
    @AppStorage(AppBehaviorSettingsKey.checksClipboardOnlyOnLaunch) private var checksClipboardOnlyOnLaunch = false
    @AppStorage(AppBehaviorSettingsKey.checksUpdatesOnLaunch) private var checksUpdatesOnLaunch = true
    @AppStorage(AppBehaviorSettingsKey.marksImageContentAsSensitive) private var marksImageContentAsSensitive = false
    @AppStorage(AppBehaviorSettingsKey.hapticsEnabled) private var hapticsEnabled = true

    var body: some View {
        List {
            Section {
                Picker("默认启动页面", selection: $defaultLaunchTabRaw) {
                    ForEach(AppTab.allCases) { tab in
                        Label(tab.title, systemImage: tab.systemImage)
                            .tag(tab.rawValue)
                    }
                }
            } footer: {
                #if os(macOS)
                Text("下次启动应用时默认打开的侧边栏页面。")
                #else
                Text("下次启动应用时默认打开的底部标签页。")
                #endif
            }

            Section {
                Toggle("检查剪贴板链接", isOn: $checksClipboardForComicLinks)

                if checksClipboardForComicLinks {
                    Toggle("仅启动应用时检查", isOn: $checksClipboardOnlyOnLaunch)
                }

                Toggle("启动时检查更新", isOn: $checksUpdatesOnLaunch)
            } footer: {
                Text("剪贴板检查会提示打开支持链接或 JM 车牌号。启动更新检查只会在发现新版本时提示，检查失败不会打断启动。")
            }

            #if os(iOS)
            Section {
                Toggle("触感反馈", isOn: $hapticsEnabled)
            } footer: {
                Text("在收藏、翻章、添加书签、复制与滑动快捷操作时提供轻触反馈。")
            }
            #endif

            Section {
                Toggle("图片页面标记为敏感内容", isOn: $marksImageContentAsSensitive)
                #if os(iOS) || os(macOS)
                NavigationLink("应用锁") { AppLockSettingsView() }
                #endif
            } footer: {
                Text("开启后，包含漫画封面或章节图片的页面会标记为敏感内容；进入后台后系统会用占位内容保护这些页面。")
            }
        }
        .picaxInsetGroupedListStyle()
        .navigationTitle("App 行为")
        .picaxHidesTabBar()
    }
}
