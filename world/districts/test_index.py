#!/usr/bin/env python3
"""Checks for the district index generator, run with python3.

A district may cover several tiles, and the index is what tells the streamer
which tiles those are and where each sits relative to the district origin. The
failures worth catching here are a district that silently claims one tile while
covering nine, two districts that claim the same tile, and a stored tile list
that disagrees with the anchor it was computed from.

    python3 world/districts/test_index.py
"""
import json, os, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
GENERATOR = os.path.join(HERE, "build_index.py")
TILE = 1024.0
CHECKS = []
FAILURES = []


def check(condition, label):
    CHECKS.append(label)
    if condition:
        print("[index-test] ok   %s" % label)
    else:
        FAILURES.append(label)
        print("[index-test] FAIL %s" % label)


def district(district_id, size_m, lon=29.906281, lat=31.19815, **extra):
    data = {"id": district_id, "builder": "osm",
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
    return {entry["id"]: entry for entry in index["districts"]}


def test_single_tile():
    code, index, out = run({"one.json": district("one", 1000.0)})
    check(code == 0, "a single-tile district builds an index")
    if code != 0:
        print(out)
        return
    entry = by_id(index)["one"]
    check(index["format"] == "the-real-city/districts/3", "the index is format 3")
    check(len(entry["tiles"]) == 1, "a 1000 m district covers one tile")
    check(entry["home_tile"] == entry["tiles"][0], "its home tile is the tile it covers")
    check(entry["sections"][0]["offset_m"] == [0.0, 0.0], "its one section sits at the origin")


def test_multi_tile():
    code, index, out = run({"wide.json": district("wide", TILE * 2.0)})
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
    check(all(offset[0] % TILE == 0.0 and offset[1] % TILE == 0.0 for offset in offsets),
          "every section offset is a whole number of tiles")
    check(len(set(offsets)) == 9, "the nine sections have nine distinct offsets")
    home = entry["home_tile"]
    check([home[0], home[1]] in entry["tiles"], "the home tile is one of the covered tiles")


def test_city_sized():
    code, index, out = run({"city.json": district("city", TILE * 4.0)})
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
    authored = district("authored", 1000.0, priority=10)
    authored["builder"] = "corniche"
    generated = district("generated", 1000.0, priority=0)
    code, index, out = run({"a.json": authored, "b.json": generated})
    check(code == 0, "authored above generated builds")
    if code == 0:
        check("authored" in by_id(index) and "generated" not in by_id(index),
              "the lower-priority district yields every tile and is dropped")
        check("entirely covered" in out, "the generator says the district was entirely outranked")

    authored_low = district("authored_low", 1000.0, priority=0)
    authored_low["builder"] = "corniche"
    generated_high = district("generated_high", 1000.0, priority=10)
    code, index, out = run({"a.json": authored_low, "b.json": generated_high})
    check(code == 0, "generated above authored builds")
    if code == 0:
        check("generated_high" in by_id(index) and "authored_low" not in by_id(index),
              "the real district wins when it outranks the authored one")


def test_partial_yield_keeps_the_rest():
    """A district that loses one tile keeps the others and says so."""
    wide = district("wide", TILE * 3.0, priority=0)
    wide["tiles"] = None
    wide.pop("tiles")
    small = district("small", 1000.0, priority=10)
    # Put the small one on the wide one's home tile.
    code, index, out = run({"wide.json": wide, "small.json": small})
    check(code == 0, "a partial yield builds")
    if code == 0:
        entry = by_id(index).get("wide")
        check(entry is not None, "the yielding district survives")
        if entry:
            check(len(entry["tiles"]) < 9, "it kept only the tiles nobody outranked (%d of 9)" % len(entry["tiles"]))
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


def main():
    test_single_tile()
    test_multi_tile()
    test_city_sized()
    test_priority_decides_overlap()
    test_partial_yield_keeps_the_rest()
    test_overlap_is_refused()
    test_stored_tiles_must_match()
    print("[index-test] %d checks, %d failures" % (len(CHECKS), len(FAILURES)))
    print("[index-test] %s" % ("PASS" if not FAILURES else "FAIL"))
    sys.exit(0 if not FAILURES else 1)


if __name__ == "__main__":
    main()
