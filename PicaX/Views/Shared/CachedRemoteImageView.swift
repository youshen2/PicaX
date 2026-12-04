import Foundation
import ImageIO
import SwiftUI
#if os(iOS)
import UIKit
#endif

private struct CachedRemoteImageTaskID: Equatable {
    let url: URL?
    let maxPixelSize: Int?
    let storesInCache: Bool
}

struct CachedRemoteImageView: View {
    let url: URL?
    let accentColor: Color
    var contentMode: ContentMode = .fill
    var storesInCache = true
    var maxPixelSize: Int? = nil
    var placeholderSystemImage = "photo"

    @State private var loadState: CachedRemoteImageLoadState = .loading

    var body: some View {
        Group {
            switch loadState {
            case .loading:
                loadingPlaceholder
            case .loaded(let image):
                Image(picaxImage: image)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            case .failed:
                failedPlaceholder
            }
        }
        .task(id: CachedRemoteImageTaskID(url: url, maxPixelSize: maxPixelSize, storesInCache: storesInCache)) {
            await load()
        }
    }

    @MainActor
    private func load() async {
        guard let url else {
            loadState = .failed
            return
        }

        if let cached = CachedRemoteImageDecoder.cachedImage(
            url: url,
            storesInCache: storesInCache,
            maxPixelSize: maxPixelSize
        ) {
            loadState = .loaded(cached.image)
            return
        }

        loadState = .loading
        do {
            let decodedImage = try await CachedRemoteImageDecoder.image(
                url: url,
                storesInCache: storesInCache,
                maxPixelSize: maxPixelSize
            )
            guard !Task.isCancelled else { return }
            loadState = .loaded(decodedImage.image)
        } catch where error.isTaskCancellation {
            return
        } catch {
            guard !Task.isCancelled else { return }
            loadState = .failed
        }
    }

    private var loadingPlaceholder: some View {
        ZStack {
            accentColor.opacity(0.10)
            Image(systemName: placeholderSystemImage)
                .font(.title3.weight(.medium))
                .foregroundStyle(accentColor.opacity(0.6))
        }
    }

    private var failedPlaceholder: some View {
        ZStack {
            accentColor.opacity(0.08)
            Image(systemName: placeholderSystemImage == "photo" ? "exclamationmark.triangle" : placeholderSystemImage)
                .font(.callout.weight(.medium))
                .foregroundStyle(.secondary)
        }
    }
}

enum CoverColorSampler {
    nonisolated private static let storage = CoverColorCacheStorage()
    nonisolated private static let coalescer = AsyncRequestCoalescer<CachedCoverColor?>()

    nonisolated static func averageColor(url: URL?) async -> Color? {
        guard let url else { return nil }
        let key = url.absoluteString
        if let cachedColor = storage.color(forKey: key) {
            return color(from: cachedColor)
        }

        do {
            let sampledColor = try await coalescer.value(for: key, priority: .utility) {
                let data = try await ImageCacheService.data(for: url)
                guard let sample = await sampleComponents(data: data) else {
                    return nil
                }
                return boostedAccentComponents(from: sample)
            }
            guard let sampledColor else { return nil }
            storage.store(sampledColor, forKey: key)
            return color(from: sampledColor)
        } catch {
            return nil
        }
    }

    nonisolated static func clear() {
        storage.removeAll()
    }

    private nonisolated static func sampleComponents(data: Data) async -> CoverRGBSample? {
        let task = Task<CoverRGBSample?, Never>.detached(priority: .utility) {
            guard !Task.isCancelled,
                  let source = CGImageSourceCreateWithData(data as CFData, nil) else {
                return nil
            }

            let thumbnailOptions: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceShouldCacheImmediately: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 48
            ]
            guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbnailOptions as CFDictionary) else {
                return nil
            }

            let width = image.width
            let height = image.height
            let bytesPerRow = width * 4
            let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue
                | CGBitmapInfo.byteOrder32Big.rawValue
            guard let context = CGContext(
                data: nil,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: bytesPerRow,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: bitmapInfo
            ) else {
                return nil
            }

            context.interpolationQuality = .low
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            guard let bytes = context.data?.assumingMemoryBound(to: UInt8.self) else {
                return nil
            }

            var red = 0.0
            var green = 0.0
            var blue = 0.0
            var weight = 0.0
            for pixelIndex in 0..<(width * height) {
                if pixelIndex.isMultiple(of: 256), Task.isCancelled {
                    return nil
                }
                let offset = pixelIndex * 4
                let alpha = Double(bytes[offset + 3]) / 255.0
                guard alpha > 0.05 else { continue }
                red += Double(bytes[offset])
                green += Double(bytes[offset + 1])
                blue += Double(bytes[offset + 2])
                weight += alpha
            }

