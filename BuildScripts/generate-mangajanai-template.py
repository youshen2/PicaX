"""Build the weight-free Core ML template for the pinned MangaJaNai V1 ONNX file.

Run with Python 3.12, coremltools 9.0 and onnx 1.24.0:
    python BuildScripts/generate-mangajanai-template.py 4x_MangaJaNai_1200p_V1_ESRGAN_70k.onnx
See PicaX/Resources/MangaJaNai/MangaJaNai-Attribution.txt for source and license.
"""

import hashlib
import json
from pathlib import Path
import sys
from tempfile import TemporaryDirectory
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

import coremltools as ct
from coremltools.converters.mil import Builder as mb
import onnx

CHECKSUM = "0f7d03fb8841e87d2f841aa066a7b81a8dfc11a7ff86af689b7f6827731dbfeb"
RESOURCE = Path(__file__).resolve().parents[1] / "PicaX/Resources/MangaJaNai/MangaJaNai1200.zip"


def convert(graph):
    weights = {w.name: onnx.numpy_helper.to_array(w) for w in graph.initializer}
    shape = (1, 3, 256, 256)

    @mb.program(input_specs=[mb.TensorSpec(shape=shape)], opset_version=ct.target.iOS16)
    def network(rgb):
        values = {"input": mb.mul(x=rgb, y=1.0 / 255)}
        for node in graph.node:
            attrs = {a.name: onnx.helper.get_attribute_value(a) for a in node.attribute}
            key = node.output[0]
            inputs = node.input
            match node.op_type:
                case "Constant":
                    values[key] = onnx.numpy_helper.to_array(attrs["value"])
                case "Conv":
                    values[key] = mb.conv(x=values[inputs[0]], weight=weights[inputs[1]],
                                          bias=weights[inputs[2]], pad_type="same")
                case "LeakyRelu":
                    values[key] = mb.leaky_relu(x=values[inputs[0]], alpha=attrs["alpha"])
                case "Concat":
                    values[key] = mb.concat(values=[values[i] for i in inputs], axis=attrs["axis"])
                case "Mul":
                    values[key] = mb.mul(x=values[inputs[0]], y=values[inputs[1]])
                case "Add":
                    values[key] = mb.add(x=values[inputs[0]], y=values[inputs[1]])
                case "Resize":
                    values[key] = mb.upsample_nearest_neighbor(
                        x=values[inputs[0]], scale_factor_height=2, scale_factor_width=2)
                case _:
                    raise ValueError(node.op_type)
        # Downsample each 4x tile before it leaves Core ML.
        pixels = mb.clip(x=values["output"], alpha=0.0, beta=1.0)
        pooled = mb.avg_pool(x=pixels, kernel_sizes=[2, 2], strides=[2, 2], pad_type="valid")
        return mb.mul(x=pooled, y=255.0, name="result")

    # Preserve a one-to-one mapping between ONNX and Core ML tensors.
    pipeline = ct.PassPipeline.DEFAULT
    pipeline.remove_passes({"common::fuse_conv_scale"})
    network.functions["main"].set_output_types([ct.ImageType(name="result")])
    return ct.convert(network, pass_pipeline=pipeline, convert_to="mlprogram",
                      inputs=[ct.ImageType(name="rgb", shape=shape)],
                      minimum_deployment_target=ct.target.iOS16,
                      compute_precision=ct.precision.FLOAT16, skip_model_load=True)


def make_template(source, graph, package):
    model = "Data/com.apple.CoreML/model.mlmodel"
    weights = "Data/com.apple.CoreML/weights/weight.bin"
    files = {path: bytearray((package / path).read_bytes()) for path in (model, weights)}
    offsets = {model: [], weights: []}
    next_weight = 0
    cursor = 0
    for tensor in graph.initializer:
        # Core ML inlines the final RGB bias in the graph.
        path = model if tensor.name == "model.model.10.bias" else weights
        start = source.index(tensor.raw_data, cursor)
        cursor = start + len(tensor.raw_data)
        half = onnx.numpy_helper.to_array(tensor).astype("<f2").tobytes()
        pos = files[path].index(half, next_weight if path == weights else 0)
        if path == weights:
            next_weight = pos + len(half)
        files[path][pos:pos + len(half)] = bytes(len(half))
        offsets[path].append(dict(source=start, target=pos, count=len(half) // 2))

    files["Manifest.json"] = (package / "Manifest.json").read_bytes()
    files["offsets.json"] = json.dumps(offsets).encode()
    with ZipFile(RESOURCE, "w") as archive:
        for path, contents in files.items():
            archive.writestr(ZipInfo(path), contents, compress_type=ZIP_DEFLATED)


if __name__ == "__main__":
    source = Path(sys.argv[1]).read_bytes()
    if hashlib.sha256(source).hexdigest() != CHECKSUM:
        raise ValueError("Expected the pinned 1200p V1 4x ONNX model")
    graph = onnx.load_model_from_string(source).graph
    with TemporaryDirectory() as folder:
        package = Path(folder) / "MangaJaNai1200.mlpackage"
        convert(graph).save(str(package))
        make_template(source, graph, package)
