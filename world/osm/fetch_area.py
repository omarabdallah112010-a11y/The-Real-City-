#!/usr/bin/env python3
"""Fetch an area's OpenStreetMap data one world tile at a time.

    python3 world/osm/fetch_area.py --area Alexandria --limit 3

A hand-picked box per district does not scale to a country. This takes a place
name, asks Overpass for the administrative boundary that carries it, and cuts
the boundary's bounding box into the same 1024 m tiles the streamer uses. Each
tile is fetched as its own extract, with its own query, timestamp and
attribution recorded beside it, so fifty districts cost one command and fifty
recorded files rather than fifty afternoons of box-picking.

Tiles are cut on the world grid rather than on round degrees, because a district
is placed by its home tile: a cell that does not line up with the grid produces
a district whose coverage spills into its neighbour's tiles, and the index
refuses overlapping coverage.

    --limit N       fetch only the first N tiles (for measuring)
    --area NAME     administrative area name, default Alexandria
    --dry-run       resolve the area and list the tiles without fetching
"""
import argparse, json, math, os, subprocess, sys, time

ENDPOINT = "https://overpass-api.de/api/interpreter"
USER_AGENT = "TheRealCity/0.1 (world building; contact omarabdallah112010@gmail.com)"
TILE = 1024.0
ORIGIN_LON, ORIGIN_LAT = 30.8, 26.8
EARTH_RADIUS_M = 6378137.0
DEG_TO_RAD = 0.017453292519943295
M_PER_DEG_LON = EARTH_RADIUS_M * DEG_TO_RAD * math.cos(math.radians(ORIGIN_LAT))
M_PER_DEG_LAT = EARTH_RADIUS_M * DEG_TO_RAD
ATTRIBUTION = "© OpenStreetMap contributors, available under the Open Database License (ODbL)"


## The public endpoint rate-limits: a city is hundreds of tiles and the server
## answers 429 after a handful of them. Every call backs off and retries, and
## calls are spaced by --delay. A full city sweep still needs a bulk source
## (Geofabrik's Egypt extract) rather than one query per tile; this is here so a
## few dozen tiles can be pulled without the tool falling over.
ENDPOINTS = [
    "https://overpass-api.de/api/interpreter",
    "https://overpass.kumi.systems/api/interpreter",
]


def overpass(query, timeout=600, attempts=5, delay=2.0):
    last = ""
    for attempt in range(attempts):
        for endpoint in ENDPOINTS:
            result = subprocess.run([
                "curl", "-sS", "-m", str(timeout), "-A", USER_AGENT,
                "--data-urlencode", "data@-", endpoint],
                input=query.encode("utf-8"), capture_output=True)
            body = result.stdout
            if result.returncode == 0 and body[:1] == b"{":
                return body
            last = body[:200].decode("utf-8", "replace") or result.stderr.decode("utf-8", "replace")[:200]
        time.sleep(delay * (2 ** attempt))
    raise RuntimeError("overpass refused every attempt: %s" % last)


## Names are not unique: "Alexandria" is also a municipality in Brazil, and a
## query by name alone silently returns Rio Grande do Norte. The search is
## confined to the country the project is about, and the match has to be an
## administrative boundary.
EGYPT_BBOX = (22.0, 24.5, 32.0, 36.9)


def area_bounds(name, bbox=EGYPT_BBOX):
    """The area's bounding box, matched on name then on name:en.

    Egyptian boundaries carry their Arabic name in `name` and the English one in
    `name:en`, so a search on `name` alone finds nothing for Alexandria while a
    search on `name` alone worldwide finds a municipality in Brazil.
    """
    elements = []
    for tag in ("name", "name:en"):
        query = ('[out:json][timeout:120];rel["%s"="%s"]["boundary"="administrative"]'
                 '(%f,%f,%f,%f);out bb;' % (tag, name, bbox[0], bbox[1], bbox[2], bbox[3]))
        data = json.loads(overpass(query, 180))
        elements = data.get("elements", [])
        if elements:
            break
    if not elements:
        raise SystemExit("no administrative boundary named %r inside %s" % (name, str(bbox)))
    # The largest relation is the city or governorate, not one of its quarters.
    best = max(elements, key=lambda e: (e["bounds"]["maxlat"] - e["bounds"]["minlat"]) *
               (e["bounds"]["maxlon"] - e["bounds"]["minlon"]))
    return best["bounds"], best.get("tags", {}), data["osm3s"]["timestamp_osm_base"]


