#!/usr/bin/env python3
"""Turn the OpenStreetMap extract into a district JSON in the game's world space.

Reads  world/osm/alexandria_central_2026-12-31.json
Writes world/districts/alexandria_central.json

The projection matches scripts/world/geo_project.gd exactly: one unit is one
metre, +X east, -Z north, and the same Egypt-centred equirectangular frame, so
the district lands where the streamer expects it.

This converts data and nothing else: footprints, road centrelines and the tags
that say what a building is. It does not choose colours, facades, heights
beyond what the tags state, or where anything is placed. Those are the design's.
"""
import json, math, os, re, sys

SRC = os.environ.get("SRC", "world/osm/alexandria_central_6km_2026-12-31.json")
OUT = os.environ.get("OUT", "world/districts/alexandria_central.json")
EARTH_RADIUS_M = 6378137.0
DEG_TO_RAD = 0.017453292519943295
ORIGIN_LON, ORIGIN_LAT = 30.8, 26.8
EXTRACT_TS = os.environ.get("EXTRACT_TS", "2026-12-31T15:45:38Z")
QUERY = os.environ.get("QUERY", "world/osm/alexandria_central_6km_query.overpassql")
DISTRICT_ID = os.environ.get("DISTRICT_ID", "alexandria_central")
DISTRICT_NAME = os.environ.get("DISTRICT_NAME", "Central Alexandria - Raml Station, Nabi Daniel, Fouad Street")
# Where the district's local (0, 0) sits in the world.
#
# "content" is for a district someone chose by hand: the anchor is the centre of
# what is in the extract, which is a meaningful place (Raml Station, Sidi Gaber).
# "tile" is for a tile the splitter produced: the anchor is the centre of the
# 1024 m tile itself. That is the difference that makes a city of tiles indexable.
# With a content anchor, a tile whose buildings sit off-centre claims its
# neighbour's tile and the index refuses it - a district must cover exactly the
# ground it draws. The tile centre is an exact world coordinate, so placement is
# no less accurate for it; it is a fact about the tile rather than a guess from
# the buildings inside it.
ORIGIN_MODE = os.environ.get("ORIGIN_MODE", "content").strip().lower()
# Index priority: a higher number claims its tiles first. The city tiles carry a
# priority above the hand-made districts so the city supersedes them on the
# ground they share, instead of the two fighting over it or one being deleted.
PRIORITY = os.environ.get("PRIORITY", "").strip()
# Tiles a higher-priority district owns: a hand-made district that still covers
# ground the city has taken would declare buildings it is never asked to build,
# which makes its own declaration fiction and the sum guard meaningless for it.
EXCLUDE_TILES = {tuple(int(v) for v in pair.split(","))
                 for pair in os.environ.get("EXCLUDE_TILES", "").split(";") if pair.strip()}
TILE_M = 1024.0
# A corridor district covers a block of tiles rather than one, because almost
# nothing out there is a building. The splitter names its files block_<bx>_<bz>
# and this is how many tiles on a side that block is; an area's tiles stay at 1.
CELL_TILES = int(os.environ.get("CELL_TILES", "1"))

M_PER_DEG_LON = EARTH_RADIUS_M * DEG_TO_RAD * math.cos(math.radians(ORIGIN_LAT))
M_PER_DEG_LAT = EARTH_RADIUS_M * DEG_TO_RAD

# A footprint this small is clip debris, not a building. Clipping a way to a tile
# can leave a sliver along the edge, and a sliver has no area to triangulate, so
# the builder silently drops it and the district then declares one more building
# than it can place. Dropping it here instead, with a count printed, keeps
# "declared" meaning "buildable" - which is what the sum guard asserts.
MIN_FOOTPRINT_M2 = 0.25
# The same argument for land, at a larger scale: a clipped field corner smaller
# than this is clip debris, and a ring that small triangulates to a sliver the
# eye reads as noise on the ground.
MIN_GROUND_M2 = 400.0

# Default storey height when a building says nothing. OSM rarely carries height
# in this area, so this is a stated assumption, not a measurement.
STOREY_M = 3.1
DEFAULT_LEVELS = 4


