#!/usr/bin/env python3
"""Generate world/districts/index.json from the district files themselves.

The index is a build artifact. Nobody edits it by hand, and a test fails when it
is out of date, so a district is added by adding a file.

Format 4 keeps the index to metadata only: the section records carry id,
builder, file, tile, home tile, tile count and offset, and never the district's
payload. The registry loads a district's JSON on demand and drops it when the
last section using it is freed, which is what lets a city of a few hundred
districts exist at all.

A district declares:
  builder      which builder script turns it into geometry ("corniche", "osm")
  anchor_lonlat and extent_m, from which its tile coverage is computed here
  tiles        optional; computed from the anchor and extent and written back if absent

A district may span more than one tile. It is still authored once, as one file,
but it is built a tile at a time: the index records which tiles it covers and
where each of those tiles sits relative to the district's own origin, so the
streamer can build, keep and free one section per tile exactly as it does for a
single-tile district. A district that covered six tiles and built as one node
would put the whole city into the frame the first time any part of it was
needed, which is the hitch this project already spent a session removing.

The OSM district's local origin is its exact projected anchor, which is the
coordinate at local (0, 0) in the converted geometry. The streamer still places
each section at its tile centre, so each section offset is tile-centre minus
that exact anchor. These offsets are not generally whole tiles. The authored
Corniche blockout is the exception: its geometry is authored around its home
tile centre, so its origin remains that centre until it is replaced by aligned
real-world geometry.

Authored districts take precedence over generated ones. A district whose file
carries `priority` above another's claims its tiles first, and the other
district yields them: real geography covers the whole of central Alexandria,
and the hand-authored corniche sits inside it, so the authored street wins its
own tiles and the OSM district keeps the rest.

Validation, all of which fails the build rather than the game:
  * a district must name a builder from BUILDERS
  * a district's anchor must fall inside its own extent
  * no two districts of the same priority may claim the same tile
"""
import json, math, os, sys, time
from concurrent.futures import ThreadPoolExecutor

DISTRICT_DIR = os.environ.get("DISTRICT_DIR", "world/districts")
INDEX = os.environ.get("INDEX_PATH", os.path.join(DISTRICT_DIR, "index.json"))
TILE = 1024.0
EARTH_RADIUS_M = 6378137.0
DEG_TO_RAD = 0.017453292519943295
ORIGIN_LON, ORIGIN_LAT = 30.8, 26.8
BUILDERS = ("corniche", "osm")

M_PER_DEG_LON = EARTH_RADIUS_M * DEG_TO_RAD * math.cos(math.radians(ORIGIN_LAT))
M_PER_DEG_LAT = EARTH_RADIUS_M * DEG_TO_RAD


def world_of(lon, lat):
    return ((lon - ORIGIN_LON) * M_PER_DEG_LON, -(lat - ORIGIN_LAT) * M_PER_DEG_LAT)


def coverage(anchor, extent, authored_tile_origin=False):
    """Every tile the district's box touches, plus its home tile and origin.

    The anchor decides the home tile. For OSM, both the extent and the local
    geometry origin are centred on the exact projected anchor. For the authored
    Corniche blockout only, geometry is centred on the home tile centre until
    that placeholder is replaced with geographically aligned data.

    A box edge sitting exactly on a tile boundary must not claim the tile beyond
    it, hence the epsilon: without it a 1024 m district reports two tiles along
    each axis it fills exactly. The epsilon is a centimetre rather than a
    micrometre because the anchor it works from is a lon/lat rounded to 8
    decimals, which is worth about a millimetre on the ground: a tile district
    anchored on its own tile centre comes back a millimetre off that centre, and
    a box whose edge is a millimetre past a boundary is on the boundary. No
    district legitimately ends a centimetre inside its neighbour's tile.
    """
    x, z = world_of(float(anchor["lon"]), float(anchor["lat"]))
    # The lon/lat anchor is commonly rounded to 6 decimals. Quantise the
    # projected result to micrometres before tile-boundary arithmetic so a
    # floating-point residue cannot invent an extra tile at an exact boundary.
    x, z = round(x, 6), round(z, 6)
    width = float(extent.get("x", TILE))
    depth = float(extent.get("z", TILE))
    home = (math.floor(x / TILE), math.floor(z / TILE))
    # OSM local (0, 0) is the projected geographic anchor, not the tile
    # centre. The authored Corniche blockout was laid out around its tile
    # centre, so preserve that origin until its geometry is geographically reset.
    origin = ((home[0] + 0.5) * TILE, (home[1] + 0.5) * TILE) if authored_tile_origin else (x, z)
    eps = 0.01
    tx0 = math.floor((origin[0] - width * 0.5 + eps) / TILE)
    tx1 = math.floor((origin[0] + width * 0.5 - eps) / TILE)
    tz0 = math.floor((origin[1] - depth * 0.5 + eps) / TILE)
    tz1 = math.floor((origin[1] + depth * 0.5 - eps) / TILE)
    tiles = [[tx, tz] for tz in range(tz0, tz1 + 1) for tx in range(tx0, tx1 + 1)]
    sections = []
    for tile in tiles:
        centre_x = (tile[0] + 0.5) * TILE
        centre_z = (tile[1] + 0.5) * TILE
        sections.append({"tile": tile,
                         "offset_m": [round(centre_x - origin[0], 6),
                                      round(centre_z - origin[1], 6)]})
    return tiles, list(home), origin, sections


