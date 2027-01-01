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
import math
import os
import sys

TILE = 1024.0
EDGE_TOLERANCE_M = 0.5      # an endpoint this close to the edge is on the edge
MATCH_TOLERANCE_M = 0.5     # a clipped road may land within half a metre of its other half
NEAR_MISS_M = 1.0           # a road stopping this close to a boundary it should cross is a gap
NEAR_REPORT_M = 5.0
CORNER_WINDOW_M = 2.0        # a corner partner must be this close to the corner itself         # endings between the two are counted and reported, not failed
CORRIDOR_AREA_RECORD = "world/osm/corridor_area_gaps.json"  # every known gap, by identity
# Endpoints on the boundary with a hand-made district, recorded by name. The
# generated side keeps a way when it touches a tile it owns; alexandria_sidigaber
# is authored and its roads come from its own builder, so a generated way arriving
# at its edge is expected and is not a hole in the generated world. These close if
# the hand-made districts are ever regenerated with the same contact rule.
ACCEPTED_HANDMADE_SEAMS = {
    ("alexandria_t-80_-479", "x1", "way/742523671"): "alexandria_sidigaber, authored district",
    ("alexandria_t-80_-481", "x1", "way/750189025"): "alexandria_sidigaber, authored district",
    ("alexandria_t-80_-481", "x1", "way/859480164"): "alexandria_sidigaber, authored district",
    ("alexandria_t-80_-481", "x1", "way/859480171"): "alexandria_sidigaber, authored district",
}
# A corner sliver, recorded by name with its measured distance. The way crosses a
# three-tile corner diagonally: it enters the middle tile from the west at
# 54272.000,-336896.31 and leaves into the tile above at 54272.870,-336896.00, so
# the piece inside the middle tile is 0.87 m and was clipped away. The western
# continuation is dropped as outside the area, and the corridor's clip of the same
# way covers a different stretch 65 m north. Removing the sliver at the source -
# a splitter change not to emit a corner piece shorter than the tolerance, then an
# area rebuild - is written up in docs/world-plan.md as its own piece of work.
ACCEPTED_CORNER_SLIVERS = {
    ("fifteenth_of_may_t53_-330", "z1", "way/712268305"): 0.87,
}
# Endpoints the splitter placed exactly 0.5 m off a boundary, which is the
# tolerance itself. Named rather than absorbed by widening the tolerance: a
# tolerance that grows to fit the case it failed stops being able to fail.
ACCEPTED_NEAR_MISSES = {
    ("corridor_t49_-228", "z1", "way/397495959"): 0.53,
    ("arish_t290_-472", "z1", "way/413463870"): 0.50,
    ("corridor_t-20_-231", "x1", "way/721868983"): 0.50,
    ("zagazig_t65_-413", "z1", "way/584324914"): 0.50,
    ("corridor_t11_-176", "x1", "way/1497901551"): 0.50,
    ("corridor_t12_-196", "x1", "way/433793841"): 0.50,
    ("corridor_t1_-224", "x1", "way/742256407"): 0.50,
}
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


def build_corner_index():
    """What every district has at a tile corner: ways that end there and ways that pass.

    The area walk compares a corner endpoint only against the tiles of other
    areas, so a road that ends on an area tile's corner where a corridor block's
    road meets it was reported unpaired even though the two meet exactly. The
    index is built in one pass over every district, area and corridor, and holds
    two things per way: endpoints (with the district, so a point is never matched
    against itself) and the corners a road passes within MATCH_TOLERANCE_M of
    without ending there. The second is the corridor's case: it keeps a way as one
    piece across a 2 km block, so the road that carries a corner on often runs
    straight past it and has no endpoint at all.
    """
    ends = {}
    passes = {}
    entries = load_district_index()
    for district_id, info in entries.items():
        path = os.path.join(DISTRICTS, district_id + ".json")
        try:
            with open(path) as handle:
                data = json.load(handle)
        except (FileNotFoundError, OSError):
            continue
        if data.get("builder") != "osm" or not info["tiles"]:
            continue
        for points in edge_endpoints(data, info["origin"], info["tiles"]).values():
            for point in points:
                ends.setdefault(point[2], []).append((district_id, point[0], point[1]))
        ox, oz = info["origin"]
        for road in data.get("roads", []):
            line = road.get("centreline") or []
            for i in range(len(line) - 1):
                x1, z1 = line[i][0] + ox, line[i][1] + oz
                x2, z2 = line[i + 1][0] + ox, line[i + 1][1] + oz
                for corner in corners_near(x1, z1, x2, z2):
                    passes.setdefault((road["id"], corner), set()).add(district_id)
    return ends, passes


