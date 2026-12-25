#!/usr/bin/env python3
"""Generate headless collision data from the approved V5 pedestrian stair submesh.

The Android/runtime build reads the real Upper_Spiral_Stairs mesh directly.
This deterministic JSON is only a headless-CI fallback, matching the existing
V5 lower-roadway collision-data approach.
"""
from __future__ import annotations

import hashlib
import json
import math
import struct
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "assets/world/futuristic_bridge_v5_v2.glb"
OUTPUT = ROOT / "assets/collision/futuristic_bridge_v5_stairs.json"
MESH_NAME = "Upper_Spiral_Stairs"
EXPECTED_SOURCE_SHA256 = "84a00ae8e1092eb5fb42fc90419133cf86c0cbd5cc6ad97211f601fa92c5ba56"
EXPECTED_VERTEX_COUNT = 2048
EXPECTED_TRIANGLE_COUNT = 3072


def read_glb(path: Path) -> tuple[dict, bytes]:
    data = path.read_bytes()
    if len(data) < 20:
        raise ValueError("GLB is truncated")
    magic, version, total_length = struct.unpack_from("<4sII", data, 0)
    if magic != b"glTF" or version != 2 or total_length != len(data):
        raise ValueError("Expected a valid glTF 2.0 binary file")

    offset = 12
    document = None
    binary = None
    while offset < len(data):
        if offset + 8 > len(data):
            raise ValueError("GLB chunk header is truncated")
        chunk_length, chunk_type = struct.unpack_from("<I4s", data, offset)
        offset += 8
        chunk_end = offset + chunk_length
        if chunk_end > len(data):
            raise ValueError("GLB chunk exceeds file length")
        chunk = data[offset:chunk_end]
        offset = chunk_end
        if chunk_type == b"JSON":
            document = json.loads(chunk.decode("utf-8").rstrip("\x00 "))
        elif chunk_type == b"BIN\x00":
            binary = chunk

    if document is None or binary is None:
        raise ValueError("GLB must contain JSON and BIN chunks")
    return document, binary


def read_accessor(document: dict, binary: bytes, accessor_index: int) -> list:
    accessor = document["accessors"][accessor_index]
    view = document["bufferViews"][accessor["bufferView"]]
    component_formats = {
        5121: ("B", 1),
        5123: ("H", 2),
        5125: ("I", 4),
        5126: ("f", 4),
    }
    component_format, component_size = component_formats[accessor["componentType"]]
    width = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[accessor["type"]]
    packed_size = component_size * width
    stride = view.get("byteStride", packed_size)
    base = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
    values = []
    for index in range(accessor["count"]):
        start = base + index * stride
        row = struct.unpack_from("<" + component_format * width, binary, start)
        values.append(row[0] if width == 1 else list(row))
    return values


def main() -> None:
    if not SOURCE.is_file():
        raise SystemExit(f"Missing approved bridge GLB: {SOURCE}")
    glb_sha256 = hashlib.sha256(SOURCE.read_bytes()).hexdigest()
    if glb_sha256 != EXPECTED_SOURCE_SHA256:
        raise SystemExit(
            "The V5 bridge GLB differs from the approved source revision. "
            "Review the replacement asset and deliberately update the collision baseline."
        )

    document, binary = read_glb(SOURCE)
    mesh_index = next(
        (i for i, mesh in enumerate(document.get("meshes", [])) if mesh.get("name") == MESH_NAME),
        None,
    )
    if mesh_index is None:
        raise SystemExit(f"Mesh '{MESH_NAME}' is missing from the bridge GLB")
    if not any(
        node.get("name") == MESH_NAME and node.get("mesh") == mesh_index
        for node in document.get("nodes", [])
    ):
        raise SystemExit(f"GLB node '{MESH_NAME}' is not bound to its expected mesh")

    mesh = document["meshes"][mesh_index]
    if len(mesh.get("primitives", [])) != 1:
        raise SystemExit("Expected one triangle primitive for the pedestrian stair mesh")
    primitive = mesh["primitives"][0]
    if primitive.get("mode", 4) != 4:
        raise SystemExit("The pedestrian stair primitive must use TRIANGLES mode")

    vertices = read_accessor(document, binary, primitive["attributes"]["POSITION"])
    indices = read_accessor(document, binary, primitive["indices"])
    if len(vertices) != EXPECTED_VERTEX_COUNT:
        raise SystemExit(f"Unexpected stair vertex count: {len(vertices)}")
    if len(indices) != EXPECTED_TRIANGLE_COUNT * 3:
        raise SystemExit(f"Unexpected stair index count: {len(indices)}")
    if any(not isinstance(i, int) or i < 0 or i >= len(vertices) for i in indices):
        raise SystemExit("Stair mesh contains an out-of-range triangle index")
    if any(not math.isfinite(float(c)) for vertex in vertices for c in vertex):
        raise SystemExit("Stair mesh contains non-finite vertex coordinates")

    bounds_min = [min(float(v[i]) for v in vertices) for i in range(3)]
    bounds_max = [max(float(v[i]) for v in vertices) for i in range(3)]
    if not (
        bounds_min[0] <= -164.0
        and bounds_max[0] >= 164.0
        and bounds_min[1] <= 0.001
        and bounds_max[1] >= 23.5
        and bounds_min[2] <= -54.0
        and bounds_max[2] >= 54.0
    ):
        raise SystemExit(f"Unexpected pedestrian stair bounds: {bounds_min} .. {bounds_max}")

    payload = {
        "version": 1,
        "source": "assets/world/futuristic_bridge_v5_v2.glb",
        "source_sha256": glb_sha256,
        "mesh": MESH_NAME,
        "vertex_count": len(vertices),
        "triangle_count": len(indices) // 3,
        "bounds_min": [round(value, 6) for value in bounds_min],
        "bounds_max": [round(value, 6) for value in bounds_max],
        "vertices": [[round(float(c), 6) for c in vertex] for vertex in vertices],
        "indices": indices,
    }
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    OUTPUT.write_text(json.dumps(payload, separators=(",", ":")) + "\n", encoding="utf-8")
    print(
        "V5 pedestrian stair collision data generated: "
        f"vertices={len(vertices)}, triangles={len(indices) // 3}, "
        f"bytes={OUTPUT.stat().st_size}, sha256={glb_sha256}"
    )


if __name__ == "__main__":
    main()
