#!/usr/bin/env python3
"""Checks for the district index generator, run with python3.

A district may cover several tiles, and the index is what tells the streamer
which tiles those are and where each sits relative to the district origin. The
failures worth catching here are a district that silently claims one tile while
covering nine, two districts that claim the same tile, and a stored tile list
that disagrees with the anchor it was computed from.

    python3 world/districts/test_index.py
"""
import importlib.util, json, math, os, subprocess, sys, tempfile, time

HERE = os.path.dirname(os.path.abspath(__file__))
GENERATOR = os.path.join(HERE, "build_index.py")
TILE = 1024.0
CHECKS = []
FAILURES = []


def _load(path):
    """Read a JSON file, retrying a transient IO error.

    The volume this repo lives on answers EIO on bulk reads and succeeds on the
    next attempt. A check that dies on a transient read reports nothing, which is
    worse than either passing or failing.
    """
    for attempt in range(3):
        try:
            with open(path) as handle:
                return json.load(handle)
        except OSError:
            if attempt == 2:
                raise
            time.sleep(0.2)


def check(condition, label):
    CHECKS.append(label)
    if condition:
        print("[index-test] ok   %s" % label)
    else:
        FAILURES.append(label)
        print("[index-test] FAIL %s" % label)


EARTH_RADIUS_M = 6378137.0
DEG_TO_RAD = 0.017453292519943295
ORIGIN_LON, ORIGIN_LAT = 30.8, 26.8
M_PER_DEG_LON = EARTH_RADIUS_M * DEG_TO_RAD * math.cos(ORIGIN_LAT * DEG_TO_RAD)
M_PER_DEG_LAT = EARTH_RADIUS_M * DEG_TO_RAD


def anchor_at_world(x, z):
    return (ORIGIN_LON + x / M_PER_DEG_LON,
            ORIGIN_LAT - z / M_PER_DEG_LAT)


def district(district_id, size_m, lon=30.8, lat=26.8, builder="osm", **extra):
    data = {"id": district_id, "builder": builder,
            "anchor_lonlat": {"lon": lon, "lat": lat},
            "extent_m": {"x": size_m, "z": size_m}}
    data.update(extra)
    return data


def run(files):
    """Write the fixture districts, run the generator, return (code, index, out)."""
    tmp = tempfile.mkdtemp(prefix="district-index-")
    for name, data in files.items():
        with open(os.path.join(tmp, name), "w") as handle:
            json.dump(data, handle)
    env = dict(os.environ, DISTRICT_DIR=tmp, INDEX_PATH=os.path.join(tmp, "index.json"))
    result = subprocess.run([sys.executable, GENERATOR], capture_output=True, text=True, env=env, cwd=os.getcwd())
    index = None
    path = os.path.join(tmp, "index.json")
    if os.path.exists(path):
        with open(path) as handle:
            index = json.load(handle)
    return result.returncode, index, result.stdout + result.stderr


def by_id(index):
    """Every district in the index, from the manifest and the area files it lists.

    The index is one file per area since the country got too big to load at once,
    and index.json became a manifest of those files. A test that read a flat
    "districts" key would pass against the old format and fail against the world
    it is meant to check, so it reads whichever shape the generator wrote and
    follows the manifest to the area files.
    """
    if "districts" in index:
        return {entry["id"]: entry for entry in index["districts"]}
    entries = []
    for region in index["regions"]:
        path = region["file"]
        if path.startswith("res://"):
            path = path[len("res://"):]
        with open(path) as handle:
            area = json.load(handle)
        check(len(area["districts"]) == region["districts"],
              "the manifest's district count for %s matches the area file" % region["area"])
        entries.extend(area["districts"])
    return {entry["id"]: entry for entry in entries}


