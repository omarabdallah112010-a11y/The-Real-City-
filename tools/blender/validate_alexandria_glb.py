#!/usr/bin/env python3
"""Validate the structure of the exported Alexandria GLB using only Python stdlib."""

from __future__ import annotations

import argparse
import json
import struct
import sys
from pathlib import Path

MAGIC = b"glTF"
JSON_CHUNK = 0x4E4F534A
ROOT_NAME = "TRC_Alexandria_Walkup_01_ROOT"
EXPECTED_NODES = (
    "Main_masonry_volume",
    "Shop_roller_shutter",
    "Residential_door",
    "Roof_water_tank_0",
    "Roof_water_tank_1",
)


def load_glb(path: Path) -> dict:
    data = path.read_bytes()
    if len(data) < 20:
        raise ValueError("File is too small to be a valid GLB")
    magic, version, declared_length = struct.unpack_from("<4sII", data, 0)
    if magic != MAGIC:
        raise ValueError("Invalid GLB magic header")
    if version != 2:
        raise ValueError(f"Expected GLB version 2, got {version}")
    if declared_length != len(data):
        raise ValueError(
            f"Header length {declared_length} does not match file size {len(data)}"
        )

    offset = 12
    document = None
    while offset + 8 <= len(data):
        chunk_length, chunk_type = struct.unpack_from("<II", data, offset)
        offset += 8
        end = offset + chunk_length
        if end > len(data):
            raise ValueError("GLB chunk extends beyond end of file")
        if chunk_type == JSON_CHUNK:
            document = json.loads(data[offset:end].decode("utf-8").rstrip(" \t\r\n\0"))
            break
        offset = end
    if not isinstance(document, dict):
        raise ValueError("GLB JSON chunk was not found")
    return document


def validate(document: dict) -> list[str]:
    errors: list[str] = []
    nodes = document.get("nodes", [])
    meshes = document.get("meshes", [])
    materials = document.get("materials", [])
    scenes = document.get("scenes", [])

    if not isinstance(nodes, list) or not nodes:
        errors.append("No nodes were exported")
        nodes = []
    if not isinstance(meshes, list) or not meshes:
        errors.append("No meshes were exported")
        meshes = []
    if not isinstance(scenes, list) or not scenes:
        errors.append("No scene definition was exported")
        scenes = []

    names = {node.get("name") for node in nodes if isinstance(node, dict)}
    if ROOT_NAME not in names:
        errors.append(f"Missing named root node: {ROOT_NAME}")

    for required in EXPECTED_NODES:
        if required not in names:
            errors.append(f"Missing expected architectural node: {required}")

    primitive_count = 0
    triangle_count = 0
    for mesh in meshes:
        for primitive in mesh.get("primitives", []):
            primitive_count += 1
            mode = primitive.get("mode", 4)
            if mode != 4:
                continue
            indices = primitive.get("indices")
            accessors = document.get("accessors", [])
            if isinstance(indices, int) and 0 <= indices < len(accessors):
                count = accessors[indices].get("count", 0)
            else:
                position = primitive.get("attributes", {}).get("POSITION")
                count = (
                    accessors[position].get("count", 0)
                    if isinstance(position, int) and 0 <= position < len(accessors)
                    else 0
                )
            triangle_count += count // 3

    if primitive_count == 0:
        errors.append("No mesh primitives were exported")
    if triangle_count == 0:
        errors.append("No triangle geometry was found")

    if scenes:
        scene_index = document.get("scene", 0)
        if not isinstance(scene_index, int) or not 0 <= scene_index < len(scenes):
            errors.append("Default scene index is invalid")

    print(f"Nodes: {len(nodes)}")
    print(f"Meshes: {len(meshes)}")
    print(f"Primitives: {primitive_count}")
    print(f"Materials: {len(materials) if isinstance(materials, list) else 0}")
    print(f"Triangle estimate: {triangle_count}")
    print(f"Root node: {'present' if ROOT_NAME in names else 'missing'}")
    return errors


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "glb",
        nargs="?",
        default="assets/models/alexandria_walkup_01/alexandria_walkup_01.glb",
        help="Path to the exported GLB",
    )
    args = parser.parse_args()
    path = Path(args.glb)
    if not path.is_file():
        print(f"ERROR: GLB not found: {path}", file=sys.stderr)
        return 2
    try:
        document = load_glb(path)
        errors = validate(document)
    except (OSError, ValueError, json.JSONDecodeError, struct.error) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 2
    if errors:
        for error in errors:
            print(f"FAIL: {error}", file=sys.stderr)
        return 1
    print("GLB structural validation: PASS")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