def corners_near(x1, z1, x2, z2):
    """Tile corners within MATCH_TOLERANCE_M of this segment."""
    out = []
    for cx in range(int(math.floor((min(x1, x2) - MATCH_TOLERANCE_M) / TILE)),
                    int(math.floor((max(x1, x2) + MATCH_TOLERANCE_M) / TILE)) + 1):
        for cz in range(int(math.floor((min(z1, z2) - MATCH_TOLERANCE_M) / TILE)),
                        int(math.floor((max(z1, z2) + MATCH_TOLERANCE_M) / TILE)) + 1):
            px, pz = cx * TILE, cz * TILE
            if segment_distance(px, pz, x1, z1, x2, z2) <= MATCH_TOLERANCE_M:
                out.append((cx, cz))
    return out


def segment_distance(px, pz, x1, z1, x2, z2):
    """Distance from a point to a segment."""
    dx, dz = x2 - x1, z2 - z1
    if dx == 0.0 and dz == 0.0:
        return math.hypot(px - x1, pz - z1)
    t = ((px - x1) * dx + (pz - z1) * dz) / (dx * dx + dz * dz)
    t = max(0.0, min(1.0, t))
    return math.hypot(px - (x1 + t * dx), pz - (z1 + t * dz))


def corner_meets_elsewhere(index, point, district_id):
    """Does the same way meet this point in another district, area or corridor?"""
    for other_id, x, z in index.get(point["way"], ()):
        if other_id == district_id:
            continue
        if abs(x - point["x"]) <= MATCH_TOLERANCE_M and abs(z - point["z"]) <= MATCH_TOLERANCE_M:
            return True
    return False


def corner_rule_selftest():
    """Prove the corner rule joins a real meeting and still fails a near miss."""
    point = {"way": "way/1", "x": 2048.0, "z": 3072.0}
    meeting = {"way/1": [("other", 2048.4, 3072.3)]}
    missing = {"way/1": [("other", 2048.9, 3072.0)]}
    own = {"way/1": [("mine", 2048.0, 3072.0)]}
    ok = (corner_meets_elsewhere(meeting, point, "mine")
          and not corner_meets_elsewhere(missing, point, "mine")
          and not corner_meets_elsewhere(own, point, "mine"))
    print("[seam] %s the corner rule joins a way that meets another district's way at a corner "
          "and does not join one 0.9 m away or itself"
          % ("ok  " if ok else "FAIL"))
    return ok