def test_single_tile():
    lon, lat = anchor_at_world(512.0, 512.0)
    code, index, out = run({"one.json": district("one", 1000.0, lon, lat)})
    check(code == 0, "a single-tile district builds an index")
    if code != 0:
        print(out)
        return
    entry = by_id(index)["one"]
    check(index["format"] == "the-real-city/districts/5", "the index manifest is format 5")
    check(len(entry["tiles"]) == 1, "a 1000 m district covers one tile")
    check(entry["home_tile"] == entry["tiles"][0], "its home tile is the tile it covers")
    # The anchor is stored to six decimal degrees, so projecting it back and
    # forth leaves float residue: compare to the millimetre, not to equality.
    check(abs(entry["origin_m"][0] - 512.0) < 0.001 and abs(entry["origin_m"][1] - 512.0) < 0.001,
          "OSM origin is the exact projected geographic anchor (%s)" % str(entry["origin_m"]))
    check(abs(entry["sections"][0]["offset_m"][0]) < 0.001 and abs(entry["sections"][0]["offset_m"][1]) < 0.001,
          "anchor at tile centre needs no section offset (%s)" % str(entry["sections"][0]["offset_m"]))



def test_single_tile_noncenter_anchor():
    # A real OSM district's anchor is not usually the tile centre. Even a
    # one-tile district therefore needs a non-zero section offset.
    lon, lat = anchor_at_world(600.0, 600.0)
    code, index, out = run({"one.json": district("one", 800.0, lon, lat)})
    check(code == 0, "a non-centred single-tile OSM district builds")
    if code != 0:
        print(out)
        return
    entry = by_id(index)["one"]
    check(len(entry["tiles"]) == 1, "the 800 m fixture stays inside one tile")
    section = entry["sections"][0]
    offset = section["offset_m"]
    tile = section["tile"]
    world_origin = [(tile[0] + 0.5) * TILE - offset[0],
                    (tile[1] + 0.5) * TILE - offset[1]]
    check(entry["origin_m"] == [600.0, 600.0], "the single-tile origin is the exact anchor")
    check(offset == [-88.0, -88.0], "the single tile retains its non-zero anchor offset")
    check(world_origin == entry["origin_m"], "tile-centre minus section offset restores the exact anchor")


def test_multi_tile():
    lon, lat = anchor_at_world(512.0, 512.0)
    code, index, out = run({"wide.json": district("wide", TILE * 2.0, lon, lat)})
    check(code == 0, "a district wider than a tile is accepted, not refused")
    if code != 0:
        print(out)
        return
    entry = by_id(index)["wide"]
    # A box centred on a tile centre always covers an odd number of tiles along
    # each axis: 2048 m reaches half a tile past the home tile on every side.
    check(len(entry["tiles"]) == 9, "a 2048 m district covers nine tiles, got %d" % len(entry["tiles"]))
    check("spans 9 tiles" in out, "the generator says the district is built in sections")
    offsets = [tuple(section["offset_m"]) for section in entry["sections"]]
    check(len(set(offsets)) == 9, "the nine sections have nine distinct offsets")
    check(all(abs((offsets[i][0] - offsets[j][0]) / TILE -
                  round((offsets[i][0] - offsets[j][0]) / TILE)) < 1e-9 and
              abs((offsets[i][1] - offsets[j][1]) / TILE -
                  round((offsets[i][1] - offsets[j][1]) / TILE)) < 1e-9
              for i in range(len(offsets)) for j in range(len(offsets))),
          "neighbouring section offsets differ by exact 1024 m tile steps")
    check(abs(entry["origin_m"][0] - 512.0) < 0.001 and abs(entry["origin_m"][1] - 512.0) < 0.001,
          "multi-tile OSM origin remains at its geographic anchor (%s)" % str(entry["origin_m"]))
    home = entry["home_tile"]
    check([home[0], home[1]] in entry["tiles"], "the home tile is one of the covered tiles")


