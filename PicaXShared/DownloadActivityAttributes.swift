#if os(iOS) && canImport(ActivityKit)
import ActivityKit
import Foundation

@available(iOS 16.1, *)
nonisolated struct PicaXDownloadActivityAttributes: ActivityAttributes {
    nonisolated enum Phase: String, Codable, Hashable, Sendable {
        case preparing
        case downloading
        case queued
        case completed
    }

    nonisolated enum AccentTone: String, Codable, Hashable, Sendable {
        case system
        case pink
        case orange
        case red
        case purple
        case blue
        case indigo
        case teal
    }

    nonisolated enum CompactTrailingStyle: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
        case percentage
        case unitProgress
        case queueCount

        var id: String { rawValue }
    }

    nonisolated struct ContentState: Codable, Hashable, Sendable {
        var title: String
        var detail: String
        var progress: Double
        var completedUnitCount: Int
        var totalUnitCount: Int
        var currentPageIndex: Int
        var currentPageCount: Int
        var activeTaskCount: Int
        var queuedTaskCount: Int
        var phase: Phase
        var accentTone: AccentTone
        var compactTrailingStyle: CompactTrailingStyle
        var hidesTitleForPrivacy: Bool

        private enum CodingKeys: String, CodingKey {
            case title
            case detail
            case progress
            case completedUnitCount
            case totalUnitCount
            case currentPageIndex
            case currentPageCount
            case activeTaskCount
            case queuedTaskCount
            case phase
            case accentTone
            case compactTrailingStyle
            case hidesTitleForPrivacy
        }

        init(
            title: String,
            detail: String,
            progress: Double,
            completedUnitCount: Int,
            totalUnitCount: Int,
            currentPageIndex: Int = 0,
            currentPageCount: Int = 0,
            activeTaskCount: Int,
            queuedTaskCount: Int,
            phase: Phase = .downloading,
            accentTone: AccentTone = .system,
            compactTrailingStyle: CompactTrailingStyle = .percentage,
            hidesTitleForPrivacy: Bool = false
        ) {
            self.title = title
            self.detail = detail
            self.progress = progress
            self.completedUnitCount = completedUnitCount
            self.totalUnitCount = totalUnitCount
            self.currentPageIndex = currentPageIndex
            self.currentPageCount = currentPageCount
            self.activeTaskCount = activeTaskCount
            self.queuedTaskCount = queuedTaskCount
            self.phase = phase
            self.accentTone = accentTone
            self.compactTrailingStyle = compactTrailingStyle
            self.hidesTitleForPrivacy = hidesTitleForPrivacy
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            title = try container.decode(String.self, forKey: .title)
            detail = try container.decode(String.self, forKey: .detail)
            progress = try container.decode(Double.self, forKey: .progress)
            completedUnitCount = try container.decode(Int.self, forKey: .completedUnitCount)
            totalUnitCount = try container.decode(Int.self, forKey: .totalUnitCount)
            currentPageIndex = try container.decodeIfPresent(Int.self, forKey: .currentPageIndex) ?? 0
            currentPageCount = try container.decodeIfPresent(Int.self, forKey: .currentPageCount) ?? 0
            activeTaskCount = try container.decode(Int.self, forKey: .activeTaskCount)
            queuedTaskCount = try container.decode(Int.self, forKey: .queuedTaskCount)
            phase = try container.decodeIfPresent(Phase.self, forKey: .phase) ?? .downloading
            accentTone = try container.decodeIfPresent(AccentTone.self, forKey: .accentTone) ?? .system
            compactTrailingStyle = try container.decodeIfPresent(CompactTrailingStyle.self, forKey: .compactTrailingStyle) ?? .percentage
            hidesTitleForPrivacy = try container.decodeIfPresent(Bool.self, forKey: .hidesTitleForPrivacy) ?? false
        }

        var clippedProgress: Double {
            min(max(progress, 0), 1)
        }

        var progressPercent: Int {
            Int((clippedProgress * 100).rounded())
        }

        var progressText: String {
            "\(progressPercent)%"
        }

        var totalVisibleTaskCount: Int {
            activeTaskCount + queuedTaskCount
        }

        var statusBadgeTitle: String {
            switch phase {
            case .preparing:
                return "准备中"
            case .downloading:
                return "正在下载"
            case .queued:
                return "等待下载"
            case .completed:
                return "下载完成"
            }
        }

        var displayTitle: String {
            if hidesTitleForPrivacy {
                if totalVisibleTaskCount > 1 {
                    return "正在下载 \(totalVisibleTaskCount) 项任务"
                }
                return phase == .completed ? "下载已完成" : "漫画下载任务"
            }
            return title
        }

        var displayDetail: String {
            if hidesTitleForPrivacy {
                switch phase {
                case .preparing:
                    return "正在准备下载内容"
                case .queued:
                    return "等待加入下载队列"
                case .completed:
                    return "全部任务已完成"
                case .downloading:
                    if currentPageCount > 0 {
                        return "第 \(min(currentPageIndex, currentPageCount))/\(currentPageCount) 页"
                    }
                    return "正在下载图片"
                }
            }
            return detail
        }

        var compactTrailingText: String {
            switch phase {
            case .completed:
                return "完成"
            case .queued where progressPercent == 0:
                return totalVisibleTaskCount > 1 ? "\(totalVisibleTaskCount)项" : "等待"
            case .preparing where progressPercent == 0:
                return "准备"
            default:
                break
            }

            switch compactTrailingStyle {
            case .percentage:
                return progressText
            case .unitProgress:
                if totalUnitCount > 1 {
                    return "\(min(completedUnitCount, totalUnitCount))/\(totalUnitCount)"
                }
                if currentPageCount > 0 {
                    return "\(min(currentPageIndex, currentPageCount))/\(currentPageCount)"
                }
                return progressText
            case .queueCount:
                if totalVisibleTaskCount > 1 {
                    return "\(totalVisibleTaskCount)项"
                }
                return progressText
            }
        }

        var unitText: String {
            guard totalUnitCount > 1 else { return "" }
            return "\(min(completedUnitCount, totalUnitCount))/\(max(totalUnitCount, 1)) 章"
        }

        var queueText: String {
            var parts: [String] = []
            if activeTaskCount > 1 {
                parts.append("\(activeTaskCount) 个下载中")
            }
            if queuedTaskCount > 0 {
                parts.append("\(queuedTaskCount) 个等待")
            }
            return parts.joined(separator: " · ")
        }

        var secondaryMetadataText: String {
            var parts: [String] = []
            if !unitText.isEmpty {
                parts.append(unitText)
            }
            if !queueText.isEmpty {
                parts.append(queueText)
            }
            return parts.joined(separator: " · ")
        }
    }

    let activityID: String
}
#endif
