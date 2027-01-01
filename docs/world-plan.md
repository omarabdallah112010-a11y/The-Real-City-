# The Real City — world partition and streaming plan

Status: first implementation landed, measured on Godot 4.3 (headless + GL Compatibility).
Everything in "What exists now" was run and its output is quoted in
`docs/world-test-output.txt`. Everything in "Not built yet" is not built.

---

## 1. The honest headline

All of Egypt at street detail does not fit on a phone, and no amount of
cleverness in the streaming layer changes that. The country is roughly
1,212 km × 1,077 km. At the 1 km tile size this system uses that is about
1.3 million tiles; even at 2 triangles each that is 2.6 million triangles for
the ground alone, before a single building.

What actually ships is three layers:

| Layer | Coverage | Detail | Cost |
|---|---|---|---|
| Far-land plate | all of Egypt | 8 km cells, one flat coloured quad per cell | 15,690 cells / 31,380 tris, one draw call, always resident |
| Streaming bubble | 5 × 5 km around the player (25 tiles) | coarse-to-detailed, rebuilt as the player moves | 11,578 tris and 178 building instances at Cairo today |
| Hand-authored detail | one district, later | real art, collision, interiors | not built yet |

The far-land plate is what makes the world *read* as Egypt from any altitude.
The bubble is what the player can actually walk on. The gap between them is the
whole engineering problem, and it is solved by adding layers, not by making the
bubble bigger.

---

## 2. Coordinate system

* One world unit = one metre. `+X` east, `-Z` north, `+Y` up.
* Local equirectangular projection centred on 30.8°E, 26.8°N
  (`scripts/world/geo_project.gd`). Error against true geodesic distance stays
  under 1% across Egypt, which is invisible at this scale; it is documented so
  nobody later mistakes it for a real projection.
* Egypt's landmass as data: `world/data/egypt_outline.json`, 2 rings
  (mainland + Sinai, exactly as the source splits them at the Suez Canal),
  465 points, bounding box 1,212 km × 1,077 km, area 1,004,026 km² against the
  real ~1,001,450 km² (0.26% over, from Douglas-Peucker at 1.2 km tolerance).
* The outline is the authority for three things: which tiles may exist, the
  visible border wall, and the far-land plate. Nothing anywhere treats the
  country as a rectangle.

## 3. Partition model

```
country  (world/data/egypt_outline.json)
  └── region    9 of them, world/regions/*.json — biome, colour, terrain
      │         amplitude, building density, priority order
      └── tile  1,024 m square, integer grid coords, generated on demand
          └── sub-tile  128 m — NOT BUILT YET, this is the next real step
```

**Region** is authored data, not a scene: a JSON file with a lon/lat rectangle,
an anchor city, a biome, a ground colour, a terrain amplitude and a building
density. `world/regions/index.json` lists them in priority order; the first
rectangle containing a point wins, and anything outside every rectangle falls
back to the nearest anchor. Adding a region is adding a file — no code change,
no scene change, no merge conflict with another designer.

Region rectangles are the current weak point: the overview screenshot shows
their hard edges as colour blocks. Real governorate polygons are a later data
swap that changes nothing else.

**Tile** is generated, never authored. `scripts/world/world_chunk.gd` builds one
from `(coords, world_seed)` alone: a deterministic hash seeds a `RandomNumberGenerator`,
terrain comes from a value-noise fbm in *world* space (so neighbouring tiles
join without a seam), and buildings are placed on a 4 × 4 grid with the road
cross kept clear. Nothing is saved. A tile can be thrown away and rebuilt
identically, which is what makes free-and-reload safe.

## 4. What is generated vs authored

Generated today:

* terrain heightfield (24 × 24 cells per tile = 42.7 m cells),
* the road cross (14 m half-width, per tile, so roads line up across tiles),
* building footprints and heights (38–88 m footprint, 12–74 m tall, scaled by
  the region's `building_density`),
* every far-land cell.

Authored today: the boundary polygon, the region JSON files.

Authored later, and this is the point of the whole split: the district the
player actually lives in. Procedural blocks are a backdrop that is cheap enough
to exist everywhere; the places the player is meant to remember get hand-built
geometry that replaces a tile's generated content, tile by tile, with a flag in
the tile record. No code change, because the generator is already per-tile.

## 5. Streaming rules

`scripts/world/world_streamer.gd`:

1. A tile is a candidate only if any of nine sample points inside it is in
   Egypt (`_tile_touches_land`). Open water loads nothing: at 31.0/32.5 the
   streamer loaded 0 tiles and skipped 25 candidates. At Alexandria it loaded
   22 of 25 — the three northern tiles are sea.
2. Tiles within `load_radius_tiles` (default 2, Chebyshev) are wanted.
3. A loaded tile is only freed past `load_radius_tiles + hysteresis_tiles`
   (default +1), so crossing one tile seam loads the new column and frees
   nothing. Measured: +1,024 m → 25 → 30 tiles loaded, 0 freed.
4. Builds are budgeted: `max_chunk_builds_per_frame` (default 4). A whole new
   bubble therefore costs about 7 frames, not one stall.
5. LOD changes are also budgeted and are not counted as loads or unloads, so
   the counters stay meaningful.

Measured cost of a chunk build at Cairo density: **1.70 ms average**, worst
frame 21 ms in headless (that frame includes four builds and the dummy
renderer). On a phone this is the number to watch; 1.7 ms is the CPU side of
one tile and it is dominated by terrain mesh generation.

## 6. LOD ladder

Three tiers, chosen by distance from the player, with widened thresholds while
a tile already sits at a tier (so it does not flip back and forth):

| Tier | Distance (default) | Content | Triangles at Cairo |
|---|---|---|---|
| DETAIL | ≤ 1.7 km | heightfield terrain, road cross, buildings via MultiMesh | 1,368 per tile |
| COARSE | ≤ 2.1 km | flat quad + up to 10 flat building slabs, no roads | 122 per tile |
| STANDIN | beyond | one flat quad | 2 per tile |

`coarse_radius_m` must stay below the farthest tile in the bubble
(3.54 km at radius 2) or no stand-in tiles ever appear — that bug existed for
one test run and is why the tier is now 2.1 km.

Buildings are drawn through two `MultiMeshInstance3D` per detailed tile: a full
box mesh and a flat 7 m slab, and the visible one is switched by distance
(950 m, with a 0.85 coming-back threshold). A detailed tile is 1 draw call for
terrain, 2 for roads and 2 for buildings, no matter how many buildings it holds.
At Cairo: 178 building instances across 25 tiles, 3 tiles on the near mesh,
22 on the far mesh.

## 7. What an Android phone can hold

Numbers from the current build, plus the arithmetic that matters:

* 25 tiles at Cairo density = **11,578 triangles, 178 building instances,
  roughly 100 draw calls**. That is comfortable for a mid-range phone at 60 fps
  in GL Compatibility.
* Raising `load_radius_tiles` to 4 gives 81 tiles and roughly 350 draw calls,
  which is where mid-range Android starts to struggle. Radius 2 is the default
  for a reason.
* A whole new bubble at 4 builds/frame costs ~43 ms of CPU spread over 7 frames.
  That is acceptable while walking; it is not acceptable while sprinting across
  a seam every second, which is what the hysteresis is protecting.
* Memory is not the problem at these numbers; draw calls and per-tile mesh
  generation are.
* **Not measured on a phone.** No APK was exported and no Android device was
  run. Everything above is desktop CPU cost in headless and GL Compatibility.
  Treat the phone numbers as a budget, not a result.

## 8. The realistic first milestone

**One walkable district, 2 × 2 km, on a phone, at a stable 30 fps, with the
streamer running around it.**

Concretely: a 2 × 2 km area around central Cairo where tiles are authored
instead of generated — real streets, real footprints, collision, a handful of
recognisable buildings — surrounded by the existing procedural bubble and the
far-land plate. Everything else in Egypt stays at the stand-in tiers.

Why this and not more: a district is the first thing that is a *game*. The
streaming layer is already good enough to carry it; what is missing is art,
collision, and the sub-tile system that gives a 128 m walkable ground inside a
1 km tile. Those three are the milestone, and none of them is a world-scale
problem.

Exit criteria for the milestone, all measurable:

1. A 2 × 2 km authored district loads and unloads with the streamer, no seams.
2. Collision works: the player can walk the streets and cannot walk through
   buildings.
3. 30 fps minimum on the target phone with the bubble at radius 2.
4. Streaming never stalls a frame by more than 16 ms.

## 9. Roadmap after that

| Stage | Work | Exit criterion |
|---|---|---|
| A | Sub-tiles: 128 m walkable tiles inside a 1 km tile, generated only for the tile the player stands in | walking 1 km does not visibly pop |
| B | Collision: generated box colliders per building, terrain collision for the detail tier only | player cannot fall through the world |
| C | Authored district: replace generated content tile by tile from a data file | a 2 × 2 km district looks like Cairo |
| D | Region polygons instead of rectangles | overview screenshot has no rectangular colour blocks |
| E | Blending: distance fade between tiers so bubble edges stop being visible squares | no hard square visible at 4 km altitude |
| F | Traffic / NPCs / interiors | one system at a time, each with its own budget |

## 10. Not built yet — the honest list

* **Collision is partial.** Authored district buildings carry it: the facade
  prototypes (five collision tests), every OSM footprint in a streamed section
  (`scripts/district/osm_collision_test.gd`), and the corniche's 346 buildings
  (`scripts/district/corniche_collision_test.gd`), which had none until
  2026-12-31 even though the corniche was the only district a player could walk
  into. What has none: street props (lamps, planters, benches, bins), the
  corniche's three landmarks (mosque, fort, library), procedural tiles, and the
  player in `scenes/main.tscn`, who still walks on the old 180 × 180 m box.
  Prop and landmark collision are known gaps: props are placed by the design, so
  their collision will be regenerated from wherever they land, and the landmarks
  are three composite structures whose collision is better decided with the
  design than guessed at now.
* **No sub-tile detail.** 42.7 m terrain cells are fine from a car, useless on
  foot. Stage A above.
* **Region shapes are rectangles.** Visible in the overview screenshot.
* **No seam blending.** The bubble edge is a visible square from altitude.
* **The far-land plate is flat at y = 0** and does not follow terrain; it is a
  backdrop, not ground.
* **Water is one big plane at y = -60.** No coastline mesh, no depth, no waves.
* **Buildings are boxes** with no windows, no interiors, no collision.
* **Nothing is saved.** Every tile is regenerated from its seed on load, which
  is intentional, but it also means nothing can be edited at runtime yet.
* **`scripts/main.gd` used to not compile at all.** At commit `490045a`,
  line 55 (`var building_count := 2 + abs(block_x + block_z) % 2`) failed with
  `Parse Error: Cannot infer the type of "building_count" variable`, because
  `abs()` returns Variant. That file was left untouched here, as instructed, and
  was fixed separately in `c54693c` by the agent working on the main scene. A
  clean `godot --headless --path . --import` on the current tree reports no
  errors.

## 11. How to run and measure

```bash
# headless behaviour test (exit 0 = all checks pass)
godot --headless --path . res://scenes/world_test.tscn

# rendered screenshots into /downloads (needs a GL context)
xvfb-run -a -s "-screen 0 1280x720x24" godot --path . \
    --rendering-driver opengl3 res://scenes/world_shot.tscn

# streaming seams: frame-time distribution across tile boundaries
OSM_WALK=1 godot --headless --path . res://scenes/stream_walk.tscn

# what a spawn costs: time to a complete view and the worst frame on the way
SPAWN_TILE=23,-445 godot --headless --path . res://scenes/spawn_probe.tscn

# where one chunk's build time goes, part by part
CHUNK_TILE=23,-445 godot --headless --path . res://scenes/chunk_probe.tscn

# does a section built in slices match the same section built whole (exit 0 = yes)
godot --headless --path . res://scenes/section_step_check.tscn

# how many footprints one slice covers, per tile: the size of a section's first slice
LOSS_TILES="-81_-481,30_-248,-263_-467" godot --headless --path . \
    res://scenes/section_loss_probe.tscn

# districts: index and registry, then sections, then collision
python3 world/districts/test_index.py
godot --headless --path . -s res://scripts/district/registry_test.gd
xvfb-run -a -s "-screen 0 640x360x24" godot --path . --rendering-driver opengl3 \
    --resolution 320x180 res://scenes/section_stream_test.tscn
xvfb-run -a -s "-screen 0 640x360x24" godot --path . --rendering-driver opengl3 \
    --resolution 320x180 res://scenes/osm_collision_test.tscn
xvfb-run -a -s "-screen 0 640x360x24" godot --path . --rendering-driver opengl3 \
    --resolution 320x180 res://scenes/corniche_collision_test.tscn
```

A fresh clone cannot run any of these until Godot has imported the assets: the
renderer tests load textures, and without an import cache they fail with
`Nonexistent function 'new'` in `world_root.gd` and then hang. Import first, once
per clone:

```
godot --headless --path . --import
```

Geometry and physics tests run with a renderer, not `--headless`. The dummy
renderer prints `ERROR: Parameter "m" is null` from `mesh_get_surface_count`
once per mesh instance that outlives its mesh, which for the section test is
about 135 lines around 21 passing checks. It is engine noise rather than a
GDScript error, but a test that prints a hundred lines of noise is a test people
stop reading, and the GL run prints none.

The headless run prints the boundary summary, thirteen land/sea samples, the
loaded tile list with per-tile LOD and triangle counts, and the streaming
counters after each move. In headless the dummy renderer also prints
`ERROR: Parameter "m" is null` from `mesh_get_surface_count` whenever a chunk
mesh is freed; it does not appear with a real renderer (checked in the GL run,
0 occurrences) and it is engine noise, not a GDScript error.

## 11a. The real district, and what it cost

`alexandria_central` is now the real OpenStreetMap extract at its full 6 km:
5,983 buildings and 6,584 road ways over 48 sections, converted on 2026-12-31
from `world/osm/alexandria_central_6km_2026-12-31.json`. The authored corniche
claims its own tile ahead of it, so the OSM district yields that tile and builds
the other 48.

Measured on the built tree:

| Thing | Cost |
|---|---|
| Registry load, once at startup (4.2 MB JSON, surface sets, bucketing) | ~320 ms |
| One section, after warm-up | 20-30 ms |
| Nine sections around the player | 176 ms total, worst 32 ms |
| The whole district as one node, for comparison | 313 ms, 155,763 triangles, 103 draw calls |
| Densest section | 488 buildings, 11,558 triangles, 834 collision shapes |

A second real district, `alexandria_sidigaber`, covers Sidi Gaber and Cleopatra
about 8 km east: 1,016 buildings and 426 road ways over three tiles, converted
from `world/osm/alexandria_sidigaber_2026-12-31.json` (extract timestamp
2026-12-31T15:46:36Z). It exists to prove the pipeline takes more than one
district, and it is where a player would walk to reach the Sidi Gaber station.

Precedence between districts is a `priority` field, highest first, and it works
in both directions: whichever district ranks higher claims the tile and the
other yields it, whether the winner is authored or generated. The authored
corniche currently outranks the real extract deliberately and temporarily,
because it is the only street anyone can look at while the design is pending.
When the design lands the real city wins and the corniche either moves to where
it belongs or retires. The district file says so in its own `priority_note`, so
the setting is not mistaken for a considered design decision.

The three costs that had to move off the entry frame to get there: the five
surface sets were being loaded per build (~165 ms each time), the footprints
were being re-scanned per section (247 ms for an empty corner section), and the
first section paid for bucketing the whole district (another ~60 ms). All three
now happen once, during registry load.

## 12. Data and licences

* Egypt outline: geoBoundaries `gbOpen` EGY ADM0 (simplified), upstream U.S.
  Department of State LSIB v11.4, **public domain**. URL, retrieval format,
  simplification tolerance and point counts are recorded inside
  `world/data/egypt_outline.json` and in `world/README.md`.
* Rebuild it with `python3 world/build_egypt_boundary.py <source.geojson>
  world/data/egypt_outline.json 1200`.
* Everything else in this folder and in `scripts/world/` is original code for
  this project.

## 13. Traps this project has already paid for

Written down because each of these cost a session or nearly did, and none of
them is visible from reading the code that survived.

**A test can pass without testing anything.** Two ways, both hit on 2026-12-31
in the section test. The first version ran as a `-s` script and added its nodes
to the script's root before the tree was live, so every global transform was
identity, the player never moved, and the neighbour check passed by never
looking at anything. The second version awaited `process_frame` inside `_ready`;
the run ended after the first step and still printed PASS for the part it had
reached. Both were caught by asking what the test had actually done, not by
reading PASS. Run scene tests as scenes, drive simulation by hand or await
`physics_frame`, and make a half-run impossible rather than unlikely.

**A single sample is not a measurement.** The district probe read the draw-call
monitor once, one frame after each change, so it reported the previous frame's
number: 134 and 137 draw calls for "everything casting" against 139 for a
reduced policy, which is impossible. Discard frames after a change, take a
median of a fixed count, and print the count. For frame times assert the
distribution (p99 inside budget, nothing past the stutter line) and print the
worst frame beside it: a shared machine produces single 19-22 ms outliers with
p99 at 7.3 ms, and a hard check on the worst frame fails on noise until someone
loosens it into meaninglessness.

**World coordinates lose precision; districts are built in local metres.** About
490 km from the projection origin, float32 has centimetres of resolution, and
Godot's `triangulate_polygon` silently rejects valid footprints: 99 of 194
buildings vanished without an error. A district is written in its own local
frame and placed by its chunk.

**Anisotropic filtering on huge surfaces stalls the rasteriser.** A 1.5 km
ground plate at a 60x uv scale with anisotropic filtering never produced a
frame; the same plate with trilinear mipmapping rendered immediately. Ground,
road and wall materials set `anisotropic = false`. The comment in
`osm_district.gd` said so before two rounds were lost ignoring it: read the
comments as evidence.

**A box round an L-shaped footprint walls the notch; a hull fills it.** Use
`Geometry2D.decompose_polygon_in_convex` and build one convex shape per piece,
with the hull as a fallback when a footprint decomposes into too many pieces.
The notch in `osm_collision_test.gd` is the check that decides it.

**A district that covers several tiles must not be built once per tile.** Only
the home tile may build a district as a whole; every other covered tile must
resolve to a section. If every covered tile were a home tile the whole district
would be built once per tile and the draw calls would multiply silently.

**A road assigned to the section its midpoint fell in leaves a dead end.** A
kilometre-long way belongs to one section, so its neighbours get a road that
stops at their edge. Clip each segment to the section instead.

**`git fetch` can fail on a corrupt loose object** (`did not send all necessary
objects`). Delete the `.git/objects/xx/...` file it names and fetch again with
`--no-tags --force origin '+refs/heads/main:refs/remotes/origin/main'`. Pushing
from this environment does not work at all; delivery is `git format-patch
--binary` cut against the current upstream head, with the coordination entry
kept out of the patch and sent as text.

## Rebuilding the world from the map

The districts are generated, not authored, so the procedure has to be written
down rather than remembered. It runs from the extract to the index in four
steps, and every step is a script in `world/osm` or `world/districts`.

1. **Fetch the extract.** One PBF covers the whole country:

   ```
   curl -O https://download.geofabrik.de/africa/egypt-latest.osm.pbf
   ```

   Record its bytes, timestamp and SHA256 in `world/osm/areas.json` under
   `source`. That file is the identity of the map the world was built from; the
   districts carry the run's endpoint and timestamp, and only the manifest says
   which file was read.

2. **Split it into 1 km tiles, one directory per area.** Splitting costs a full
   pass over the PBF, so pass every area at once rather than once per city:

   ```
   python3 world/osm/split_pbf.py --pbf egypt-latest.osm.pbf \
       --out /workspace/osm-cities --cities cities.json --radius-km 6
   ```

   `cities.json` is a list of `{"name", "lat", "lon"}`. Tiles land in
   `<out>/<name>/tile_<tx>_<tz>_<date>.json` with a `.meta.json` sidecar each.
   `world/osm/areas/` holds the areas that live in the repo's own scratch space;
   the split output is a build artefact and is gitignored either way.

   An area owns every tile its circle overlaps, worked out once as a grid. A way
   belongs to an area when its polyline touches one of those tiles, and it is
   written only into them, so a fifty-kilometre road that crosses a city cannot
   carry the country with it: the pieces outside the owned set are dropped and
   counted, and the check refuses to exit 0 if a written tile still lies outside
   its circle.

   Contact with the owned tiles, not with the circle, is the rule because of what
   the circle test did at the edge. A road arriving along a tile the area owns -
   one that overlaps the circle at a corner while its middle sits outside it -
   failed a centroid or segment-distance test, so the road came in from the
   corridor and stopped dead at the area's tile edge. Measured on 2026-12-31:
   the circle test joined 1 of the 1,502 corridor roads that ended there; contact
   with the owned tiles keeps the road, and the seam check counts what still does
   not join.

   The pass also refuses to exit 0 if it drops a piece in a tile that lies inside
   the circle. An owned set smaller than the circle's own tiles cuts roads in the
   middle of an area, and the seam check only looks at edges, so nothing else
   would ever see it.

   Towns are split the same way at a smaller radius, and in batches: one pass
   holds every area's tiles in memory before it writes, and the whole country at
   once is more than the box has.

   ```
   python3 world/osm/split_pbf.py --pbf egypt-latest.osm.pbf \
       --out /workspace/osm-towns --cities towns-b1.json --radius-km 3 \
       --manifest world/osm/areas.json
   ```

   `world/osm/towns.json` is the 73-town list: every built-up 1 km tile at least
   12 km from a city centre, deduplicated to one town per 7 km. A town is named
   after the nearest OpenStreetMap place node within 4 km when there is one; 31
   of the 73 have no place node near them and keep their `townNNN` id.

3. **Convert each tile to a district.** One call per tile, all of it env:

   ```
   SRC=<tile>.json OUT=world/districts/<area>_t<tx>_<tz>.json \
   DISTRICT_ID=<area>_t<tx>_<tz> DISTRICT_NAME="<area> tile <tx>,<tz>" \
   EXTRACT_TS=<sidecar source_timestamp> QUERY="PBF split, <area>" \
   ORIGIN_MODE=tile PRIORITY=20 python3 world/osm/build_district.py
   ```

   `ORIGIN_MODE=tile` anchors the district on its tile centre, which is what
   makes coverage exactly one tile. A hand-made district keeps the default
   `content` anchor. `EXCLUDE_TILES="tx,tz;tx,tz"` drops what a higher-priority
   district owns, for a hand-run district that overlaps a city.

4. **Join the areas with strips along the roads between them.** The corridor has
   no centre to split around, so its extent comes from the map.
   `world/osm/find_corridor.py` routes the shortest major-road path between each
   pair of neighbouring areas - each area's three nearest, unioned, 200 pairs over
   107 areas - and owns the tiles that path passes through, dilated by one tile.
   A route starts on a major road on or beside the area's own ground, and two
   areas have no such road at all (al_lewa_sobeih, bedouin_village), so their 8
   pairs are reported unjoined rather than padded towards.

   The corridor's own districts are 2 km blocks: almost nothing out there is a
   building, and a 1 km tile buys detail nobody sees. Against the 6,000 tiles the
   areas own, the strips are 24,284 tiles at 1 km and 7,369 blocks at 2 km, of
   which 6,085 carry content. The districts are built with priority -1 so every
   authored district keeps its ground and the corridor yields where they meet.

   ```
   python3 world/osm/find_corridor.py --pbf egypt-latest.osm.pbf \
       --manifest world/osm/areas.json --out world/osm/corridor.json --block 2
   python3 world/osm/build_corridor.py --pbf egypt-latest.osm.pbf
   ```

   `corridor.json` is committed: it is 7,369 block coordinates, small enough to
   read, and it is the thing the run is checked against. **It is deliberately
   pinned to the area tile set it was computed against, and should not be
   regenerated to match a later area rebuild.** Regenerating renumbers the corridor
   blocks, which invalidates both the corridor-area gap record and the shadowed
   block record below, and it would only be chasing an area edge that already
   yields correctly: areas are priority 20 and the corridor is -1, so where both
   claim a tile the area wins by design. After the 2026-12-31 rebuild the areas
   own 724 more tiles, and 104 corridor blocks are now entirely covered by area
   districts; the index drops a wholly shadowed district, and those 104 are
   recorded by identity in `world/osm/corridor_shadowed_blocks.json` so a new one
   fails rather than hiding in a count. `build_corridor.py`
   splits the extract in batches and converts each block, and every split pass
   prints kept against written.

5. **Rebuild the index and check it.**

   ```
   python3 world/districts/build_index.py      # writes world/districts/index.json
   python3 world/districts/test_index.py       # 49 checks
   python3 world/osm/test_seam.py              # every road crossing a tile edge
   ```

   `test_seam.py` reads `world/osm/areas.json` for the boundaries it expects, so
   a tile that failed to convert fails the check instead of quietly leaving the
   count. Update the manifest's `areas` entry when an area is added.

   It also walks every boundary between two districts, corridor to corridor,
   corridor to area and area to area, so the ground that joins one city to the
   next is checked and not only the seams inside an area.

   Two limits worth knowing before trusting a green run:

   * **A road that ends more than a metre from a boundary is invisible.** The
     check only looks at endpoints within a metre of an edge, so a road that
     stops 20 m short of a seam is not in the boundary set at all and nothing
     reports it. Proved by moving a city endpoint 20 m: the check stayed green.
     Catching that needs a different check - every road endpoint inside a tile
     must be a junction or a genuine dead end in OSM - which is a large
     false-positive surface, because OSM is full of real dead ends and driveways,
     so it is not attempted here.
   * **Corridor-area endpoints with no road on the area side are recorded, not
     fixed.** Before the tile-contact rebuild an area kept a way only when its
     centroid was inside the 6 km circle while the corridor kept any way touching
     its cells, so a road just outside a circle arrived from the corridor and
     stopped at the area's tile edge: 1,502 of them on 2026-12-31. The rebuild
     closed 1,495 of those and 7 remain, listed by identity in
     `world/osm/corridor_area_gaps.json`. A new one fails the check by name, and so
     does a recorded one that moves. The 7 that remain are real dead ends on one
     side of the seam, not roads cut at an edge.

   * **A generated way arriving at a hand-made district's edge is recorded by
     name.** `alexandria_sidigaber` is authored and its roads come from its own
     builder, so a generated way reaching its boundary has nothing to pair with
     there. Four endpoints, listed in `ACCEPTED_HANDMADE_SEAMS` with that reason.
     They close if the hand-made districts are ever regenerated with the same
     contact rule.

   * **One corner sliver is recorded by name at 0.87 m.** `fifteenth_of_may`
     way/712268305 crosses a three-tile corner diagonally: it enters the middle
     tile from the west at 54272.000,-336896.31 and leaves into the tile above at
     54272.870,-336896.00, so the piece inside the middle tile is 0.87 m and was
     clipped away. The western continuation is dropped as outside the area, and the
     corridor's clip of the same way covers a different stretch 65 m north. It is
     in `ACCEPTED_CORNER_SLIVERS` with the distance. **Follow-up, not done:** stop
     the splitter emitting a corner piece shorter than the match tolerance, which
     removes the sliver instead of excusing it. That needs an area rebuild and a
     measurement of how many corners it affects, so it is its own change.

The Godot side is `scripts/district/registry_test.gd` (the index and the
declarations reconcile), `scripts/district/osm_collision_test.gd` (every section
against the collision ceiling) and `scripts/world/section_stream_test.gd` (the
ground texture continues across a seam). Run them with a renderer:

```
xvfb-run -a -s "-screen 0 640x360x24" godot --path . --rendering-driver opengl3 \
    --resolution 320x180 res://scenes/osm_collision_test.tscn
```

To regenerate one area and see what changed, run steps 2 to 4 for that area
alone and diff `world/districts/<area>_t*.json` against the committed files. If
the manifest's SHA256 does not match the extract you are holding, the diff is
telling you the map moved, not the converter.

## Silent fallbacks, and the check that could not fail

Four faults in one evening had the same shape: something asked for a value, did
not get it, and carried on looking plausible.

- The splitter kept a way only when its centroid was inside a city's circle, so
  a road crossing mostly from outside was dropped whole - and the pass still
  exited 0.
- A world-clock test compared 6:00 with 18:00, mirror images about noon, so the
  check could never pass and never said so.
- Land rings were written in world metres instead of the district's local
  metres. The section clip discarded every one of them, the layer drew nothing,
  and one frame paid 1,041 ms for the privilege. The district still validated.
- `Content.surface_material` loads albedo, normal and roughness with
  `load(path)` and checks none of the three. A failed load leaves a material
  with a bare tint, which reads as a pale design choice rather than a bug.

The rule for this path, from now on: every load, every lookup and every map
access either succeeds loudly or fails loudly. `osm_district._commit` now
refuses a mesh whose material is missing, names the key and the district, and
does not draw it - the alternative is the engine's default white, which is
plausible enough to survive a review. `surface_material` still needs the same
treatment for a null albedo texture.

### The inspector that reported zero

A dev shot (`scenes/corridor_shot.tscn`) walks the scene tree and prints every
mesh near the camera. Three variants - `MeshInstance3D` by node position, plus
`MultiMeshInstance3D`, plus transformed mesh bounds walking from the scene root
- all reported "0 meshes within 1200 m" at cameras whose frames are visibly full
of geometry. The reading was believed for two runs and produced one wrong
conclusion (that a frame's white boxes were not district meshes at all).

The fix that exposed it was not another variant, it was a control: run the same
inspector against a frame whose contents are not in question, and print the
total number of mesh nodes in the tree beside the near count. The control frame
returned 0 mesh nodes in the whole tree, so the walk is broken and every earlier
zero was meaningless.

A check that can report zero without saying what it looked at is not a check.
Print the total beside the count, print the camera's own position, and make a
zero total print `BROKEN` rather than a number.

**Solved.** The walk found no meshes because it threw on the first one it met:
`MeshInstance3D.get_surface_material()` does not exist in Godot 4, and the call
aborted `_walk` at the Sea before it reached a single chunk. Godot logged one
`SCRIPT ERROR` line and the walk returned an empty list, which read as "no meshes
near the camera" for three variants and two runs. The material now comes from
`material_override` and falls back to `mesh.surface_get_material(0)`. The
inspector also prints the root path, its child count and `current_scene` before
any count, and counts the procedural building proxies it drew with the distance
to the nearest one.

### Where the proxy question stands

A Delta frame at 31.06E 30.89N showed untextured white boxes about 260 m from the
camera, in a place where every district within 1.2 km has zero buildings in its
own JSON. With the inspector fixed, the same camera now reports 63 mesh nodes in
the tree, 15 within 1200 m, and **4 procedural building proxies drawn with the
nearest at 1775 m** - the nearest mesh of any kind is the district Ground of
chunk (25,-445) at 307 m. The frame at that camera is flat textured ground with no
boxes in it, and the 4 proxies it does draw are all beyond the near radius, which
is where a placeholder box is allowed to be.

The rule, implemented in `world_chunk.set_proxy_visible`: a procedural building
box is never drawn inside `PROXY_NEAR_RADIUS_M` (400 m) whatever is loaded, and
never drawn at all for a tile whose district section is streamed. The near radius
owns the still-building case because it does not consult load state, so it cannot
fall through to whichever check happens to run first. `scenes/chunk_probe.tscn`
proves it both ways on a real chunk: hidden at 200 m, shown at 800 m, hidden when
the district is streamed, with 9 buildings in the tile.

Next step for the inspector, so nobody re-derives it: the first line to print is
not a count. Print the path of the root the walk started from, that root's child
count, and `get_tree().current_scene`. A walk that reports zero mesh nodes in a
tree that is rendering 25 chunks is almost certainly walking a different tree -
started before the world root was added, or from a root that does not hold it -
and one line of root identity says which. Until then, treat any count it prints
as unverified.

## 12. The spawn freeze, and what it was

Spawning in the Delta cost 9.2 s to a complete view with a worst frame around
3 s, while driving afterwards was fine (worst 93 ms). The district path was not
the cause: corridor_t12_-222 builds in 3.7 ms and the 808-building
corridor_t30_-173 in 108.7 ms, linear in content. The cost was in the procedural
tier, in `_build_detail` on a chunk with no district data, and it was one line
away from the code that draws the terrain.

`_height_at` asks `_district_flatten()` how far this chunk should be pulled flat
toward an authored district, and `_district_flatten()` walked every district tile
in the world to answer. The terrain surface asks `_height_at` once per height
sample: 25 × 25 = 625 samples per chunk at DETAIL_CELLS = 24, each walking the
19,000 tiles the districts cover. That is 12 million distance checks to answer a
question whose answer depends only on the chunk's own coordinates and a district
set that does not change during a build.

It is now computed once per build and cached on the chunk. Measured on tile
(23,-445) with `scenes/chunk_probe.tscn`:

| part | before | after |
| --- | --- | --- |
| terrain | 2,437.7 ms | 4.2 ms |
| roads | 45.0 ms | 0.1 ms |
| buildings | 42.4 ms | 0.1 ms |
| whole chunk | 2,525.2 ms | 11.0 ms |

And the spawn itself, with `scenes/spawn_probe.tscn`, 25 chunks at
`load_radius_tiles = 2`:

| spawn tile | time to complete | worst frame | frames over 50 ms |
| --- | --- | --- | --- |
| 23,-445 (Delta), before | 4,907.3 ms | 2,438.8 ms | 3 |
| 23,-445 (Delta), after | 80.5 ms | 18.4 ms | 0 |
| -82,-479 (Alexandria), after | 825.5 ms | 38.4 ms | 0 |
| 25,-500 (desert), after | 98.0 ms | 33.0 ms | 0 |

The view fills in faster as well as more smoothly: the work was redundant, not
deferred, so nothing was traded away. The stream walk improved with it - worst
frame 12.74 ms against 46.35 ms before, 0 frames over budget against 4.

`scenes/world_test.tscn` had three failures that predated this change and were
reproduced without it, and all three were the test's model of the world, not the
streaming:

* "far tiles fall back to stand-ins (standin 0)" and "detail tiles cost more
  triangles than stand-in tiles" described a Cairo bubble that no longer exists.
  With the areas covering 724 more tiles, the whole 5x5 bubble at Cairo is
  district chunks (detail 25 of 25), so there is no procedural far tile left to
  fall back to there. The check now asserts exactly that, and the stand-in
  fallback and the triangle ordering are checked at Farafra, where the desert
  still is: detail 9, coarse 4, standin 12 of 25.
* "a 300 m move inside a tile loads nothing new (6 -> 9)" compared
  `loads_total`, which also counts a district section finishing its stepped
  build, so it was still climbing from the spawn and read as three new chunks for
  a move that loaded none. The streamer now also counts `chunk_loads_total`, and
  the check uses that.

The walk's WARN band stays where it is, at FAIL over 50 ms and WARN 33.3-50 ms,
because the evidence does not support tightening it to 33.3. Four crossings
measured after the spawn fix, worst frame each:

| crossing | worst frame | frames over budget |
| --- | --- | --- |
| corridor 66,2 | 10.27 ms | 0 |
| Delta 23,-445 | 18.95 ms | 2 |
| Delta 30,-440 | 25.51 ms | 8 |
| Alexandria -80,-479 | 48.10 ms | 4 |

Alexandria was the one that mattered: the walk crosses from alexandria_t-80_-479
into alexandria_sidigaber, a hand-made district covering six tiles, and the frame
that started that section was 48 ms. A 33.3 ms FAIL line would have failed a real
crossing on real content, so the band stayed at 50 and the section start became
its own piece of work.

**Solved, and it was not the section build.** The streamer now times its own tick
part by part - build, add_child, section step, LODs - and the walk prints that
breakdown for every frame over 25 ms. On the Alexandria crossing a 38 ms frame
reported build 9.6 ms, add_child 0.01 ms, step 0 ms: about 28 ms was outside the
streamer entirely. It was `queue_free()`. Freeing a chunk is deferred - the nodes
are deleted at the end of the frame, outside every budget the script measures - and
a tile crossing frees five chunks at once, which is that 30 ms. The streamer now
frees at most `max_chunk_frees_per_frame` (1) per frame, so the deletion is spread
instead of paid in one hitch.

Four crossings after that change, worst frame each:

| crossing | worst frame | over 33.3 ms | over 50 ms |
| --- | --- | --- | --- |
| corridor 66,2 | 7.86 ms | 0 | 0 |
| Delta 23,-445 | 19.12 ms | 0 | 0 |
| Delta 30,-440 | 23.75 ms | 0 | 0 |
| Alexandria -80,-479 | 37.25 ms | 1 | 0 |

Alexandria's remaining worst frame is at 11.5 m into the walk, in the settle right
after the first bubble, not at a tile crossing; its crossing frames are 6.9-9 ms.
The band stays at 50 ms because that settle frame is still above 33.3, and it is
the next thing to look at if the band is ever to be tightened.

### The grid on the ground

A Delta frame at 31.06E 30.89N showed a regular grid of straight lines across the
ground at what looked like tile spacing. It is neither a plate seam nor
deliberate geometry: it is the `concrete_pavement` texture, which is a paving-slab
pattern with joint lines, repeated every `GROUND_UV_METRES` (60 m) on every terrain
plate. Ruled out by experiment, in this order:

* canals off (`OSM_NO_CANALS=1`): grid unchanged;
* land polygons off (`OSM_NO_LAND=1`): grid unchanged;
* the plate's material replaced by a flat colour: grid gone;
* the texture repeat scaled 10x: the grid scaled with it.

The fix is to stop paving fields. A district with no buildings now draws its plate
with a flat sand tone (`_open_ground_material`) instead of the paving set; a
built-up district keeps the pavement, where slabs belong. The Delta frame after the
change has no grid in it.

**The surface set is in.** Open terrain now draws Poly Haven's `aerial_ground_rock`
(dry ground with grit), CC0 1.0, registered as `sand` in
`scripts/district/street_content.gd`, with the licence and file list in
`assets/textures/aerial_ground_rock/SOURCE.md`. Swapping it is one entry in
`SURFACES` and the name in `_open_ground_material`.

Three rules came out of fitting it:

* The plate's UVs are world metres divided by `GROUND_UV_METRES`, so a material's
  `uv1_scale` multiplies on top of that. Open ground uses 0.5, one repeat per 120 m.
* The built-up plate uses the paving set at `uv1_scale` 10, one repeat per 6 m. At
  one repeat per 60 m the slab joints came out ten metres apart and read as a
  lattice of straight lines across the city: the same artefact the fields had,
  only larger, and it was still in the built-up path after the field fix.
* A surface with joints cannot go on a field. Dry ground has no joints to line up,
  so it cannot draw a grid at any repeat, which is why it is the right kind of
  texture for open terrain rather than a better-scaled paving one.

The set tiles without a visible seam at 120 m: the opposite edges differ by 8.9
against a neighbouring-column difference of 6.5 on the albedo, a step no larger
than the texture's own grain, and no repeat line appears in a 1.4 km frame.

`corridor_shot` also takes `SHOT_EYE` and `SHOT_TOP` now, because a missing
building and a building somewhere else look identical from eight metres up.

**Open question for the design, not a fix:** a built-up plate is paving across the
whole block, so a street reads as one continuous paved plaza rather than a road with
ground either side. What the ground between buildings should be (soil, kerb, yard,
dirt) is the design's call, so it stays as it is until the design answers.

## The streamed section that stopped at z +30

Reported as a player-visible defect: tile (-81,-481), `alexandria_t-81_-481`, has
2,952 footprints and the streamed world drew them only south of local z +30. The
northern 482 m of the tile was empty, and moving the player did not move the cut.

**Cause: the resume path replayed from the first element every time.** All four
budgeted loops in `osm_district.gd` (`_build_land`, `_build_canals`,
`_build_roads`, `_build_buildings`) resumed like this:

```gdscript
var cursor := start - 1
for building in buildings:
    cursor += 1
    if cursor < start:
        continue
```

`cursor` counts iterations, not array positions, and the loop always starts at the
first element. On the first iteration `cursor` becomes `start`, so `cursor < start`
is false immediately and the element at index 0 is processed again. Every resumed
call therefore rebuilt the *first* slice's elements and returned a cursor one slice
further along, until the cursor passed the end of the array and the phase declared
itself finished. The first slice was built dozens of times; everything after it was
never built at all.

Per-building trail on the player's tile (`OSM_BUILDING_LOG=1`, one flushed line per
building), streamed against one-step:

| | one-step | streamed, before |
| --- | --- | --- |
| buildings built | 2,952 | 3,003, from **87 distinct ids**, 34 times each |
| triangles | 170,459 | 233,187 |
| vertices committed | 511,375 | 699,559 |
| meshes | 122 | 120 |
| wall extent, tile-local | x -512..512, z -512..512 | x -512..373, **z -512..30** |

The 87 ids are the JSON's first 87 footprints, and they sit in the northern row of
the tile: the geometry that survived is exactly the band that was still drawn, which
is why the cut looked like a straight line. The surplus vertices were those same 87
buildings drawn over each other, which is why the streamed chunk looked *bigger*
than the probe while showing less.

**Fix:** resume by index instead of by a replayed counter, in all four loops:

```gdscript
for idx in range(start, items.size()):
    if idx > start and _out_of_budget():
        return idx
```

`i > start` guarantees forward progress: one element is always processed per call,
so an element that alone costs more than a slice cannot stall a section forever.
The one-step path (`build()`, budget 0) is unchanged by construction.

**Check that would have caught it: `scenes/section_step_check.tscn`.** It builds
the same section twice in one process, once whole and once in 6 ms slices, and
compares buildings, triangles, vertices, mesh count and the four edges of the wall
extent. Proved red on the unfixed builder (10 of 17 checks failing, including
`wall geometry reaches as far sliced as whole (x -512..373 z -512..30 vs x
-512..512 z -512..512)`), green after (all checks, 0 failures), on five sections:
2,952 buildings, 602, 40, and two sections of multi-tile corridor districts
(782 buildings and 511, both with non-zero section offsets, both red before). `scenes/chunk_step_probe.tscn` is the same idea with
the numbers printed rather than asserted.

**How much of the world:** every section that needed more than one slice lost
everything after the first. One 6 ms slice covers 60 to 190 footprints, measured
across the size range with `scenes/section_loss_probe.tscn`. Of the country's
367,791 mapped buildings, 265,649 sit in the 867 sections that hold more than 60
buildings each, so roughly 100,000 to 210,000 buildings never drew in the streamed
path - all of them in the dense city tiles, none of them in the villages and small
towns that fit in a single slice. The one-step probes were clean throughout, which
is exactly why this survived: nothing in the test set built a section the way the
streamer does.

## Two defects closed: the proxy near radius and a test that passed on four checks

**The near-radius rule was measured to the tile centre.** `world_chunk.set_proxy_visible`
was handed the distance from the player to the centre of the tile, so a player standing
near a tile edge was 500 m from the centre of the tile he was standing in and about
120 m from a box inside it. The rule read "far" and drew the placeholder in front of
the camera, which is the white box Omar reported in empty land. The distance is now
the one to the nearest box (`WorldChunk.nearest_proxy_distance`, from the instance
centres recorded at build), and `set_building_lod` no longer writes visibility itself:
both rules go through `_apply_proxy_visibility`, so whichever runs last cannot undo
the other. The near/far building LOD at 950 m still uses the tile-centre distance,
because that switch is about how much of the tile is on screen, not about any one box.

Measured with `scenes/proxy_visibility_test.tscn`, player 500 m from the centre of
tile (23,-445), 25 chunks loaded, 12 of them holding boxes:

| tile | centre | nearest box | drawn after the fix |
| --- | --- | --- | --- |
| (23,-445) | 500 m | 217 m | no |
| (24,-445) | 524 m | 120 m | no |
| (24,-446) | 1150 m | 608 m | yes |

12 chunks hold boxes, 10 still drawn, nearest drawn 608 m, nearest hidden 120 m,
none drawn inside 400 m. The two hidden ones are the tiles the old rule drew: their
centres are past 400 m and their nearest boxes are at 120 m and 217 m. The far view
is unchanged - every chunk beyond the radius still draws. The test is the
regression: it fails if a drawn box is inside the radius, if nothing is drawn beyond
it, or if it finds no boxes at all, so it cannot pass by looking at nothing.

**`world_test` printed PASS after four checks.** With no `.godot` import cache the
`class_name WorldChunk` global is not registered, `world_streamer.gd` fails to parse,
`WorldRoot._ready()` leaves `streamer` null, and each phase died on its first call
through it. GDScript aborted the phase, `_ready` carried on, and the summary counted
the four boundary and region checks that had already run: `checks=4 failures=0
RESULT: PASS`, exit 0. The run now states how many checks it expects (17), refuses
to continue when the world did not build, compares the count it reached against that
number, and fails a run that never finishes (600 s watchdog). Verified with the class
cache removed:

```
[ABORT] the world did not build: streamer is null after WorldRoot._ready()
checks=0 of 17 expected failures=0
RESULT: FAIL
```

exit 1. No check was weakened, skipped or deleted; the 17 are the same 17.

Not run here: a full 17-check pass. `WorldRoot` calls `DistrictRegistry.load_all()`,
which walks the country's 13,097 district entries through `FileAccess.file_exists`;
on the box this was written on that is about 7 ms per entry, so it does not finish
inside one command window (`load_manifest()`, the path the streamer uses, takes
138 ms). The fix above is what makes that a loud failure instead of a false pass.

## The dark ground wedge at eye height was the procedural road, not the ground

Reported as a defect in the procedural ground colouring: at eye height a dark
wedge runs from the bottom of the frame to the horizon, present with shadows off,
in the same frame before and after the Jan 1 proxy-visibility change. The frame
is `proxy_close.png` from `scripts/world/proxy_visibility_test.gd`, camera at
(24564, 8, -455168) on tile (23,-445) looking west.

**It is the road cross.** `world_chunk._add_roads` drew each road of the cross as
a `BoxMesh` 1024 m x 0.6 m x 28 m parked at the tile's *mean* height
(`_tile_mean_height(amplitude) + 0.4`). The test camera stands on the east-west
road's centreline, 500 m east of the tile centre, looking along it, so that slab
fills the lower frame and narrows to the vanishing point. Measured on the same
frame, with `scripts/dev/ground_probe.gd` (`PROBE_VARIANT=`):

| variant | share of the frame darker than luminance 110, rows 380-720 |
| --- | --- |
| `base` | 0.254 |
| `noroads` (RoadNS/RoadEW hidden) | **0.000** |
| `noshadow` (sun shadows off) | 0.283 |
| `redroad` (unshaded red on the two road nodes) | the wedge's silhouette exactly: row 700 x 302..977, row 500 x 600..679 |

So the wedge is that geometry and nothing else: not a shadow, not a proxy box, not
a terrain colour, not a UV or tiling seam. The terrain mesh carries no UVs and no
vertex colours at all - a flat `StandardMaterial3D` tint per region - so there is
no texture-coordinate or vertex-colour path that could draw it.

Two faults in that one slab, both fixed in `_add_roads`:

1. **It did not follow the heightfield.** At tile (23,-445) the terrain runs from
   -8.80 m to -5.39 m while the slab's top face sits at -5.27 m: it hovers up to
   3.4 m above the ground for its whole kilometre and cuts through the highest
   ground. A player walking this tile is *under* it. The road is now a strip
   sampled from the terrain surface itself (`_terrain_surface_height`, the same
   24 x 24 grid and the same two triangles per cell as the terrain mesh) lifted
   `ROAD_LIFT` = 0.2 m.
2. **It was painted near-black.** `#2a2f36` has a linear albedo of 0.023 and a
   horizontal face gets `sin(14 degrees)` of this project's sun, so the road
   rendered at about 5% of white against 78% for the fields: a black wedge rather
   than a road. The procedural road now uses the same `asphalt` surface set the
   authored districts draw (`street_content.surface_material`, anisotropic off
   for the reason in "Traps"), one repeat per 8 m.

Measured on the reported camera, same lighting, same streamer, before and after
(`ground_probe`, dark-frame share rows 380-720): **0.254 -> 0.033**. Row 700 of
the frame goes from (91,83,73)..(46,45,46) to (208,186,160)..(178,160,134) - a
textured road on the ground instead of a black band. The second angle (6 m over
the ground, 120 m north of the road, looking down its length) is `ground_base_side`
in the same run.

Not claimed: this is not a design decision about how a street should look. The
road cross stays where the layout puts it, 28 m wide; what changed is that it is
on the ground and drawn with the city's asphalt.