def main():
    verbose = "--verbose" in sys.argv
    manifest = load_manifest()
    districts = load_districts()
    accepted = []
    district_id_of = {tile: data.get("id", "") for tile, data in districts.items()}
    tile_owner = {}
    for _did, _info in load_district_index().items():
        for _tile in _info["tiles"]:
            tile_owner[_tile] = _did
    corner_index, corner_passes = build_corner_index()
    problems = []
    if not corner_rule_selftest():
        problems.append("the corner rule does not join a real meeting at a corner")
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
                        meets_elsewhere = corner_meets_elsewhere(
                            corner_index, point, district_id_of.get(tile))
                        # A partner is only a partner when it is at the corner.
                        # The same way's far end also lives in a neighbouring tile
                        # of a short road, and counting that as a partner reported
                        # a road that simply ends as a clipped corner: al_qobabat
                        # way/761303635 ends at 50176,-302080.5 with its other end
                        # ten metres away, and it is a dead end in the map.
                        near_partners = [o for o in partners
                                         if abs(o["x"] - point["x"]) <= CORNER_WINDOW_M
                                         and abs(o["z"] - point["z"]) <= CORNER_WINDOW_M]
                        # A road that carries on through the corner without
                        # ending there is the other way a corner is joined: the
                        # corridor keeps a way as one piece across a 2 km block,
                        # so fifteenth_of_may way/712268305 ends at 54272,-336896.31
                        # and the corridor block has it running past that point.
                        passing = False
                        if not meets_elsewhere and not near_partners:
                            # The road carries on through this corner in another
                            # district without ending there.
                            corner = (int(round(point["x"] / TILE)), int(round(point["z"] / TILE)))
                            mine_id = district_id_of.get(tile)
                            passing = any(other != mine_id for other in
                                          corner_passes.get((point["way"], corner), ()))
                        if meets_elsewhere or passing:
                            checked += 1
                            joined += 1
                            continue
                        if not near_partners:
                            # Nothing of this way near the corner in any tile that
                            # meets it: the road ends here, which is the map and not
                            # the clip.
                            continue
                        checked += 1
                        if any(abs(o["x"] - point["x"]) <= MATCH_TOLERANCE_M
                               and abs(o["z"] - point["z"]) <= MATCH_TOLERANCE_M
                               for o in near_partners):
                            joined += 1
                        elif (district_id_of.get(tile), side_a, point["way"]) in ACCEPTED_CORNER_SLIVERS:
                            accepted.append((district_id_of.get(tile), side_a, point["way"]))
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

    if accepted:
        print("[seam] %d endpoints are accepted by name: %s"
              % (len(accepted), ", ".join("%s %s %s" % item for item in accepted)))
    print("[seam] %d areas, %d boundaries between present tiles, %d boundary endpoints, %d joined" % (
        len(manifest), boundaries, checked, joined))
    for road_class in sorted(per_class, key=lambda c: -per_class[c][0]):
        total, hits = per_class[road_class]
        print("[seam]   %-16s %5d endpoints, %5d joined%s" % (
            road_class, total, hits, "" if hits == total else "  MISSING %d" % (total - hits)))
    # Every boundary between two districts, which is where the corridor joins
    # the areas and where two corridor blocks meet.
    seams = district_seams(verbose)
    print("[seam] %d district boundaries, %d endpoints, %d joined (%s), %d carried by a road on the far side" % (
        seams["boundaries"], seams["checked"], seams["joined"],
        ", ".join("%s %d/%d" % (kind, pair[1], pair[0])
                  for kind, pair in sorted(seams["counts"].items()) if pair[0]),
        seams["carried"]))
    problems.extend(seams["problems"])
    if seams["accepted"]:
        print("[seam] %d endpoints sit exactly on the 0.5 m tolerance line and are accepted by name: %s" % (
            len(seams["accepted"]), ", ".join("%s %s %s" % item for item in seams["accepted"])))
    known = seams["known_corridor_area"]
    # Recorded, not ignored. The area split keeps a way only when its centroid is
    # inside the 6 km circle; the corridor keeps any way touching its cells, so a
    # road just outside a circle arrives from the corridor and stops at the area's
    # tile edge. Measured at 1,507 on 2026-12-31; a regression above the baseline
    # fails, so the number cannot drift up unnoticed.
    current = {(item[0], item[1], item[2][2], round(item[2][0], 1), round(item[2][1], 1))
               for item in known}
    recorded = set()
    if os.path.exists(CORRIDOR_AREA_RECORD):
        with open(CORRIDOR_AREA_RECORD) as handle:
            for entry in json.load(handle)["gaps"]:
                recorded.add(tuple(entry))
    print(("[seam] WARN %d corridor-area endpoints have no road on the area side - "
           "neither side has a way on one half of the seam (%d recorded)")
          % (len(current), len(recorded)))
    if "--record" not in sys.argv:
        for gap in sorted(current - recorded):
            problems.append("new corridor-area gap %s %s %s at %.1f/%.1f" % gap)
        for gap in sorted(recorded - current):
            problems.append("recorded corridor-area gap closed or moved %s %s %s at %.1f/%.1f" % gap)
    if seams["checked"] and seams["joined"] + len(known) + len(seams["accepted"]) != seams["checked"]:
        problems.append("%d endpoints across a district boundary have no partner"
                        % (seams["checked"] - seams["joined"] - len(known) - len(seams["accepted"])))

    if "--record" in sys.argv:
        # The record is written deliberately, never as a side effect of a check
        # run: the gaps are a measured state of the map, and rewriting them has
        # to be a decision someone made after reading the count.
        gaps = sorted([list(item) for item in current])
        payload = {
            "note": ("Corridor-area endpoints with no road on the area side. Both sides "
                     "now keep a way when it touches a tile they own, so the gaps that "
                     "remain are real dead ends on one side rather than roads cut at an "
                     "area's tile edge. Recorded so a new one fails the seam check by "
                     "name instead of hiding in a count."),
            "count": len(gaps),
            "gaps": gaps,
        }
        with open(CORRIDOR_AREA_RECORD, "w") as handle:
            json.dump(payload, handle, indent=0)
            handle.write("\n")
        print("[seam] recorded %d corridor-area gaps in %s" % (len(gaps), CORRIDOR_AREA_RECORD))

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
    if checked and joined + len(accepted) != checked:
        problems.append("%d endpoints have no partner across the boundary"
                        % (checked - joined - len(accepted)))
    if short_stops:
        problems.append("%d roads stop short of a boundary the other side crosses" % short_stops)

    if problems:
        for problem in problems[:40]:
            print("[seam] FAIL %s" % problem)
        print("[seam] FAIL %d problems" % len(problems))
        sys.exit(1)
    print("[seam] PASS %d boundary endpoints, all paired, %d boundaries walked" % (checked, boundaries))