            guard weight > 0 else { return nil }
            return CoverRGBSample(
                red: min(max(red / weight / 255.0, 0), 1),
                green: min(max(green / weight / 255.0, 0), 1),
                blue: min(max(blue / weight / 255.0, 0), 1)
            )
        }
        return await withTaskCancellationHandler {
            await task.value
        } onCancel: {
            task.cancel()
        }
    }

    private nonisolated static func boostedAccentComponents(from sample: CoverRGBSample) -> CachedCoverColor {
        let maximum = max(sample.red, sample.green, sample.blue)
        let minimum = min(sample.red, sample.green, sample.blue)
        let delta = maximum - minimum

        guard delta > 0 else {
            return CachedCoverColor(hue: 0, saturation: 0, brightness: maximum)
        }

        let rawHue: Double
        if maximum == sample.red {
            rawHue = ((sample.green - sample.blue) / delta).truncatingRemainder(dividingBy: 6)
        } else if maximum == sample.green {
            rawHue = ((sample.blue - sample.red) / delta) + 2
        } else {
            rawHue = ((sample.red - sample.green) / delta) + 4
        }

        let hue = rawHue < 0 ? (rawHue / 6) + 1 : rawHue / 6
        let saturation = maximum == 0 ? 0 : delta / maximum
        return CachedCoverColor(
            hue: hue,
            saturation: min(max(saturation * 1.85, 0.48), 0.96),
            brightness: min(max(maximum * 1.16, 0.68), 0.88)
        )
    }

    private nonisolated static func color(from cachedColor: CachedCoverColor) -> Color {
        Color(
            hue: cachedColor.hue,
            saturation: cachedColor.saturation,
            brightness: cachedColor.brightness
        )
    }
}

private struct CoverRGBSample: Sendable {
    let red: Double
    let green: Double
    let blue: Double
}

private final class CachedCoverColor: NSObject, @unchecked Sendable {
    let hue: Double
    let saturation: Double
    let brightness: Double

    nonisolated init(hue: Double, saturation: Double, brightness: Double) {
        self.hue = hue
        self.saturation = saturation
        self.brightness = brightness
    }
}

nonisolated private final class CoverColorCacheStorage: @unchecked Sendable {
    private let cache: NSCache<NSString, CachedCoverColor> = {
        let cache = NSCache<NSString, CachedCoverColor>()
        cache.countLimit = 256
        return cache
    }()

    init() {
        NotificationCenter.default.addObserver(
            forName: .picaxImageMemoryCacheShouldClear,
            object: nil,
            queue: nil
        ) { [weak self] _ in
            self?.removeAll()
        }
        #if os(iOS)
        NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil,
            queue: nil
        ) { [weak self] _ in
            self?.removeAll()
        }
        #endif
    }

    func color(forKey key: String) -> CachedCoverColor? {
        cache.object(forKey: key as NSString)
    }

    func store(_ color: CachedCoverColor, forKey key: String) {
        cache.setObject(color, forKey: key as NSString)
    }

    func removeAll() {
        cache.removeAllObjects()
    }
}

private enum CachedRemoteImageLoadState {
    case loading
    case loaded(PicaXPlatformImage)
    case failed
}

private struct CachedDecodedRemoteImage: @unchecked Sendable {
    let image: PicaXPlatformImage
}

nonisolated private final class CachedRemoteImageMemoryCacheStorage: @unchecked Sendable {
    static let shared = CachedRemoteImageMemoryCacheStorage()

    private let cache: NSCache<NSString, PicaXPlatformImage> = {
        let cache = NSCache<NSString, PicaXPlatformImage>()
        let preset = ImageMemoryCachePreset.current()
        cache.countLimit = preset.remoteCountLimit
        cache.totalCostLimit = preset.remoteCostLimitBytes
        return cache
    }()

    private init() {
        NotificationCenter.default.addObserver(
            forName: .picaxImageMemoryCacheShouldClear,
            object: nil,
            queue: nil
        ) { [weak self] _ in
            self?.removeAll()
        }
        NotificationCenter.default.addObserver(
            forName: .picaxImageMemoryCacheLimitsDidChange,
            object: nil,
            queue: nil
        ) { [weak self] notification in
            let rawValue = notification.userInfo?["preset"] as? String ?? ""
            let preset = ImageMemoryCachePreset(rawValue: rawValue) ?? ImageMemoryCachePreset.current()
            self?.applyLimits(preset: preset)
        }
        #if os(iOS)
        NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil,
            queue: nil
        ) { [weak self] _ in
            self?.removeAll()
        }
        #endif
    }

    func removeAll() {
        cache.removeAllObjects()
    }

    func applyLimits(preset: ImageMemoryCachePreset) {
        cache.countLimit = preset.remoteCountLimit
        cache.totalCostLimit = preset.remoteCostLimitBytes
    }

    func image(for key: String) -> CachedDecodedRemoteImage? {
        guard let image = cache.object(forKey: key as NSString) else {
            return nil
        }
        return CachedDecodedRemoteImage(image: image)
    }

    func store(_ decodedImage: CachedDecodedRemoteImage, key: String) {
        cache.setObject(decodedImage.image, forKey: key as NSString, cost: decodedImage.image.picaxEstimatedMemoryCost)
    }
}