def repair_ring(points):
    """Make an OSM ring something a triangulator will accept.

    Real footprints carry repeated points, collinear runs and a closing point
    that duplicates the first. None of that is wrong data, it is just data, and
    a triangulator rejects it. This drops consecutive duplicates, drops points
    that sit on the straight line between their neighbours, and leaves the ring
    closed.
    """
    cleaned = []
    for point in points:
        if not cleaned or abs(point[0] - cleaned[-1][0]) > 0.01 or abs(point[1] - cleaned[-1][1]) > 0.01:
            cleaned.append(point)
    if len(cleaned) > 1 and abs(cleaned[0][0] - cleaned[-1][0]) <= 0.01 and abs(cleaned[0][1] - cleaned[-1][1]) <= 0.01:
        cleaned.pop()
    changed = True
    while changed and len(cleaned) > 3:
        changed = False
        result = []
        count = len(cleaned)
        for i in range(count):
            a = cleaned[(i - 1) % count]
            b = cleaned[i]
            c = cleaned[(i + 1) % count]
            cross = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
            if abs(cross) < 0.05:
                changed = True
                continue
            result.append(b)
        cleaned = result
    return cleaned


def to_world(lon, lat):
    return ((lon - ORIGIN_LON) * M_PER_DEG_LON, -(lat - ORIGIN_LAT) * M_PER_DEG_LAT)


def levels_of(tags):
    for key in ("building:levels", "levels"):
        if key in tags:
            try:
                return max(1, int(float(tags[key])))
            except ValueError:
                pass
    return DEFAULT_LEVELS


def ring_area(points):
    total = 0.0
    for i in range(len(points)):
        x1, z1 = points[i]
        x2, z2 = points[(i + 1) % len(points)]
        total += x1 * z2 - x2 * z1
    return abs(total) * 0.5


def clip_ring(points, rect):
    """Sutherland-Hodgman: the ring clipped to a rectangle, in metres.

    The splitter already clips every way to its tile, so in the normal case this
    changes nothing. It runs anyway because "nothing outside the tile" is the
    district's promise, and the two ways that promise breaks are both invisible
    from here: a clip that leaked on one shape, and a point that lands exactly on
    a boundary and comes back a fraction of a millimetre on the wrong side. The
    first is a bug, the second is arithmetic, and refusing to build hides both.
    """
    min_x, min_z, max_x, max_z = rect

    def inside(point):
        return min_x <= point[0] <= max_x and min_z <= point[1] <= max_z

    output = []
    for index in range(len(points)):
        current = points[index]
        previous = points[index - 1]
        if inside(current):
            if not inside(previous):
                output.append(_intersect(previous, current, rect))
            output.append(current)
        elif inside(previous):
            output.append(_intersect(previous, current, rect))
    return output


def _intersect(a, b, rect):
    min_x, min_z, max_x, max_z = rect
    dx, dz = b[0] - a[0], b[1] - a[1]
    best = None
    for edge, value, delta, start in (
            (min_x, a[0], dx, a[1]), (max_x, a[0], dx, a[1]),
            (min_z, a[1], dz, a[0]), (max_z, a[1], dz, a[0])):
        if abs(delta) < 1e-12:
            continue
        t = (edge - value) / delta
        if t < 0.0 or t > 1.0:
            continue
        if best is None or t < best[0]:
            point = (a[0] + dx * t, a[1] + dz * t)
            best = (t, point)
    return best[1] if best else a


def clip_line(points, rect):
    """The polyline clipped to a rectangle, keeping only the pieces inside."""
    min_x, min_z, max_x, max_z = rect
    pieces = []
    current = []
    for index in range(len(points) - 1):
        a, b = points[index], points[index + 1]
        clipped = _clip_segment(a, b, rect)
        if clipped is None:
            if len(current) > 1:
                pieces.append(current)
            current = []
            continue
        start, end = clipped
        if current and abs(current[-1][0] - start[0]) < 1e-6 and abs(current[-1][1] - start[1]) < 1e-6:
            current.append(end)
        else:
            if len(current) > 1:
                pieces.append(current)
            current = [start, end]
    if len(current) > 1:
        pieces.append(current)
    return pieces