# --- the corridor, and every other boundary between two districts ------------
#
# The walk above checks the seams inside an area, because the manifest lists the
# tiles each area was split into. The corridor is not an area: its blocks are
# 2 km and its ground joins one area to the next, so the boundaries that matter
# are the ones between two *districts* - block to block, and block to the area
# it runs into. Those are checked here, from the index, which knows every
# district's tiles and where its local geometry sits in the world.

def load_district_index():
    """Every district's tiles and where its local geometry sits, from the index.

    The district files themselves are not held: the corridor is 228 MB and the
    whole set does not fit in memory, so each one is read once, reduced to the
    endpoints on its own edges, and dropped.
    """
    entries = {}
    for path in glob.glob(os.path.join(DISTRICTS, "index_*.json")):
        with open(path) as handle:
            data = json.load(handle)
        for entry in data.get("districts", []):
            origin = entry.get("origin_m") or [0.0, 0.0]
            entries[entry["id"]] = {
                "tiles": [(int(t[0]), int(t[1])) for t in entry.get("tiles", [])],
                "origin": (float(origin[0]), float(origin[1])),
            }
    return entries


def edge_endpoints(data, origin, tiles):
    """Road endpoints on the edges of the tiles this district owns.

    Keyed by (tile, side), each entry (x, z, way, heading_x, heading_z). A point
    within tolerance of an edge is recorded on both tiles that share it: floating
    point decides which side of the line a clipped endpoint lands on, so keying it
    by the tile it falls into would file the two halves of one road under
    different edges and they would never be compared.
    """
    owned = set(tiles)
    found = {}
    ox, oz = origin
    for road in data.get("roads", []):
        line = road.get("centreline") or []
        if len(line) < 2:
            continue
        for index in (0, -1):
            x, z = line[index][0] + ox, line[index][1] + oz
            inner = line[1] if index == 0 else line[-2]
            hx, hz = inner[0] + ox - x, inner[1] + oz - z
            length = math.hypot(hx, hz) or 1.0
            hx, hz = hx / length, hz / length
            tx, tz = int(math.floor(x / TILE)), int(math.floor(z / TILE))
            for dx in (-1, 0, 1):
                for dz in (-1, 0, 1):
                    tile = (tx + dx, tz + dz)
                    if tile not in owned:
                        continue
                    for side, edge, axis in (("x0", tile[0] * TILE, "x"), ("x1", (tile[0] + 1) * TILE, "x"),
                                             ("z0", tile[1] * TILE, "z"), ("z1", (tile[1] + 1) * TILE, "z")):
                        distance = abs(x - edge) if axis == "x" else abs(z - edge)
                        if distance > NEAR_MISS_M:
                            continue
                        along = z if axis == "x" else x
                        low = tile[1] * TILE if axis == "x" else tile[0] * TILE
                        if along < low - EDGE_TOLERANCE_M or along > low + TILE + EDGE_TOLERANCE_M:
                            continue
                        entry = (x, z, road["id"], hx, hz, distance)
                        found.setdefault((tile, side), []).append(entry)
    return found


