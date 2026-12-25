import CryptoKit
import Foundation
import ImageIO

extension Notification.Name {
    nonisolated static let picaxImageMemoryCacheShouldClear = Notification.Name("picax.imageMemoryCacheShouldClear")
    nonisolated static let picaxImageMemoryCacheLimitsDidChange = Notification.Name("picax.imageMemoryCacheLimitsDidChange")
}

struct ImageCacheUsage: Equatable, Sendable {
    let memoryBytes: Int
    let diskBytes: Int

    var totalBytes: Int {
        memoryBytes + diskBytes
    }
}

nonisolated private final class SharedByteCountFormatter: @unchecked Sendable {
    static let shared = SharedByteCountFormatter()

    private let lock = NSLock()
    private let formatter: ByteCountFormatter = {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.countStyle = .file
        return formatter
    }()

    func string(fromByteCount bytes: Int64) -> String {
        lock.lock()
        defer { lock.unlock() }
        return formatter.string(fromByteCount: bytes)
    }
}

enum ImageCacheService {
    @MainActor static weak var platformAccounts: PlatformAccountService?
    nonisolated static let defaultMaxDiskSizeMB = 400
    nonisolated private static let stateLock = NSLock()
    nonisolated private static let diskLock = NSLock()
    nonisolated(unsafe) private static var diskCapacityBytes = defaultMaxDiskSizeMB * 1024 * 1024
    nonisolated(unsafe) private static var activeTrimTask: Task<Void, Never>?
    nonisolated(unsafe) private static var scheduledTrimTask: Task<Void, Never>?
    nonisolated private static let requestCoalescer = AsyncRequestCoalescer<Data>()
    nonisolated static var cacheDirectoryURL: URL {
        cachedDirectoryURL
    }

    nonisolated private static let cachedDirectoryURL: URL = {
        let baseURL = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return baseURL.appendingPathComponent("ImageCache", isDirectory: true)
    }()

    @MainActor
    @discardableResult
    static func configure(defaults: UserDefaults = .standard) -> Task<Void, Never> {
        if defaults.object(forKey: ImageCacheSettingsKey.maxDiskSizeMB) == nil {
            defaults.set(defaultMaxDiskSizeMB, forKey: ImageCacheSettingsKey.maxDiskSizeMB)
        }

        let storedSize = defaults.integer(forKey: ImageCacheSettingsKey.maxDiskSizeMB)
        let diskCapacity = max(storedSize, 50) * 1024 * 1024
        URLCache.shared.removeAllCachedResponses()
        URLCache.shared = URLCache(memoryCapacity: 0, diskCapacity: 0)

        let trimTask = Task.detached(priority: .utility) {
            guard !Task.isCancelled else { return }
            withDiskCacheLock {
                prepareDiskCacheDirectoryLocked()
                trimDiskCacheIfNeededLocked()
            }
        }
        withStateLock {
            diskCapacityBytes = diskCapacity
            activeTrimTask?.cancel()
            scheduledTrimTask?.cancel()
            scheduledTrimTask = nil
            activeTrimTask = trimTask
        }
        applyMemoryCachePreset(defaults: defaults)
        return trimTask
    }

    @MainActor
    static func applyMemoryCachePreset(defaults: UserDefaults = .standard) {
        let preset = ImageMemoryCachePreset.current(defaults: defaults)
        NotificationCenter.default.post(
            name: .picaxImageMemoryCacheLimitsDidChange,
            object: nil,
            userInfo: ["preset": preset.rawValue]
        )
    }

    @MainActor
    static func clearMemoryCaches() {
        URLCache.shared.removeAllCachedResponses()
        NotificationCenter.default.post(name: .picaxImageMemoryCacheShouldClear, object: nil)
    }

    @MainActor
    static func clear() async {
        withStateLock {
            activeTrimTask?.cancel()
            activeTrimTask = nil
            scheduledTrimTask?.cancel()
            scheduledTrimTask = nil
        }
        clearMemoryCaches()
        await Task.detached(priority: .utility) {
            withDiskCacheLock {
                let directoryURL = cachedDirectoryURL
                try? FileManager.default.removeItem(at: directoryURL)
                prepareDiskCacheDirectoryLocked()
            }
        }.value
    }

