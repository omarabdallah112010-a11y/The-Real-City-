#!/usr/bin/env python3
"""Join the areas with strips along the roads that actually connect them.

A country is discs where people live and the roads between them. The discs are
split from centres; the strip between two discs is not a circle and not a blanket
over every road in the country, so it is built from the road graph: for each pair
of neighbouring areas, the shortest path along major roads between their centres,
the tiles that path passes through, dilated by one tile.

Neighbouring is the three nearest areas by centre distance, unioned, so every
area is joined to something and no pair appears twice. It is a rule rather than a
taste: it cannot become the map of every road in Egypt, and it cannot leave an
area stranded.

The corridor's own tiles are 2 km blocks (four 1 km tiles, built one section per
tile), because almost nothing out there is a building and a 1 km tile buys detail
nobody sees. `--block 4` measures what a 4 km block would save.

The routing is at tile resolution, not node resolution: a tile is joined to a tile
one of its road segments reaches, weighted by the length of the road between them.
A node-level graph over the whole country costs gigabytes to produce the same set
of tiles. The cost is that two roads passing through one tile without meeting
count as joined; on the major-road network, at 1 km, that shortens a path by at
most the width of a tile.

    python3 world/osm/find_corridor.py --pbf egypt-latest.osm.pbf \
        --manifest world/osm/areas.json --out corridor.json --block 2
"""
import argparse
import heapq
import json
import math
import os
import time

import osmium

TILE = 1024.0
EARTH_RADIUS_M = 6378137.0
DEG_TO_RAD = 0.017453292519943295
ORIGIN_LON, ORIGIN_LAT = 30.8, 26.8
M_PER_DEG_LON = EARTH_RADIUS_M * DEG_TO_RAD * math.cos(math.radians(ORIGIN_LAT))
M_PER_DEG_LAT = EARTH_RADIUS_M * DEG_TO_RAD

# The roads a drive between two cities uses. Residential streets are inside the
# areas already, and the tracks that cross the desert join nothing.
MAJOR_ROADS = {"motorway", "trunk", "primary", "secondary", "tertiary",
               "motorway_link", "trunk_link", "primary_link", "secondary_link", "tertiary_link"}
NEIGHBOURS = 3


def to_world(lon, lat):
    return ((lon - ORIGIN_LON) * M_PER_DEG_LON, -(lat - ORIGIN_LAT) * M_PER_DEG_LAT)


def to_lonlat(x, z):
    return (ORIGIN_LON + x / M_PER_DEG_LON, ORIGIN_LAT - z / M_PER_DEG_LAT)


def tile_of(lon, lat):
    x, z = to_world(lon, lat)
    return (int(math.floor(x / TILE)), int(math.floor(z / TILE)))


def tile_centre(tile):
    return to_lonlat((tile[0] + 0.5) * TILE, (tile[1] + 0.5) * TILE)


class Roads(osmium.SimpleHandler):
    """The major-road network as a graph of tiles, plus what stands on each tile."""

    def __init__(self):
        super().__init__()
        self.edges = {}
        self.buildings = {}
        self.ways = 0
        self.invalid = 0

    def way(self, w):
        tags = w.tags
        if "building" in tags:
            try:
                nodes = w.nodes
                if len(nodes) < 3:
                    return
                lon = sum(n.lon for n in nodes) / len(nodes)
                lat = sum(n.lat for n in nodes) / len(nodes)
            except osmium.InvalidLocationError:
                self.invalid += 1
                return
            tile = tile_of(lon, lat)
            self.buildings[tile] = self.buildings.get(tile, 0) + 1
            return
        if tags.get("highway") not in MAJOR_ROADS:
            return
        previous = None
        for node in w.nodes:
            try:
                here = (node.lon, node.lat)
            except osmium.InvalidLocationError:
                previous = None
                continue
            if previous is not None:
                ta, tb = tile_of(*previous), tile_of(*here)
                if ta != tb:
                    # Fill the tiles between two nodes of a long straight segment,
                    # or the route jumps two tiles at once and the strip has a
                    # hole where the road has none.
                    for tx in range(min(ta[0], tb[0]), max(ta[0], tb[0]) + 1):
                        for tz in range(min(ta[1], tb[1]), max(ta[1], tb[1]) + 1):
                            for a in ((tx, tz),):
                                for b in (((tx + 1, tz), (tx, tz + 1), (tx + 1, tz + 1))
                                          if (tx, tz) != tb else (tb,)):
                                    if a != b:
                                        self.edges.setdefault(a, {})[b] = TILE
                                        self.edges.setdefault(b, {})[a] = TILE
                    # The step is worth one tile, not the few metres of road that
                    # happen to cross the boundary. Weighing the crossing itself
                    # made a 26 km route between two cities cost 2 km, because a
                    # path through corners picks up cheap short crossings; what
                    # this graph is for is the fewest tiles to own.
                    for a, b in ((ta, tb), (tb, ta)):
                        self.edges.setdefault(a, {})[b] = TILE
            previous = here
        self.ways += 1


