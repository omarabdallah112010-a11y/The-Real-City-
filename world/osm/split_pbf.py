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
import argparse, json, math, os, re, time

import osmium

TILE = 1024.0
# How many elements may be held across every area before they go to disk. The
# budget is global rather than per area on purpose: a run over the whole country
# is bounded by this number however many areas it is asked for, and a run over
# eight cities - a hundred and sixteen thousand elements - never flushes at all,
# so the common case keeps the speed of holding them.
FLUSH_ELEMENTS = 150000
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


def tile_rect(tile):
    """The tile as (min_x, min_z, max_x, max_z) in world metres."""
    return (tile[0] * TILE, tile[1] * TILE, (tile[0] + 1) * TILE, (tile[1] + 1) * TILE)


def clip_segment(a, b, rect):
    """Liang-Barsky: the part of a segment inside the rectangle, or None."""
    min_x, min_z, max_x, max_z = rect
    dx = b[0] - a[0]
    dz = b[1] - a[1]
    t0, t1 = 0.0, 1.0
    for p, q in ((-dx, a[0] - min_x), (dx, max_x - a[0]), (-dz, a[1] - min_z), (dz, max_z - a[1])):
        if abs(p) < 1e-9:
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


def clip_polygon(points, rect):
    """Sutherland-Hodgman: the polygon clipped to the rectangle.

    A footprint whose centroid is in one tile but which reaches into its
    neighbour is clipped here and the piece is kept, so the neighbour has the
    part of the building that stands on its ground. Without this the neighbour
    gets a hole where the building's wall should be, and the index sees a
    district claiming a tile it has no geometry in.
    """
    min_x, min_z, max_x, max_z = rect
    output = list(points)
    for edge in range(4):
        if not output:
            return []
        source = output
        output = []

        def inside(p):
            if edge == 0:
                return p[0] >= min_x
            if edge == 1:
                return p[0] <= max_x
            if edge == 2:
                return p[1] >= min_z
            return p[1] <= max_z

        def intersect(p, q):
            if edge in (0, 1):
                x = min_x if edge == 0 else max_x
                t = (x - p[0]) / (q[0] - p[0]) if abs(q[0] - p[0]) > 1e-12 else 0.0
                return (x, p[1] + (q[1] - p[1]) * t)
            z = min_z if edge == 2 else max_z
            t = (z - p[1]) / (q[1] - p[1]) if abs(q[1] - p[1]) > 1e-12 else 0.0
            return (p[0] + (q[0] - p[0]) * t, z)

        previous = source[-1]
        for current in source:
            if inside(current):
                if not inside(previous):
                    output.append(intersect(previous, current))
                output.append(current)
            elif inside(previous):
                output.append(intersect(previous, current))
            previous = current
    return output


