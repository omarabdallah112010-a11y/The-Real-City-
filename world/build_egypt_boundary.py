#!/usr/bin/env python3
"""Build world/data/egypt_outline.json from a public Egypt ADM0 boundary.

Source : geoBoundaries gbOpen EGY ADM0 (simplified), itself derived from
         U.S. Department of State, Office of the Geographer and Global Issues,
         Large Scale International Boundaries (LSIB) v11.4.
Licence: Public Domain (see world/data/egypt_outline.json header).

The script keeps only the two outer rings that make up the country landmass
(mainland + Sinai), drops the small offshore islands and interior lake holes,
and simplifies each ring with Douglas-Peucker in metres.

Run from the repository root:
    python3 world/build_egypt_boundary.py path/to/geoBoundaries-EGY-ADM0_simplified.geojson
"""
import json
import math
import sys

R = 6378137.0  # WGS84 equatorial radius, metres
LAT0 = 26.8    # Egypt's rough centre; the game projects lon/lat to metres around this


def to_xy(lon, lat):
    x = math.radians(lon) * R * math.cos(math.radians(LAT0))
    y = math.radians(lat) * R
    return x, y


def perp_distance(p, a, b):
    ax, ay = a
    bx, by = b
    px, py = p
    dx, dy = bx - ax, by - ay
    if dx == 0.0 and dy == 0.0:
        return math.hypot(px - ax, py - ay)
    t = ((px - ax) * dx + (py - ay) * dy) / (dx * dx + dy * dy)
    t = max(0.0, min(1.0, t))
    cx, cy = ax + t * dx, ay + t * dy
    return math.hypot(px - cx, py - cy)


def douglas_peucker(points, tolerance):
    if len(points) < 3:
        return points
    keep = [False] * len(points)
    keep[0] = keep[-1] = True
    stack = [(0, len(points) - 1)]
    while stack:
        start, end = stack.pop()
        worst = 0.0
        index = -1
        for i in range(start + 1, end):
            d = perp_distance(points[i], points[start], points[end])
            if d > worst:
                worst, index = d, i
        if index != -1 and worst > tolerance:
            keep[index] = True
            stack.append((start, index))
            stack.append((index, end))
    return [p for p, k in zip(points, keep) if k]


def ring_area_km2(ring):
    """Spherical excess area of a closed lon/lat ring, in km^2."""
    if ring[0] != ring[-1]:
        ring = ring + [ring[0]]
    total = 0.0
    for i in range(len(ring) - 1):
        lon1, lat1 = ring[i]
        lon2, lat2 = ring[i + 1]
        total += math.radians(lon2 - lon1) * (
            2 + math.sin(math.radians(lat1)) + math.sin(math.radians(lat2))
        )
    return abs(total * R * R / 2.0) / 1e6


def main():
    src = sys.argv[1]
    out_path = sys.argv[2] if len(sys.argv) > 2 else "world/data/egypt_outline.json"
    tolerance_m = float(sys.argv[3]) if len(sys.argv) > 3 else 1200.0

    geo = json.load(open(src))
    geom = geo["features"][0]["geometry"]
    polygons = geom["coordinates"] if geom["type"] == "MultiPolygon" else [geom["coordinates"]]

    # Keep the two outer rings with the most points: the mainland and Sinai.
    rings = sorted((p[0] for p in polygons), key=len, reverse=True)[:2]
    names = ["mainland", "sinai"]

    out = []
    for name, ring in zip(names, rings):
        # Drop the duplicated closing point before simplifying.
        pts = [tuple(p) for p in ring]
        if pts[0] == pts[-1]:
            pts = pts[:-1]
        xy = [to_xy(lon, lat) for lon, lat in pts]
        keep_mask = douglas_peucker(xy, tolerance_m)
        # Recover the lon/lat points whose projected form survived.
        kept = []
        k = 0
        for i, p in enumerate(xy):
            if k < len(keep_mask) and p == keep_mask[k]:
                kept.append(pts[i])
                k += 1
        if kept[0] != kept[-1]:
            kept.append(kept[0])
        area = ring_area_km2(kept)
        xs = [p[0] for p in kept]
        ys = [p[1] for p in kept]
        print(
            "%-9s in=%5d out=%4d area=%9.0f km2  bbox lon %.3f..%.3f lat %.3f..%.3f"
            % (name, len(pts), len(kept), area, min(xs), max(xs), min(ys), max(ys))
        )
        out.append(
            {
                "name": name,
                "ring": [[round(lon, 5), round(lat, 5)] for lon, lat in kept],
            }
        )

    total = sum(ring_area_km2(p["ring"]) for p in out)
    print("total land area: %.0f km2" % total)

    doc = {
        "format": "the-real-city/egypt-outline/1",
        "description": "Outer coastline and land border of Egypt as closed lon/lat rings, "
        "included in the game world so the playable landmass has Egypt's real shape.",
        "source": {
            "name": "geoBoundaries gbOpen EGY ADM0 (simplified)",
            "url": "https://www.geoboundaries.org/data/snapshots/"
            "64c2d8ecd0fe8481558ab931dbeeb8a5f74353ee79406e3b10576d22fb4e03ed/"
            "gbOpen/EGY/ADM0/geoBoundaries-EGY-ADM0_simplified.geojson",
            "upstream": "U.S. Department of State, Office of the Geographer and Global Issues, "
            "Large Scale International Boundaries (LSIB) v11.4",
            "boundary_year": 2025,
        },
        "licence": "Public Domain (geoBoundaries gbOpen; upstream LSIB is a U.S. Government work)",
        "attribution": "Boundary data: geoBoundaries (gbOpen) / U.S. Department of State LSIB v11.4",
        "projection": {
            "name": "equirectangular centred on latitude %s" % LAT0,
            "earth_radius_m": R,
            "centre_latitude_deg": LAT0,
            "note": "Local metres: x = lon * R * cos(lat0), y = lat * R. "
            "Error versus true geodesic distance is under 1%% across Egypt.",
        },
        "simplification": {
            "method": "Douglas-Peucker in projected metres",
            "tolerance_m": tolerance_m,
            "rings_kept": names,
            "dropped": "offshore islands smaller than the two main rings, and interior lake holes",
        },
        "total_area_km2": round(total),
        "polygons": out,
    }
    with open(out_path, "w") as handle:
        json.dump(doc, handle, indent=1)
        handle.write("\n")
    print("wrote", out_path)


if __name__ == "__main__":
    main()