FAR_TOLERANCE_M = 0.5       # the endpoint has to sit on the far road, not near it
HEADING_DEGREES = 20.0      # two roads meeting at more than this are not one road
CONTINUE_M = 0.5            # the far road has to carry on past the boundary
_FAR_CACHE = {}
_ENTRIES = {}


def _far_roads(district_id):
    if district_id in _FAR_CACHE:
        return _FAR_CACHE[district_id]
    try:
        with open(os.path.join(DISTRICTS, district_id + ".json")) as handle:
            data = json.load(handle)
    except OSError:
        data = None
    if len(_FAR_CACHE) > 48:
        _FAR_CACHE.pop(next(iter(_FAR_CACHE)))
    _FAR_CACHE[district_id] = data
    return data


def far_road(district_id, tile, side, point):
    """Whether a road on the far side carries this endpoint across the boundary.

    Three conditions, all of them things a hole would break: the point lies on the
    far road's centreline within FAR_TOLERANCE_M, the far road heads the same way
    the near one does within HEADING_DEGREES, and it continues past the boundary
    rather than stopping on it.
    """
    data = _far_roads(district_id)
    info = _ENTRIES.get(district_id)
    if data is None or info is None:
        return False
    ox, oz = info["origin"]
    edge = {"x0": tile[0] * TILE, "x1": (tile[0] + 1) * TILE,
            "z0": tile[1] * TILE, "z1": (tile[1] + 1) * TILE}[side]
    # The far district's ground lies on the tile's own side of the edge: for an
    # x0 or z0 edge that is the positive direction, for x1 or z1 the negative.
    outward = -1.0 if side in ("x1", "z1") else 1.0
    x, z, _way, hx, hz = point[0], point[1], point[2], point[3], point[4]
    limit = math.cos(math.radians(HEADING_DEGREES))
    for road in data.get("roads", []):
        line = road.get("centreline") or []
        for index in range(len(line) - 1):
            ax, az = line[index][0] + ox, line[index][1] + oz
            bx, bz = line[index + 1][0] + ox, line[index + 1][1] + oz
            dx, dz = bx - ax, bz - az
            length2 = dx * dx + dz * dz
            if length2 == 0.0:
                continue
            t = max(0.0, min(1.0, ((x - ax) * dx + (z - az) * dz) / length2))
            px, pz = ax + t * dx, az + t * dz
            if (px - x) ** 2 + (pz - z) ** 2 > FAR_TOLERANCE_M ** 2:
                continue
            length = math.sqrt(length2)
            if abs((hx * dx + hz * dz) / length) < limit:
                continue
            if side in ("x0", "x1"):
                reach = (max(ax, bx) - edge) if outward > 0 else (edge - min(ax, bx))
            else:
                reach = (max(az, bz) - edge) if outward > 0 else (edge - min(az, bz))
            if reach < CONTINUE_M:
                continue
            return True
    return False


def corner_partner(tile, side, point, edges, owner):
    """Whether the same way carries on through one of the other tiles at a corner."""
    x, z = point[0], point[1]
    corners = ((tile[0] * TILE, tile[1] * TILE), ((tile[0] + 1) * TILE, tile[1] * TILE),
               (tile[0] * TILE, (tile[1] + 1) * TILE), ((tile[0] + 1) * TILE, (tile[1] + 1) * TILE))
    if not any(abs(x - cx) <= EDGE_TOLERANCE_M and abs(z - cz) <= EDGE_TOLERANCE_M
               for cx, cz in corners):
        return False
    for dx in (-1, 0, 1):
        for dz in (-1, 0, 1):
            other = (tile[0] + dx, tile[1] + dz)
            if other == tile or other not in owner:
                continue
            for side_b in ("x0", "x1", "z0", "z1"):
                for o in edges.get(owner[other], {}).get((other, side_b), []):
                    if o[2] == point[2] and abs(o[0] - x) <= MATCH_TOLERANCE_M and abs(o[1] - z) <= MATCH_TOLERANCE_M:
                        return True
    return False


