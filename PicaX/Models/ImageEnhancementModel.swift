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
    case anime6B
    case mangaJaNai

    static let bundled = allCases.filter { $0.packageChecksum == nil }

    static var downloadable: [Self] {
        var models: [Self] = [.minimal, .medium]
        if #available(iOS 18, macOS 15, visionOS 2, *) { models += [.cugan, .cuganHigh] }
        if #available(iOS 16, macOS 13, *) { models += [.anime6B, .mangaJaNai] }
        return models
    }

    var downloadSize: String {
        switch self {
        case .anime6B: "8.3 MB"
        case .mangaJaNai: "67.2 MB"
        case .cugan, .cuganHigh: "2.6 MB"
        default: "2.2 MB"
        }
    }

    var packageChecksum: String? {
        switch self {
        case .minimal: "09288536faaa4eb4f3e46bf0c66e748f4226a4bb5fd8068e38a5f434f0a75b48"
        case .medium: "7aa191c4c72f35ea6a5936ce28ac17e3adfa127c08a11444d93a7bc614003a8c"
        case .cugan: "9fc5ece4ad8a2ceb18bf4031d4910dfe2b62e9812238236ed6cf86f2da514471"
        case .cuganHigh: "45b1bdca4fb009f84b3a1721308c3668522eb46cc4dec37e3af1372908feb255"
        case .anime6B: "a1ae41e2217c5a7db5605266b399bb1e0c36b21d4166793cf25968f48e113674"
        case .mangaJaNai: "0f7d03fb8841e87d2f841aa066a7b81a8dfc11a7ff86af689b7f6827731dbfeb"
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
        case .anime6B: "Real-ESRGAN Anime 6B · 彩漫"
        case .mangaJaNai: "MangaJaNai · 黑白网点"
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
        case .anime6B: "RealESRGAN_x4plus_anime_6B"
        case .mangaJaNai: "MangaJaNai1200"
        }
    }
}