def _clip_segment(a, b, rect):
    min_x, min_z, max_x, max_z = rect
    dx, dz = b[0] - a[0], b[1] - a[1]
    t0, t1 = 0.0, 1.0
    for p, q in ((-dx, a[0] - min_x), (dx, max_x - a[0]), (-dz, a[1] - min_z), (dz, max_z - a[1])):
        if abs(p) < 1e-12:
            if q < 0.0:
                return None
            continue
        t = q / p
        if p < 0.0:
            t0 = max(t0, t)
        else:
            t1 = min(t1, t)
        if t0 > t1:
            return None
    return ((a[0] + dx * t0, a[1] + dz * t0), (a[0] + dx * t1, a[1] + dz * t1))


def height_of(tags):
    if "height" in tags:
        try:
            return float(str(tags["height"]).replace("m", "").strip())
        except ValueError:
            pass
    return levels_of(tags) * STOREY_M


def coverage_tiles(world_centre_x, world_centre_z, width, depth):
    """Every tile the district's box touches, in the generator's own rule.

    The rule is owned by world/districts/build_index.py: the anchor picks the
    home tile, and the box is centred on that tile's centre because that is
    where the streamer places the district. It is duplicated here only so a
    regenerated district file carries the same tiles the committed one does;
    the generator validates these against its own computation and fails the
    build if the two ever drift apart.
    """
    home_x = math.floor(world_centre_x / 1024.0)
    home_z = math.floor(world_centre_z / 1024.0)
    # The source geometry's local (0, 0) is its exact bounding-box centre.
    # Coverage must be computed around that same projected coordinate; snapping
    # the extent to the home tile centre shifts the district geographically.
    origin_x = world_centre_x
    origin_z = world_centre_z
    # Same epsilon as build_index.coverage: the anchor is a lon/lat rounded to
    # 8 decimals, worth about a millimetre on the ground.
    eps = 0.01
    tx0 = math.floor((origin_x - width * 0.5 + eps) / 1024.0)
    tx1 = math.floor((origin_x + width * 0.5 - eps) / 1024.0)
    tz0 = math.floor((origin_z - depth * 0.5 + eps) / 1024.0)
    tz1 = math.floor((origin_z + depth * 0.5 - eps) / 1024.0)
    return [[tx, tz] for tz in range(tz0, tz1 + 1) for tx in range(tx0, tx1 + 1)]


