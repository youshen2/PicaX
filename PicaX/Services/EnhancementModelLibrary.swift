import Combine
import CoreML
import CryptoKit
import Foundation
import ZIPFoundation

@MainActor
final class EnhancementModelLibrary: ObservableObject {
    static let shared = EnhancementModelLibrary()

    @Published private(set) var installed = ImageEnhancementModel.allCases.filter {
        $0.packageChecksum == nil || (ImageEnhancementModel.downloadable.contains($0) && FileManager.default.fileExists(atPath: $0.compiledURL.path))
    }
    @Published private(set) var downloading: ImageEnhancementModel?
    @Published private(set) var errorMessage: String?

    var remaining: [ImageEnhancementModel] {
        ImageEnhancementModel.downloadable.filter { !installed.contains($0) }
    }

    func download(_ model: ImageEnhancementModel) async {
        guard downloading == nil, remaining.contains(model) else { return }
        downloading = model
        errorMessage = nil
        defer { downloading = nil }
        do {
            try await model.install()
            installed = ImageEnhancementModel.allCases.filter { installed.contains($0) || $0 == model }
        } catch {
            errorMessage = "\(model.title) 下载失败，\(error.localizedDescription)"
        }
    }
}

extension ImageEnhancementModel {
    nonisolated var compiledURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("PicaX", isDirectory: true)
            .appendingPathComponent("EnhancementModels", isDirectory: true)
            .appendingPathComponent(resource + ".mlmodelc", isDirectory: true)
    }

    nonisolated func install() async throws {
        let base: String
        let files: [String]
        let source: String
        switch self {
        case .mangaJaNai:
            let revision = "2f67ff30209f2e0c75b7c55e6f3ffc3adbc960f7"
            base = "https://huggingface.co/haesslerian/MangaJaNai_V1_ONNX/resolve/\(revision)"
            source = resource + ".mlpackage"
            files = ["4x_MangaJaNai_1200p_V1_ESRGAN_70k.onnx"]
        case .anime6B:
            let revision = "7648d736499a324c15d0e8ce26b08cbf5008390f"
            base = "https://huggingface.co/ddutchie/archwiz-upscalers/resolve/\(revision)"
            source = resource + ".mlpackage"
            files = [source + ".zip"]
        case .cugan, .cuganHigh:
            let revision = "bba74ed48a5dce21258c4845325d1f8eaebc4ac1"
            base = "https://raw.githubusercontent.com/aiden0rchad/Waifu2x-Mac/\(revision)/Sources/UpscaleCore/Models"
            source = resource + ".mlpackage"
            files = ["Manifest.json", "Data/com.apple.CoreML/model.mlmodel", "Data/com.apple.CoreML/weights/weight.bin"]
                .map { "\(source)/\($0)" }
        case .minimal, .medium:
            let revision = "5676e6258e580e5940628811123f8402950013e3"
            base = "https://raw.githubusercontent.com/imxieyi/waifu2x-ios/\(revision)/waifu2x/models"
            source = resource + ".mlmodel"
            files = [source]
        default:
            throw CocoaError(.featureUnsupported)
        }
        let manager = FileManager.default
        let staging = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let package = staging.appendingPathComponent(source)
        defer { try? manager.removeItem(at: staging) }

        // Verify the archive or ordered package files before extraction or compilation.
        var digest = SHA256()
        for path in files {
            let url = URL(string: "\(base)/\(path)")!
            let (data, response) = try await AppProxyNetwork.shared.data(for: URLRequest(url: url))
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            digest.update(data: data)
            let file = staging.appendingPathComponent(path)
            try manager.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: file)
        }
        let checksum = digest.finalize().map { String(format: "%02x", $0) }.joined()
        guard checksum == packageChecksum else { throw CocoaError(.fileReadCorruptFile) }
        if self == .anime6B {
            try manager.unzipItem(at: package.appendingPathExtension("zip"), to: staging)
        } else if self == .mangaJaNai {
            try MangaJaNaiTemplate.assemble(from: staging.appendingPathComponent(files[0]), at: package)
        }

        let compiled: URL
        if #available(iOS 16, macOS 13, *) {
            compiled = try await MLModel.compileModel(at: package)
        } else {
            compiled = try await Task.detached(priority: .utility) {
                try Self.compileForLegacyOS(package)
            }.value
        }
        defer { try? manager.removeItem(at: compiled) }
        let target = compiledURL
        var directory = target.deletingLastPathComponent()
        try manager.createDirectory(at: directory, withIntermediateDirectories: true)
        var attributes = URLResourceValues()
        attributes.isExcludedFromBackup = true
        try directory.setResourceValues(attributes)
        try manager.moveItem(at: compiled, to: target)
    }

    private nonisolated static func compileForLegacyOS(_ url: URL) throws -> URL {
        try MLModel.compileModel(at: url)
    }
}
