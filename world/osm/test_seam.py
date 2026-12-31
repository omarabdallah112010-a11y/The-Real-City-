#!/usr/bin/env python3
"""Every road that crosses a tile boundary must cross it on both sides.

The splitter clips each way to the tile it is in, so a road running from one tile
into the next becomes two centrelines with an endpoint on the shared edge. If the
clip is right, those endpoints sit at the same world coordinate on both sides. If
it is wrong, a road stops dead at the boundary and the seam shows as a line of
broken streets.

Two things make this a check rather than a report, and both were missing from the
first version.

The boundaries come from world/osm/areas.json - the tiles each area was split
into - not from the districts being checked. A version that walked the districts
lost a boundary whenever a tile failed to generate, so 103 tiles with 2,195
endpoints passed clean while a whole tile was missing from the world. Here a
missing tile fails, and so does a boundary the walk never reached.

Endpoints are also checked for stopping short. An endpoint two metres short of a
boundary is not on the boundary, so a walk that only counts endpoints on edges
never sees it, and the road simply ends. Any endpoint within NEAR_MISS_M of an
edge whose opposite number sits on the far side is a failure: the road was meant
to cross and did not.

    python3 world/osm/test_seam.py            # check every area in the manifest
    python3 world/osm/test_seam.py --verbose  # list what failed
"""
import glob
import json
import os
import sys

TILE = 1024.0
EDGE_TOLERANCE_M = 0.5      # an endpoint this close to the edge is on the edge
MATCH_TOLERANCE_M = 0.5     # a clipped road may land within half a metre of its other half
NEAR_MISS_M = 1.0           # a road stopping this close to a boundary it should cross is a gap
NEAR_REPORT_M = 5.0         # endings between the two are counted and reported, not failed
MANIFEST = "world/osm/areas.json"
DISTRICTS = "world/districts"


def load_manifest():
    with open(MANIFEST) as handle:
        return json.load(handle)["areas"]


def load_districts():
    districts = {}
    for path in glob.glob(os.path.join(DISTRICTS, "*.json")):
        if path.endswith("index.json"):
            continue
        with open(path) as handle:
            data = json.load(handle)
        covered = data.get("tiles") or []
        if len(covered) != 1 or data.get("builder") != "osm":
            continue        # hand-made districts cover many tiles; the city is the tile case
        districts[(int(covered[0][0]), int(covered[0][1]))] = data
    return districts


def world_centre(tile):
    return ((tile[0] + 0.5) * TILE, (tile[1] + 0.5) * TILE)


def edge_coordinate(tile, side):
    return {"x0": tile[0] * TILE, "x1": (tile[0] + 1) * TILE,
            "z0": tile[1] * TILE, "z1": (tile[1] + 1) * TILE}[side]


def endpoints(data, side, window, inward_only=False):
    """Road endpoints within `window` metres of one edge, and how far short they stop.

    With inward_only, the endpoint must also be the far end of a segment heading
    at the edge: a road running parallel to the boundary, or a cul-de-sac whose
    mouth faces away from it, is not a road that meant to cross.
    """
    tile = (int(data["tiles"][0][0]), int(data["tiles"][0][1]))
    cx, cz = world_centre(tile)
    edge = edge_coordinate(tile, side)
    found = []
    for road in data.get("roads", []):
        line = road.get("centreline") or []
        if len(line) < 2:
            continue
        for index in (0, -1):
            point = line[index]
            inner = line[1] if index == 0 else line[-2]
            x, z = point[0] + cx, point[1] + cz
            ix, iz = inner[0] + cx, inner[1] + cz
            distance = abs(x - edge) if side in ("x0", "x1") else abs(z - edge)
            inner_distance = abs(ix - edge) if side in ("x0", "x1") else abs(iz - edge)
            if distance > window:
                continue
            if inward_only and inner_distance <= distance:
                continue        # the segment does not head at this edge
            found.append({"x": x, "z": z, "short": distance, "along": z if side in ("x0", "x1") else x,
                          "way": road["id"], "class": road.get("class", "?"),
                          "closed": bool(road.get("closed", False))})
    return found


def _on_corner(point, tile, side):
    """True when the endpoint sits on the tile corner at the end of this edge."""
    return point["short"] <= EDGE_TOLERANCE_M and point["along"] in (
        tile[1] * TILE, (tile[1] + 1) * TILE, tile[0] * TILE, (tile[0] + 1) * TILE)


def _corner_tiles(tile, side, point):
    tx, tz = tile
    east = point["x"] >= (tx + 1) * TILE - EDGE_TOLERANCE_M
    north = point["z"] >= (tz + 1) * TILE - EDGE_TOLERANCE_M
    south = point["z"] <= tz * TILE + EDGE_TOLERANCE_M
    out = []
    for dx in (-1, 0, 1):
        for dz in (-1, 0, 1):
            other = (tx + dx, tz + dz)
            if other != tile:
                out.append(other)
    return out


