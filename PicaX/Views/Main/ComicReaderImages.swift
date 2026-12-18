import CryptoKit
import Foundation
import ImageIO
import SwiftUI
#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

private struct ReaderImageRequest: Equatable {
    let urlString: String
    let targetPixelWidth: Int?
}

private struct ReaderImageTaskID: Equatable {
    let urlString: String
    let targetPixelWidth: Int?
    let retryID: Int
    let isLoadAllowed: Bool
}

nonisolated enum ReaderImageHorizontalAlignment: Equatable, Sendable {
    case center
    case leading
    case trailing

    var swiftUIAlignment: Alignment {
        switch self {
        case .center:
            .center
        case .leading:
            .leading
        case .trailing:
            .trailing
        }
    }
}

struct ReaderImageView: View {
    let image: ComicChapterImage
    let retryCount: Int
    let retryInterval: Double
    let targetPixelWidth: Int?
    var displayWidth: CGFloat? = nil
    var containerSize: CGSize? = nil
    var horizontalAlignment: ReaderImageHorizontalAlignment = .center
    var backgroundColor: Color = .black
    var isLoadAllowed = true
    let zoomConfiguration: ReaderZoomConfiguration
    let dimsImage: Bool
    var pageNumber: Int? = nil
    var onAspectRatioResolved: ((Double) -> Void)? = nil
    @State private var retryID = 0
    @State private var loadState: ReaderImageLoadState = .loading
    @State private var representedURLString: String?
    @State private var loadedRequest: ReaderImageRequest?
    @State private var knownAspectRatio: Double?
    @State private var layoutAspectRatio: Double?

    var body: some View {
        Group {
            switch loadState {
            case .loading:
                ReaderImagePlaceholder(height: reservedHeight, pageNumber: pageNumber)
            case .loaded(let image):
                ReaderZoomableImage(
                    image: image,
                    imageID: self.image.urlString,
                    displayWidth: displayWidth,
                    containerSize: containerSize,
                    horizontalAlignment: horizontalAlignment,
                    backgroundColor: backgroundColor,
                    configuration: zoomConfiguration,
                    layoutAspectRatio: currentLayoutAspectRatio,
                    dimsImage: dimsImage
                )
            case .failed:
                ReaderImageFailure(height: reservedHeight, pageNumber: pageNumber) {
                    retryID += 1
                }
            }
        }
        .frame(maxWidth: .infinity)
        .background(backgroundColor)
        .picaxSensitiveImageContent(image.url != nil)
        .transaction { transaction in
            transaction.animation = nil
            transaction.disablesAnimations = true
        }
        .task(id: ReaderImageTaskID(
            urlString: image.urlString,
            targetPixelWidth: targetPixelWidth,
            retryID: retryID,
            isLoadAllowed: isLoadAllowed
        )) {
            if representedURLString != image.urlString {
                resetLocalImageState()
                representedURLString = image.urlString
            }
            guard isLoadAllowed else {
                loadCachedAspectRatio()
                if loadedRequest != nil {
                    loadedRequest = nil
                    loadState = .loading
                }
                return
            }
            await loadImage()
        }
    }

    private var reservedHeight: CGFloat? {
        guard let displayWidth, displayWidth > 0 else {
            return nil
        }
        let aspectRatio = currentLayoutAspectRatio
        guard aspectRatio.isFinite, aspectRatio > 0 else {
            return max(displayWidth * 1.42, 120)
        }
        return max(displayWidth * CGFloat(aspectRatio), 120)
    }

    private var currentLayoutAspectRatio: Double {
        let aspectRatio = layoutAspectRatio
            ?? knownAspectRatio
            ?? ReaderImageAspectRatioCache.shared.aspectRatio(for: image.urlString)
            ?? 1.42
        return aspectRatio.isFinite && aspectRatio > 0 ? aspectRatio : 1.42
    }

    @MainActor
    private func loadCachedAspectRatio() {
        guard knownAspectRatio == nil,
              let cachedAspectRatio = ReaderImageAspectRatioCache.shared.aspectRatio(for: image.urlString) else {
            return
        }
        receiveAspectRatio(cachedAspectRatio, storesInCache: false)
    }

    @MainActor
    private func loadImage() async {
        let request = ReaderImageRequest(urlString: image.urlString, targetPixelWidth: targetPixelWidth)
        guard loadedRequest != request else { return }
        guard let url = image.url else {
            loadState = .failed
            return
        }

        if let cachedAspectRatio = ReaderImageAspectRatioCache.shared.aspectRatio(for: image.urlString) {
            receiveAspectRatio(cachedAspectRatio, storesInCache: false)
        }
        // Keep the displayed image while the preload window or decode size changes.
        if loadedRequest == nil {
            loadState = .loading
        }
        let attempts = max(retryCount, 0) + 1
        for attempt in 0..<attempts {
            do {
                let decodedImage = try await ReaderImageDecoder.image(
                    url: url,
                    targetPixelWidth: targetPixelWidth,
                    onAspectRatioResolved: { aspectRatio in
                        guard !Task.isCancelled else { return }
                        receiveAspectRatio(aspectRatio)
                    }
                )
                guard !Task.isCancelled else { return }
                receiveAspectRatio(decodedImage.aspectRatio)
                loadState = .loaded(decodedImage.image)
                loadedRequest = request
                return
            } catch {
                guard !Task.isCancelled, !error.isTaskCancellation else { return }
                guard attempt < attempts - 1 else {
                    if loadedRequest == nil {
                        loadState = .failed
                    }
                    return
                }
                let delay = UInt64(max(retryInterval, 0.2) * 1_000_000_000)
                try? await Task.sleep(nanoseconds: delay)
                guard !Task.isCancelled else { return }
            }
        }
    }