    nonisolated static func usage() async -> ImageCacheUsage {
        await Task.detached(priority: .utility) {
            withDiskCacheLock {
                ImageCacheUsage(memoryBytes: 0, diskBytes: Int(min(diskUsageBytesLocked(), Int64(Int.max))))
            }
        }.value
    }

    nonisolated static func formattedSize(_ bytes: Int) -> String {
        formattedSize(Int64(bytes))
    }

    nonisolated static func formattedSize(_ bytes: Int64) -> String {
        SharedByteCountFormatter.shared.string(fromByteCount: bytes)
    }

    nonisolated static func data(for url: URL, storesInCache: Bool = true) async throws -> Data {
        if let fileURL = url.picaxLocalFileURL {
            return try await localFileData(for: fileURL)
        }
        if storesInCache, let cachedData = await cachedImageData(for: url) {
            return cachedData
        }
        let data = try await requestCoalescer.value(for: url.absoluteString) {
            try await loadRemoteData(for: url, storesInCache: storesInCache)
        }
        if storesInCache {
            scheduleStoreImageData(data, for: url)
        }
        return data
    }

    private nonisolated static func loadRemoteData(
        for url: URL,
        storesInCache: Bool
    ) async throws -> Data {
        if EhentaiLazyImageResolver.isLazyImageURL(url) {
            if storesInCache, let cachedData = await cachedImageData(for: url) {
                return cachedData
            }
            let data = try await EhentaiLazyImageResolver.shared.data(for: url)
            guard isDecodableImageData(data) else {
                throw URLError(.cannotDecodeContentData)
            }
            return data
        }

        guard url.picaxSupportsURLCache else {
            throw URLError(.unsupportedURL)
        }

        if storesInCache, let cachedData = await cachedImageData(for: url) {
            return cachedData
        }

        let (data, response) = try await uncachedData(for: url)
        if let httpResponse = response as? HTTPURLResponse,
           !(200...299).contains(httpResponse.statusCode) {
            throw URLError(.badServerResponse)
        }
        guard isDecodableImageData(data) else {
            throw URLError(.cannotDecodeContentData)
        }
        return data
    }

    nonisolated static func storeDecodedImageData(_ data: Data, for url: URL) {
        guard url.picaxLocalFileURL == nil,
              url.picaxSupportsURLCache,
              isDecodableImageData(data) else {
            return
        }
        let fileURL = cacheFileURL(for: url)
        withDiskCacheLock {
            prepareDiskCacheDirectoryLocked()
            try? data.write(to: fileURL, options: [.atomic])
        }
        scheduleStoreTrim()
    }

    nonisolated static func removeCachedImageData(for url: URL) {
        guard url.picaxSupportsURLCache else { return }
        withDiskCacheLock {
            try? FileManager.default.removeItem(at: cacheFileURL(for: url))
        }
    }

    nonisolated static func prefetchImageData(for url: URL) async throws {
        _ = try await data(for: url)
    }