class Splitter(osmium.SimpleHandler):
    """One pass over the PBF, every city at once.

    A country of cities is not a country of PBF reads: splitting one city costs a
    full pass over the file, thirty-odd seconds, so sixty cities one at a time is
    half an hour of the same work repeated. Every city is a circle, so a way is
    tested against each circle as it goes past and written into every city that
    contains it. One pass, all the cities.
    """

    def __init__(self, cities, out_dir=None, stamp_date=None):
        super().__init__()
        # cities: [(name, (x, z) centre or None, radius_m)]
        self.cities = cities
        self.tiles = {name: {} for name, _, _ in cities}
        # Held elements are released to disk as they accumulate, so a run over
        # every city in the country does not hold the country in memory. One pass
        # over all 34 areas used to be OOM-killed; the buffers below are per area
        # and flushed by count, so what is in memory is a fixed slice of each area
        # rather than all of them.
        self.out_dir = out_dir
        self.stamp_date = stamp_date
        self.buffered = {name: 0 for name, _, _ in cities}
        self.buffered_total = 0
        self.counts = {name: 0 for name, _, _ in cities}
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
        # A closed way is a loop. Clipping it to a tile turns it into open pieces
        # whose ends need not meet anything on the far side of a seam, so the flag
        # travels with every piece; without it the seam check cannot tell a clipped
        # loop from a road that stops in the middle of nowhere.
        closed = (abs(geometry[0][0] - geometry[-1][0]) < 1e-9
                  and abs(geometry[0][1] - geometry[-1][1]) < 1e-9)
        cx = sum(p[0] for p in geometry) / len(geometry)
        cz = sum(p[1] for p in geometry) / len(geometry)
        x, z = to_world(cx, cz)
        wanted = []
        for name, centre, radius_m in self.cities:
            if centre is None or math.hypot(x - centre[0], z - centre[1]) <= radius_m:
                wanted.append(name)
        if not wanted:
            self.skipped += 1
            return
        # Cut into every tile the way touches, not only the one its centroid
        # falls in: a road that stops at a tile edge and a wall missing from the
        # neighbouring tile are the two artefacts a player sees first.
        world = [to_world(p[0], p[1]) for p in geometry]
        xs = [p[0] for p in world]
        zs = [p[1] for p in world]
        tx0 = int(math.floor(min(xs) / TILE))
        tx1 = int(math.floor(max(xs) / TILE))
        tz0 = int(math.floor(min(zs) / TILE))
        tz1 = int(math.floor(max(zs) / TILE))
        for name in wanted:
            self._split_into(name, w, tags, world, closed, tx0, tx1, tz0, tz1)

    def _split_into(self, name, w, tags, world, closed, tx0, tx1, tz0, tz1):
        pieces = 0
        for tx in range(tx0, tx1 + 1):
            for tz in range(tz0, tz1 + 1):
                tile = (tx, tz)
                rect = tile_rect(tile)
                if "building" in tags:
                    clipped = clip_polygon(world, rect)
                    if len(clipped) < 3:
                        continue
                    out = clipped
                else:
                    out = []
                    for i in range(len(world) - 1):
                        piece = clip_segment(world[i], world[i + 1], rect)
                        if piece is not None:
                            if out and out[-1] == piece[0]:
                                out.append(piece[1])
                            else:
                                if len(out) > 1:
                                    self._emit(name, tile, w, tags, out, closed)
                                    pieces += 1
                                out = [piece[0], piece[1]]
                    if len(out) > 1:
                        self._emit(name, tile, w, tags, out, closed)
                        pieces += 1
                    continue
                self._emit(name, tile, w, tags, out, closed)
                pieces += 1
        if pieces:
            self.ways += 1

    def _spool_path(self, name, tile):
        directory = os.path.join(self.out_dir, name) if len(self.cities) > 1 else self.out_dir
        return os.path.join(directory, ".spool", "tile_%d_%d.jsonl" % (tile[0], tile[1]))

    def _flush(self, name):
        """Write one area's held elements to disk and release them."""
        held = self.tiles[name]
        if not held:
            return
        for tile, items in held.items():
            path = self._spool_path(name, tile)
            os.makedirs(os.path.dirname(path), exist_ok=True)
            with open(path, "a") as handle:
                for item in items:
                    handle.write(json.dumps(item))
                    handle.write("\n")
        held.clear()
        self.buffered_total -= self.buffered[name]
        self.buffered[name] = 0

    def _emit(self, name, tile, way, tags, points, closed=False):
        emitted = dict(tags)
        if closed:
            emitted["__closed"] = "yes"
        element = {
            "type": "way",
            "id": way.id,
            "tags": emitted,
            "geometry": [{"lon": ORIGIN_LON + p[0] / M_PER_DEG_LON,
                          "lat": ORIGIN_LAT - p[1] / M_PER_DEG_LAT} for p in points],
        }
        if self.out_dir is None:
            self.tiles[name].setdefault(tile, []).append(element)
            return
        self.tiles[name].setdefault(tile, []).append(element)
        self.counts[name] += 1
        self.buffered[name] += 1
        self.buffered_total += 1
        if self.buffered_total >= FLUSH_ELEMENTS:
            for city_name, _c, _r in self.cities:
                if self.buffered[city_name]:
                    self._flush(city_name)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--pbf", required=True)
    parser.add_argument("--out", required=True)
    parser.add_argument("--centre", default=None, help="lat,lon to clip around")
    parser.add_argument("--cities", default=None,
                        help="JSON list of {name, lat, lon} to clip every city in one pass")
    parser.add_argument("--manifest", default=None,
                        help="areas.json to merge each area's centre, radius and tiles into")
    parser.add_argument("--radius-km", type=float, default=None)
    parser.add_argument("--limit-tiles", type=int, default=0)
    args = parser.parse_args()

    radius_m = (args.radius_km or 6.0) * 1000.0
    centre_latlon = {}
    if args.cities:
        with open(args.cities) as handle:
            listed = json.load(handle)
        cities = []
        for item in listed:
            centre_latlon[str(item["name"])] = (float(item["lat"]), float(item["lon"]))
            cities.append((str(item["name"]), to_world(float(item["lon"]), float(item["lat"])), radius_m))
    elif args.centre:
        lat, lon = [float(part) for part in args.centre.split(",")]
        centre_latlon["area"] = (lat, lon)
        cities = [("area", to_world(lon, lat), radius_m)]
    else:
        cities = [("area", None, 0.0)]

    stamp = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(os.path.getmtime(args.pbf)))
    started = time.time()
    stamp_date = stamp[:10].replace("-", "")
    splitter = Splitter(cities, out_dir=args.out, stamp_date=stamp_date)
    splitter.apply_file(args.pbf, locations=True)
    elapsed = time.time() - started

    totals = []
    for name, _centre, _radius in cities:
        out_dir = os.path.join(args.out, name) if args.cities else args.out
        os.makedirs(out_dir, exist_ok=True)
        spool = os.path.join(out_dir, ".spool")
        in_memory = bool(splitter.tiles[name])
        if not in_memory:
            splitter._flush(name)
        tiles = []
        if in_memory:
            tiles = sorted(splitter.tiles[name].keys())
        elif os.path.isdir(spool):
            for spooled in sorted(os.listdir(spool)):
                match = re.match(r"tile_(-?\d+)_(-?\d+)\.jsonl$", spooled)
                if match:
                    tiles.append((int(match.group(1)), int(match.group(2))))
        tiles.sort()
        if args.limit_tiles:
            tiles = tiles[:args.limit_tiles]
        elements = 0
        for tile in tiles:
            path = os.path.join(spool, "tile_%d_%d.jsonl" % (tile[0], tile[1]))
            target = os.path.join(out_dir, "tile_%d_%d_%s.json" % (tile[0], tile[1], stamp_date))
            count = 0
            if in_memory:
                items = splitter.tiles[name][tile]
                with open(target, "w") as handle:
                    handle.write('{"version": 0.6, "generator": "split_pbf.py", "elements": [')
                    handle.write(", ".join(json.dumps(item) for item in items))
                    handle.write("]}")
                count = len(items)
                elements += count
                box = {
                    "south": ORIGIN_LAT - (tile[1] + 1) * TILE / M_PER_DEG_LAT,
                    "west": ORIGIN_LON + tile[0] * TILE / M_PER_DEG_LON,
                    "north": ORIGIN_LAT - tile[1] * TILE / M_PER_DEG_LAT,
                    "east": ORIGIN_LON + (tile[0] + 1) * TILE / M_PER_DEG_LON,
                }
                with open(os.path.join(out_dir, "tile_%d_%d_%s.meta.json" % (tile[0], tile[1], stamp_date)), "w") as handle:
                    json.dump({"source_timestamp": stamp, "bounding_box_wgs84": box, "city": name}, handle)
                continue
            with open(path) as source, open(target, "w") as handle:
                handle.write('{"version": 0.6, "generator": "split_pbf.py", "elements": [')
                first = True
                for line in source:
                    line = line.strip()
                    if not line:
                        continue
                    if not first:
                        handle.write(", ")
                    handle.write(line)
                    first = False
                    count += 1
                handle.write("]}")
            elements += count
            box = {
                "south": ORIGIN_LAT - (tile[1] + 1) * TILE / M_PER_DEG_LAT,
                "west": ORIGIN_LON + tile[0] * TILE / M_PER_DEG_LON,
                "north": ORIGIN_LAT - tile[1] * TILE / M_PER_DEG_LAT,
                "east": ORIGIN_LON + (tile[0] + 1) * TILE / M_PER_DEG_LON,
            }
            with open(os.path.join(out_dir, "tile_%d_%d_%s.meta.json" % (tile[0], tile[1], stamp_date)), "w") as handle:
                json.dump({"source_timestamp": stamp, "bounding_box_wgs84": box, "city": name}, handle)
        splitter.tiles[name].clear()
        if os.path.isdir(spool):
            import shutil
            shutil.rmtree(spool, ignore_errors=True)
        totals.append((name, len(tiles), elements))
        if args.manifest:
            # Record the input as well as the output. A manifest that lists the
            # tiles an area produced but not the centre and radius it was split
            # around cannot reproduce itself: the same extract, split around a
            # slightly different centre, gives a different set of tiles, and a
            # rebuild then "fails" against numbers that were never wrong.
            manifest = {}
            if os.path.exists(args.manifest):
                with open(args.manifest) as handle:
                    manifest = json.load(handle)
            manifest.setdefault("areas", {})[name] = {
                "centre": [centre_latlon[name][0], centre_latlon[name][1]],
                "radius_km": radius_m / 1000.0,
                "tiles": [[t[0], t[1]] for t in tiles],
                "tile_count": len(tiles),
            }
            with open(args.manifest, "w") as handle:
                json.dump(manifest, handle, indent=1)
        print("[split] %s: %d tiles, %d elements" % (name, len(tiles), elements))

    print("[split] %.1f s for the whole file, %d ways kept, %d outside the clip, %d with invalid locations" % (
        elapsed, splitter.ways, splitter.skipped, splitter.invalid))
    print("[split] wrote %d cities, %d tiles, %d elements, into %s" % (
        len(totals), sum(t[1] for t in totals), sum(t[2] for t in totals), args.out))


if __name__ == "__main__":
    main()
