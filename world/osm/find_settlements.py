#!/usr/bin/env python3
"""Find where the country is actually built, from the extract rather than a list.

Egypt is not a list of cities: it is a ribbon along the Nile and across the Delta,
with towns of every size along it. Picking the next hundred by hand would be
picking from memory. This counts building footprints per 1 km tile over the whole
extract, then groups tiles that touch into clusters and reports each cluster's
weighted centre and its building count. A city is the biggest cluster near a
point; a town is a smaller one; the ribbon is the chain of them.

    python3 world/osm/find_settlements.py --pbf egypt-latest.osm.pbf --out settlements.json
"""
import argparse
import json
import math
import osmium
import time

TILE = 1024.0
EARTH_RADIUS_M = 6378137.0
DEG_TO_RAD = 0.017453292519943295
ORIGIN_LON, ORIGIN_LAT = 30.8, 26.8
M_PER_DEG_LON = EARTH_RADIUS_M * DEG_TO_RAD * math.cos(math.radians(ORIGIN_LAT))
M_PER_DEG_LAT = EARTH_RADIUS_M * DEG_TO_RAD


def to_world(lon, lat):
    return ((lon - ORIGIN_LON) * M_PER_DEG_LON, -(lat - ORIGIN_LAT) * M_PER_DEG_LAT)


def to_lonlat(x, z):
    return (ORIGIN_LON + x / M_PER_DEG_LON, ORIGIN_LAT - z / M_PER_DEG_LAT)


class Counter(osmium.SimpleHandler):
    def __init__(self):
        super().__init__()
        self.tiles = {}
        self.buildings = 0

    def way(self, w):
        if "building" not in w.tags:
            return
        try:
            nodes = w.nodes
            if len(nodes) < 3:
                return
            lon = sum(n.lon for n in nodes) / len(nodes)
            lat = sum(n.lat for n in nodes) / len(nodes)
        except osmium.InvalidLocationError:
            return
        x, z = to_world(lon, lat)
        tile = (int(math.floor(x / TILE)), int(math.floor(z / TILE)))
        self.tiles[tile] = self.tiles.get(tile, 0) + 1
        self.buildings += 1


def clusters(tiles, minimum):
    """Group tiles that touch, and report each group's building-weighted centre."""
    remaining = {t for t, n in tiles.items() if n >= minimum}
    groups = []
    while remaining:
        start = remaining.pop()
        stack = [start]
        group = [start]
        while stack:
            tx, tz = stack.pop()
            for dx in (-1, 0, 1):
                for dz in (-1, 0, 1):
                    other = (tx + dx, tz + dz)
                    if other in remaining:
                        remaining.remove(other)
                        stack.append(other)
                        group.append(other)
        weight = sum(tiles[t] for t in group)
        wx = sum((t[0] + 0.5) * TILE * tiles[t] for t in group) / weight
        wz = sum((t[1] + 0.5) * TILE * tiles[t] for t in group) / weight
        groups.append({"tiles": len(group), "buildings": weight, "x": wx, "z": wz})
    groups.sort(key=lambda g: -g["buildings"])
    return groups


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--pbf", required=True)
    parser.add_argument("--out", default="settlements.json")
    parser.add_argument("--min-tile", type=int, default=40,
                        help="buildings in a 1 km tile before it counts as built up")
    parser.add_argument("--min-cluster", type=int, default=2000,
                        help="buildings in a cluster before it counts as a settlement")
    args = parser.parse_args()
    started = time.time()
    counter = Counter()
    counter.apply_file(args.pbf, locations=True)
    print("[settle] %.1f s, %d buildings over %d built-up tiles" % (
        time.time() - started, counter.buildings, len(counter.tiles)))
    groups = clusters(counter.tiles, args.min_tile)
    keep = [g for g in groups if g["buildings"] >= args.min_cluster]
    for group in keep:
        lon, lat = to_lonlat(group["x"], group["z"])
        group["lon"] = round(lon, 6)
        group["lat"] = round(lat, 6)
    json.dump({"min_tile": args.min_tile, "min_cluster": args.min_cluster,
               "total_buildings": counter.buildings, "settlements": keep},
              open(args.out, "w"), indent=1)
    print("[settle] %d clusters, %d of them settlements of %d+ buildings" % (
        len(groups), len(keep), args.min_cluster))
    for group in keep[:15]:
        print("[settle]   %.4f,%.4f  %7d buildings over %3d tiles" % (
            group["lat"], group["lon"], group["buildings"], group["tiles"]))


if __name__ == "__main__":
    main()
