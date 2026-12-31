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
import json, math, os, sys

SRC = os.environ.get("SRC", "world/osm/alexandria_central_6km_2026-12-31.json")
OUT = os.environ.get("OUT", "world/districts/alexandria_central.json")
EARTH_RADIUS_M = 6378137.0
DEG_TO_RAD = 0.017453292519943295
ORIGIN_LON, ORIGIN_LAT = 30.8, 26.8
EXTRACT_TS = os.environ.get("EXTRACT_TS", "2026-12-31T15:45:38Z")
QUERY = os.environ.get("QUERY", "world/osm/alexandria_central_6km_query.overpassql")
DISTRICT_ID = os.environ.get("DISTRICT_ID", "alexandria_central")
DISTRICT_NAME = os.environ.get("DISTRICT_NAME", "Central Alexandria - Raml Station, Nabi Daniel, Fouad Street")

M_PER_DEG_LON = EARTH_RADIUS_M * DEG_TO_RAD * math.cos(math.radians(ORIGIN_LAT))
M_PER_DEG_LAT = EARTH_RADIUS_M * DEG_TO_RAD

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
    eps = 1e-6
    tx0 = math.floor((origin_x - width * 0.5) / 1024.0)
    tx1 = math.floor((origin_x + width * 0.5 - eps) / 1024.0)
    tz0 = math.floor((origin_z - depth * 0.5) / 1024.0)
    tz1 = math.floor((origin_z + depth * 0.5 - eps) / 1024.0)
    return [[tx, tz] for tz in range(tz0, tz1 + 1) for tx in range(tx0, tx1 + 1)]


def main():
    data = json.load(open(SRC))
    # The credit and the extent travel with the data itself; fall back to the
    # recorded values if a copy has been stripped of the header.
    header = data.get("the_real_city", {})
    box = header.get("bounding_box_wgs84", {})
    buildings, roads = [], []
    skipped_rings = [0]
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
            buildings.append({
                "id": "way/%d" % element["id"],
                "kind": tags.get("building", "yes"),
                "levels": levels_of(tags),
                "height_m": round(height_of(tags), 2),
                "outline": [[round(x, 2), round(z, 2)] for x, z in points],
            })
        elif "highway" in tags:
            roads.append({
                "id": "way/%d" % element["id"],
                "class": tags["highway"],
                "name": tags.get("name", ""),
                "centreline": [[round(x, 2), round(z, 2)] for x, z in points],
            })
    if not buildings:
        sys.exit("no buildings in the extract")
    crop_raw = os.environ.get("CROP_METRES", "")
    if crop_raw == "" and "--full" not in sys.argv:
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
    world_centre_x = round((min(xs) + max(xs)) * 0.5, 6)
    world_centre_z = round((min(zs) + max(zs)) * 0.5, 6)
    # Everything below happens in the district's own local frame. This matters
    # more than it looks: world coordinates here are around 490,000 m from the
    # projection origin, and a float32 loses enough precision at that magnitude
    # that Godot's triangulator rejects perfectly good footprints - 99 of 194
    # buildings went missing for exactly that reason before this shift existed.
    xs = [p[0] for b in buildings for p in b["outline"]]
    zs = [p[1] for b in buildings for p in b["outline"]]
    centre_x = (min(xs) + max(xs)) * 0.5
    centre_z = (min(zs) + max(zs)) * 0.5
    for b in buildings:
        b["outline"] = [[round(x - centre_x, 2), round(z - centre_z, 2)] for x, z in b["outline"]]
    for r in roads:
        r["centreline"] = [[round(x - centre_x, 2), round(z - centre_z, 2)] for x, z in r["centreline"]]
    xs = [p[0] for b in buildings for p in b["outline"]]
    zs = [p[1] for b in buildings for p in b["outline"]]
    min_x, max_x = min(xs), max(xs)
    min_z, max_z = min(zs), max(zs)
    centre_x, centre_z = (min_x + max_x) * 0.5, (min_z + max_z) * 0.5
    # Shift to a local frame centred on the extract, which is what a district
    # tile is built in; the anchor keeps the tie back to real coordinates.
    for b in buildings:
        b["outline"] = [[round(x - centre_x, 2), round(z - centre_z, 2)] for x, z in b["outline"]]
    for r in roads:
        r["centreline"] = [[round(x - centre_x, 2), round(z - centre_z, 2)] for x, z in r["centreline"]]
    size = max(max_x - min_x, max_z - min_z)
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
        "extent_m": {"x": round(max_x - min_x, 1), "z": round(max_z - min_z, 1)},
        # Written here as well as computed by build_index.py, so a regenerated
        # district file is identical to the committed one. The generator
        # validates these against the anchor and fails if they disagree.
        "tiles": coverage_tiles(world_centre_x, world_centre_z,
                                round(max_x - min_x, 1), round(max_z - min_z, 1)),
        "road_class_counts": classes,
        "roads": roads,
        "buildings": buildings,
    }
    json.dump(district, open(OUT, "w"), indent=1, ensure_ascii=False)
    if skipped_rings[0]:
        print("[convert] %d rings were too degenerate to repair and were dropped" % skipped_rings[0])
    print("[convert] %d buildings, %d road ways, extent %.0f x %.0f m, anchor %.6f/%.6f" % (
        len(buildings), len(roads), max_x - min_x, max_z - min_z, lon, lat))
    print("[convert] road classes: %s" % ", ".join("%s=%d" % kv for kv in sorted(classes.items())))
    print("[convert] wrote %s (%.1f MB)" % (OUT, os.path.getsize(OUT) / 1048576.0))


if __name__ == "__main__":
    main()
