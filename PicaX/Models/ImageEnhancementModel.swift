import Foundation

nonisolated enum ImageEnhancementModel: String, CaseIterable, Codable, Sendable {
    case scale
    case standard
    case strong
    case photo

    var title: String {
        switch self {
        case .scale: "漫画 · 仅放大"
        case .standard: "漫画 · 轻度降噪"
        case .strong: "漫画 · 强力降噪"
        case .photo: "照片 · 轻度降噪"
        }
    }

    var resource: String {
        switch self {
        case .scale: "ReaderWaifu2xScale"
        case .standard: "ReaderWaifu2x"
        case .strong: "ReaderWaifu2xStrong"
        case .photo: "ReaderWaifu2xPhoto"
        }
    }
}
