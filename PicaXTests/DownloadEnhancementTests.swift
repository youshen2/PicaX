import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import PicaX

@MainActor
final class DownloadEnhancementTests: XCTestCase {
    func testSwitchingModelsUsesOriginalAndKeepsPageOrder() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }

        let first = directory.appendingPathComponent("0001.png")
        let second = directory.appendingPathComponent("0002.png")
        let context = try XCTUnwrap(CGContext(
            data: nil, width: 151, height: 40, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.setFillColor(gray: 1, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 151, height: 40))
        context.setFillColor(gray: 0.15, alpha: 1)
        context.fill(CGRect(x: 14, y: 12, width: 132, height: 5))
        let output = try XCTUnwrap(CGImageDestinationCreateWithURL(first as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(output, try XCTUnwrap(context.makeImage()), nil)
        XCTAssertTrue(CGImageDestinationFinalize(output))
        try FileManager.default.copyItem(at: first, to: second)
        let original = try Data(contentsOf: first)

        let enhancer = ReaderImageEnhancer.shared
        var variants = Set<Data>()
        for model in ImageEnhancementModel.bundled {
            let result = await enhancer.processPage(first, model: model)
            XCTAssertEqual(result, .changed, model.title)
            let copy = EnhancedPageStore.copyURL(for: first, model: model)
            XCTAssertTrue(EnhancedPageStore.isEnhanced(copy.absoluteString))
            let pages = try EnhancedPageStore.pages(in: directory)
            XCTAssertEqual(pages.map(\.lastPathComponent), [copy.lastPathComponent, second.lastPathComponent])
            XCTAssertEqual(try Data(contentsOf: XCTUnwrap(pages.last)), original)
            let source = try XCTUnwrap(CGImageSourceCreateWithURL(copy as CFURL, nil))
            let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
            XCTAssertEqual(image.width, 302)
            XCTAssertEqual(image.height, 80)
            variants.insert(try Data(contentsOf: copy))
        }
        XCTAssertEqual(variants.count, ImageEnhancementModel.bundled.count)
        let repeated = await enhancer.processPage(first, model: ImageEnhancementModel.bundled.last)
        XCTAssertEqual(repeated, .unchanged)
        let removed = await enhancer.processPage(first, model: nil)
        XCTAssertEqual(removed, .changed)
        XCTAssertEqual(try EnhancedPageStore.pages(in: directory).map(\.lastPathComponent), ["0001.png", "0002.png"])
        XCTAssertEqual(try Data(contentsOf: first), original)
    }

    func testMangaJaNaiUsesBundledModelForColorCovers() async throws {
        let context = try XCTUnwrap(CGContext(
            data: nil, width: 64, height: 80, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.setFillColor(red: 0.1, green: 0.4, blue: 0.8, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 64, height: 80))
        let cover = try XCTUnwrap(context.makeImage())
        let enhancer = ReaderImageEnhancer.shared
        let expected = await enhancer.upscale(cover, using: .standard)
        let result = await enhancer.upscale(cover, using: .mangaJaNai)
        XCTAssertEqual(try XCTUnwrap(result?.dataProvider?.data) as Data, try XCTUnwrap(expected?.dataProvider?.data) as Data)
    }

    func testDownloadQueuePreservesModelAndReadsOlderTasks() throws {
        let item = ComicListItem(id: "test", platform: .local, title: "测试", subtitle: "", coverURLString: "",
                                 tags: [], pageCount: 1, likesCount: nil, favoriteDate: nil)
        for option: ImageEnhancementModel? in [nil, .strong, .cuganHigh, .anime6B, .mangaJaNai] {
            let task = ComicDownloadTask(item: item, downloadsComments: false, enhancementModel: option)
            let data = try JSONEncoder().encode(task)
            let restored = try JSONDecoder().decode(ComicDownloadTask.self, from: data)
            XCTAssertEqual(restored.enhancementModel, option)
        }
    }
}