def main():
    verbose = "--verbose" in sys.argv
    manifest = load_manifest()
    districts = load_districts()
    problems = []
    checked = 0
    joined = 0
    short_stops = 0
    per_class = {}
    boundaries = 0
    seen = set()

    for area, info in manifest.items():
        tiles = [(int(t[0]), int(t[1])) for t in info["tiles"]]
        present = [t for t in tiles if t in districts]
        missing = [t for t in tiles if t not in districts]
        if missing:
            problems.append("%s: %d of %d tiles have no district (%s)" % (
                area, len(missing), len(tiles), missing[:4]))
        for tile in present:
            seen.add(tile)
            for other, side_a, side_b in (((tile[0] + 1, tile[1]), "x1", "x0"),
                                          ((tile[0], tile[1] + 1), "z1", "z0")):
                if other not in present:
                    continue
                boundaries += 1
                east = endpoints(districts[tile], side_a, EDGE_TOLERANCE_M)
                west = endpoints(districts[other], side_b, EDGE_TOLERANCE_M)
                near_east = endpoints(districts[tile], side_a, NEAR_MISS_M, True)
                near_west = endpoints(districts[other], side_b, NEAR_MISS_M, True)
                for point in east:
                    # A road that ends exactly on a tile corner is not crossing
                    # this edge: the way may stop there, or continue into either of
                    # the other two tiles that meet at the corner. Only count it
                    # when the same way appears in a neighbouring tile, and then
                    # look for its partner in all of them.
                    if _on_corner(point, tile, side_a):
                        corner_tiles = _corner_tiles(tile, side_a, point)
                        partners = []
                        for other_tile in corner_tiles:
                            if other_tile in present and other_tile != tile:
                                partners += [o for o in endpoints(districts[other_tile], "x0", EDGE_TOLERANCE_M)
                                             + endpoints(districts[other_tile], "x1", EDGE_TOLERANCE_M)
                                             + endpoints(districts[other_tile], "z0", EDGE_TOLERANCE_M)
                                             + endpoints(districts[other_tile], "z1", EDGE_TOLERANCE_M)
                                             if o["way"] == point["way"]]
                        if not partners:
                            continue    # the way ends here; that is the map, not the clip
                        checked += 1
                        if any(abs(o["x"] - point["x"]) <= MATCH_TOLERANCE_M
                               and abs(o["z"] - point["z"]) <= MATCH_TOLERANCE_M for o in partners):
                            joined += 1
                        else:
                            problems.append("unpaired corner %s %s %s at %.2f/%.2f" % (
                                tile, side_a, point["way"], point["x"], point["z"]))
                        continue
                    checked += 1
                    if side_a == "x1":
                        partner = any(abs(o["x"] - point["x"]) <= MATCH_TOLERANCE_M for o in west)
                    else:
                        partner = any(abs(o["z"] - point["z"]) <= MATCH_TOLERANCE_M for o in west)
                    counts = per_class.setdefault(point["class"], [0, 0])
                    counts[0] += 1
                    if partner:
                        joined += 1
                        counts[1] += 1
                    else:
                        problems.append("unpaired %s %s %s at %.2f/%.2f" % (
                            tile, side_a, point["way"], point["x"], point["z"]))
                # A road that comes within a few metres of the boundary without
                # reaching it, where the far side has an endpoint at that point.
                for point in near_east:
                    if point["short"] <= EDGE_TOLERANCE_M:
                        continue
                    # Same way id on both sides: the clip split one road and lost
                    # a piece of it, which is a bug. Different way ids: two roads
                    # that meet near the boundary in OSM itself, which is data.
                    # A closed way is a loop: clipped at a tile edge it becomes
                    # open pieces whose ends need not meet anything across the
                    # seam, so a loop ending just inside the boundary is not a
                    # road that stops short.
                    counterpart = (not point["closed"]) and any(
                        o["way"] == point["way"] and abs(o["along"] - point["along"]) <= 0.5
                        for o in near_west if o["short"] <= EDGE_TOLERANCE_M)
                    if counterpart:
                        short_stops += 1
                        problems.append("stops short %s %s %s at %.2f m from the edge" % (
                            tile, side_a, point["way"], point["short"]))

    print("[seam] %d areas, %d boundaries between present tiles, %d boundary endpoints, %d joined" % (
        len(manifest), boundaries, checked, joined))
    for road_class in sorted(per_class, key=lambda c: -per_class[c][0]):
        total, hits = per_class[road_class]
        print("[seam]   %-16s %5d endpoints, %5d joined%s" % (
            road_class, total, hits, "" if hits == total else "  MISSING %d" % (total - hits)))
    if verbose:
        for problem in problems[:40]:
            print("[seam]   %s" % problem)

    expected_boundaries = 0
    for area, info in manifest.items():
        tiles = {(int(t[0]), int(t[1])) for t in info["tiles"]}
        for tile in tiles:
            if (tile[0] + 1, tile[1]) in tiles:
                expected_boundaries += 1
            if (tile[0], tile[1] + 1) in tiles:
                expected_boundaries += 1
    if boundaries != expected_boundaries:
        problems.append("walked %d boundaries, the manifest expects %d" % (boundaries, expected_boundaries))
    if checked == 0:
        problems.append("nothing was checked")
    if checked and joined != checked:
        problems.append("%d endpoints have no partner across the boundary" % (checked - joined))
    if short_stops:
        problems.append("%d roads stop short of a boundary the other side crosses" % short_stops)

    if problems:
        for problem in problems[:40]:
            print("[seam] FAIL %s" % problem)
        print("[seam] FAIL %d problems" % len(problems))
        sys.exit(1)
    print("[seam] PASS %d boundary endpoints, all paired, %d boundaries walked" % (checked, boundaries))


if __name__ == "__main__":
    main()
