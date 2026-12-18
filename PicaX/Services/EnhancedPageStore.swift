import Foundation
import ImageIO
import UniformTypeIdentifiers

// Keep original page names and ordering intact for integrity checks and repairs.
nonisolated enum EnhancedPageStore {
    private static let folder = "PicaX-Enhanced"

    static func hasCopies(in directory: URL) -> Bool {
        FileManager.default.fileExists(atPath: directory.appendingPathComponent(folder, isDirectory: true).path)
    }

    static func isEnhanced(_ urlString: String) -> Bool {
        URL.picaxResolved(from: urlString)?.picaxLocalFileURL?.deletingLastPathComponent().lastPathComponent == folder
    }

    static func originals(in directory: URL) throws -> [URL] {
        try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])
            .filter { DownloadService.isImageFile($0) }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
    }

    static func pages(in directory: URL) throws -> [URL] {
        let originals = try originals(in: directory)
        let folderURL = directory.appendingPathComponent(folder, isDirectory: true)
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: folderURL.path) else { return originals }
        let available = Set(names)
        return originals.map { page in
            for model in ImageEnhancementModel.allCases {
                let name = fileName(for: page, model: model)
                if available.contains(name) { return folderURL.appendingPathComponent(name) }
            }
            return page
        }
    }

    private static func fileName(for page: URL, model: ImageEnhancementModel) -> String {
        let ext = ["jpg", "jpeg"].contains(page.pathExtension.lowercased()) ? "jpg" : "png"
        return "\(page.lastPathComponent).\(model.rawValue).\(ext)"
    }

    static func copyURL(for page: URL, model: ImageEnhancementModel) -> URL {
        page.deletingLastPathComponent()
            .appendingPathComponent(folder, isDirectory: true)
            .appendingPathComponent(fileName(for: page, model: model))
    }

    @discardableResult
    static func removeCopies(for page: URL, keeping model: ImageEnhancementModel? = nil) throws -> Bool {
        var removed = false
        for candidate in ImageEnhancementModel.allCases where candidate != model {
            let url = copyURL(for: page, model: candidate)
            if FileManager.default.fileExists(atPath: url.path) {
                try FileManager.default.removeItem(at: url)
                removed = true
            }
        }
        return removed
    }

    static func save(_ image: CGImage, for page: URL, model: ImageEnhancementModel) throws {
        let target = copyURL(for: page, model: model)
        let jpeg = target.pathExtension == "jpg"
        let data = NSMutableData()
        let type = jpeg ? UTType.jpeg : UTType.png
        guard let destination = CGImageDestinationCreateWithData(data, type.identifier as CFString, 1, nil) else {
            throw CocoaError(.fileWriteUnknown)
        }
        let properties = jpeg ? [kCGImageDestinationLossyCompressionQuality: 0.95] as CFDictionary : nil
        CGImageDestinationAddImage(destination, image, properties)
        guard CGImageDestinationFinalize(destination) else { throw CocoaError(.fileWriteUnknown) }
        try Task.checkCancellation()
        let directory = target.deletingLastPathComponent()
        if !FileManager.default.fileExists(atPath: directory.path) {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        }
        try data.write(to: target, options: .atomic)
        try removeCopies(for: page, keeping: model)
    }
}

extension ReaderImageEnhancer {
    enum PageResult: Sendable {
        case changed, unchanged, unsupported, failed
    }

    func processPage(_ page: URL, model: ImageEnhancementModel?) -> PageResult {
        guard !Task.isCancelled else { return .unchanged }
        do {
            return try autoreleasepool {
                guard let model else {
                    return try EnhancedPageStore.removeCopies(for: page) ? .changed : .unchanged
                }
                let existing = EnhancedPageStore.copyURL(for: page, model: model)
                if FileManager.default.fileExists(atPath: existing.path) { return .unchanged }
                guard let source = CGImageSourceCreateWithURL(page as CFURL, nil),
                      let info = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
                      let width = info[kCGImagePropertyPixelWidth] as? Int,
                      let height = info[kCGImagePropertyPixelHeight] as? Int else { return .failed }
                guard CGImageSourceGetCount(source) == 1, Self.supports(width: width, height: height) else {
                    return .unsupported
                }
                let options: [CFString: Any] = [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceThumbnailMaxPixelSize: max(width, height)
                ]
                guard let input = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
                      let output = upscale(input, using: model) else { return .failed }
                try EnhancedPageStore.save(output, for: page, model: model)
                return .changed
            }
        } catch {
            return .failed
        }
    }
}
