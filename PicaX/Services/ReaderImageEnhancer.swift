import CoreGraphics
import CoreML
import Foundation

// Run one page at a time so simultaneous reader loads share a model and a bounded working set.
actor ReaderImageEnhancer {
    static let shared = ReaderImageEnhancer()

    private var loaded: (model: ImageEnhancementModel, network: MLModel)?

    private func network(for model: ImageEnhancementModel) -> MLModel? {
        if let loaded, loaded.model == model { return loaded.network }
        let url = model.packageChecksum == nil
            ? Bundle.main.url(forResource: model.resource, withExtension: "mlmodelc")
            : model.compiledURL
        guard let url, let network = try? MLModel(contentsOf: url, configuration: MLModelConfiguration()) else { return nil }
        loaded = (model, network)
        return network
    }

    // Cap the output bitmap at 12 MP and the reader's 8192-pixel dimension limit.
    static func supports(width: Int, height: Int) -> Bool {
        max(width, height) <= 4096 && width * height <= 3_000_000
    }

    func upscale(_ image: CGImage, using model: ImageEnhancementModel) -> CGImage? {
        let width = image.width
        let height = image.height
        guard !Task.isCancelled, Self.supports(width: width, height: height),
              let source = bitmap(width: width, height: height),
              let destination = bitmap(width: width * 2, height: height * 2) else { return nil }

        source.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        // The monochrome model would turn color covers into halftones.
        let selected = model == .mangaJaNai && Self.hasColor(source) ? ImageEnhancementModel.standard : model
        guard let network = network(for: selected) else { return nil }
        if let upscaler = PixelBufferUpscaler(model: selected) {
            return upscaler.render(network, source: source, destination: destination)
        }
        guard let input = try? MLMultiArray(shape: [3, 156, 156], dataType: .double),
              let features = try? MLDictionaryFeatureProvider(dictionary: ["input": input]) else { return nil }

        for y in stride(from: 0, to: height, by: Self.tileSize) {
            for x in stride(from: 0, to: width, by: Self.tileSize) {
                guard !Task.isCancelled else { return nil }
                let succeeded = autoreleasepool {
                    Self.fillInput(input, from: source, x: x, y: y)
                    guard let prediction = try? network.prediction(from: features),
                          let output = prediction.featureValue(for: "conv7")?.multiArrayValue else { return false }
                    Self.writeOutput(output, from: source, to: destination, x: x, y: y)
                    return true
                }
                guard succeeded else { return nil }
            }
        }
        return destination.makeImage()
    }

    private static func hasColor(_ source: CGContext) -> Bool {
        let pixels = source.data!.assumingMemoryBound(to: UInt8.self)
        // Ignore slight JPEG tints and isolated colored pixels on scanned pages.
        let threshold = source.width * source.height / (8 * 8 * 500)
        var colored = 0
        for y in stride(from: 0, to: source.height, by: 8) {
            let row = pixels + y * source.bytesPerRow
            for x in stride(from: 0, to: source.width, by: 8) {
                let p = row + x * 4
                if max(p[0], p[1], p[2]) - min(p[0], p[1], p[2]) > 16 {
                    colored += 1
                    if colored > threshold { return true }
                }
            }
        }
        return false
    }

    private func bitmap(width: Int, height: Int) -> CGContext? {
        CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        )
    }

    // Waifu2x upconv_7 consumes planar RGB with seven context pixels on every side.
    // Only the central 142 × 142 pixels become the 284 × 284 output tile.
    private static let tileSize = 142
    private static let border = 7

    private static func fillInput(_ input: MLMultiArray, from source: CGContext, x: Int, y: Int) {
        let size = Self.tileSize + 2 * Self.border
        let plane = size * size
        let values = input.dataPointer.assumingMemoryBound(to: Double.self)
        let pixels = source.data!.assumingMemoryBound(to: UInt8.self)
        let width = source.width
        let height = source.height
        for row in 0..<size {
            let sourceY = min(max(y + row - Self.border, 0), height - 1)
            let scanline = pixels + sourceY * width * 4
            for column in 0..<size {
                let sourceX = min(max(x + column - Self.border, 0), width - 1)
                let offset = row * size + column
                let pixel = scanline + sourceX * 4
                values[offset] = Double(pixel[0]) / 255
                values[plane + offset] = Double(pixel[1]) / 255
                values[2 * plane + offset] = Double(pixel[2]) / 255
            }
        }
    }

    private static func writeOutput(_ output: MLMultiArray, from source: CGContext, to destination: CGContext, x: Int, y: Int) {
        let values = output.dataPointer.assumingMemoryBound(to: Double.self)
        let strides = output.strides.suffix(3).map(\.intValue)
        let original = source.data!.assumingMemoryBound(to: UInt8.self)
        let result = destination.data!.assumingMemoryBound(to: UInt8.self)
        let width = source.width
        let rows = 2 * min(Self.tileSize, source.height - y)
        let columns = 2 * min(Self.tileSize, width - x)
        for row in 0..<rows {
            let sourceRow = original + (y + row / 2) * width * 4
            let outputRow = result + ((2 * y + row) * width * 2 + 2 * x) * 4
            for column in 0..<columns {
                let offset = row * strides[1] + column * strides[2]
                let pixel = outputRow + column * 4
                let alpha = sourceRow[column / 2 * 4 + 3]
                for channel in 0..<3 {
                    let value = values[channel * strides[0] + offset] * 255
                    pixel[channel] = UInt8(min(max(value.rounded(), 0), Double(alpha)))
                }
                pixel[3] = alpha
            }
        }
    }
}