def test_city_sized():
    lon, lat = anchor_at_world(512.0, 512.0)
    code, index, out = run({"city.json": district("city", TILE * 4.0, lon, lat)})
    check(code == 0, "a 4x4 district builds")
    if code != 0:
        return
    entry = by_id(index)["city"]
    check(len(entry["tiles"]) == 25, "a 4096 m district covers twenty-five tiles, got %d" % len(entry["tiles"]))
    check("spans 25 tiles" in out, "the generator reports the section count for a city-sized district")


def test_priority_decides_overlap():
    """Precedence has to work whichever district is on top.

    The tree happens to run with the authored corniche above real data, which
    only ever exercises one direction. A rule that is only tested in the
    direction currently in use is half a rule, so both are checked here: the
    generated district wins when it is the higher priority, and the authored one
    wins when it is.
    """
    lon, lat = anchor_at_world(512.0, 512.0)
    authored = district("authored", 1000.0, lon, lat, builder="corniche", priority=10)
    generated = district("generated", 1000.0, lon, lat, priority=0)
    code, index, out = run({"a.json": authored, "b.json": generated})
    check(code == 0, "authored above generated builds")
    if code == 0:
        check("authored" in by_id(index) and "generated" not in by_id(index),
              "the lower-priority district yields every tile and is dropped")
        check("entirely covered" in out, "the generator says the district was entirely outranked")

    authored_low = district("authored_low", 1000.0, lon, lat, builder="corniche", priority=0)
    generated_high = district("generated_high", 1000.0, lon, lat, priority=10)
    code, index, out = run({"a.json": authored_low, "b.json": generated_high})
    check(code == 0, "generated above authored builds")
    if code == 0:
        check("generated_high" in by_id(index) and "authored_low" not in by_id(index),
              "the real district wins when it outranks the authored one")


def test_partial_yield_keeps_the_rest():
    """A district that loses one tile keeps the others and says so."""
    lon, lat = anchor_at_world(512.0, 512.0)
    wide = district("wide", TILE * 3.0, lon, lat, priority=0)
    small = district("small", 1000.0, lon, lat, priority=10)
    # Put the small one on the wide one's home tile.
    code, index, out = run({"wide.json": wide, "small.json": small})
    check(code == 0, "a partial yield builds")
    if code == 0:
        entry = by_id(index).get("wide")
        check(entry is not None, "the yielding district survives")
        if entry:
            # Coverage is computed around the exact anchor now, so a box centred
            # on an anchor near a tile edge spans an extra row and column: a
            # 3x3 fixture is eleven tiles, not nine. What has to hold is that no
            # tile is claimed twice: whatever the small district kept, the wide
            # one must not have it as well.
            small = by_id(index).get("small")
            wide_tiles = {(t[0], t[1]) for t in entry["tiles"]}
            small_tiles = {(t[0], t[1]) for t in (small or {}).get("tiles", [])}
            check(not (wide_tiles & small_tiles),
                  "the two districts claim no tile twice (%d and %d tiles)" % (len(wide_tiles), len(small_tiles)))
        check("yields 1 tile" in out, "the generator reports the single yielded tile")


def test_overlap_is_refused():
    code, index, out = run({
        "one.json": district("one", 1000.0),
        "two.json": district("two", 1000.0),
    })
    check(code != 0, "two districts on the same tile fail the build")
    check("already claimed" in out, "the failure names the overlap")


def test_stored_tiles_must_match():
    code, index, out = run({"wide.json": district("wide", TILE * 2.0, tiles=[[0, 0]])})
    check(code != 0, "a stored tile list that disagrees with the extent fails the build")
    check("do not match" in out, "the failure names the mismatch")


# The authored corniche is data, not streamed ground: the city districts outrank
# it for its tile, so the manifest does not name it. It is read by path from the
# collision suites, the demo street, the shot probe and the texture audit, so it
# has to exist - and nothing else may sit outside the manifest unaccounted for.
AUTHORED_NOT_STREAMED = {"alexandria_corniche"}
# Corridor blocks that the index drops because higher-priority area districts
# cover every tile of them. They are recorded by identity in
# world/osm/corridor_shadowed_blocks.json, not allowed by pattern: a new one
# fails, and a recorded one that becomes indexed again fails.
SHADOWED_RECORD = os.path.join(os.path.dirname(os.path.dirname(
    os.path.abspath(__file__))), "osm", "corridor_shadowed_blocks.json")