    @MainActor
    private func receiveAspectRatio(_ aspectRatio: Double, storesInCache: Bool = true) {
        guard aspectRatio.isFinite, aspectRatio > 0 else { return }
        guard knownAspectRatio.map({ abs($0 - aspectRatio) > 0.001 }) ?? true else {
            if storesInCache {
                ReaderImageAspectRatioCache.shared.store(aspectRatio, for: image.urlString)
            }
            return
        }
        knownAspectRatio = aspectRatio
        applyLayoutAspectRatio(aspectRatio)
        if storesInCache {
            ReaderImageAspectRatioCache.shared.store(aspectRatio, for: image.urlString)
        }
    }

    @MainActor
    private func applyLayoutAspectRatio(_ aspectRatio: Double) {
        guard aspectRatio.isFinite, aspectRatio > 0 else { return }
        guard layoutAspectRatio.map({ abs($0 - aspectRatio) > 0.001 }) ?? true else {
            return
        }
        layoutAspectRatio = aspectRatio
        onAspectRatioResolved?(aspectRatio)
    }

    @MainActor
    private func resetLocalImageState() {
        loadState = .loading
        loadedRequest = nil
        knownAspectRatio = nil
        layoutAspectRatio = nil
    }
}

struct ReaderZoomableImage: View {
    let image: PicaXPlatformImage
    let imageID: String
    let displayWidth: CGFloat?
    let containerSize: CGSize?
    var horizontalAlignment: ReaderImageHorizontalAlignment = .center
    var backgroundColor: Color = .black
    let configuration: ReaderZoomConfiguration
    let layoutAspectRatio: Double?
    let dimsImage: Bool
    @AppStorage(ReaderSettingsKey.waifu2xEnabled) private var waifu2xEnabled = false
    @AppStorage(ReaderSettingsKey.enhancementModel) private var enhancementModel = ImageEnhancementModel.standard
    @State private var enhanced: (key: String, image: PicaXPlatformImage)?

    var body: some View {
        let key = waifu2xEnabled && !EnhancedPageStore.isEnhanced(imageID)
            ? "\(enhancementModel.rawValue)#\(imageID)#\(image.size.width)x\(image.size.height)" : nil
        let displayedImage = enhanced?.key == key ? (enhanced?.image ?? image) : image
        Group {
            if displayWidth != nil {
                Image(picaxImage: displayedImage)
                    .resizable()
                    .scaledToFit()
                    .readerImageBrightnessReduction(dimsImage)
            } else {
                ReaderPhotoViewImage(
                    image: displayedImage,
                    imageID: imageID,
                    horizontalAlignment: horizontalAlignment,
                    backgroundColor: backgroundColor,
                    configuration: configuration,
                    dimsImage: dimsImage
                )
                .id(imageID)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: reservedDisplayHeight)
        .task(id: key, priority: .utility) {
            if enhanced != nil { enhanced = nil }
            guard let key else { return }
            if let cached = ReaderImageMemoryCache.image(for: key) {
                enhanced = (key, cached.image)
                return
            }
            // Keep the decoded page visible and skip pages that scroll straight past.
            try? await Task.sleep(nanoseconds: 180_000_000)
            guard !Task.isCancelled, let source = image.picaxCGImage,
                  let output = await ReaderImageEnhancer.shared.upscale(source, using: enhancementModel),
                  !Task.isCancelled else { return }
            let result = PicaXPlatformImage.picaxImage(cgImage: output)
            ReaderImageMemoryCache.store(ReaderDecodedImage(image: result), key: key)
            enhanced = (key, result)
        }
        .onDisappear {
            if enhanced != nil { enhanced = nil }
        }
    }

    private var reservedDisplayHeight: CGFloat? {
        guard let displayWidth, displayWidth > 0 else { return nil }
        if let layoutAspectRatio, layoutAspectRatio.isFinite, layoutAspectRatio > 0 {
            return max(displayWidth * CGFloat(layoutAspectRatio), 120)
        }
        let size = image.size
        guard size.width > 0, size.height > 0 else { return nil }
        return displayWidth * size.height / size.width
    }
}

@MainActor
enum ReaderZoomTapSuppressor {
    private static var suppressUntil = Date.distantPast

    static var shouldSuppressTap: Bool {
        Date() < suppressUntil
    }

