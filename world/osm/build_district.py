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

SRC = "world/osm/alexandria_central_2026-12-31.json"
OUT = "world/districts/alexandria_central.json"
EARTH_RADIUS_M = 6378137.0
DEG_TO_RAD = 0.017453292519943295
ORIGIN_LON, ORIGIN_LAT = 30.8, 26.8
EXTRACT_TS = "2026-12-31T14:15:33Z"
QUERY = "world/osm/alexandria_central_query.overpassql"

M_PER_DEG_LON = EARTH_RADIUS_M * DEG_TO_RAD * math.cos(math.radians(ORIGIN_LAT))
M_PER_DEG_LAT = EARTH_RADIUS_M * DEG_TO_RAD

# Default storey height when a building says nothing. OSM rarely carries height
# in this area, so this is a stated assumption, not a measurement.
STOREY_M = 3.1
DEFAULT_LEVELS = 4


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


def main():
    data = json.load(open(SRC))
    # The credit and the extent travel with the data itself; fall back to the
    # recorded values if a copy has been stripped of the header.
    header = data.get("the_real_city", {})
    box = header.get("bounding_box_wgs84", {})
    buildings, roads = [], []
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
            if len(points) < 3:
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
    crop = float(os.environ.get("CROP_METRES", "0"))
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
        xs = [p[0] for b in buildings for p in b["outline"]]
        zs = [p[1] for b in buildings for p in b["outline"]]
        min_x, max_x = min(xs), max(xs)
        min_z, max_z = min(zs), max(zs)
        centre_x, centre_z = (min_x + max_x) * 0.5, (min_z + max_z) * 0.5
        for b in buildings:
            b["outline"] = [[round(x - centre_x, 2), round(z - centre_z, 2)] for x, z in b["outline"]]
        for r in roads:
            r["centreline"] = [[round(x - centre_x, 2), round(z - centre_z, 2)] for x, z in r["centreline"]]
        lon = ORIGIN_LON + centre_x / M_PER_DEG_LON
        lat = ORIGIN_LAT - centre_z / M_PER_DEG_LAT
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
    lon = ORIGIN_LON + centre_x / M_PER_DEG_LON
    lat = ORIGIN_LAT - centre_z / M_PER_DEG_LAT
    classes = {}
    for r in roads:
        classes[r["class"]] = classes.get(r["class"], 0) + 1
    district = {
        "id": "alexandria_central",
        "name": "Central Alexandria — Raml Station, Nabi Daniel, Fouad Street",
        "inspiration": "Real street layout and building footprints from OpenStreetMap, converted without tracing or copying any map imagery.",
        "size_m": round(size, 1),
        "anchor_lonlat": {"lon": round(lon, 6), "lat": round(lat, 6)},
        "source": {
            "dataset": "OpenStreetMap extract, central Alexandria",
            "endpoint": "https://overpass-api.de/api/interpreter",
            "query": QUERY,
            "extract_timestamp": EXTRACT_TS,
            "licence": "ODbL 1.0 — © OpenStreetMap contributors, available under the Open Database License",
            "attribution": header.get("attribution", "© OpenStreetMap contributors, available under the Open Database License (ODbL)."),
            "bounding_box_wgs84": box,
            "converted_by": "world/osm/build_district.py",
        },
        "extent_m": {"x": round(max_x - min_x, 1), "z": round(max_z - min_z, 1)},
        "road_class_counts": classes,
        "roads": roads,
        "buildings": buildings,
    }
    json.dump(district, open(OUT, "w"), indent=1, ensure_ascii=False)
    print("[convert] %d buildings, %d road ways, extent %.0f x %.0f m, anchor %.6f/%.6f" % (
        len(buildings), len(roads), max_x - min_x, max_z - min_z, lon, lat))
    print("[convert] road classes: %s" % ", ".join("%s=%d" % kv for kv in sorted(classes.items())))
    print("[convert] wrote %s (%.1f MB)" % (OUT, os.path.getsize(OUT) / 1048576.0))


if __name__ == "__main__":
    main()