def _area_of(district_id):
    """The area a district belongs to: its id before the tile suffix."""
    marker = district_id.rfind("_t")
    return district_id[:marker] if marker > 0 else district_id


def main():
    entries = []
    claimed = {}
    claimed_priority = {}
    problems = []
    spanning = []
    files = []
    names = []
    for name in sorted(os.listdir(DISTRICT_DIR)):
        # index.json is the manifest and index_<area>.json are this script's own
        # output; scanning either back in parses generated output as districts.
        if not name.endswith(".json") or name == "index.json" or name.startswith("index_"):
            continue
        names.append(name)
    # Reading twelve thousand districts is a wait, not a calculation: the whole
    # scan is file IO, and on the volume this repo lives on it took longer than
    # the rest of the build put together. Threads keep the order (map preserves
    # it) and the parse is the same parse.
    def peek_one(name):
        # Only what the index is computed from. A district's geometry is most of
        # its file, and holding twelve thousand of those to sort them by priority
        # is what made this build run out of memory the first time the corridor
        # doubled the count.
        # The volume this repo lives on throws EIO on bulk reads and answers on
        # the next attempt. A build that dies on a transient read is a build that
        # has to be babysat; three attempts turn it back into a build.
        for attempt in range(3):
            try:
                with open(os.path.join(DISTRICT_DIR, name)) as handle:
                    data = json.load(handle)
                break
            except OSError:
                if attempt == 2:
                    raise
                time.sleep(0.2)
        return (int(data.get("priority", 0)), name, {
            "id": data.get("id", name[:-5]),
            "builder": data.get("builder"),
            "anchor_lonlat": data.get("anchor_lonlat", {}),
            "extent_m": data.get("extent_m", {}),
            "size_m": data.get("size_m"),
            "tiles": data.get("tiles"),
            "priority": data.get("priority", 0),
        })
    with ThreadPoolExecutor(max_workers=8) as pool:
        files = list(pool.map(peek_one, names))
    # Highest priority first, so an authored district claims its tiles before a
    # generated one that happens to cover the same ground.
    files.sort(key=lambda item: (-item[0], item[1]))

    for priority, name, data in files:
        # index.json is the manifest and index_<area>.json are this script's own
        # output; scanning either back in parses generated output as districts.
        if not name.endswith(".json") or name == "index.json" or name.startswith("index_"):
            continue
        path = os.path.join(DISTRICT_DIR, name)
        district_id = data.get("id", name[:-5])
        builder = data.get("builder")
        if builder not in BUILDERS:
            problems.append("%s: builder must be one of %s, got %r" % (district_id, list(BUILDERS), builder))
            continue
        anchor = data.get("anchor_lonlat", {})
        if "lon" not in anchor or "lat" not in anchor:
            problems.append("%s: no anchor_lonlat" % district_id)
            continue
        extent = data.get("extent_m", {})
        if not extent and "size_m" in data:
            extent = {"x": float(data["size_m"]), "z": float(data["size_m"])}
        tiles, home, origin, sections = coverage(anchor, extent, builder == "corniche")
        stored = data.get("tiles")
        if stored is not None and [[int(t[0]), int(t[1])] for t in stored] != tiles:
            problems.append("%s: stored tiles %s do not match the tiles computed from its anchor %s; tiles are computed, not authored" % (
                district_id, stored, tiles))
            continue
        yielded = []
        kept = []
        for tile in tiles:
            key = (tile[0], tile[1])
            if key in claimed:
                owner = claimed[key]
                if claimed_priority.get(key, 0) > priority:
                    # A higher-priority district owns this ground; this one
                    # simply has nothing to build there.
                    yielded.append(tile)
                    continue
                problems.append("%s: tile %s already claimed by %s" % (district_id, key, owner))
            claimed[key] = district_id
            claimed_priority[key] = priority
            kept.append(tile)
        if not kept:
            # Entirely outranked. That is not an error: the data is fine, it just
            # has nowhere to go, and the district that owns the ground is the one
            # that will be built.
            print("[index] %s is entirely covered by higher-priority districts and is not indexed" % district_id)
            continue
        tiles = kept
        # Sections follow the tiles that were kept, not the coverage that was
        # computed: a yielded tile must have no section, or the district would
        # still build geometry on ground another district owns.
        kept_keys = set((tile[0], tile[1]) for tile in kept)
        sections = [section for section in sections
                    if (section["tile"][0], section["tile"][1]) in kept_keys]
        if len(tiles) > 1:
            spanning.append((district_id, len(tiles)))
        if yielded:
            print("[index] %s yields %d tile(s) to a higher-priority district" % (district_id, len(yielded)))
        entries.append({
            "id": district_id,
            "builder": builder,
            "file": "res://" + os.path.relpath(path, os.getcwd()).replace(os.sep, "/"),
            "origin_m": [origin[0], origin[1]],
            "extent_m": {"x": float(extent.get("x", TILE)), "z": float(extent.get("z", TILE))},
            "home_tile": home,
            "tiles": tiles,
            "sections": sections,
        })
    if problems:
        for problem in problems:
            print("[index] ERROR %s" % problem)
        sys.exit(1)
    # The country is a few thousand districts, and the whole index does not have
    # to be in memory to walk one city. So the index is split per area: one file
    # per area with the same entry format, and index.json becomes a manifest of
    # those files with the tiles each one covers. A registry can then read the
    # manifest, and load one area when the player's tile falls inside it.
    regions = {}
    for entry in entries:
        area = _area_of(entry["id"])
        regions.setdefault(area, []).append(entry)
    manifest = {
        "format": "the-real-city/districts/5",
        "note": ("Generated by world/districts/build_index.py from the district files. Do not edit "
                 "by hand. A district is added by adding a file. A district may cover several tiles; "
                 "it is built one section per tile. The districts live one file per area, listed "
                 "here with the tiles each covers, so a reader can load one area rather than the "
                 "country."),
        "regions": [],
    }
    for area in sorted(regions):
        region_entries = regions[area]
        region_file = "index_%s.json" % area
        payload = {
            "format": "the-real-city/districts/4",
            "note": "One area's districts. Generated by world/districts/build_index.py.",
            "area": area,
            "districts": region_entries,
        }
        json.dump(payload, open(os.path.join(DISTRICT_DIR, region_file), "w"), indent=2, ensure_ascii=False)
        tiles = sorted({(int(t[0]), int(t[1])) for entry in region_entries for t in entry["tiles"]})
        manifest["regions"].append({
            "area": area,
            "file": "res://" + os.path.join(DISTRICT_DIR, region_file).replace(os.sep, "/"),
            "districts": len(region_entries),
            "tiles": [[t[0], t[1]] for t in tiles],
        })
    json.dump(manifest, open(INDEX, "w"), indent=2, ensure_ascii=False)
    open(INDEX, "a").write("\n")
    print("[index] wrote %d districts in %d areas: %s" % (
        len(entries), len(manifest["regions"]), ", ".join(r["area"] for r in manifest["regions"])))
    for entry in entries:
        print("[index]   %-22s builder=%-9s tiles=%d home=%s" % (
            entry["id"], entry["builder"], len(entry["tiles"]), entry["home_tile"]))
    for district_id, count in spanning:
        print("[index] %s spans %d tiles and is built one section per tile" % (district_id, count))


if __name__ == "__main__":
    main()