    static func suppressTap(for duration: TimeInterval = 0.36) {
        suppressUntil = Date().addingTimeInterval(duration)
    }
}

extension View {
    func readerImageBrightnessReduction(_ isEnabled: Bool) -> some View {
        modifier(ReaderImageDimmingModifier(isEnabled: isEnabled))
    }
}

private struct ReaderImageDimmingModifier: ViewModifier {
    let isEnabled: Bool
    @AppStorage(ReaderSettingsKey.darkModeImageDimmingStrength) private var dimmingStrength = 0.20

    func body(content: Content) -> some View {
        if isEnabled {
            content.overlay {
                Color.black
                    .opacity(min(max(dimmingStrength, 0.05), 0.65))
                    .allowsHitTesting(false)
            }
        } else {
            content
        }
    }
}

#if os(iOS)
struct ReaderPhotoViewImage: UIViewRepresentable {
    let image: UIImage
    let imageID: String
    var horizontalAlignment: ReaderImageHorizontalAlignment = .center
    var backgroundColor: Color = .black
    let configuration: ReaderZoomConfiguration
    let dimsImage: Bool

    func makeUIView(context: Context) -> ReaderPhotoZoomView {
        ReaderPhotoZoomView()
    }

    func updateUIView(_ uiView: ReaderPhotoZoomView, context: Context) {
        uiView.update(
            image: image,
            imageID: imageID,
            horizontalAlignment: horizontalAlignment,
            backgroundColor: UIColor(backgroundColor),
            configuration: configuration,
            dimsImage: dimsImage
        )
    }

    static func dismantleUIView(_ uiView: ReaderPhotoZoomView, coordinator: ()) {
        uiView.prepareForReuse()
    }
}

final class ReaderPhotoZoomView: UIView, UIScrollViewDelegate, UIGestureRecognizerDelegate {
    private let scrollView = UIScrollView()
    private let imageView = UIImageView()
    private var imageID = ""
    private var dimsImage = false
    private var horizontalAlignment: ReaderImageHorizontalAlignment = .center
    private var configuration = ReaderZoomConfiguration(
        pinchEnabled: true,
        doubleTapEnabled: true,
        doubleTapScale: 1.75,
        longPressEnabled: true,
        longPressScale: 1.75,
        longPressTriggerDuration: ReaderZoomConfiguration.defaultLongPressTriggerDuration
    )
    private var longPressStartedZoom = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    func update(
        image: UIImage,
        imageID: String,
        horizontalAlignment: ReaderImageHorizontalAlignment,
        backgroundColor: UIColor,
        configuration: ReaderZoomConfiguration,
        dimsImage: Bool
    ) {
        self.configuration = configuration
        self.dimsImage = dimsImage
        let didChangeImage = self.imageID != imageID
        let didChangeAlignment = self.horizontalAlignment != horizontalAlignment
        self.imageID = imageID
        self.horizontalAlignment = horizontalAlignment
        self.backgroundColor = backgroundColor
        scrollView.backgroundColor = backgroundColor
        if didChangeImage {
            resetZoom(animated: false)
        }
        if imageView.image !== image {
            imageView.image = image
        }
        imageView.alpha = dimsImage ? 0.8 : 1
        configureGestures()
        configureZoomLimits()
        if didChangeImage || didChangeAlignment {
            setNeedsLayout()
        }
    }

