import Accelerate
import Foundation
import ZIPFoundation

// The template and tensor offsets are generated together from one SHA-256 pinned ONNX file.
nonisolated enum MangaJaNaiTemplate {
    private struct Tensor: Decodable {
        let source: Int
        let target: UInt64
        let count: Int
    }

    static func assemble(from verifiedFile: URL, at package: URL) throws {
        guard let template = Bundle.main.url(forResource: ImageEnhancementModel.mangaJaNai.resource, withExtension: "zip") else {
            throw CocoaError(.fileNoSuchFile)
        }
        try FileManager.default.unzipItem(at: template, to: package)
        let index = package.appendingPathComponent("offsets.json")
        let offsets = try JSONDecoder().decode([String: [Tensor]].self, from: Data(contentsOf: index))
        try FileManager.default.removeItem(at: index)
        let weights = try Data(contentsOf: verifiedFile, options: .mappedIfSafe)
        for (path, tensors) in offsets {
            let file = try FileHandle(forWritingTo: package.appendingPathComponent(path))
            defer { try? file.close() }
            for tensor in tensors {
                try Task.checkCancellation()
                let end = tensor.source + tensor.count * 4
                guard end <= weights.count else { throw CocoaError(.fileReadCorruptFile) }
                // Convert one FP32 tensor at a time, in place, to bound installation memory.
                var data = weights.subdata(in: tensor.source..<end)
                let status = data.withUnsafeMutableBytes { bytes in
                    var input = vImage_Buffer(data: bytes.baseAddress, height: 1, width: UInt(tensor.count), rowBytes: bytes.count)
                    var output = input
                    return vImageConvert_PlanarFtoPlanar16F(&input, &output, vImage_Flags(kvImageDoNotTile))
                }
                guard status == kvImageNoError else { throw CocoaError(.fileReadCorruptFile) }
                try file.seek(toOffset: tensor.target)
                try file.write(contentsOf: data.prefix(tensor.count * 2))
            }
        }
    }
}