def dijkstra(edges, source):
    dist = {source: 0.0}
    previous = {source: None}
    queue = [(0.0, source)]
    while queue:
        cost, tile = heapq.heappop(queue)
        if cost > dist.get(tile, float("inf")):
            continue
        for other, weight in edges.get(tile, {}).items():
            step = cost + weight
            if step < dist.get(other, float("inf")):
                dist[other] = step
                previous[other] = tile
                heapq.heappush(queue, (step, other))
    return dist, previous


def path_between(previous, source, target):
    if target not in previous:
        return None
    path = [target]
    while path[-1] != source:
        path.append(previous[path[-1]])
    path.reverse()
    return path


def nearest_tile(tiles, tile, limit=25):
    """The nearest tile in the graph to a centre tile, within `limit` tiles."""
    if tile in tiles:
        return tile
    best = None
    for dx in range(-limit, limit + 1):
        for dz in range(-limit, limit + 1):
            other = (tile[0] + dx, tile[1] + dz)
            if other in tiles:
                d = max(abs(dx), abs(dz))
                if best is None or d < best[0]:
                    best = (d, other)
    return best[1] if best else None


def dilate(tiles, rings=1):
    out = set(tiles)
    for _ in range(rings):
        grown = set(out)
        for tx, tz in out:
            for dx in (-1, 0, 1):
                for dz in (-1, 0, 1):
                    grown.add((tx + dx, tz + dz))
        out = grown
    return out


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--pbf", required=True)
    parser.add_argument("--manifest", default="world/osm/areas.json")
    parser.add_argument("--out", default="corridor.json")
    parser.add_argument("--block", type=int, default=2, choices=(1, 2, 4))
    parser.add_argument("--neighbours", type=int, default=NEIGHBOURS)
    args = parser.parse_args()

    started = time.time()
    roads = Roads()
    roads.apply_file(args.pbf, locations=True)
    print("[corridor] %.1f s, %d major road ways, %d tiles in the road graph, %d tile-to-tile edges" % (
        time.time() - started, roads.ways, len(roads.edges),
        sum(len(v) for v in roads.edges.values()) // 2))

    with open(args.manifest) as handle:
        areas = json.load(handle)["areas"]
    names = sorted(areas)
    centre_tiles = {}
    # The route has to start on the area's own ground, or the strip begins at a
    # road out in the desert with nothing joining it to the town: a gap that is
    # ours, not the map's. So a route endpoint is a road tile inside the area or
    # touching it, and an area with no road on or beside its ground is reported
    # as unreachable rather than quietly padded towards.
    area_tiles = {}
    for name in names:
        tiles = {(int(t[0]), int(t[1])) for t in areas[name]["tiles"]}
        area_tiles[name] = tiles
        lat, lon = areas[name]["centre"]
        centre = tile_of(lon, lat)
        near = set()
        for tx, tz in tiles:
            for dx in (-1, 0, 1):
                for dz in (-1, 0, 1):
                    near.add((tx + dx, tz + dz))
        candidates = [t for t in near if t in roads.edges]
        if candidates:
            centre_tiles[name] = min(candidates, key=lambda t: (abs(t[0] - centre[0]) + abs(t[1] - centre[1])))
        else:
            centre_tiles[name] = None
    stranded = [n for n, t in centre_tiles.items() if t is None]
    if stranded:
        print("[corridor] no major road on or beside the ground of: %s" % ", ".join(stranded))

    # Neighbouring pairs: each area's nearest few, unioned.
    points = {n: (areas[n]["centre"][1], areas[n]["centre"][0]) for n in names}
    pairs = set()
    for a in names:
        ax, az = to_world(*points[a])
        ordered = sorted(names, key=lambda b: (to_world(*points[b])[0] - ax) ** 2
                         + (to_world(*points[b])[1] - az) ** 2)
        for b in ordered[1:args.neighbours + 1]:
            pairs.add(tuple(sorted((a, b))))
    pairs = sorted(pairs)
    lengths = []
    for a, b in pairs:
        ax, az = to_world(*points[a])
        bx, bz = to_world(*points[b])
        lengths.append(math.hypot(bx - ax, bz - az) / 1000.0)
    lengths.sort()
    print("[corridor] %d areas, %d neighbouring pairs (each area's %d nearest), "
          "straight-line median %.0f km, longest %.0f km" % (
              len(names), len(pairs), args.neighbours,
              lengths[len(lengths) // 2], lengths[-1]))

    # One Dijkstra per area, and the paths for the pairs it is the lower name of.
    wanted = {}
    for a, b in pairs:
        wanted.setdefault(a, []).append(b)
    path_tiles = set()
    unjoined = []
    joined_km = []
    routed = 0
    started = time.time()
    for a in sorted(wanted):
        source = centre_tiles.get(a)
        if source is None:
            for b in wanted[a]:
                unjoined.append((a, b, "no road near the centre"))
            continue
        dist, previous = dijkstra(roads.edges, source)
        for b in wanted[a]:
            target = centre_tiles.get(b)
            if target is None or target not in dist:
                unjoined.append((a, b, "no road path between them"))
                continue
            path = path_between(previous, source, target)
            if len(joined_km) < 8:
                ax, az = to_world(*points[a]); bx, bz = to_world(*points[b])
                print("[corridor]   %s - %s: straight %.0f km, road %.0f km, %d tiles, %s->%s" % (
                    a, b, math.hypot(bx - ax, bz - az) / 1000.0, dist[target] / 1000.0,
                    len(path), source, target))
            path_tiles.update(path)
            joined_km.append(dist[target] / 1000.0)
            routed += 1
    joined_km.sort()
    print("[corridor] routed %d of %d pairs in %.1f s; road distance median %.0f km, longest %.0f km" % (
        routed, len(pairs), time.time() - started,
        joined_km[len(joined_km) // 2] if joined_km else 0, joined_km[-1] if joined_km else 0))
    for a, b, why in unjoined:
        print("[corridor] UNJOINED %s - %s: %s" % (a, b, why))

    strip = dilate(path_tiles, 1)
    claimed = set()
    for area in areas.values():
        for tile in area["tiles"]:
            claimed.add((int(tile[0]), int(tile[1])))
    print("[corridor] the strips cover %d tiles (%d on the paths, %d after a ring), "
          "%d of them already owned by an area" % (
              len(strip), len(path_tiles), len(strip), len(strip & claimed)))

    # Start the continuity walk on ground an area actually owns near its centre,
    # not on the road tile the router snapped to: a centre whose nearest road is
    # outside its own circle would otherwise read as a gap that is not there.
    def nearest_claimed(tile):
        best = None
        for dx in range(-12, 13):
            for dz in range(-12, 13):
                other = (tile[0] + dx, tile[1] + dz)
                if other in claimed:
                    d = max(abs(dx), abs(dz))
                    if best is None or d < best[0]:
                        best = (d, other)
        return best[1] if best else None

    starts = {n: nearest_claimed(centre_tiles[n]) if centre_tiles[n] else None for n in names}

    def block_tiles(b, size):
        return [(b[0] * size + dx, b[1] * size + dz)
                for dx in range(size) for dz in range(size)]

    results = {}
    for block in sorted({1, 2, 4, args.block}):
        blocks = {(tile[0] // block, tile[1] // block) for tile in strip}
        fresh = [b for b in sorted(blocks) if not all(t in claimed for t in block_tiles(b, block))]
        buildings = sum(roads.buildings.get(t, 0) for b in fresh for t in block_tiles(b, block))
        busy = sum(1 for b in fresh if any(roads.buildings.get(t, 0) for t in block_tiles(b, block)))
        km2 = len(fresh) * (block * TILE / 1000.0) ** 2
        # Continuity over the areas plus this corridor.
        owned = set(claimed)
        for b in fresh:
            owned.update(block_tiles(b, block))
        seen = {}
        def walk(start):
            if start in seen:
                return seen[start]
            reach = {start}
            stack = [start]
            while stack:
                tx, tz = stack.pop()
                for dx in (-1, 0, 1):
                    for dz in (-1, 0, 1):
                        other = (tx + dx, tz + dz)
                        if other in owned and other not in reach:
                            reach.add(other)
                            stack.append(other)
            seen[start] = reach
            return reach
        gaps = []
        checked = 0
        for a, b in pairs:
            ta, tb = starts.get(a), starts.get(b)
            if ta is None or tb is None:
                continue
            checked += 1
            if tb not in walk(ta):
                gaps.append((a, b))
        results[block] = {"blocks": len(fresh), "buildings": buildings, "with_buildings": busy,
                          "blocks_list": [[b[0], b[1]] for b in fresh],
                          "km2": km2, "joined": checked - len(gaps), "checked": checked,
                          "gaps": gaps}
        print("[corridor] %d km blocks: %6d districts, %7d buildings, %5d with any building, "
              "%6.0f km2, %d of %d neighbouring pairs joined" % (
                  block, len(fresh), buildings, busy, km2, checked - len(gaps), checked))
        for a, b in gaps[:6]:
            print("[corridor]   GAP %s - %s" % (a, b))

    with open(args.out, "w") as handle:
        json.dump({
            "note": ("The corridor's blocks: the shortest major-road path between each pair of "
                     "neighbouring areas, dilated by one tile, at %d km blocks. Generated by "
                     "world/osm/find_corridor.py; the rule is in that file, not in this list." % block),
            "block_km": args.block,
            "neighbours": args.neighbours,
            "pairs": len(pairs),
            "routed": routed,
            "path_tiles": len(path_tiles),
            "strip_tiles": len(strip),
            "blocks": results[args.block]["blocks_list"],
            "buildings": results[args.block]["buildings"],
            "measured": {str(k): {kk: vv for kk, vv in v.items()
                                  if kk not in ("gaps", "blocks_list")} for k, v in results.items()},
        }, handle, indent=1)
    print("[corridor] wrote %s" % args.out)


if __name__ == "__main__":
    main()