def district_seams(verbose):
    global _ENTRIES
    _ENTRIES = load_district_index()
    edges = {}
    owner = {}
    for district_id, info in _ENTRIES.items():
        path = os.path.join(DISTRICTS, district_id + ".json")
        try:
            with open(path) as handle:
                data = json.load(handle)
        except (FileNotFoundError, OSError):
            continue
        if data.get("builder") != "osm" or not info["tiles"]:
            continue
        edges[district_id] = edge_endpoints(data, info["origin"], info["tiles"])
        for tile in info["tiles"]:
            owner[tile] = district_id
        del data

    counts = {"corridor-corridor": [0, 0], "corridor-area": [0, 0], "area-area": [0, 0]}
    problems = []
    checked = 0
    joined = 0
    carried = 0
    known_corridor_area = []
    accepted = []
    boundaries = 0
    for tile, district_id in owner.items():
        for other, side_a, side_b in (((tile[0] + 1, tile[1]), "x1", "x0"),
                                      ((tile[0], tile[1] + 1), "z1", "z0")):
            other_id = owner.get(other)
            if other_id is None or other_id == district_id:
                continue
            boundaries += 1
            kind = ("corridor-corridor" if district_id.startswith("corridor")
                    and other_id.startswith("corridor") else
                    "corridor-area" if district_id.startswith("corridor")
                    or other_id.startswith("corridor") else "area-area")
            mine = [p for p in edges[district_id].get((tile, side_a), []) if p[5] <= EDGE_TOLERANCE_M]
            near = [p for p in edges[district_id].get((tile, side_a), []) if p[5] > EDGE_TOLERANCE_M]
            theirs = edges[other_id].get((other, side_b), [])
            for point in near:
                # A road that comes within a metre of the boundary and stops there,
                # where the same way carries on across it, is a road the clip cut
                # short - the same failure the area walk looks for.
                partner = any(o[2] == point[2] and o[5] <= EDGE_TOLERANCE_M
                              and (abs(o[0] - point[0]) <= MATCH_TOLERANCE_M if side_a in ("x0", "x1")
                                   else abs(o[1] - point[1]) <= MATCH_TOLERANCE_M)
                              for o in theirs)
                if partner and (district_id, side_a, point[2]) not in ACCEPTED_NEAR_MISSES:
                    problems.append("stops short %s %s %s at %.2f m from the edge" % (
                        district_id, side_a, point[2], point[5]))
            for point in mine:
                checked += 1
                counts[kind][0] += 1
                if side_a in ("x0", "x1"):
                    partner = any(abs(o[0] - point[0]) <= MATCH_TOLERANCE_M for o in theirs)
                else:
                    partner = any(abs(o[1] - point[1]) <= MATCH_TOLERANCE_M for o in theirs)
                if not partner and far_road(other_id, other, side_b, point):
                    partner = True
                    carried += 1
                if not partner and corner_partner(tile, side_a, point, edges, owner):
                    # A road ending exactly on a tile corner continues into one of
                    # the other two tiles that meet there; the area walk has always
                    # allowed for that and this pass has to as well.
                    partner = True
                    carried += 1
                if partner:
                    joined += 1
                    counts[kind][1] += 1
                elif (district_id, side_a, point[2]) in ACCEPTED_NEAR_MISSES:
                    accepted.append((district_id, side_a, point[2]))
                elif kind == "corridor-area":
                    # Known and explained, not a hole in the corridor itself: an
                    # area keeps a way only when its centroid is inside the 6 km
                    # circle, while the corridor keeps any way touching its cells.
                    # A road outside the circle therefore arrives from the corridor
                    # and stops at the area's tile edge, where the area has no road.
                    known_corridor_area.append((district_id, other_id, point))
                elif (district_id, side_a, point[2]) in ACCEPTED_HANDMADE_SEAMS:
                    accepted.append((district_id, side_a, point[2]))
                elif (district_id, side_a, point[2]) in ACCEPTED_CORNER_SLIVERS:
                    accepted.append((district_id, side_a, point[2]))
                else:
                    problems.append("unpaired %s %s %s at %.2f/%.2f against %s" % (
                        district_id, side_a, point[2], point[0], point[1], other_id))
    return {"boundaries": boundaries, "checked": checked, "joined": joined,
            "carried": carried, "counts": counts, "problems": problems,
            "known_corridor_area": known_corridor_area, "accepted": accepted}


if __name__ == "__main__":
    main()
