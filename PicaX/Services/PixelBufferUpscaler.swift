import CoreGraphics
import CoreML
import CoreVideo

nonisolated struct PixelBufferUpscaler {
    private let inputSize: Int
    private let border: Int
    private let outputInset: Int
    private let step: Int
    private let inputName: String
    private let outputName: String
    private let overlap = 8
    private var tile: Int { inputSize - 2 * border }

    init?(model: ImageEnhancementModel) {
        switch model {
        case .cugan, .cuganHigh:
            // Real-CUGAN crops its own 24 px context before emitting the tile.
            inputSize = 176
            border = 24
            outputInset = 0
            step = 1
            inputName = "rgb"
            outputName = "result"
        case .anime6B:
            inputSize = 512
            border = 32
            outputInset = border * 4
            step = 2
            inputName = "input"
            outputName = "output"
        case .mangaJaNai:
            inputSize = 256
            border = 16
            outputInset = border * 2
            step = 1
            inputName = "rgb"
            outputName = "result"
        default:
            return nil
        }
    }

    func render(_ network: MLModel, source: CGContext, destination: CGContext) -> CGImage? {
        var buffer: CVPixelBuffer?
        let attributes = [kCVPixelBufferIOSurfacePropertiesKey: [:]] as CFDictionary
        guard CVPixelBufferCreate(nil, inputSize, inputSize, kCVPixelFormatType_32BGRA, attributes, &buffer) == kCVReturnSuccess,
              let input = buffer,
              let features = try? MLDictionaryFeatureProvider(dictionary: [inputName: MLFeatureValue(pixelBuffer: input)]) else { return nil }

        for y in stride(from: 0, to: max(source.height - overlap, 1), by: tile - overlap) {
            for x in stride(from: 0, to: max(source.width - overlap, 1), by: tile - overlap) {
                guard !Task.isCancelled else { return nil }
                let success = autoreleasepool {
                    guard fill(input, from: source, x: x, y: y),
                          let prediction = try? network.prediction(from: features),
                          let output = prediction.featureValue(for: outputName)?.imageBufferValue else { return false }
                    return write(output, from: source, to: destination, x: x, y: y)
                }
                guard success else { return nil }
            }
        }
        return destination.makeImage()
    }

    private func fill(_ buffer: CVPixelBuffer, from source: CGContext, x: Int, y: Int) -> Bool {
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

    private func write(_ output: CVPixelBuffer, from source: CGContext, to destination: CGContext, x: Int, y: Int) -> Bool {
        guard CVPixelBufferLockBaseAddress(output, .readOnly) == kCVReturnSuccess else { return false }
        defer { CVPixelBufferUnlockBaseAddress(output, .readOnly) }
        let original = source.data!.assumingMemoryBound(to: UInt8.self)
        let result = destination.data!.assumingMemoryBound(to: UInt8.self)
        let pixels = CVPixelBufferGetBaseAddress(output)!.assumingMemoryBound(to: UInt8.self)
        let rowBytes = CVPixelBufferGetBytesPerRow(output)
        let blend = 2 * overlap
        for row in 0..<(2 * min(tile, source.height - y)) {
            let src = pixels + (outputInset + row * step) * rowBytes + outputInset * 4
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
                    let index = offset * step + 2 - channel
                    let sample: UInt8
                    if step == 2 {
                        // Average 4× pixels directly into the 2× page, keeping only one 4× tile in memory.
                        let top = Int(src[index]) + Int(src[index + 4])
                        let bottom = Int(src[index + rowBytes]) + Int(src[index + rowBytes + 4])
                        sample = UInt8((top + bottom + 2) / 4)
                    } else {
                        sample = src[index]
                    }
                    let value = min(sample, alpha)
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