    func prepareForReuse() {
        resetZoom(animated: false)
        imageID = ""
        dimsImage = false
        imageView.alpha = 1
        imageView.image = nil
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 0, bounds.height > 0 else { return }
        var focalPoint: CGPoint?
        if scrollView.bounds.size != bounds.size,
           scrollView.zoomScale > scrollView.minimumZoomScale + 0.01,
           imageView.bounds.width > 0, imageView.bounds.height > 0 {
            let center = scrollView.convert(
                CGPoint(x: scrollView.bounds.midX, y: scrollView.bounds.midY),
                to: imageView
            )
            focalPoint = CGPoint(
                x: center.x / imageView.bounds.width,
                y: center.y / imageView.bounds.height
            )
        }
        scrollView.frame = bounds
        layoutImageView(focalPoint: focalPoint)
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? {
        imageView
    }

    func scrollViewDidZoom(_ scrollView: UIScrollView) {
        centerImageView()
        updatePanState()
    }

    private func setup() {
        backgroundColor = .black
        clipsToBounds = true

        scrollView.delegate = self
        scrollView.backgroundColor = .black
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.showsVerticalScrollIndicator = false
        scrollView.bouncesZoom = true
        scrollView.bounces = true
        scrollView.decelerationRate = .fast
        scrollView.contentInsetAdjustmentBehavior = .never
        scrollView.delaysContentTouches = false
        scrollView.canCancelContentTouches = true
        scrollView.panGestureRecognizer.isEnabled = false

        imageView.contentMode = .scaleAspectFit
        imageView.isUserInteractionEnabled = true

        addSubview(scrollView)
        scrollView.addSubview(imageView)
        configureGestures()
        configureZoomLimits()
    }

    private func configureGestures() {
        scrollView.pinchGestureRecognizer?.isEnabled = configuration.pinchEnabled
        if scrollView.gestureRecognizers?.contains(where: { $0.name == "reader.doubleTapZoom" }) != true {
            let recognizer = UITapGestureRecognizer(target: self, action: #selector(handleDoubleTap(_:)))
            recognizer.numberOfTapsRequired = 2
            recognizer.name = "reader.doubleTapZoom"
            recognizer.delegate = self
            scrollView.addGestureRecognizer(recognizer)
        }
        if scrollView.gestureRecognizers?.contains(where: { $0.name == "reader.longPressZoom" }) != true {
            let recognizer = UILongPressGestureRecognizer(target: self, action: #selector(handleLongPress(_:)))
            recognizer.minimumPressDuration = configuration.normalizedLongPressTriggerDuration
            recognizer.allowableMovement = 12
            recognizer.name = "reader.longPressZoom"
            recognizer.delegate = self
            scrollView.addGestureRecognizer(recognizer)
        }
        scrollView.gestureRecognizers?.forEach { recognizer in
            if recognizer.name == "reader.doubleTapZoom" {
                recognizer.isEnabled = configuration.doubleTapEnabled
            } else if recognizer.name == "reader.longPressZoom" {
                recognizer.isEnabled = configuration.longPressEnabled
                (recognizer as? UILongPressGestureRecognizer)?.minimumPressDuration = configuration.normalizedLongPressTriggerDuration
            }
        }
    }

    private func configureZoomLimits() {
        scrollView.minimumZoomScale = 1
        scrollView.maximumZoomScale = max(2.5, configuration.normalizedDoubleTapScale, configuration.normalizedLongPressScale)
        if scrollView.zoomScale < scrollView.minimumZoomScale {
            scrollView.zoomScale = scrollView.minimumZoomScale
        } else if scrollView.zoomScale > scrollView.maximumZoomScale {
            scrollView.zoomScale = scrollView.maximumZoomScale
        }
        updatePanState()
    }

    private func resetZoom(animated: Bool) {
        longPressStartedZoom = false
        scrollView.setZoomScale(scrollView.minimumZoomScale, animated: animated)
        scrollView.contentOffset = .zero
        updatePanState()
    }

    private func layoutImageView(focalPoint: CGPoint?) {
        guard let image = imageView.image, image.size.width > 0, image.size.height > 0 else {
            imageView.frame = bounds
            scrollView.contentSize = bounds.size
            return
        }

        let scale = min(bounds.width / image.size.width, bounds.height / image.size.height)
        let fittedSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        imageView.bounds = CGRect(origin: .zero, size: fittedSize)
        scrollView.contentSize = CGSize(
            width: fittedSize.width * scrollView.zoomScale,
            height: fittedSize.height * scrollView.zoomScale
        )
        centerImageView()
        if let focalPoint {
            let center = imageView.convert(
                CGPoint(x: focalPoint.x * fittedSize.width, y: focalPoint.y * fittedSize.height),
                to: scrollView
            )
            scrollView.contentOffset = CGPoint(
                x: min(max(center.x - bounds.width * 0.5, 0), max(scrollView.contentSize.width - bounds.width, 0)),
                y: min(max(center.y - bounds.height * 0.5, 0), max(scrollView.contentSize.height - bounds.height, 0))
            )
        }
    }

    private func centerImageView() {
        let contentSize = scrollView.contentSize
        let leftoverWidth = max(bounds.width - contentSize.width, 0)
        let offsetX: CGFloat
        switch horizontalAlignment {
        case .center:
            offsetX = leftoverWidth * 0.5
        case .leading:
            offsetX = 0
        case .trailing:
            offsetX = leftoverWidth
        }
        let offsetY = max((bounds.height - contentSize.height) * 0.5, 0)
        imageView.center = CGPoint(
            x: contentSize.width * 0.5 + offsetX,
            y: contentSize.height * 0.5 + offsetY
        )
    }

    private func updatePanState() {
        scrollView.panGestureRecognizer.isEnabled = scrollView.zoomScale > scrollView.minimumZoomScale + 0.01
    }

    @objc private func handleDoubleTap(_ recognizer: UITapGestureRecognizer) {
        guard configuration.doubleTapEnabled, recognizer.state == .ended else { return }
        ReaderZoomTapSuppressor.suppressTap()
        if scrollView.zoomScale > scrollView.minimumZoomScale + 0.01 {
            scrollView.setZoomScale(scrollView.minimumZoomScale, animated: true)
            return
        }

        zoom(to: configuration.normalizedDoubleTapScale, at: recognizer.location(in: imageView), animated: true)
    }

    @objc private func handleLongPress(_ recognizer: UILongPressGestureRecognizer) {
        guard configuration.longPressEnabled else { return }
        switch recognizer.state {
        case .began:
            ReaderZoomTapSuppressor.suppressTap(for: 0.5)
            guard scrollView.zoomScale <= scrollView.minimumZoomScale + 0.01 else {
                longPressStartedZoom = false
                return
            }
            longPressStartedZoom = true
            zoom(to: configuration.normalizedLongPressScale, at: recognizer.location(in: imageView), animated: true)
        case .changed:
            if longPressStartedZoom {
                ReaderZoomTapSuppressor.suppressTap(for: 0.5)
            }
        case .ended, .cancelled, .failed:
            if longPressStartedZoom {
                ReaderZoomTapSuppressor.suppressTap()
                scrollView.setZoomScale(scrollView.minimumZoomScale, animated: true)
            }
            longPressStartedZoom = false
        default:
            break
        }
    }

    private func zoom(to multiplier: CGFloat, at imageLocation: CGPoint, animated: Bool) {
        let targetScale = min(max(scrollView.minimumZoomScale * multiplier, scrollView.minimumZoomScale), scrollView.maximumZoomScale)
        let size = CGSize(width: bounds.width / targetScale, height: bounds.height / targetScale)
        let zoomRect = CGRect(
            x: imageLocation.x - size.width * 0.5,
            y: imageLocation.y - size.height * 0.5,
            width: size.width,
            height: size.height
        )
        scrollView.zoom(to: zoomRect, animated: animated)
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        true
    }
}
#elseif os(macOS)
struct ReaderPhotoViewImage: View {
    let image: PicaXPlatformImage
    let imageID: String
    var horizontalAlignment: ReaderImageHorizontalAlignment = .center
    var backgroundColor: Color = .black
    let configuration: ReaderZoomConfiguration
    let dimsImage: Bool

    var body: some View {
        MacOSReaderZoomView(
            image: image,
            imageID: imageID,
            horizontalAlignment: horizontalAlignment,
            backgroundColor: backgroundColor,
            configuration: configuration,
            dimsImage: dimsImage
        )
    }
}
#else
struct ReaderPhotoViewImage: View {
    let image: PicaXPlatformImage
    let imageID: String
    var horizontalAlignment: ReaderImageHorizontalAlignment = .center
    var backgroundColor: Color = .black
    let configuration: ReaderZoomConfiguration
    let dimsImage: Bool

    var body: some View {
        Image(picaxImage: image)
            .resizable()
            .scaledToFit()
            .readerImageBrightnessReduction(dimsImage)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: horizontalAlignment.swiftUIAlignment)
            .background(backgroundColor)
    }
}
#endif

func + (lhs: CGSize, rhs: CGSize) -> CGSize {
    CGSize(width: lhs.width + rhs.width, height: lhs.height + rhs.height)
}

nonisolated struct ReaderDecodedImage: @unchecked Sendable {
    let image: PicaXPlatformImage

    var aspectRatio: Double {
        let size = image.size
        guard size.width > 0, size.height > 0 else { return 1.4 }
        return Double(size.height / size.width)
    }
}

struct ReaderHistoryRecordSnapshot: Equatable {
    let item: ComicListItem
    let chapterIndex: Int
    let pageIndex: Int
    let totalPages: Int
    let totalChapters: Int
}

struct ReaderProgressSelectionContext: Identifiable, Equatable {
    let id = UUID()
    let chapterIndex: Int
    let chapterTitle: String
    let pageIndex: Int
    let pageCount: Int
}

struct ReaderProgressJumpRequest: Equatable {
    let id = UUID()
    let chapterIndex: Int
    let pageIndex: Int
}

nonisolated private final class ReaderImageMemoryCacheStorage: @unchecked Sendable {
    static let shared = ReaderImageMemoryCacheStorage()

    private let cache: NSCache<NSString, PicaXPlatformImage> = {
        let cache = NSCache<NSString, PicaXPlatformImage>()
        let preset = ImageMemoryCachePreset.current()
        cache.countLimit = preset.readerCountLimit
        cache.totalCostLimit = preset.readerCostLimitBytes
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

    func image(for key: String) -> ReaderDecodedImage? {
        guard let image = cache.object(forKey: key as NSString) else {
            return nil
        }
        return ReaderDecodedImage(image: image)
    }

    func store(_ decodedImage: ReaderDecodedImage, key: String) {
        cache.setObject(decodedImage.image, forKey: key as NSString, cost: decodedImage.image.picaxEstimatedMemoryCost)
    }

    func removeAll() {
        cache.removeAllObjects()
    }

    func applyLimits(preset: ImageMemoryCachePreset) {
        cache.countLimit = preset.readerCountLimit
        cache.totalCostLimit = preset.readerCostLimitBytes
    }
}

enum ReaderImageMemoryCache {
    nonisolated static func image(for key: String) -> ReaderDecodedImage? {
        ReaderImageMemoryCacheStorage.shared.image(for: key)
    }

    nonisolated static func store(_ decodedImage: ReaderDecodedImage, key: String) {
        ReaderImageMemoryCacheStorage.shared.store(decodedImage, key: key)
    }

    nonisolated static func clear() {
        ReaderImageMemoryCacheStorage.shared.removeAll()
    }
}

nonisolated final class ReaderImageAspectRatioCache: @unchecked Sendable {
    static let shared = ReaderImageAspectRatioCache()

    private let lock = NSLock()
    private var aspectRatios: [String: Double] = [:]
    private var insertionOrder: [String] = []
    private let maxEntries = 800

    private init() {}

    func aspectRatio(for key: String) -> Double? {
        lock.lock()
        defer { lock.unlock() }
        return aspectRatios[key]
    }

    func store(_ aspectRatio: Double, for key: String) {
        guard aspectRatio.isFinite, aspectRatio > 0 else { return }
        lock.lock()
        defer { lock.unlock() }
        let isNewKey = aspectRatios[key] == nil
        aspectRatios[key] = aspectRatio
        if isNewKey {
            insertionOrder.append(key)
        }
        if aspectRatios.count > maxEntries, !insertionOrder.isEmpty {
            let overflow = aspectRatios.count - maxEntries
            let evictedKeys = insertionOrder.prefix(overflow)
            insertionOrder.removeFirst(min(overflow, insertionOrder.count))
            for evictedKey in evictedKeys {
                aspectRatios.removeValue(forKey: evictedKey)
            }
        }
    }
}

enum ReaderImageDecoder {
    nonisolated private static let maxDecodedPixelDimension = 8_192
    nonisolated private static let maxConcurrentPreloads = 3

    nonisolated static func image(
        url: URL,
        targetPixelWidth: Int?,
        decodePriority: TaskPriority = .userInitiated,
        onAspectRatioResolved: (@MainActor (Double) -> Void)? = nil
    ) async throws -> ReaderDecodedImage {
        let cacheKey = cacheKey(url: url, targetPixelWidth: targetPixelWidth)
        if let cached = ReaderImageMemoryCache.image(for: cacheKey) {
            return cached
        }

        var data = try await ImageCacheService.data(for: url)
        guard !Task.isCancelled else { throw CancellationError() }
        if let aspectRatio = encodedAspectRatio(data: data) {
            await onAspectRatioResolved?(aspectRatio)
        }
        let decoded: ReaderDecodedImage
        var shouldRepairDiskCache = false
        do {
            decoded = try await decode(data: data, url: url, targetPixelWidth: targetPixelWidth, priority: decodePriority)
        } catch where error.isTaskCancellation {
            throw error
        } catch {
            guard url.picaxLocalFileURL == nil else { throw error }
            ImageCacheService.removeCachedImageData(for: url)
            data = try await ImageCacheService.data(for: url, storesInCache: false)
            guard !Task.isCancelled else { throw CancellationError() }
            if let aspectRatio = encodedAspectRatio(data: data) {
                await onAspectRatioResolved?(aspectRatio)
            }
            decoded = try await decode(data: data, url: url, targetPixelWidth: targetPixelWidth, priority: decodePriority)
            shouldRepairDiskCache = true
        }
        if shouldRepairDiskCache {
            Task.detached(priority: .utility) {
                ImageCacheService.storeDecodedImageData(data, for: url)
            }
        }
        ReaderImageMemoryCache.store(decoded, key: cacheKey)
        return decoded
    }

    nonisolated static func preload(urlStrings: [String], targetPixelWidth: Int?) async {
        let targets: [(urlString: String, url: URL)] = urlStrings.compactMap { urlString in
            guard let url = URL.picaxResolved(from: urlString),
                  ReaderImageMemoryCache.image(for: cacheKey(url: url, targetPixelWidth: targetPixelWidth)) == nil else {
                return nil
            }
            return (urlString, url)
        }
        guard !targets.isEmpty else { return }

        await withTaskGroup(of: Void.self) { group in
            var nextIndex = 0
            let initialBatch = min(maxConcurrentPreloads, targets.count)
            for _ in 0..<initialBatch {
                let target = targets[nextIndex]
                nextIndex += 1
                group.addTask(priority: .utility) {
                    await preloadSingle(urlString: target.urlString, url: target.url, targetPixelWidth: targetPixelWidth)
                }
            }

            while await group.next() != nil {
                guard !Task.isCancelled, nextIndex < targets.count else { continue }
                let target = targets[nextIndex]
                nextIndex += 1
                group.addTask(priority: .utility) {
                    await preloadSingle(urlString: target.urlString, url: target.url, targetPixelWidth: targetPixelWidth)
                }
            }
        }
    }

    private nonisolated static func preloadSingle(urlString: String, url: URL, targetPixelWidth: Int?) async {
        guard !Task.isCancelled else { return }
        if let decodedImage = try? await image(
            url: url,
            targetPixelWidth: targetPixelWidth,
            decodePriority: .utility
        ) {
            ReaderImageAspectRatioCache.shared.store(decodedImage.aspectRatio, for: urlString)
        }
    }

    private nonisolated static func decode(data: Data, url: URL, targetPixelWidth: Int?, priority: TaskPriority) async throws -> ReaderDecodedImage {
        let task = Task.detached(priority: priority) {
            if Task.isCancelled {
                throw CancellationError()
            }

            let image = JmImageScrambler.decodedImage(
                data: data,
                url: url,
                targetPixelWidth: targetPixelWidth
            ) ?? downsampledImage(data: data, targetPixelWidth: targetPixelWidth)
              ?? eagerlyDecodedImage(data: data)
              ?? PicaXPlatformImage.picaxImage(data: data)

            guard let image else {
                throw URLError(.cannotDecodeContentData)
            }
            return ReaderDecodedImage(image: image)
        }
        return try await withTaskCancellationHandler {
            try await task.value
        } onCancel: {
            task.cancel()
        }
    }

    nonisolated static func downsampledImage(data: Data, targetPixelWidth: Int?) -> PicaXPlatformImage? {
        guard let targetPixelWidth,
              targetPixelWidth > 0,
              let source = CGImageSourceCreateWithData(data as CFData, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let sourceWidthNumber = properties[kCGImagePropertyPixelWidth] as? NSNumber,
              let sourceHeightNumber = properties[kCGImagePropertyPixelHeight] as? NSNumber,
              sourceWidthNumber.doubleValue > 0,
              sourceHeightNumber.doubleValue > 0 else {
            return nil
        }

        let sourceWidth = CGFloat(sourceWidthNumber.doubleValue)
        let sourceHeight = CGFloat(sourceHeightNumber.doubleValue)
        let outputWidth = min(CGFloat(targetPixelWidth), sourceWidth)
        let scale = outputWidth / sourceWidth
        let rawMaxPixelSize = max(Int((sourceHeight * scale).rounded(.up)), Int(outputWidth.rounded(.up)), 1)
        let maxPixelSize = min(rawMaxPixelSize, maxDecodedPixelDimension)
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

    private nonisolated static func encodedAspectRatio(data: Data) -> Double? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let widthNumber = properties[kCGImagePropertyPixelWidth] as? NSNumber,
              let heightNumber = properties[kCGImagePropertyPixelHeight] as? NSNumber,
              widthNumber.doubleValue > 0,
              heightNumber.doubleValue > 0 else {
            return nil
        }
        let orientation = (properties[kCGImagePropertyOrientation] as? NSNumber)?.intValue ?? 1
        let swapsDimensions = (5...8).contains(orientation)
        let width = swapsDimensions ? heightNumber.doubleValue : widthNumber.doubleValue
        let height = swapsDimensions ? widthNumber.doubleValue : heightNumber.doubleValue
        let aspectRatio = height / width
        return aspectRatio.isFinite && aspectRatio > 0 ? aspectRatio : nil
    }

    private nonisolated static func cacheKey(url: URL, targetPixelWidth: Int?) -> String {
        "\(url.absoluteString)#\(targetPixelWidth ?? 0)"
    }
}

enum JmImageScrambler {
    private nonisolated static let scrambleID = 220_980

    struct DecodedStorageImage: Sendable {
        let data: Data
        let fileExtension: String?
    }

    enum DecodingError: LocalizedError {
        case invalidImage
        case cannotReorder
        case cannotEncode

        var errorDescription: String? {
            switch self {
            case .invalidImage:
                "JMComic 图片数据无效，无法在下载时解密。"
            case .cannotReorder:
                "JMComic 图片分块重组失败。"
            case .cannotEncode:
                "JMComic 图片解密后无法保存。"
            }
        }
    }

    nonisolated static func decodedImage(data: Data, url: URL, targetPixelWidth: Int?) -> PicaXPlatformImage? {
        guard let info = imageInfo(from: url),
              let segmentCount = segmentCount(epsID: info.epsID, pictureName: info.pictureName),
              segmentCount > 1,
              let cgImage = originalCGImage(data: data) else {
            return nil
        }

        guard let rendered = reorderedImage(cgImage: cgImage, segmentCount: segmentCount) else {
            return PicaXPlatformImage.picaxImage(cgImage: cgImage)
        }
        let finalImage = scaledImageIfNeeded(cgImage: rendered, targetPixelWidth: targetPixelWidth) ?? rendered
        return PicaXPlatformImage.picaxImage(cgImage: finalImage)
    }

    nonisolated static func decodedDataForStorage(data: Data, url: URL) throws -> DecodedStorageImage {
        guard let info = imageInfo(from: url),
              let segmentCount = segmentCount(epsID: info.epsID, pictureName: info.pictureName),
              segmentCount > 1 else {
            return DecodedStorageImage(data: data, fileExtension: nil)
        }
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let cgImage = CGImageSourceCreateImageAtIndex(source, 0, [
                kCGImageSourceShouldCache: true,
                kCGImageSourceShouldCacheImmediately: true
              ] as CFDictionary) else {
            throw DecodingError.invalidImage
        }
        guard let rendered = reorderedImage(cgImage: cgImage, segmentCount: segmentCount) else {
            throw DecodingError.cannotReorder
        }

        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            output,
            "public.jpeg" as CFString,
            1,
            nil
        ) else {
            throw DecodingError.cannotEncode
        }
        CGImageDestinationAddImage(destination, rendered, [
            kCGImageDestinationLossyCompressionQuality: 0.95
        ] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else {
            throw DecodingError.cannotEncode
        }
        return DecodedStorageImage(data: output as Data, fileExtension: "jpg")
    }

    private nonisolated static func imageInfo(from url: URL) -> (epsID: Int, pictureName: String)? {
        let components = url.pathComponents
        guard let photosIndex = components.lastIndex(of: "photos"),
              components.indices.contains(photosIndex + 2),
              let epsID = Int(components[photosIndex + 1]) else {
            return nil
        }

        let pictureName = (components[photosIndex + 2] as NSString).deletingPathExtension
        guard !pictureName.isEmpty else { return nil }
        return (epsID, pictureName)
    }

    private nonisolated static func segmentCount(epsID: Int, pictureName: String) -> Int? {
        if epsID < scrambleID {
            return 0
        }
        if epsID < 268_850 {
            return 10
        }

        let hashInput = "\(epsID)\(pictureName)"
        let digest = Insecure.MD5.hash(data: Data(hashInput.utf8))
            .map { String(format: "%02x", $0) }
            .joined()
        guard let last = digest.utf8.last else { return nil }

        let divisor = epsID > 421_926 ? 8 : 10
        return Int(last % UInt8(divisor)) * 2 + 2
    }

    private nonisolated static func originalCGImage(data: Data) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            return nil
        }
        return CGImageSourceCreateImageAtIndex(source, 0, [
            kCGImageSourceShouldCache: true,
            kCGImageSourceShouldCacheImmediately: true
        ] as CFDictionary)
    }

    private nonisolated static func reorderedImage(cgImage: CGImage, segmentCount: Int) -> CGImage? {
        let width = cgImage.width
        let height = cgImage.height
        let blockHeight = height / segmentCount
        let remainder = height % segmentCount
        guard width > 0, height > 0, blockHeight > 0 else { return cgImage }

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue
        guard let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else {
            return nil
        }

        context.interpolationQuality = .none
        var destinationTop = 0
        for index in stride(from: segmentCount - 1, through: 0, by: -1) {
            let sourceTop = index * blockHeight
            let currentHeight = blockHeight + (index == segmentCount - 1 ? remainder : 0)
            let cropRect = CGRect(x: 0, y: sourceTop, width: width, height: currentHeight)
            guard let slice = cgImage.cropping(to: cropRect) else { continue }
            // CGContext origin is bottom-left; top-down y maps to height - destinationTop - currentHeight.
            let destinationY = height - destinationTop - currentHeight
            context.draw(slice, in: CGRect(x: 0, y: destinationY, width: width, height: currentHeight))
            destinationTop += currentHeight
        }
        return context.makeImage()
    }

    private nonisolated static func scaledImageIfNeeded(cgImage: CGImage, targetPixelWidth: Int?) -> CGImage? {
        guard let targetPixelWidth,
              targetPixelWidth > 0,
              cgImage.width > targetPixelWidth,
              cgImage.width > 0,
              cgImage.height > 0 else {
            return cgImage
        }

        let scale = CGFloat(targetPixelWidth) / CGFloat(cgImage.width)
        let targetHeight = max(Int((CGFloat(cgImage.height) * scale).rounded(.up)), 1)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue
        guard let context = CGContext(
            data: nil,
            width: targetPixelWidth,
            height: targetHeight,
            bitsPerComponent: 8,
            bytesPerRow: targetPixelWidth * 4,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else {
            return nil
        }

        context.interpolationQuality = .high
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: CGFloat(targetPixelWidth), height: CGFloat(targetHeight)))
        return context.makeImage()
    }
}

enum ReaderImageLoadState {
    case loading
    case loaded(PicaXPlatformImage)
    case failed
}

struct ReaderImagePlaceholder: View {
    var height: CGFloat? = nil
    var pageNumber: Int? = nil

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.white.opacity(0.06))
            VStack(spacing: 8) {
                ProgressView()
                    .tint(.white.opacity(0.72))
                if let pageNumber {
                    Text("\(pageNumber)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.white.opacity(0.45))
                }
            }
        }
        .frame(height: height ?? 280)
        .padding(.horizontal, 10)
    }
}

struct ReaderImageFailure: View {
    var height: CGFloat? = nil
    var pageNumber: Int? = nil
    let retry: () -> Void

    private var failureSymbolName: String {
        if #available(iOS 17.0, macOS 14.0, *) {
            "photo.badge.exclamationmark"
        } else {
            "exclamationmark.triangle"
        }
    }

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: failureSymbolName)
                .font(.title2)
            Text(pageNumber.map { "第 \($0) 页加载失败" } ?? "图片加载失败")
                .font(.footnote)
            Button {
                ReaderZoomTapSuppressor.suppressTap()
                AppHaptics.lightImpact()
                retry()
            } label: {
                Label("重试", systemImage: "arrow.clockwise")
                    .font(.footnote.weight(.semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.white.opacity(0.16), in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .foregroundStyle(.white.opacity(0.74))
        .frame(maxWidth: .infinity)
        .frame(height: height ?? 240)
        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .padding(.horizontal, 10)
    }
}
