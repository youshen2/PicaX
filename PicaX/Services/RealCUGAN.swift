import CoreGraphics
import CoreML
import CoreVideo

nonisolated enum RealCUGAN {
    // The 176 px input includes 24 px of context around a 128 px tile.
    private static let inputSize = 176
    private static let border = 24
    private static let tile = inputSize - 2 * border
    private static let overlap = 8

    static func render(_ network: MLModel, source: CGContext, destination: CGContext) -> CGImage? {
        var buffer: CVPixelBuffer?
        let attributes = [kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary
        guard CVPixelBufferCreate(nil, inputSize, inputSize, kCVPixelFormatType_32BGRA, attributes, &buffer) == kCVReturnSuccess,
              let input = buffer,
              let features = try? MLDictionaryFeatureProvider(dictionary: ["rgb": MLFeatureValue(pixelBuffer: input)]) else { return nil }

        for y in stride(from: 0, to: max(source.height - overlap, 1), by: tile - overlap) {
            for x in stride(from: 0, to: max(source.width - overlap, 1), by: tile - overlap) {
                guard !Task.isCancelled else { return nil }
                let success = autoreleasepool {
                    guard fill(input, from: source, x: x, y: y),
                          let prediction = try? network.prediction(from: features),
                          let output = prediction.featureValue(for: "result")?.imageBufferValue else { return false }
                    return write(output, from: source, to: destination, x: x, y: y)
                }
                guard success else { return nil }
            }
        }
        return destination.makeImage()
    }

    private static func fill(_ buffer: CVPixelBuffer, from source: CGContext, x: Int, y: Int) -> Bool {
        guard CVPixelBufferLockBaseAddress(buffer, []) == kCVReturnSuccess else { return false }
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        let pixels = source.data!.assumingMemoryBound(to: UInt8.self)
        let input = CVPixelBufferGetBaseAddress(buffer)!.assumingMemoryBound(to: UInt8.self)
        let rowBytes = CVPixelBufferGetBytesPerRow(buffer)
        for row in 0..<inputSize {
            let src = pixels + min(max(y + row - border, 0), source.height - 1) * source.bytesPerRow
            let dst = input + row * rowBytes
            for column in 0..<inputSize {
                let pixel = src + min(max(x + column - border, 0), source.width - 1) * 4
                let offset = column * 4
                dst[offset] = pixel[2]
                dst[offset + 1] = pixel[1]
                dst[offset + 2] = pixel[0]
                dst[offset + 3] = 255
            }
        }
        return true
    }

    private static func write(_ output: CVPixelBuffer, from source: CGContext, to destination: CGContext, x: Int, y: Int) -> Bool {
        guard CVPixelBufferLockBaseAddress(output, .readOnly) == kCVReturnSuccess else { return false }
        defer { CVPixelBufferUnlockBaseAddress(output, .readOnly) }
        let original = source.data!.assumingMemoryBound(to: UInt8.self)
        let result = destination.data!.assumingMemoryBound(to: UInt8.self)
        let pixels = CVPixelBufferGetBaseAddress(output)!.assumingMemoryBound(to: UInt8.self)
        let rowBytes = CVPixelBufferGetBytesPerRow(output)
        let blend = 2 * overlap
        for row in 0..<(2 * min(tile, source.height - y)) {
            let src = pixels + row * rowBytes
            let dst = result + (2 * y + row) * destination.bytesPerRow + x * 8
            let alphaRow = original + (y + row / 2) * source.bytesPerRow + x * 4
            let vertical = y == 0 ? blend : min(row + 1, blend)
            for column in 0..<(2 * min(tile, source.width - x)) {
                // Cross-fade the edges because the model uses per-tile channel statistics.
                let horizontal = x == 0 ? blend : min(column + 1, blend)
                let weight = horizontal * vertical
                let alpha = alphaRow[column / 2 * 4 + 3]
                let offset = column * 4
                for channel in 0..<3 {
                    let value = min(src[offset + 2 - channel], alpha)
                    if weight == blend * blend {
                        dst[offset + channel] = value
                    } else {
                        let old = Int(dst[offset + channel])
                        dst[offset + channel] = UInt8(old + (Int(value) - old) * weight / (blend * blend))
                    }
                }
                dst[offset + 3] = alpha
            }
        }
        return true
    }
}
