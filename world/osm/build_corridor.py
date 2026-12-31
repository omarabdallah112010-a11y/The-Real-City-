#!/usr/bin/env python3
"""Build the corridor from the extract: split it into 2 km blocks, convert them.

The corridor is 6,085 districts, 228 MB. It is not transferred; it is rebuilt
from the same Geofabrik extract the areas come from, with the block list in
world/osm/corridor.json deciding where it goes. This script is the whole build:
the split in batches (one pass over the PBF holds every block's elements in
memory, and the whole corridor at once is more than the box has) and the
conversion, one district per block.

    python3 world/osm/build_corridor.py --pbf egypt-latest.osm.pbf
    python3 world/districts/build_index.py
    python3 world/districts/test_index.py
    python3 world/osm/test_seam.py

Each split pass prints kept against written and refuses to exit 0 if they
disagree, and each pass prints how many of the blocks it was given carried
content. A block with nothing in it writes no district: 1,284 of the 7,369 are
empty ground.
"""
import argparse
import json
import os
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor

TILE = 1024.0
CELL_TILES = 2          # a corridor block is 2 km on a side


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--pbf", required=True)
    parser.add_argument("--corridor", default="world/osm/corridor.json")
    parser.add_argument("--split-out", default="/workspace/osm-corridor")
    parser.add_argument("--districts", default="world/districts")
    parser.add_argument("--batches", type=int, default=6)
    parser.add_argument("--skip-split", action="store_true",
                        help="convert what is already split")
    parser.add_argument("--limit", type=int, default=0, help="convert only the first N blocks")
    args = parser.parse_args()

    with open(args.corridor) as handle:
        listed = json.load(handle)
    blocks = sorted(tuple(b) for b in listed["blocks"])
    print("[corridor] %d blocks listed in %s" % (len(blocks), args.corridor))

    if not args.skip_split:
        size = (len(blocks) + args.batches - 1) // args.batches
        for index in range(args.batches):
            part = blocks[index * size:(index + 1) * size]
            if not part:
                continue
            path = "/tmp/corridor-batch-%d.json" % (index + 1)
            with open(path, "w") as handle:
                json.dump({"note": "corridor batch %d of %d" % (index + 1, args.batches),
                           "block_km": CELL_TILES, "blocks": [list(b) for b in part]}, handle)
            command = [sys.executable, "world/osm/split_pbf.py", "--pbf", args.pbf,
                       "--corridor", path, "--block", str(CELL_TILES), "--out", args.split_out]
            print("[corridor] batch %d of %d: %d blocks" % (index + 1, args.batches, len(part)))
            result = subprocess.run(command)
            if result.returncode != 0:
                sys.exit("split batch %d failed" % (index + 1))

    files = sorted(f for f in os.listdir(args.split_out)
                   if f.startswith("block_") and not f.endswith(".meta.json"))
    if args.limit:
        files = files[:args.limit]
    print("[corridor] converting %d blocks with content" % len(files))

    os.makedirs(args.districts, exist_ok=True)

    def convert(name):
        source = os.path.join(args.split_out, name)
        with open(source[:-5] + ".meta.json") as handle:
            stamp = json.load(handle)["source_timestamp"]
        block_id = name.replace("block_", "").replace("_20261231.json", "")
        out = os.path.join(args.districts, "corridor_t%s.json" % block_id)
        env = dict(os.environ, SRC=source, OUT=out,
                   DISTRICT_ID="corridor_t%s" % block_id,
                   DISTRICT_NAME="Corridor block %s" % block_id.replace("_", ","),
                   EXTRACT_TS=stamp, QUERY="PBF split, corridor",
                   ORIGIN_MODE="tile", PRIORITY="-1", CELL_TILES=str(CELL_TILES))
        result = subprocess.run([sys.executable, "world/osm/build_district.py"], env=env,
                                stdout=subprocess.DEVNULL, stderr=subprocess.PIPE)
        return name, result.returncode, result.stderr.decode()[-200:]

    started = time.time()
    failed = []
    written = 0
    total_bytes = 0
    with ThreadPoolExecutor(max_workers=6) as pool:
        for name, code, error in pool.map(convert, files):
            if code:
                failed.append((name, error))
            else:
                written += 1
                total_bytes += os.path.getsize(os.path.join(
                    args.districts, "corridor_t%s.json" % name.replace("block_", "").replace("_20261231.json", "")))
    print("[corridor] %d of %d blocks converted, %.1f MB, %.0f s" % (
        written, len(files), total_bytes / 1e6, time.time() - started))
    for name, error in failed[:5]:
        print("[corridor] FAILED %s: %s" % (name, error))
    if failed:
        sys.exit(1)


if __name__ == "__main__":
    main()
