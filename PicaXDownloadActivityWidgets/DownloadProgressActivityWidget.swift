import ActivityKit
import SwiftUI
import WidgetKit

@main
enum PicaXDownloadActivityWidgetEntryPoint {
    static func main() {
        if #available(iOS 18.0, *) {
            PicaXDownloadActivitySupplementalWidgetBundle.main()
        } else {
            PicaXDownloadActivityWidgetBundle.main()
        }
    }
}

struct PicaXDownloadActivityWidgetBundle: WidgetBundle {
    var body: some Widget {
        PicaXDownloadActivityWidget()
    }
}

@available(iOS 18.0, *)
struct PicaXDownloadActivitySupplementalWidgetBundle: WidgetBundle {
    var body: some Widget {
        PicaXDownloadActivitySupplementalWidget()
    }
}

struct PicaXDownloadActivityWidget: Widget {
    var body: some WidgetConfiguration {
        Self.makeActivityConfiguration()
    }

    static func makeActivityConfiguration() -> ActivityConfiguration<PicaXDownloadActivityAttributes> {
        ActivityConfiguration(for: PicaXDownloadActivityAttributes.self) { context in
            DownloadActivityLockScreenView(state: context.state)
                .activitySystemActionForegroundColor(.primary)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    DownloadActivityExpandedLeadingView(state: context.state)
                }

                DynamicIslandExpandedRegion(.trailing) {
                    DownloadActivityExpandedTrailingView(state: context.state)
                }

                DynamicIslandExpandedRegion(.bottom) {
                    DownloadActivityExpandedBottomView(state: context.state)
                }
            } compactLeading: {
                DownloadActivityCompactLeadingView(state: context.state)
            } compactTrailing: {
                DownloadActivityCompactTrailingView(state: context.state)
            } minimal: {
                DownloadActivityMinimalView(state: context.state)
            }
            .keylineTint(DownloadActivityTheme.keylineTint(for: context.state))
        }
    }
}

@available(iOS 18.0, *)
struct PicaXDownloadActivitySupplementalWidget: Widget {
    var body: some WidgetConfiguration {
        PicaXDownloadActivityWidget.makeActivityConfiguration()
            .supplementalActivityFamilies([.small])
    }
}
