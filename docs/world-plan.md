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

* **No collision anywhere.** Tiles are visual only. The player in
  `scenes/main.tscn` still walks on the old 180 × 180 m box.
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
```

The headless run prints the boundary summary, thirteen land/sea samples, the
loaded tile list with per-tile LOD and triangle counts, and the streaming
counters after each move. In headless the dummy renderer also prints
`ERROR: Parameter "m" is null` from `mesh_get_surface_count` whenever a chunk
mesh is freed; it does not appear with a real renderer (checked in the GL run,
0 occurrences) and it is engine noise, not a GDScript error.

## 12. Data and licences

* Egypt outline: geoBoundaries `gbOpen` EGY ADM0 (simplified), upstream U.S.
  Department of State LSIB v11.4, **public domain**. URL, retrieval format,
  simplification tolerance and point counts are recorded inside
  `world/data/egypt_outline.json` and in `world/README.md`.
* Rebuild it with `python3 world/build_egypt_boundary.py <source.geojson>
  world/data/egypt_outline.json 1200`.
* Everything else in this folder and in `scripts/world/` is original code for
  this project.