def main():
    data = json.load(open(SRC))
    # The credit and the extent travel with the data itself; fall back to the
    # recorded values if a copy has been stripped of the header.
    header = data.get("the_real_city", {})
    box = header.get("bounding_box_wgs84", {})
    buildings, roads, ground, canals = [], [], [], []
    skipped_rings = [0]
    slivers = [0]
    xs, zs = [], []
    for element in data.get("elements", []):
        tags = element.get("tags", {})
        geometry = element.get("geometry")
        if not geometry or len(geometry) < 2:
            continue
        points = [to_world(node["lon"], node["lat"]) for node in geometry]
        for x, z in points:
            xs.append(x)
            zs.append(z)
        if "building" in tags:
            points = repair_ring(points)
            if len(points) < 3:
                skipped_rings[0] += 1
                continue
            if ring_area(points) < MIN_FOOTPRINT_M2:
                slivers[0] += 1
                continue
            buildings.append({
                "id": "way/%d" % element["id"],
                "kind": tags.get("building", "yes"),
                "levels": levels_of(tags),
                "height_m": round(height_of(tags), 2),
                "outline": [[round(x, 2), round(z, 2)] for x, z in points],
            })
        elif "landuse" in tags or "natural" in tags:
            # Land, kept as the ring the map gives: fields, orchards, canals and
            # the water. The renderer decides what a kind looks like; this only
            # says where it is and what the map calls it.
            points = repair_ring(points)
            if len(points) < 3 or ring_area(points) < MIN_GROUND_M2:
                continue
            ground.append({
                "id": "way/%d" % element["id"],
                "kind": tags.get("landuse") or tags.get("natural"),
                "outline": [[round(x, 2), round(z, 2)] for x, z in points],
            })
        elif "waterway" in tags:
            # A canal, a drain, a river: the map draws them as lines and so does
            # this. The renderer gives each kind its width; the converter only
            # says where the line runs.
            canals.append({
                "id": "way/%d" % element["id"],
                "kind": tags["waterway"],
                "centreline": [[round(x, 2), round(z, 2)] for x, z in points],
            })
        elif "highway" in tags:
            road = {
                "id": "way/%d" % element["id"],
                "class": tags["highway"],
                "name": tags.get("name", ""),
                "centreline": [[round(x, 2), round(z, 2)] for x, z in points],
            }
            # A closed way is a loop, and a loop that crosses a tile edge is
            # clipped into open pieces whose ends do not have to meet anything on
            # the far side - the loop turns back into itself. Recording that is
            # what lets the seam check tell a clipped loop from a road that stops
            # in the middle of nowhere.
            if tags.get("__closed") == "yes":
                road["closed"] = True
            elif len(geometry) > 2:
                first, last = geometry[0], geometry[-1]
                if abs(first["lon"] - last["lon"]) < 1e-9 and abs(first["lat"] - last["lat"]) < 1e-9:
                    road["closed"] = True
            roads.append(road)
    # A tile with roads but no buildings is still a real place: the corniche at
    # the edge of the clip, the desert road out of town, the port apron. Dropping
    # it does not leave a hole, it hands the tile to the generated fallback,
    # which invents buildings where OSM has real roads. So a tile district keeps
    # its ground and its roads even with nothing built on them. A hand-made
    # district still needs buildings: it exists to be a place, not a road.
    if not buildings and ORIGIN_MODE != "tile":
        sys.exit("no buildings in the extract")
    if ORIGIN_MODE not in ("content", "tile"):
        sys.exit("ORIGIN_MODE must be 'content' or 'tile', not %r" % ORIGIN_MODE)
    crop_raw = os.environ.get("CROP_METRES", "")
    # A tile extract is already clipped to its tile by the splitter, so it needs
    # no crop; a whole-extract source still does.
    if crop_raw == "" and ORIGIN_MODE == "content" and "--full" not in sys.argv:
        sys.exit("refusing to run: this would rewrite the registered district with the whole "
                 "extract. Pass CROP_METRES=<metres> to crop it to a district-sized box, or "
                 "--full if you really mean the full extract (which the generator will then "
                 "reject, because it does not fit a tile).")
    crop = float(crop_raw) if crop_raw else 0.0
    if crop > 0.0:
        # A district occupies one 1024 m tile, so a registered district is cropped
        # to a box that fits inside one. The full extract stays on disk as source.
        cx = sum(p[0] for b in buildings for p in b["outline"]) / sum(len(b["outline"]) for b in buildings)
        cz = sum(p[1] for b in buildings for p in b["outline"]) / sum(len(b["outline"]) for b in buildings)
        half = crop * 0.5
        def inside(b):
            xs = [p[0] for p in b["outline"]]
            zs = [p[1] for p in b["outline"]]
            return min(xs) >= cx - half and max(xs) <= cx + half and min(zs) >= cz - half and max(zs) <= cz + half
        buildings = [b for b in buildings if inside(b)]
        def line_inside(r):
            return all(cx - half <= p[0] <= cx + half and cz - half <= p[1] <= cz + half for p in r["centreline"])
        roads = [r for r in roads if line_inside(r)]
        print("[convert] cropped to %.0f m around the building centroid: %d buildings, %d road ways" % (
            crop, len(buildings), len(roads)))

    # The anchor is a real-world coordinate, so it is computed from the world-frame
    # centre, before the shift into local metres below. Computing it after the
    # shift silently collapses it to the projection origin, and the generator
    # would then place the district in the desert.
    # Recompute from what is actually being written: if a crop happened, the
    # anchor belongs to the cropped district, not to the whole extract.
    xs = [p[0] for b in buildings for p in b["outline"]]
    zs = [p[1] for b in buildings for p in b["outline"]]
    if ORIGIN_MODE == "tile":
        # The tile is the one the splitter wrote this file for, read from its name.
        # Deriving it from the geometry instead fails on the two cases that matter:
        # a clip that leaked and a point that lands exactly on a boundary and comes
        # back a fraction of a millimetre on the wrong side. The first is a bug
        # that has to be clipped away, the second is arithmetic, and a district
        # that refuses to build leaves a hole in the world for either.
        match = re.search(r"(tile|block)_(-?\d+)_(-?\d+)_", os.path.basename(SRC))
        if match:
            cell = CELL_TILES if match.group(1) == "block" else 1
            tx0 = int(match.group(2)) * cell
            tz0 = int(match.group(3)) * cell
            tx1 = tx0 + cell - 1
            tz1 = tz0 + cell - 1
        else:
            cell = 1
            tx0 = tx1 = math.floor(((min(xs) + max(xs)) * 0.5) / TILE_M)
            tz0 = tz1 = math.floor(((min(zs) + max(zs)) * 0.5) / TILE_M)
        rect = (tx0 * TILE_M, tz0 * TILE_M, (tx1 + 1) * TILE_M, (tz1 + 1) * TILE_M)
        trimmed_buildings = 0
        kept_buildings = []
        for building in buildings:
            clipped = clip_ring([tuple(p) for p in building["outline"]], rect)
            clipped = repair_ring([[round(x, 2), round(z, 2)] for x, z in clipped])
            if len(clipped) < 3 or ring_area(clipped) < MIN_FOOTPRINT_M2:
                trimmed_buildings += 1
                continue
            if len(clipped) != len(building["outline"]):
                trimmed_buildings += 1
            building["outline"] = [[round(x, 2), round(z, 2)] for x, z in clipped]
            kept_buildings.append(building)
        buildings = kept_buildings
        trimmed_ground = 0
        kept_ground = []
        for area in ground:
            clipped = clip_ring([tuple(p) for p in area["outline"]], rect)
            clipped = repair_ring([[round(x, 2), round(z, 2)] for x, z in clipped])
            if len(clipped) < 3 or ring_area(clipped) < MIN_GROUND_M2:
                trimmed_ground += 1
                continue
            area["outline"] = [[round(x, 2), round(z, 2)] for x, z in clipped]
            kept_ground.append(area)
        ground = kept_ground
        trimmed_canals = 0
        kept_canals = []
        for canal in canals:
            pieces = clip_line([tuple(p) for p in canal["centreline"]], rect)
            if not pieces:
                trimmed_canals += 1
                continue
            for piece in pieces:
                copy = dict(canal)
                copy["centreline"] = [[round(x, 2), round(z, 2)] for x, z in piece]
                kept_canals.append(copy)
        canals = kept_canals
        trimmed_roads = 0
        kept_roads = []
        for road in roads:
            pieces = clip_line([tuple(p) for p in road["centreline"]], rect)
            if not pieces:
                trimmed_roads += 1
                continue
            if len(pieces) > 1:
                trimmed_roads += 1
            for piece in pieces:
                copy = dict(road)
                copy["centreline"] = [[round(x, 2), round(z, 2)] for x, z in piece]
                kept_roads.append(copy)
        roads = kept_roads
        if trimmed_buildings or trimmed_roads or trimmed_ground:
            print("[convert] clipped to the tile: %d buildings, %d road pieces and %d land polygons touched the boundary" % (
                trimmed_buildings, trimmed_roads, trimmed_ground))
        origin_x = (tx0 + tx1 + 1) * 0.5 * TILE_M
        origin_z = (tz0 + tz1 + 1) * 0.5 * TILE_M
        world_centre_x = round(origin_x, 6)
        world_centre_z = round(origin_z, 6)
        extent_x = extent_z = (tx1 - tx0 + 1) * TILE_M
    else:
        # Full precision for the shift itself: rounding the origin first flips
        # ties in the per-point rounding below, and one flipped tie moves the
        # whole district by a centimetre.
        origin_x = (min(xs) + max(xs)) * 0.5
        origin_z = (min(zs) + max(zs)) * 0.5
        world_centre_x = round(origin_x, 6)
        world_centre_z = round(origin_z, 6)
    # Shift to a local frame around the chosen origin; the anchor keeps the tie
    # back to real coordinates. This matters more than it looks: world
    # coordinates here are around 490,000 m from the projection origin, and a
    # float32 loses enough precision at that magnitude that Godot's triangulator
    # rejects perfectly good footprints - 99 of 194 buildings went missing for
    # exactly that reason before this shift existed.
    for b in buildings:
        b["outline"] = [[round(x - origin_x, 2), round(z - origin_z, 2)] for x, z in b["outline"]]
    for r in roads:
        r["centreline"] = [[round(x - origin_x, 2), round(z - origin_z, 2)] for x, z in r["centreline"]]
    # Land makes the same move as the footprints. A ring left in world metres is
    # 490 km from the origin, and the section clip then throws all of it away: the
    # layer was built and drew nothing.
    for g in ground:
        g["outline"] = [[round(x - origin_x, 2), round(z - origin_z, 2)] for x, z in g["outline"]]
    for c in canals:
        c["centreline"] = [[round(x - origin_x, 2), round(z - origin_z, 2)] for x, z in c["centreline"]]
    if ORIGIN_MODE == "content":
        # The content anchor is the centre of the box, so re-centring once after
        # the first shift is a no-op apart from the centimetre rounding. It is
        # kept because it is what the committed hand-made districts were built
        # with, and regenerating them should not move a wall by a centimetre.
        xs = [p[0] for b in buildings for p in b["outline"]]
        zs = [p[1] for b in buildings for p in b["outline"]]
        again_x = (min(xs) + max(xs)) * 0.5
        again_z = (min(zs) + max(zs)) * 0.5
        for b in buildings:
            b["outline"] = [[round(x - again_x, 2), round(z - again_z, 2)] for x, z in b["outline"]]
        for r in roads:
            r["centreline"] = [[round(x - again_x, 2), round(z - again_z, 2)] for x, z in r["centreline"]]
        for g in ground:
            g["outline"] = [[round(x - again_x, 2), round(z - again_z, 2)] for x, z in g["outline"]]
        for c in canals:
            c["centreline"] = [[round(x - again_x, 2), round(z - again_z, 2)] for x, z in c["centreline"]]
    xs = [p[0] for b in buildings for p in b["outline"]]
    zs = [p[1] for b in buildings for p in b["outline"]]
    if ORIGIN_MODE == "tile":
        # Every kind of geometry counts toward the extent, not only roads and
        # buildings: a tile whose only content is a canal or a field is still a
        # tile the area owns, and a district has to exist for it. Counting roads
        # alone crashed on the first stream-only tile the ground-and-canals split
        # produced.
        xs += [p[0] for r in roads for p in r["centreline"]]
        zs += [p[1] for r in roads for p in r["centreline"]]
        xs += [p[0] for c in canals for p in c["centreline"]]
        zs += [p[1] for c in canals for p in c["centreline"]]
        xs += [p[0] for g in ground for p in g["outline"]]
        zs += [p[1] for g in ground for p in g["outline"]]
    if not xs or not zs:
        # A tile the area owns can still hold nothing the converter keeps: the
        # first one here was six fragments of a salt pond, all below the minimum
        # ground area. Coverage is one district per owned tile, so the district is
        # written empty and anchored on the tile rather than skipped.
        xs, zs = [0.0], [0.0]
        print("[convert] %s has no kept geometry; writing it empty" % OUT)
    min_x, max_x = min(xs), max(xs)
    min_z, max_z = min(zs), max(zs)
    if ORIGIN_MODE == "tile":
        # The tile is the extent, not the buildings: that is what makes coverage
        # exactly one tile. Geometry that reached past the edge would mean the
        # splitter's clip leaked, so it is an error, not something to absorb.
        assert max(abs(min_x), abs(max_x)) <= extent_x * 0.5 + 0.05, "tile district leaks past its cell in x"
        assert max(abs(min_z), abs(max_z)) <= extent_x * 0.5 + 0.05, "tile district leaks past its cell in z"
    else:
        extent_x, extent_z = max_x - min_x, max_z - min_z
    if EXCLUDE_TILES:
        # Drop what a higher-priority district owns, after the extent is fixed, so
        # the district keeps the ground it still covers instead of shrinking away
        # from tiles it should keep drawing bare ground on.
        def owned_elsewhere(building):
            xs = [p[0] for p in building["outline"]]
            zs = [p[1] for p in building["outline"]]
            return (math.floor((origin_x + (min(xs) + max(xs)) * 0.5) / TILE_M),
                    math.floor((origin_z + (min(zs) + max(zs)) * 0.5) / TILE_M)) in EXCLUDE_TILES
        before = len(buildings)
        buildings = [b for b in buildings if not owned_elsewhere(b)]
        if before != len(buildings):
            print("[convert] %d buildings sit in tiles a higher-priority district owns and were dropped" % (before - len(buildings)))
    size = max(extent_x, extent_z)
    lon = ORIGIN_LON + world_centre_x / M_PER_DEG_LON
    lat = ORIGIN_LAT - world_centre_z / M_PER_DEG_LAT
    assert max(abs(min_x), abs(max_x)) < 5000.0, "district must be in local metres"
    assert max(abs(min_z), abs(max_z)) < 5000.0, "district must be in local metres"
    classes = {}
    for r in roads:
        classes[r["class"]] = classes.get(r["class"], 0) + 1
    district = {
        "id": DISTRICT_ID,
        "builder": "osm",
        "name": DISTRICT_NAME,
        "inspiration": "Real street layout and building footprints from OpenStreetMap, converted without tracing or copying any map imagery.",
        "size_m": round(size, 1),
        "anchor_lonlat": {"lon": round(lon, 8), "lat": round(lat, 8)},
        "source": {
            "dataset": "OpenStreetMap extract, %s" % DISTRICT_NAME,
            "endpoint": "https://overpass-api.de/api/interpreter",
            "query": QUERY,
            "extract_timestamp": EXTRACT_TS,
            "licence": "ODbL 1.0 — © OpenStreetMap contributors, available under the Open Database License",
            "attribution": header.get("attribution", "© OpenStreetMap contributors, available under the Open Database License (ODbL)."),
            "bounding_box_wgs84": box,
            "converted_by": "world/osm/build_district.py",
        },
        "extent_m": {"x": round(extent_x, 1), "z": round(extent_z, 1)},
        # Written here as well as computed by build_index.py, so a regenerated
        # district file is identical to the committed one. The generator
        # validates these against the anchor and fails if they disagree.
        "tiles": coverage_tiles(world_centre_x, world_centre_z,
                                round(extent_x, 1), round(extent_z, 1)),
        "road_class_counts": classes,
        "roads": roads,
        "buildings": buildings,
        "ground": ground,
        "canals": canals,
    }
    if PRIORITY != "":
        district["priority"] = int(PRIORITY)
    json.dump(district, open(OUT, "w"), indent=1, ensure_ascii=False)
    if skipped_rings[0]:
        print("[convert] %d rings were too degenerate to repair and were dropped" % skipped_rings[0])
    if slivers[0]:
        print("[convert] %d footprints were under %.2f m2 after clipping and were dropped" % (
            slivers[0], MIN_FOOTPRINT_M2))
    print("[convert] %d buildings, %d road ways, extent %.0f x %.0f m, anchor %.6f/%.6f" % (
        len(buildings), len(roads), extent_x, extent_z, lon, lat))
    print("[convert] road classes: %s" % ", ".join("%s=%d" % kv for kv in sorted(classes.items())))
    print("[convert] wrote %s (%.1f MB)" % (OUT, os.path.getsize(OUT) / 1048576.0))


if __name__ == "__main__":
    main()