def tiles_for(bounds, centre=None, radius_km=None):
    """Every world tile that touches the area's bounding box, on the tile grid.

    A governorate's bounding box is mostly desert: Alexandria's is 130 km across
    for a city 20 km wide. A centre and a radius clip the tile list to the part
    anyone would build.
    """
    west = (bounds["minlon"] - ORIGIN_LON) * M_PER_DEG_LON
    east = (bounds["maxlon"] - ORIGIN_LON) * M_PER_DEG_LON
    north = -(bounds["maxlat"] - ORIGIN_LAT) * M_PER_DEG_LAT
    south = -(bounds["minlat"] - ORIGIN_LAT) * M_PER_DEG_LAT
    out = []
    for tz in range(int(math.floor(north / TILE)), int(math.floor(south / TILE)) + 1):
        for tx in range(int(math.floor(west / TILE)), int(math.floor(east / TILE)) + 1):
            if centre is not None and radius_km:
                cx = (centre[0] - ORIGIN_LON) * M_PER_DEG_LON
                cz = -(centre[1] - ORIGIN_LAT) * M_PER_DEG_LAT
                tx_c = (tx + 0.5) * TILE
                tz_c = (tz + 0.5) * TILE
                if math.hypot(tx_c - cx, tz_c - cz) > radius_km * 1000.0:
                    continue
            out.append((tx, tz))
    return out


def tile_bounds(tile):
    """WGS84 box of one tile, so a query asks for exactly the tile."""
    x0 = tile[0] * TILE
    x1 = x0 + TILE
    z0 = tile[1] * TILE
    z1 = z0 + TILE
    return {
        "south": ORIGIN_LAT - z1 / M_PER_DEG_LAT,
        "west": ORIGIN_LON + x0 / M_PER_DEG_LON,
        "north": ORIGIN_LAT - z0 / M_PER_DEG_LAT,
        "east": ORIGIN_LON + x1 / M_PER_DEG_LON,
    }


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--area", default="Alexandria")
    parser.add_argument("--limit", type=int, default=0)
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--centre", default=None, help="lat,lon to clip tiles around")
    parser.add_argument("--radius-km", type=float, default=None)
    parser.add_argument("--delay", type=float, default=1.0, help="seconds between tile requests")
    parser.add_argument("--out", default=None)
    args = parser.parse_args()

    slug = args.area.lower().replace(" ", "_")
    out_dir = args.out or os.path.join("world/osm/areas", slug)
    bounds, tags, stamp = area_bounds(args.area)
    centre = None
    if args.centre:
        lat, lon = [float(part) for part in args.centre.split(",")]
        centre = (lon, lat)
    tiles = tiles_for(bounds, centre, args.radius_km)
    print("[area] %s: admin_level %s, %d tiles on the world grid, boundary data %s" % (
        args.area, tags.get("admin_level", "?"), len(tiles), stamp))
    if args.dry_run:
        for tile in tiles[:20]:
            print("[area]   tile %s" % str(tile))
        return

    os.makedirs(out_dir, exist_ok=True)
    fetched = 0
    elements = 0
    total_bytes = 0
    started = time.time()
    for tile in tiles:
        if args.limit and fetched >= args.limit:
            break
        box = tile_bounds(tile)
        query = ('[out:json][timeout:300];\n(\n'
                 '  way["highway"](%f,%f,%f,%f);\n'
                 '  way["building"](%f,%f,%f,%f);\n);\nout geom;\n') % (
            box["south"], box["west"], box["north"], box["east"],
            box["south"], box["west"], box["north"], box["east"])
        tile_started = time.time()
        raw = overpass(query, 320)
        time.sleep(args.delay)
        data = json.loads(raw)
        stamp_tile = data["osm3s"]["timestamp_osm_base"]
        name = "tile_%d_%d_%s.json" % (tile[0], tile[1], stamp_tile[:10].replace("-", ""))
        path = os.path.join(out_dir, name)
        with open(path, "wb") as handle:
            handle.write(raw)
        meta = {
            "area": args.area,
            "tile": list(tile),
            "bbox_wgs84": box,
            "query": query,
            "endpoint": ENDPOINT,
            "extract_timestamp": stamp_tile,
            "licence": "ODbL 1.0",
            "attribution": ATTRIBUTION,
            "elements": len(data.get("elements", [])),
        }
        with open(path.replace(".json", ".meta.json"), "w") as handle:
            json.dump(meta, handle, indent=2, ensure_ascii=False)
        fetched += 1
        elements += len(data.get("elements", []))
        total_bytes += len(raw)
        print("[area] tile %s: %d elements, %.2f MB, %.1f s" % (
            str(tile), len(data.get("elements", [])), len(raw) / 1048576.0,
            time.time() - tile_started))
    elapsed = time.time() - started
    print("[area] %d tiles, %d elements, %.1f MB, %.1f s total (%.1f s per tile)" % (
        fetched, elements, total_bytes / 1048576.0, elapsed, elapsed / max(fetched, 1)))
    print("[area] wrote %s" % out_dir)


if __name__ == "__main__":
    main()
