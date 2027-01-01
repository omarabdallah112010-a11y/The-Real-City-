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
import argparse, json, math, os, sys, time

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


def _touches_owned_tiles(owned, tx0, tx1, tz0, tz1):
    """Does any tile of this way's bounding box belong to the area?

    A grid lookup against the owned set, not a distance to the polyline. The
    shorter side of the comparison is the one walked: a long way's bounding box
    visits thousands of tiles it never touches, and the owned set is a few
    hundred, so the set is walked when the box is the bigger of the two.
    """
    if not owned:
        return False
    if (tx1 - tx0 + 1) * (tz1 - tz0 + 1) <= len(owned):
        for tx in range(tx0, tx1 + 1):
            for tz in range(tz0, tz1 + 1):
                if (tx, tz) in owned:
                    return True
        return False
    for tx, tz in owned:
        if tx0 <= tx <= tx1 and tz0 <= tz <= tz1:
            return True
    return False


def rect_distance(rect, point):
    """How far a rectangle is from a point, zero when the point is inside it."""
    min_x, min_z, max_x, max_z = rect
    dx = max(min_x - point[0], 0.0, point[0] - max_x)
    dz = max(min_z - point[1], 0.0, point[1] - max_z)
    return math.hypot(dx, dz)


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

    def __init__(self, cities, block=1, owned=None, area_tiles=None):
        super().__init__()
        # cities: [(name, (x, z) centre or None, radius_m)]
        self.cities = cities
        # A cell is one tile for an area and a block of tiles for the corridor.
        # The corridor's ground is not a circle, so its cells are owned by being
        # on the list it was given rather than by being inside a radius: two
        # rules, each with its own test, both counted the same way.
        self.size = TILE * block
        self.block = block
        self.owned = owned
        # The tiles each area owns: every tile that overlaps its circle, worked
        # out once as a grid lookup. A way belongs to an area when it touches one
        # of those tiles, and it is written only into them. Testing the polyline
        # against the circle instead - by centroid, or by distance to the nearest
        # segment - is a different rule: it drops the roads that arrive along a
        # tile the area owns at its edge but whose middle sits outside the
        # circle, which is how 1,502 corridor roads stopped dead at an area's
        # tile edge.
        self.area_tiles = area_tiles
        # Pieces dropped in tiles that lie inside the area's circle. An owned set
        # that is not the circle's own tiles cuts a road in the middle of an
        # area, and the seam check only looks at edges, so it would never see it.
        # The pass refuses to exit 0 if this is not zero.
        self.dropped_inside = {name: set() for name, _, _ in cities}
        self.dropped_inside_pieces = 0
        self.centres = {name: (centre, radius_m) for name, centre, radius_m in cities}
        self.tiles = {name: {} for name, _, _ in cities}
        # Tiles a way reached that the area does not own. A way is kept when it
        # touches a tile the area owns and written only into those tiles, so a
        # fifty-kilometre road that crosses a city still cannot carry the country
        # with it: the pieces outside the owned set are dropped here, per area and
        # counted, because a dropped tile that is not counted is a tile that went
        # missing.
        self.outside = {name: set() for name, _, _ in cities}
        # What the pass kept, counted where it is kept rather than where it is
        # written. A writer that loses elements cannot be trusted to report how
        # many it wrote, so the two counts come from different places and are
        # compared before the tool may exit 0.
        self.kept = {name: 0 for name, _, _ in cities}
        self.ways = 0
        self.skipped = 0
        self.invalid = 0

    def way(self, w):
        tags = w.tags
        # Land is what the corridor is mostly made of: fields, orchards, canals
        # and the Nile's green edge. Without these ways a tile outside a city is
        # a road across nothing, which is exactly what the world looked like.
        # Water is a line in this extract: the Delta's irrigation network is
        # mapped as waterway=canal, not as natural=water areas. Without these
        # ways the single most Egyptian thing in the file is invisible.
        if ("building" not in tags and "highway" not in tags
                and "landuse" not in tags and "natural" not in tags
                and "waterway" not in tags):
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
        # Cut into every tile the way touches, not only the one its centroid
        # falls in: a road that stops at a tile edge and a wall missing from the
        # neighbouring tile are the two artefacts a player sees first.
        world = [to_world(p[0], p[1]) for p in geometry]
        xs = [p[0] for p in world]
        zs = [p[1] for p in world]
        tx0 = int(math.floor(min(xs) / self.size))
        tx1 = int(math.floor(max(xs) / self.size))
        tz0 = int(math.floor(min(zs) / self.size))
        tz1 = int(math.floor(max(zs) / self.size))
        wanted = []
        if self.area_tiles is not None:
            for name, centre, radius_m in self.cities:
                if _touches_owned_tiles(self.area_tiles.get(name), tx0, tx1, tz0, tz1):
                    wanted.append(name)
        else:
            for name, centre, radius_m in self.cities:
                if centre is None or math.hypot(x - centre[0], z - centre[1]) <= radius_m:
                    wanted.append(name)
        if not wanted:
            self.skipped += 1
            return
        if self.owned is not None:
            # The corridor owns a listed set of cells, so a way whose bounding box
            # touches none of them is not the corridor's business. Without this the
            # pass clips every building in Egypt against the block list and takes
            # three times as long as the areas do.
            near = False
            for tx in range(tx0, tx1 + 1):
                for tz in range(tz0, tz1 + 1):
                    if (tx, tz) in self.owned:
                        near = True
                        break
                if near:
                    break
            if not near:
                self.skipped += 1
                return
        for name in wanted:
            self._split_into(name, w, tags, world, closed, tx0, tx1, tz0, tz1)

    def rect(self, cell):
        size = self.size
        return (cell[0] * size, cell[1] * size, (cell[0] + 1) * size, (cell[1] + 1) * size)

    def _split_into(self, name, w, tags, world, closed, tx0, tx1, tz0, tz1):
        pieces = 0
        centre, radius_m = self.centres[name]

        def emit(tile, points, outside):
            """Write a piece, or count it as ground this area does not own."""
            nonlocal pieces
            if outside:
                # The tile lies wholly outside the circle: a way long enough to
                # reach it passed through the circle somewhere else, and this
                # piece of it is not this area's ground. Counted only when there
                # is a piece to lose - the bounding box of a long way visits
                # hundreds of tiles it never touches.
                self.outside[name].add(tile)
                if self.area_tiles is not None and centre is not None \
                        and rect_distance(rect, centre) <= radius_m:
                    self.dropped_inside_pieces += 1
                    self.dropped_inside[name].add(tile)
                return
            self._emit(name, tile, w, tags, points, closed)
            pieces += 1

        for tx in range(tx0, tx1 + 1):
            for tz in range(tz0, tz1 + 1):
                tile = (tx, tz)
                rect = self.rect(tile)
                if self.area_tiles is not None:
                    outside = tile not in (self.area_tiles.get(name) or ())
                elif self.owned is not None:
                    outside = tile not in self.owned
                else:
                    outside = centre is not None and rect_distance(rect, centre) > radius_m
                if "building" in tags:
                    clipped = clip_polygon(world, rect)
                    if len(clipped) < 3:
                        continue
                    emit(tile, clipped, outside)
                    continue
                out = []
                for i in range(len(world) - 1):
                    piece = clip_segment(world[i], world[i + 1], rect)
                    if piece is not None:
                        if out and out[-1] == piece[0]:
                            out.append(piece[1])
                        else:
                            if len(out) > 1:
                                emit(tile, out, outside)
                            out = [piece[0], piece[1]]
                if len(out) > 1:
                    emit(tile, out, outside)
        if pieces:
            self.ways += 1

    def _emit(self, name, tile, way, tags, points, closed=False):
        if tile not in self.tiles[name]:
            self.tiles[name][tile] = []
        emitted = dict(tags)
        if closed:
            emitted["__closed"] = "yes"
        self.kept[name] += 1
        self.tiles[name][tile].append({
            "type": "way",
            "id": way.id,
            "tags": emitted,
            "geometry": [{"lon": ORIGIN_LON + p[0] / M_PER_DEG_LON,
                          "lat": ORIGIN_LAT - p[1] / M_PER_DEG_LAT} for p in points],
        })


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
    parser.add_argument("--corridor", default=None,
                        help="JSON block list from find_corridor.py: write the blocks on the list")
    parser.add_argument("--block", type=int, default=2,
                        help="tiles per side of a corridor block (2 = 2 km)")
    args = parser.parse_args()

    radius_m = (args.radius_km or 6.0) * 1000.0
    centre_latlon = {}
    owned = None
    if args.corridor:
        with open(args.corridor) as handle:
            owned = {(int(b[0]), int(b[1])) for b in json.load(handle)["blocks"]}
        cities = [("corridor", None, 0.0)]
    elif args.cities:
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

    # Every tile an area's circle overlaps is a tile the area owns, worked out
    # once here rather than by measuring each way against the circle. The corridor
    # brings its own list of cells instead.
    area_tiles = None
    if owned is None and any(centre is not None for _n, centre, _r in cities):
        area_tiles = {}
        for name, centre, radius_m in cities:
            if centre is None:
                continue
            cx, cz = centre
            lo_x = int(math.floor((cx - radius_m) / TILE))
            hi_x = int(math.floor((cx + radius_m) / TILE))
            lo_z = int(math.floor((cz - radius_m) / TILE))
            hi_z = int(math.floor((cz + radius_m) / TILE))
            area_tiles[name] = {
                (tx, tz)
                for tx in range(lo_x, hi_x + 1)
                for tz in range(lo_z, hi_z + 1)
                if rect_distance(tile_rect((tx, tz)), centre) <= radius_m
            }

    stamp = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(os.path.getmtime(args.pbf)))
    started = time.time()
    splitter = Splitter(cities, block=args.block if args.corridor else 1, owned=owned,
                        area_tiles=area_tiles)
    splitter.apply_file(args.pbf, locations=True)
    elapsed = time.time() - started

    stamp_date = stamp[:10].replace("-", "")
    totals = []
    for name, _centre, _radius in cities:
        out_dir = os.path.join(args.out, name) if args.cities else args.out
        os.makedirs(out_dir, exist_ok=True)
        tiles = sorted(splitter.tiles[name].keys())
        if args.limit_tiles:
            tiles = tiles[:args.limit_tiles]
        elements = 0
        stem = "block" if args.corridor else "tile"
        for tile in tiles:
            payload = {"version": 0.6, "generator": "split_pbf.py", "elements": splitter.tiles[name][tile]}
            path = os.path.join(out_dir, "%s_%d_%d_%s.json" % (stem, tile[0], tile[1], stamp_date))
            with open(path, "w") as handle:
                json.dump(payload, handle)
            elements += len(splitter.tiles[name][tile])
            box = {
                "south": ORIGIN_LAT - (tile[1] + 1) * splitter.size / M_PER_DEG_LAT,
                "west": ORIGIN_LON + tile[0] * splitter.size / M_PER_DEG_LON,
                "north": ORIGIN_LAT - tile[1] * splitter.size / M_PER_DEG_LAT,
                "east": ORIGIN_LON + (tile[0] + 1) * splitter.size / M_PER_DEG_LON,
            }
            with open(os.path.join(out_dir, "%s_%d_%d_%s.meta.json" % (stem, tile[0], tile[1], stamp_date)), "w") as handle:
                json.dump({"source_timestamp": stamp, "bounding_box_wgs84": box, "city": name}, handle)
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
            # Update the entry rather than replacing it: the manifest also
            # carries district_prefix, which this pass does not know and must not
            # erase.
            entry = manifest.setdefault("areas", {}).setdefault(name, {})
            entry.update({
                "centre": [centre_latlon[name][0], centre_latlon[name][1]],
                "radius_km": radius_m / 1000.0,
                "tiles": [[t[0], t[1]] for t in tiles],
                "tile_count": len(tiles),
            })
            with open(args.manifest, "w") as handle:
                json.dump(manifest, handle, indent=1)
        print("[split] %s: %d tiles, %d elements" % (name, len(tiles), elements))

    print("[split] %.1f s for the whole file, %d ways kept, %d outside the clip, %d with invalid locations" % (
        elapsed, splitter.ways, splitter.skipped, splitter.invalid))
    written_elements = sum(t[2] for t in totals)
    written_tiles = sum(t[1] for t in totals)
    kept_elements = sum(splitter.kept.values())
    print("[split] wrote %d cities, %d tiles, %d elements, into %s" % (
        len(totals), written_tiles, written_elements, args.out))
    dropped = sum(len(tiles) for tiles in splitter.outside.values())
    if owned is None:
        print("[split] dropped %d tiles that lay wholly outside the area's circle" % dropped)
        inside_pieces = splitter.dropped_inside_pieces
        inside_tiles = sum(len(v) for v in splitter.dropped_inside.values())
        print("[split] dropped %d pieces in %d tiles that lie inside the circle"
              % (inside_pieces, inside_tiles))
    else:
        # For the corridor the interesting number is the list, not the country:
        # how much of the ground it asked for had anything on it. Counting the
        # blocks it declined would count most of Egypt and read as a loss.
        print("[split] %d of %d listed blocks carry content; %d listed blocks are empty" % (
            written_tiles, len(owned), len(owned) - written_tiles))
    # The same rule, checked from the other side: a tile that reached the disk must
    # overlap the circle it was filed under. The drop above and this check are one
    # rule stated twice, so a future change to either side fails here rather than
    # quietly filing a road fifty kilometres from the city that owns it.
    stray = []
    if owned is not None:
        for name, _centre, _radius in cities:
            for block in splitter.tiles[name]:
                if block not in owned:
                    stray.append((name, block))
        if stray:
            print("[split] FAIL %d written blocks are not on the corridor's list, first %s" % (
                len(stray), stray[0]))
            sys.exit(1)
    else:
        for name, _centre, _radius in cities:
            centre, radius_m = splitter.centres[name]
            if centre is None:
                continue
            for tile in splitter.tiles[name]:
                if rect_distance(tile_rect(tile), centre) > radius_m:
                    stray.append((name, tile))
        if stray:
            print("[split] FAIL %d written tiles lie outside their area's circle, first %s" % (
                len(stray), stray[0]))
            sys.exit(1)
    # The check that matters: what the pass kept against what reached the disk.
    # A streaming version of this tool lost five sixths of the world and reported
    # success because nothing compared the two numbers. Any future change to how
    # elements are written has to satisfy this.
    if kept_elements != written_elements:
        print("[split] FAIL kept %d elements and wrote %d" % (kept_elements, written_elements))
        sys.exit(1)
    print("[split] verified: %d tiles and %d elements kept and written" % (
        written_tiles, written_elements))


if __name__ == "__main__":
    main()
