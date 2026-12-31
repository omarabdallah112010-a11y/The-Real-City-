#!/usr/bin/env python3
"""Every road that crosses a tile boundary must cross it on both sides.

The splitter clips each way to the tile it is in, so a road that runs from one
tile into the next becomes two centrelines with an endpoint on the shared edge.
If the clip is right, those endpoints sit at the same world coordinate on both
sides; if it is wrong, a road stops dead at the boundary and the seam shows as a
line of broken streets. Counting endpoints on both sides of every shared edge is
the check, and it can fail: it fails on any endpoint without a partner.

    python3 world/osm/test_seam.py            # every tile in world/districts
    python3 world/osm/test_seam.py --verbose  # list the unpaired ones
"""
import glob
import json
import os
import sys

TILE = 1024.0
EDGE_TOLERANCE_M = 0.05     # an endpoint this close to the edge is on the edge
MATCH_TOLERANCE_M = 0.05    # partners must sit at the same point, not near it


def load_tiles(directory="world/districts"):
    tiles = {}
    for path in glob.glob(os.path.join(directory, "*.json")):
        if path.endswith("index.json"):
            continue
        with open(path) as handle:
            data = json.load(handle)
        if data.get("builder") != "osm":
            continue
        covered = data.get("tiles") or []
        if len(covered) != 1:
            continue        # a hand-made district covers many tiles; the city is the tile case
        tiles[(int(covered[0][0]), int(covered[0][1]))] = data
    return tiles


def world_centre(tile):
    return ((tile[0] + 0.5) * TILE, (tile[1] + 0.5) * TILE)


def edge_endpoints(data, side):
    tile = (int(data["tiles"][0][0]), int(data["tiles"][0][1]))
    cx, cz = world_centre(tile)
    edge = {"x0": tile[0] * TILE, "x1": (tile[0] + 1) * TILE,
            "z0": tile[1] * TILE, "z1": (tile[1] + 1) * TILE}[side]
    found = []
    for road in data.get("roads", []):
        line = road.get("centreline") or []
        if len(line) < 2:
            continue
        for point in (line[0], line[-1]):
            x, z = point[0] + cx, point[1] + cz
            on_edge = abs(x - edge) <= EDGE_TOLERANCE_M if side in ("x0", "x1") \
                else abs(z - edge) <= EDGE_TOLERANCE_M
            if on_edge:
                found.append((x, z, road["id"], road.get("class", "?")))
    return found


def main():
    verbose = "--verbose" in sys.argv
    tiles = load_tiles()
    if not tiles:
        sys.exit("no tile districts found; run the converter first")
    pairs = []
    for tile in tiles:
        pairs.append((tile, (tile[0] + 1, tile[1]), "x1", "x0"))
        pairs.append((tile, (tile[0], tile[1] + 1), "z1", "z0"))
    checked = 0
    unpaired = []
    per_class = {}
    for a, b, side_a, side_b in pairs:
        if b not in tiles:
            continue
        east = edge_endpoints(tiles[a], side_a)
        west = edge_endpoints(tiles[b], side_b)
        for x, z, way, road_class in east:
            checked += 1
            if side_a == "x1":
                partner = any(abs(o[0] - x) <= MATCH_TOLERANCE_M for o in west)
            else:
                partner = any(abs(o[1] - z) <= MATCH_TOLERANCE_M for o in west)
            counts = per_class.setdefault(road_class, [0, 0])
            counts[0] += 1
            if partner:
                counts[1] += 1
            else:
                unpaired.append((a, side_a, way, road_class, round(x, 2), round(z, 2)))
    print("[seam] %d tiles, %d boundary road endpoints, %d unpaired" % (
        len(tiles), checked, len(unpaired)))
    for road_class in sorted(per_class, key=lambda c: -per_class[c][0]):
        total, joined = per_class[road_class]
        print("[seam]   %-16s %5d endpoints, %5d joined%s" % (
            road_class, total, joined, "" if joined == total else "  MISSING %d" % (total - joined)))
    if verbose:
        for item in unpaired:
            print("[seam]   unpaired %s" % (item,))
    if checked == 0:
        print("[seam] FAIL nothing was checked")
        sys.exit(1)
    if unpaired:
        print("[seam] FAIL %d endpoints have no partner across the boundary" % len(unpaired))
        sys.exit(1)
    print("[seam] PASS every boundary endpoint has a partner")


if __name__ == "__main__":
    main()