private enum CachedRemoteImageDecoder {
    nonisolated private static let decodeCoalescer = AsyncRequestCoalescer<CachedDecodedRemoteImage>()

    nonisolated static func cachedImage(url: URL, storesInCache: Bool, maxPixelSize: Int?) -> CachedDecodedRemoteImage? {
        guard usesMemoryCache(url: url, storesInCache: storesInCache) else { return nil }
        return CachedRemoteImageMemoryCacheStorage.shared.image(for: cacheKey(url: url, storesInCache: storesInCache, maxPixelSize: maxPixelSize))
    }

    nonisolated static func image(url: URL, storesInCache: Bool, maxPixelSize: Int?) async throws -> CachedDecodedRemoteImage {
        let usesMemoryCache = usesMemoryCache(url: url, storesInCache: storesInCache)
        let cacheKey = cacheKey(url: url, storesInCache: storesInCache, maxPixelSize: maxPixelSize)
        if usesMemoryCache, let cached = CachedRemoteImageMemoryCacheStorage.shared.image(for: cacheKey) {
            return cached
        }

        let decoded = try await decodeCoalescer.value(for: cacheKey) {
            var data = try await ImageCacheService.data(for: url, storesInCache: storesInCache)
            guard !Task.isCancelled else { throw CancellationError() }
            let image: CachedDecodedRemoteImage
            var shouldRepairDiskCache = false
            do {
                image = try await decode(data: data, maxPixelSize: maxPixelSize)
            } catch where error.isTaskCancellation {
                throw error
            } catch {
                guard storesInCache else { throw error }
                ImageCacheService.removeCachedImageData(for: url)
                data = try await ImageCacheService.data(for: url, storesInCache: false)
                guard !Task.isCancelled else { throw CancellationError() }
                image = try await decode(data: data, maxPixelSize: maxPixelSize)
                shouldRepairDiskCache = true
            }
            if shouldRepairDiskCache {
                Task.detached(priority: .utility) {
                    ImageCacheService.storeDecodedImageData(data, for: url)
                }
            }
            return image
        }
        if usesMemoryCache {
            CachedRemoteImageMemoryCacheStorage.shared.store(decoded, key: cacheKey)
        }
        return decoded
    }

    private nonisolated static func decode(data: Data, maxPixelSize: Int?) async throws -> CachedDecodedRemoteImage {
        let task = Task.detached(priority: .utility) {
            try Task.checkCancellation()
            let image = downsampledImage(data: data, maxPixelSize: maxPixelSize)
                ?? eagerlyDecodedImage(data: data)
                ?? PicaXPlatformImage.picaxImage(data: data)
            guard let image else {
                throw URLError(.cannotDecodeContentData)
            }
            return CachedDecodedRemoteImage(image: image)
        }
        return try await withTaskCancellationHandler {
            try await task.value
        } onCancel: {
            task.cancel()
        }
    }

    private nonisolated static func downsampledImage(data: Data, maxPixelSize: Int?) -> PicaXPlatformImage? {
        guard let maxPixelSize,
              maxPixelSize > 0,
              let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            return nil
        }

        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ]

        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }
        return PicaXPlatformImage.picaxImage(cgImage: cgImage)
    }

    private nonisolated static func eagerlyDecodedImage(data: Data) -> PicaXPlatformImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            return nil
        }
        let options: [CFString: Any] = [
            kCGImageSourceShouldCache: true,
            kCGImageSourceShouldCacheImmediately: true
        ]
        guard let cgImage = CGImageSourceCreateImageAtIndex(source, 0, options as CFDictionary) else {
            return nil
        }
        return PicaXPlatformImage.picaxImage(cgImage: cgImage)
    }

    private nonisolated static func cacheKey(url: URL, storesInCache: Bool, maxPixelSize: Int?) -> String {
        "\(url.absoluteString)#\(storesInCache ? "cached" : "fresh")#\(maxPixelSize ?? 0)"
    }

    private nonisolated static func usesMemoryCache(url: URL, storesInCache: Bool) -> Bool {
        storesInCache && url.picaxLocalFileURL == nil
    }
}