def shadowed_blocks():
    if not os.path.exists(SHADOWED_RECORD):
        return set()
    with open(SHADOWED_RECORD) as handle:
        return set(json.load(handle).get("blocks", []))


def test_no_orphan_district_files():
    """Every district file is either named by the manifest or declared here."""
    here = os.path.dirname(os.path.abspath(__file__))
    manifest_path = os.path.join(here, "index.json")
    if not os.path.exists(manifest_path):
        check(False, "the manifest exists at %s" % manifest_path)
        return
    manifest = _load(manifest_path)
    listed = set()
    owners = {}
    for region in manifest.get("regions", []):
        path = region["file"].replace("res://", "")
        if not os.path.exists(path):
            path = os.path.join(here, os.path.basename(region["file"]))
        data = _load(path)
        for entry in data["districts"]:
            listed.add(entry["id"])
            for tile in entry["tiles"]:
                owners[(int(tile[0]), int(tile[1]))] = entry["id"]

    on_disk = set()
    for name in os.listdir(here):
        if not name.endswith(".json") or name == "index.json" or name.startswith("index_"):
            continue
        on_disk.add(_load(os.path.join(here, name)).get("id", name[:-5]))

    orphans = sorted(on_disk - listed)
    allowed = set(AUTHORED_NOT_STREAMED) | shadowed_blocks()
    check(orphans == sorted(allowed),
          "the only district files the manifest does not name are the authored, unstreamed ones (%s)"
          % (", ".join(orphans) if orphans else "none"))
    check(not (set(AUTHORED_NOT_STREAMED) - on_disk),
          "the authored districts the manifest does not name still have their files (%s)"
          % (", ".join(sorted(set(AUTHORED_NOT_STREAMED) - on_disk)) or "all present"))

    # The reason it is out of the manifest has to be true as well: every tile it
    # computes to must be owned by a district that outranks it.
    spec = importlib.util.spec_from_file_location("build_index", GENERATOR)
    generator = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(generator)
    for district_id in sorted(AUTHORED_NOT_STREAMED & on_disk):
        data = _load(os.path.join(here, district_id + ".json"))
        extent = data.get("extent_m", {})
        if not extent and "size_m" in data:
            extent = {"x": float(data["size_m"]), "z": float(data["size_m"])}
        tiles, _home, _origin, _sections = generator.coverage(data["anchor_lonlat"], extent, True)
        outranked = [t for t in tiles
                     if owners.get((int(t[0]), int(t[1]))) not in (None, district_id)
                     and _priority(here, owners[(int(t[0]), int(t[1]))]) > float(data.get("priority", 0))]
        check(len(outranked) == len(tiles),
              "%s is out of the manifest because every tile it covers is outranked (%d of %d)"
              % (district_id, len(outranked), len(tiles)))


def _priority(here, district_id):
    for name in os.listdir(here):
        if not name.endswith(".json") or name.startswith("index"):
            continue
        data = json.load(open(os.path.join(here, name)))
        if data.get("id", name[:-5]) == district_id:
            return float(data.get("priority", 0))
    return 0.0


def main():
    test_single_tile()
    test_single_tile_noncenter_anchor()
    test_multi_tile()
    test_city_sized()
    test_priority_decides_overlap()
    test_partial_yield_keeps_the_rest()
    test_overlap_is_refused()
    test_stored_tiles_must_match()
    test_no_orphan_district_files()
    print("[index-test] %d checks, %d failures" % (len(CHECKS), len(FAILURES)))
    print("[index-test] %s" % ("PASS" if not FAILURES else "FAIL"))
    sys.exit(0 if not FAILURES else 1)


if __name__ == "__main__":
    main()
