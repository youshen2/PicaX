import Foundation

nonisolated enum ImageEnhancementModel: String, CaseIterable, Codable, Sendable {
    case scale
    case minimal
    case standard
    case medium
    case strong
    case photo
    case cugan
    case cuganHigh

    static let bundled = allCases.filter { $0.packageChecksum == nil }

    static var downloadable: [Self] {
        if #available(iOS 18, macOS 15, visionOS 2, *) { return [.minimal, .medium, .cugan, .cuganHigh] }
        return [.minimal, .medium]
    }

    var usesRealCUGAN: Bool {
        self == .cugan || self == .cuganHigh
    }

    var packageChecksum: String? {
        switch self {
        case .minimal: "09288536faaa4eb4f3e46bf0c66e748f4226a4bb5fd8068e38a5f434f0a75b48"
        case .medium: "7aa191c4c72f35ea6a5936ce28ac17e3adfa127c08a11444d93a7bc614003a8c"
        case .cugan: "9fc5ece4ad8a2ceb18bf4031d4910dfe2b62e9812238236ed6cf86f2da514471"
        case .cuganHigh: "45b1bdca4fb009f84b3a1721308c3668522eb46cc4dec37e3af1372908feb255"
        default: nil
        }
    }

    var title: String {
        switch self {
        case .scale: "漫画 · 仅放大"
        case .minimal: "漫画 · 微量降噪"
        case .standard: "漫画 · 轻度降噪"
        case .medium: "漫画 · 中度降噪"
        case .strong: "漫画 · 强力降噪"
        case .photo: "照片 · 轻度降噪"
        case .cugan: "Real-CUGAN · 保留线稿"
        case .cuganHigh: "Real-CUGAN · 强力降噪"
        }
    }

    var resource: String {
        switch self {
        case .scale: "ReaderWaifu2xScale"
        case .minimal: "up_anime_noise0_scale2x_model"
        case .standard: "ReaderWaifu2x"
        case .medium: "up_anime_noise2_scale2x_model"
        case .strong: "ReaderWaifu2xStrong"
        case .photo: "ReaderWaifu2xPhoto"
        case .cugan: "CUGAN"
        case .cuganHigh: "CUGANHigh"
        }
    }
}
