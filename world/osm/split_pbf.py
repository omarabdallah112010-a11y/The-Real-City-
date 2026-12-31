#!/usr/bin/env python3
"""Cut the Geofabrik Egypt PBF into world tiles the district converter can read.

    python3 world/osm/split_pbf.py --pbf egypt-latest.osm.pbf \
        --out world/osm/areas/alexandria --centre 31.20,29.92 --radius-km 3

One streaming pass over the file, ways bucketed by centroid into the streamer's
1024 m tiles, and one extract written per tile in exactly the shape the
converter already reads (`elements[]` with `type`, `tags` and inline
`geometry`), so nothing downstream changes.

Requires pyosmium (`pip install osmium`); it is a tool, not a runtime
dependency, so it lives outside the game.

Each tile gets a sidecar with the Geofabrik URL, the file's timestamp, the
tile's own bounding box and the ODbL attribution. There is no per-request query
to record here, so the licence obligation is discharged by this file writing
that metadata for every tile it emits: a bug in the sidecar is a licence
problem, not a metadata problem.
"""
import argparse, json, math, os, time

import osmium

TILE = 1024.0
ORIGIN_LON, ORIGIN_LAT = 30.8, 26.8
EARTH_RADIUS_M = 6378137.0
DEG_TO_RAD = 0.017453292519943295
M_PER_DEG_LON = EARTH_RADIUS_M * DEG_TO_RAD * math.cos(math.radians(ORIGIN_LAT))
M_PER_DEG_LAT = EARTH_RADIUS_M * DEG_TO_RAD
SOURCE_URL = "https://download.geofabrik.de/africa/egypt-latest.osm.pbf"
ATTRIBUTION = "© OpenStreetMap contributors, available under the Open Database License (ODbL)"


def to_world(lon, lat):
    return ((lon - ORIGIN_LON) * M_PER_DEG_LON, -(lat - ORIGIN_LAT) * M_PER_DEG_LAT)


def tile_of(x, z):
    return (int(math.floor(x / TILE)), int(math.floor(z / TILE)))


class Splitter(osmium.SimpleHandler):
    def __init__(self, centre, radius_m):
        super().__init__()
        self.centre = centre
        self.radius_m = radius_m
        self.tiles = {}
        self.ways = 0
        self.skipped = 0
        self.invalid = 0

    def way(self, w):
        tags = w.tags
        if "building" not in tags and "highway" not in tags:
            return
        try:
            geometry = [[n.lon, n.lat] for n in w.nodes]
        except osmium.InvalidLocationError:
            self.invalid += 1
            return
        if len(geometry) < 2:
            return
        cx = sum(p[0] for p in geometry) / len(geometry)
        cz = sum(p[1] for p in geometry) / len(geometry)
        x, z = to_world(cx, cz)
        if self.centre is not None:
            if math.hypot(x - self.centre[0], z - self.centre[1]) > self.radius_m:
                self.skipped += 1
                return
        key = tile_of(x, z)
        if key not in self.tiles:
            self.tiles[key] = []
        self.tiles[key].append({
            "type": "way",
            "id": w.id,
            "tags": dict(tags),
            "geometry": [{"lon": p[0], "lat": p[1]} for p in geometry],
        })
        self.ways += 1


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--pbf", required=True)
    parser.add_argument("--out", required=True)
    parser.add_argument("--centre", default=None, help="lat,lon to clip around")
    parser.add_argument("--radius-km", type=float, default=None)
    parser.add_argument("--limit-tiles", type=int, default=0)
    args = parser.parse_args()

    centre = None
    radius_m = 0.0
    if args.centre:
        lat, lon = [float(part) for part in args.centre.split(",")]
        centre = to_world(lon, lat)
        radius_m = (args.radius_km or 1.0) * 1000.0

    stamp = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(os.path.getmtime(args.pbf)))
    started = time.time()
    splitter = Splitter(centre, radius_m)
    splitter.apply_file(args.pbf, locations=True)
    elapsed = time.time() - started

    os.makedirs(args.out, exist_ok=True)
    tiles = sorted(splitter.tiles.keys())
    if args.limit_tiles:
        tiles = tiles[:args.limit_tiles]
    written = 0
    elements = 0
    for tile in tiles:
        payload = {"version": 0.6, "generator": "split_pbf.py", "elements": splitter.tiles[tile]}
        name = "tile_%d_%d_%s.json" % (tile[0], tile[1], stamp[:10].replace("-", ""))
        path = os.path.join(args.out, name)
        with open(path, "w") as handle:
            json.dump(payload, handle)
        box = {
            "south": ORIGIN_LAT - (tile[1] + 1) * TILE / M_PER_DEG_LAT,
            "west": ORIGIN_LON + tile[0] * TILE / M_PER_DEG_LON,
            "north": ORIGIN_LAT - tile[1] * TILE / M_PER_DEG_LAT,
            "east": ORIGIN_LON + (tile[0] + 1) * TILE / M_PER_DEG_LON,
        }
        with open(path.replace(".json", ".meta.json"), "w") as handle:
            json.dump({
                "tile": list(tile),
                "bbox_wgs84": box,
                "source": SOURCE_URL,
                "source_timestamp": stamp,
                "split_by": "world/osm/split_pbf.py",
                "licence": "ODbL 1.0",
                "attribution": ATTRIBUTION,
                "elements": len(splitter.tiles[tile]),
            }, handle, indent=2, ensure_ascii=False)
        written += 1
        elements += len(splitter.tiles[tile])
    print("[split] %.1f s for the whole file, %d ways kept, %d outside the clip, %d with invalid locations" % (
        elapsed, splitter.ways, splitter.skipped, splitter.invalid))
    print("[split] wrote %d tiles, %d elements, into %s" % (written, elements, args.out))


if __name__ == "__main__":
    main()