    private nonisolated static func uncachedData(for url: URL) async throws -> (Data, URLResponse) {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30)
        request.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
        if let host = EhentaiImageHost(url) {
            request.httpShouldHandleCookies = false
            let headers = await host.headers(account: platformAccounts?.account(for: .eHentai))
            headers.forEach { request.setValue($0.value, forHTTPHeaderField: $0.key) }
        } else if HitomiImageRoutes.isImageURL(url) {
            let base = await PlatformFeatureSettings.frontendBaseURL(for: .hitomi)
            request.setValue(base + "/", forHTTPHeaderField: "Referer")
            request.setValue(base, forHTTPHeaderField: "Origin")
            request.setValue(PlatformWebUserAgent.defaultBrowser, forHTTPHeaderField: "User-Agent")
        } else if HtMangaGallery.isImageHost(url) {
            let base = await PlatformFeatureSettings.frontendBaseURL(for: .htManga)
            request.setValue(base + "/", forHTTPHeaderField: "Referer")
            request.setValue(PlatformWebUserAgent.defaultBrowser, forHTTPHeaderField: "User-Agent")
        }
        do {
            return try await AppProxyNetwork.shared.data(for: request, purpose: .image)
        } catch {
            guard error.isTaskCancellation else {
                throw error
            }
            throw CancellationError()
        }
    }

    private nonisolated static func localFileData(for fileURL: URL) async throws -> Data {
        try await Task.detached(priority: .utility) {
            try Data(contentsOf: fileURL)
        }.value
    }

    private nonisolated static func cachedImageData(for url: URL) async -> Data? {
        await Task.detached(priority: .utility) {
            diskCachedImageData(for: url)
        }.value
    }

    private nonisolated static func scheduleStoreImageData(_ data: Data, for url: URL) {
        let fileURL = cacheFileURL(for: url)
        guard url.picaxLocalFileURL == nil,
              url.picaxSupportsURLCache,
              !FileManager.default.fileExists(atPath: fileURL.path) else {
            return
        }
        Task.detached(priority: .utility) {
            storeDecodedImageData(data, for: url)
        }
    }

    private nonisolated static func diskCachedImageData(for url: URL) -> Data? {
        guard url.picaxLocalFileURL == nil, url.picaxSupportsURLCache else {
            return nil
        }

        let fileURL = cacheFileURL(for: url)
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            return nil
        }

        guard let data = try? Data(contentsOf: fileURL), !data.isEmpty else {
            withDiskCacheLock {
                try? FileManager.default.removeItem(at: fileURL)
            }
            return nil
        }

        return data
    }

    private nonisolated static func isDecodableImageData(_ data: Data) -> Bool {
        guard !data.isEmpty,
              let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            return false
        }
        return CGImageSourceGetCount(source) > 0
    }

    private nonisolated static func withStateLock<T>(_ body: () throws -> T) rethrows -> T {
        stateLock.lock()
        defer { stateLock.unlock() }
        return try body()
    }

    private nonisolated static func withDiskCacheLock<T>(_ body: () throws -> T) rethrows -> T {
        diskLock.lock()
        defer { diskLock.unlock() }
        return try body()
    }

    private nonisolated static func currentDiskCapacityBytes() -> Int {
        withStateLock { diskCapacityBytes }
    }

    private nonisolated static func scheduleStoreTrim() {
        withStateLock {
            guard scheduledTrimTask == nil else { return }
            scheduledTrimTask = Task.detached(priority: .utility) {
                try? await Task.sleep(nanoseconds: 500_000_000)
                withStateLock {
                    scheduledTrimTask = nil
                }
                guard !Task.isCancelled else { return }
                withDiskCacheLock {
                    trimDiskCacheIfNeededLocked()
                }
            }
        }
    }

    private nonisolated static func cacheFileURL(for url: URL) -> URL {
        let digest = SHA256.hash(data: Data(url.absoluteString.utf8))
            .map { String(format: "%02x", $0) }
            .joined()
        return cachedDirectoryURL.appendingPathComponent(digest, isDirectory: false)
    }

    private nonisolated static func prepareDiskCacheDirectoryLocked() {
        try? FileManager.default.createDirectory(at: cachedDirectoryURL, withIntermediateDirectories: true)
    }

    private nonisolated static func trimDiskCacheIfNeededLocked() {
        guard !Task.isCancelled else { return }
        let capacity = Int64(currentDiskCapacityBytes())
        let files = cacheFilesLocked()
        var totalBytes = files.reduce(Int64(0)) { $0 + $1.byteCount }
        guard totalBytes > capacity else { return }

        for file in files.sorted(by: { $0.modificationDate < $1.modificationDate }) {
            guard !Task.isCancelled else { return }
            try? FileManager.default.removeItem(at: file.url)
            totalBytes -= file.byteCount
            if totalBytes <= capacity {
                break
            }
        }
    }

    private nonisolated static func diskUsageBytesLocked() -> Int64 {
        cacheFilesLocked().reduce(Int64(0)) { $0 + $1.byteCount }
    }

    private nonisolated static func cacheFilesLocked() -> [DiskCacheFile] {
        let keys: Set<URLResourceKey> = [.contentModificationDateKey, .fileSizeKey, .isRegularFileKey]
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: cachedDirectoryURL,
            includingPropertiesForKeys: Array(keys),
            options: [.skipsHiddenFiles]
        )) ?? []

        return urls.compactMap { url in
            guard let values = try? url.resourceValues(forKeys: keys),
                  values.isRegularFile == true else {
                return nil
            }
            return DiskCacheFile(
                url: url,
                byteCount: Int64(values.fileSize ?? 0),
                modificationDate: values.contentModificationDate ?? .distantPast
            )
        }
    }

    private nonisolated struct DiskCacheFile {
        let url: URL
        let byteCount: Int64
        let modificationDate: Date
    }
}
