extends Node3D

## Builds a district from OpenStreetMap footprints, roads, land and waterways.
##
## Building massing and collision follow the imported footprints. A separate,
## deterministic facade-detail pass adds restrained windows, selected balconies
## and AC units to a share of buildings, all merged into section-level surfaces.
## Roads, ground and canals are also merged by material to keep draw calls bounded.
##
## The ground layer is the same rule applied to land: the extract's own landuse
## and natural rings (farmland, orchard, water, scrub, built-up land) are drawn as
## flat polygons in the colour their kind is given. Nothing is scattered and
## nothing is invented - a field appears where the map has a field, and the desert
## stays desert because the map says so. The colours are placeholders like the
## walls: neutral, plain, no texture, waiting on the design.
##
## Attribution: the data is © OpenStreetMap contributors, ODbL 1.0. The district
## file records the source, the extract timestamp and the query.
##
## SOLVED — the frame stalled because of anisotropic texture filtering on large
## surfaces, not because of the geometry. Found by bisecting on the ground plate
## alone (scenes/ground_test.tscn): a 1.5 km plate at a 60x uv scale with
## anisotropic filtering never produced a frame; the same plate with plain
## trilinear mipmapping rendered immediately, and so did the same material at a
## 1x uv scale. Turning anisotropy off for this district's ground, road and wall
## materials was the whole fix. Five other causes were ruled out first and are
## worth not retrying: content size (ten buildings behaved like 1,319), the road
## ribbons, bad vertices (zero NaN in 121,177), mesh extents, and the viewport
## readback.

const Content := preload("res://scripts/district/street_content.gd")
const FacadeDetail := preload("res://scripts/district/osm_facade_detail.gd")
const Geo := preload("res://scripts/world/geo_project.gd")
const GROUND_MAX_M := 1500.0
## Ground texture repeat in metres. The UV is world metres over this, so the
## pattern is a function of position and continues across a section boundary.
const GROUND_UV_METRES := 60.0
const DISTRICT_PATH := "res://world/districts/alexandria_central.json"

## Carriageway width per OSM highway class, in metres. A stated assumption, not a
## measurement, and the place to change it when a real cross-section arrives.
const ROAD_WIDTH := {
	"motorway": 14.0, "motorway_link": 8.0, "trunk": 14.0, "trunk_link": 8.0,
	"primary": 12.0, "primary_link": 8.0, "secondary": 10.0, "secondary_link": 7.0,
	"tertiary": 9.0, "tertiary_link": 7.0, "residential": 7.0, "unclassified": 6.0,
	"service": 5.0, "pedestrian": 6.0, "footway": 2.5, "path": 2.0, "steps": 2.0,
}

## Height of the land polygons. The plate is at 0 and roads at 0.02, so land sits
## between them: a field never z-fights the plate it lies on, and a road still
## draws over the field it crosses.
const LAND_Y := 0.01
## One colour per kind the extract names, and a neutral for the rest. Deliberately
## dull: this says "this is farmland" and leaves the look to the design. A kind
## missing here falls back to LAND_DEFAULT, so a new tag is visible rather than
## invisible.
const LAND_COLOUR := {
	"farmland": Color("#8d9570"), "agriculture": Color("#8d9570"),
	"farm": Color("#8d9570"), "farmyard": Color("#9a9481"),
	"meadow": Color("#889670"), "grass": Color("#889670"),
	"orchard": Color("#7a8660"), "vineyard": Color("#7a8660"),
	"plant_nursery": Color("#7a8660"), "allotments": Color("#8d8f6d"),
	"forest": Color("#6d7a58"), "wood": Color("#6d7a58"),
	"water": Color("#5c7480"), "reservoir": Color("#5c7480"),
	"basin": Color("#5c7480"), "wetland": Color("#6a7f74"),
	"sand": Color("#a89b80"), "desert": Color("#a89b80"),
	"bare_rock": Color("#a09a8e"), "scree": Color("#a09a8e"),
	"shingle": Color("#a09a8e"), "mud": Color("#948a76"),
	"scrub": Color("#96916c"), "heath": Color("#96916c"),
	"residential": Color("#9a958b"), "commercial": Color("#9a958b"),
	"industrial": Color("#9a958b"), "retail": Color("#9a958b"),
	"brownfield": Color("#9a958b"), "greenfield": Color("#93977a"),
	"construction": Color("#9a958b"), "military": Color("#95917f"),
	"quarry": Color("#9c968c"), "railway": Color("#9a958b"),
}
const LAND_DEFAULT := Color("#8f8d85")

## Water line width per OSM waterway kind, in metres. Same kind of stated
## assumption as ROAD_WIDTH, and the place to change it when a real section
## arrives. A canal in the Delta is 10-30 m wide on the ground; 8 m is the low
## end and reads correctly at driving distance.
const CANAL_WIDTH := {
	"canal": 8.0, "river": 30.0, "stream": 4.0, "drain": 3.0,
	"ditch": 2.0, "wadi": 6.0, "riverbank": 12.0,
}
const CANAL_Y := 0.015

var triangle_count: int = 0
var building_count: int = 0
var road_count: int = 0
## Land polygons drawn for this section, counted so the layer's cost is a number
## and not an impression.
var land_count: int = 0
var canal_count: int = 0
## Batched facade-detail cost, counted separately from the footprint massing.
var facade_detail_vertices: int = 0
var facade_detail_buildings: int = 0
## A mesh committed without its material draws in the engine's default white,
## which is plausible enough to survive a review: a Delta frame full of unlit
## white boxes looked like a palette choice for a while. A missing material is a
## fault, so it is counted and named here and the mesh is not drawn at all.
var missing_materials: int = 0
var draw_calls: int = 0
## The streamer reads these off a district builder, so this builder offers the
## same interface as the corniche builder even though it has no signs, no
## landmarks and no batched instances of its own.
var sign_count: int = 0
var batch_count: int = 0
var landmark_count: int = 0
var ground_y: float = 0.0
var fallback_hulls: int = 0
var skipped_polygons: int = 0
## Collision, counted so a tile's cost can be asserted rather than admired. A
## footprint becomes a box when it is a rectangle and convex pieces when it is
## not, because a box round an L-shaped block puts a wall across the notch and a
## single hull fills the notch with air nobody can walk through.
## Set before build() to skip collision. A check that only wants to know what
## geometry a section builds does not need physics, and building it makes a
## country-wide walk take minutes instead of seconds.
var skip_collision: bool = false
var collision_shapes: int = 0
var collision_triangles: int = 0
var collision_bodies: int = 0
const MAX_COLLISION_PIECES := 6

var _tools: Dictionary = {}
var _tool_material: Dictionary = {}
var _chunk_slot: Dictionary = {}
var _built_per_material: Dictionary = {}
# A section is built in steps so a frame never pays for a whole one. A village
# block in the corridor is 800 buildings and 5,600 road pieces: 250 ms in one
# frame on this machine, and the first time a player drove out of a city the
# whole column cost 1,314 ms. The loops below are the same loops; they carry a
# cursor and a deadline and stop when the budget runs out.
var _setup_usec := 0
var _phase := 0                  ## 0 not started, 1 land, 2 canals, 3 roads, 4 buildings, 5 done
var _road_i := 0
var _building_i := 0
var _land_i := 0
var _canal_i := 0
var _deadline_usec := 0          ## 0 means no budget
var _section_roads: Array = []
var _section_buildings: Array = []
var _section_land: Array = []
var _section_canals: Array = []
## One merged surface per material can carry 60,000 vertices; splitting it into
## chunks keeps each submitted mesh small. This is also the test for the render
## hang recorded at the top of the file.
const MAX_CHUNK_VERTS := 4000
## How much goes into one submitted mesh. These are the knobs for the chunking
## experiment recorded at the top of the file.
var BUILDINGS_PER_CHUNK := 60
var ROADS_PER_CHUNK := 300
var _stats: Dictionary = {}
var _materials: Dictionary = {}
var _data: Dictionary = {}
## Section support. A district may cover several tiles; the streamer then asks
## this builder for one tile's section at a time. The section is expressed in the
## district's own metres, and the chunk offsets this node so the section lands in
## the tile it belongs to. A section draws the ground for its own tile and the
## buildings and road segments whose own centre falls inside it, so nothing is
## drawn twice and nothing is missing: a building that straddles a seam belongs
## to the tile its centroid is in, and stays on screen from the neighbouring
## section's load radius while the player is near the seam.
var section_enabled := false
var section_offset := Vector2.ZERO
var section_size := 0.0
## Footprints and road segments bucketed by the tile they belong to, built once
## per district and shared by every section of it. Without this a section build
## scans the whole district: at 5,983 buildings and 6,584 ways an empty corner
## section cost 247 ms, almost all of it reading data it then threw away.
static var _bucket_cache: Dictionary = {}


func supports_sections() -> bool:
	return true


func set_section(offset: Vector2, size: float) -> void:
	section_enabled = size > 0.0
	section_offset = offset
	section_size = size


## Liang-Barsky clip of a road segment against the section square. Returns
## [start, end] inside the section, or an empty array when the segment misses it.
func _clip_to_section(a: Vector2, b: Vector2) -> Array:
	var half := section_size * 0.5
	var min_x := section_offset.x - half
	var max_x := section_offset.x + half
	var min_y := section_offset.y - half
	var max_y := section_offset.y + half
	var delta := b - a
	var t0 := 0.0
	var t1 := 1.0
	for edge in [[-delta.x, a.x - min_x], [delta.x, max_x - a.x],
			[-delta.y, a.y - min_y], [delta.y, max_y - a.y]]:
		var p := float(edge[0])
		var q := float(edge[1])
		if absf(p) < 0.000001:
			if q < 0.0:
				return []
			continue
		var t := q / p
		if p < 0.0:
			t0 = maxf(t0, t)
		else:
			t1 = minf(t1, t)
		if t0 > t1:
			return []
	return [a + delta * t0, a + delta * t1]


func _in_section(point: Vector2) -> bool:
	if not section_enabled:
		return true
	var half := section_size * 0.5
	return point.x >= section_offset.x - half and point.x < section_offset.x + half \
		and point.y >= section_offset.y - half and point.y < section_offset.y + half


## Build the whole section in one call. Every caller that does not care about
## frames - the tests, the probes, the authored districts - keeps this path, and
## it is the same code the streamer runs when it has a budget to respect.
func build(district: Dictionary, p_ground_y: float = 0.0, font: Font = null) -> void:
	begin_build(district, p_ground_y, font)
	while not step_build(0):
		pass


## Prepare a section: materials, ground and the buckets its pieces come from.
## Separated from the loops so a caller can start one section and finish it over
## several frames without paying for the setup twice.
func begin_build(district: Dictionary, p_ground_y: float = 0.0, _font: Font = null) -> void:
	_data = district
	ground_y = p_ground_y
	position.y = ground_y
	_phase = 1
	_road_i = 0
	_building_i = 0
	_land_i = 0
	_canal_i = 0
	missing_materials = 0
	facade_detail_vertices = 0
	facade_detail_buildings = 0
	_deadline_usec = 0
	var t0 := Time.get_ticks_usec()
	_setup_materials()
	var t1 := Time.get_ticks_usec()
	_build_ground()
	var t2 := Time.get_ticks_usec()
	var buckets := _buckets_for(district)
	var t3 := Time.get_ticks_usec()
	if section_enabled:
		var key := _section_key(district)
		var bucket: Dictionary = buckets.get(key, {})
		_section_roads = bucket.get("roads", [])
		_section_buildings = bucket.get("buildings", [])
	else:
		_section_roads = buckets.get("all_roads", [])
		_section_buildings = district.get("buildings", [])
	# Land is not bucketed by tile: a field is often larger than the tile it is
	# in, so each section clips every polygon to itself instead of drawing the
	# ones whose centre it happens to own. Two sections then meet exactly on the
	# seam, with no gap and nothing drawn twice.
	_section_land = [] if OS.has_environment("OSM_NO_LAND") else district.get("ground", [])
	# OSM_NO_CANALS turns the water layer off in the same code, so its cost can be
	# measured as a difference on one crossing instead of compared against a
	# different run on a different crossing on a machine with a moving noise floor.
	_section_canals = [] if OS.has_environment("OSM_NO_CANALS") else district.get("canals", [])
	_setup_usec = t3 - t0
	if OS.has_environment("OSM_TIMING"):
		print("[osm] materials=%.0f ground=%.0f buckets=%.0f ms" % [
			float(t1 - t0) / 1000.0, float(t2 - t1) / 1000.0, float(t3 - t2) / 1000.0])


## Continue a section's build until it is done or the budget runs out. Returns
## true when the section is complete and committed. A budget of 0 means "no
## budget": finish it in this call.
func step_build(budget_usec: int) -> bool:
	if _phase == 0:
		return false
	if _phase == 5:
		# Already committed. Committing a SurfaceTool twice returns a null mesh,
		# and asking a null mesh for its surface count is an engine error, so a
		# second step on a finished section must be a no-op.
		return true
	var started := Time.get_ticks_usec()
	_deadline_usec = started + budget_usec if budget_usec > 0 else 0
	if _phase == 1:
		_land_i = _build_land(_section_land, _land_i)
		if _land_i < _section_land.size():
			return false
		_phase = 2
	if _phase == 2:
		_canal_i = _build_canals(_section_canals, _canal_i)
		if _canal_i < _section_canals.size():
			return false
		_phase = 3
	if _phase == 3:
		_road_i = _build_roads(_section_roads, _road_i)
		if _road_i < _section_roads.size():
			return false
		_phase = 4
	if _phase == 4:
		_building_i = _build_buildings(_section_buildings, _building_i)
		if _building_i < _section_buildings.size():
			return false
		_phase = 5
	_commit()
	var spent := Time.get_ticks_usec() - started
	if OS.has_environment("OSM_TIMING"):
		print("[osm] geometry=%.0f ms (buildings=%d, roads=%d, land=%d, canals=%d, facades=%d/%d vertices=%d, section %s)" % [
			float(spent) / 1000.0, building_count, road_count, land_count, canal_count,
			facade_detail_buildings, building_count, facade_detail_vertices, str(section_offset)])
	_phase = 5
	return true


func _out_of_budget() -> bool:
	return _deadline_usec > 0 and Time.get_ticks_usec() >= _deadline_usec


## Bucket every footprint by the tile its centroid falls in## Bucket every footprint by the tile its centroid falls in, and every road
## segment by the tile its midpoint falls in. The tile grid here is the
## district's own: its origin is the centre of its home tile, so local metres
## map to a tile index by adding half a tile and dividing.
## Bucket a district's footprints and road segments ahead of the first section
## that needs them, for the same reason as warm_materials: the first section
## otherwise pays for the whole district's bucketing in one frame.
static func warm_buckets(district: Dictionary) -> void:
	var probe = load("res://scripts/district/osm_district.gd").new()
	probe._buckets_for(district)
	probe.free()


## Which section a point in district-local metres belongs to, measured from the
## exact anchor. Without an anchor the district's origin is its home tile centre,
## which is the rule the authored corniche still uses.
## The anchor, its home tile and whether there is one, from one place, so the
## bucketing and the section key cannot disagree about where the district starts.
func _anchor_of(district: Dictionary, size: float) -> Array:
	var anchor := Vector2.ZERO
	var have_anchor := false
	if district.has("anchor_lonlat"):
		var anchor_data: Dictionary = district["anchor_lonlat"]
		if anchor_data.has("lon") and anchor_data.has("lat"):
			anchor = Geo.lonlat_to_world(float(anchor_data["lon"]), float(anchor_data["lat"]))
			have_anchor = true
	var home := Vector2i(floori(anchor.x / size), floori(anchor.y / size)) if have_anchor else Vector2i.ZERO
	return [anchor, home, have_anchor]


## The section a builder was asked to build, keyed by the same rule that keys the
## buildings belonging to it.
##
## Deriving it from roundi(offset / size) instead put a section and its buildings
## on opposite sides of a tile boundary whenever the anchor sits on one. A 2 km
## corridor block's anchor is exactly on a 1 km boundary by construction, and in
## float32 the anchor 66559.9995 becomes 66560.0, so the builder's home tile came
## out one to the east of the index's while the section key was still derived from
## the offset: two of every four corridor sections looked up a bucket that was
## never created, placed none of their buildings, and counted none of them as
## outside. One rule, one key.
func _section_key(district: Dictionary) -> Vector2i:
	var size := section_size if section_size > 0.0 else 1024.0
	var parts := _anchor_of(district, size)
	return _bucket_of(section_offset, parts[0], parts[1], size, parts[2])


## Which section a point in district-local metres belongs to, measured from the
## exact anchor. Without an anchor the district's origin is its home tile centre,
## which is the rule the authored corniche still uses.
func _bucket_of(point: Vector2, anchor: Vector2, home: Vector2i, size: float, have_anchor: bool) -> Vector2i:
	if not have_anchor:
		return Vector2i(floori((point.x + size * 0.5) / size), floori((point.y + size * 0.5) / size))
	return Vector2i(floori((anchor.x + point.x) / size) - home.x,
		floori((anchor.y + point.y) / size) - home.y)


func _buckets_for(district: Dictionary) -> Dictionary:
	var key := "%s|%d|%d" % [String(district.get("id", "?")),
		int(district.get("buildings", []).size()), int(district.get("roads", []).size())]
	if _bucket_cache.has(key):
		return _bucket_cache[key]
	var size := section_size if section_size > 0.0 else 1024.0
	# Bucket keys are section offsets measured from the district's own origin,
	# and since exact anchoring that origin is the projected anchor rather than
	# the home tile centre. Bucketing from the tile centre put 1,819 of central
	# Alexandria's 5,983 buildings into sections that were never asked for, so
	# they were silently dropped.
	var anchor_parts := _anchor_of(district, size)
	var anchor: Vector2 = anchor_parts[0]
	var home: Vector2i = anchor_parts[1]
	var have_anchor: bool = anchor_parts[2]
	var half := size * 0.5
	var buckets: Dictionary = {}
	var all_roads: Array = []
	for building in district.get("buildings", []):
		var outline: Array = building.get("outline", [])
		if outline.is_empty():
			continue
		var centroid := Vector2.ZERO
		for point in outline:
			centroid += Vector2(float(point[0]), float(point[1]))
		centroid /= float(outline.size())
		var tile := _bucket_of(centroid, anchor, home, size, have_anchor)
		if not buckets.has(tile):
			buckets[tile] = {"buildings": [], "roads": []}
		buckets[tile]["buildings"].append(building)
	for road in district.get("roads", []):
		var points: Array = road.get("centreline", [])
		for i in range(points.size() - 1):
			var a := Vector2(float(points[i][0]), float(points[i][1]))
			var b := Vector2(float(points[i + 1][0]), float(points[i + 1][1]))
			var mid := (a + b) * 0.5
			var tile := _bucket_of(mid, anchor, home, size, have_anchor)
			if not buckets.has(tile):
				buckets[tile] = {"buildings": [], "roads": []}
			var segment := {"class": String(road.get("class", "residential")), "a": a, "b": b}
			buckets[tile]["roads"].append(segment)
			all_roads.append(segment)
	buckets["all_roads"] = all_roads
	_bucket_cache[key] = buckets
	return buckets


## Built once per process and shared by every section. Loading the five surface
## sets cost about 165 ms per build, which for a district of 48 sections is 48
## times that for five materials that never change: it was the whole fixed cost
## of building an empty section.
static var _materials_cache: Dictionary = {}


## Load the five surface sets before anything needs them. The first section that
## builds otherwise pays for all five in one frame, which was 318 ms on the real
## district against 20 ms for the sections after it. The registry calls this
## while it loads, so the cost lands on startup rather than on the frame the
## player walks into a district.
static func warm_materials() -> void:
	if not _materials_cache.is_empty():
		return
	# The ground plate's UVs are already world metres divided by GROUND_UV_METRES,
	# so the material must not scale them again: at 60x on top of that the pavement
	# tiled once per METRE and the Delta read as a 1 m grid of texture seams. One
	# texture per GROUND_UV_METRES is what the mapping was built for.
	_materials_cache["ground"] = Content.surface_material("pavement", Vector2.ONE, 0.6, false)
	_materials_cache["road"] = Content.surface_material("asphalt", Vector2(40.0, 40.0), 0.9, false)
	_materials_cache["wall_a"] = Content.wall_material(Color("#dcc9a8"), 6.0, false)
	_materials_cache["wall_b"] = Content.wall_material(Color("#c8b79b"), 6.0, false)
	_materials_cache["wall_c"] = Content.wall_material(Color("#e3d6bd"), 6.0, false)
	_materials_cache["land"] = _land_material()
	_materials_cache["ground_open"] = _open_ground_material()
	_materials_cache["water"] = _water_material()
	_materials_cache["facade_detail"] = FacadeDetail.make_material()


## One plain material for every land polygon, coloured per vertex. A material per
## kind would be eight more submitted meshes and eight more draw calls a section
## for colours that only differ in albedo; the kind travels in the vertex colour
## instead, so the whole ground layer of a section is one surface. No texture, so
## the anisotropic-filtering stall recorded at the top of this file cannot apply.
static func _land_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 1.0
	material.metallic = 0.0
	material.metallic_specular = 0.0
	return material


## Open ground: fields, desert, anything without a building on it. The pavement
## set is a paving-slab texture, and a paving slab is not what a Delta field is;
## repeated every GROUND_UV_METRES it draws a grid of joints across the whole
## terrain, which is what a Delta frame showed. A flat sand tone with no texture
## has no joints to repeat. A proper soil or sand surface set is the follow-up.
static func _open_ground_material() -> StandardMaterial3D:
	# Dry sand, CC0 from Poly Haven, at a quarter of the plate's UV scale so one
	# tile of the texture covers 240 m: the plate's UVs are world metres over
	# GROUND_UV_METRES, so 0.25 gives 4 x GROUND_UV_METRES per repeat. A sand
	# surface has no joints to line up, which is why it can replace the paving set
	# here where the paving joints drew a grid.
	var material := Content.surface_material("sand", Vector2(0.5, 0.5), 0.35, false)
	material.albedo_color = Color("#d9d5ca")
	return material


## Water is one plain material for the same reason as land: a texture on a long
## thin ribbon across a tile seam buys nothing and can stall the software
## rasteriser. Blue-grey, flat, slightly glossier than ground.
static func _water_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#4f6b78")
	material.roughness = 0.35
	material.metallic = 0.0
	return material


func _setup_materials() -> void:
	if _materials_cache.is_empty():
		_materials_cache["ground"] = Content.surface_material("pavement", Vector2.ONE, 0.6, false)
		# The ground is one continuous surface in the world, so it is mapped in
		# world space rather than per section. A section's plate carries UVs from
		# 0 to 1 across its own 1024 m, so with per-plate UVs the texture phase
		# jumps at every tile boundary - 1024 does not divide by the 60 m repeat -
		# and a city of tiles reads as a grid of plates however well the geometry
		# joins. Triplanar world mapping makes the noise a function of position,
		# so a boundary cannot fall inside a change of texture.
		_materials_cache["road"] = Content.surface_material("asphalt", Vector2(40.0, 40.0), 0.9, false)
		# Wall tones provide the massing base; facade details are merged separately.
		_materials_cache["wall_a"] = Content.wall_material(Color("#dcc9a8"), 6.0, false)
		_materials_cache["wall_b"] = Content.wall_material(Color("#c8b79b"), 6.0, false)
		_materials_cache["wall_c"] = Content.wall_material(Color("#e3d6bd"), 6.0, false)
		_materials_cache["land"] = _land_material()
		_materials_cache["ground_open"] = _open_ground_material()
		_materials_cache["water"] = _water_material()
		_materials_cache["facade_detail"] = FacadeDetail.make_material()
	_materials = _materials_cache


func _tool(material_name: String) -> SurfaceTool:
	var slot := int(_chunk_slot.get(material_name, 0))
	var key := "%s#%d" % [material_name, slot]
	if not _tools.has(key):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[key] = tool
		_tool_material[key] = material_name
	return _tools[key]


## Start a new chunk for this material: the next geometry goes into a fresh mesh.
func _advance(material_name: String) -> void:
	_chunk_slot[material_name] = int(_chunk_slot.get(material_name, 0)) + 1


func _build_ground() -> void:
	var size_x := 0.0
	var size_z := 0.0
	if section_enabled:
		# One tile's worth of ground, centred on the section, so a district that
		# covers twenty-five tiles does not draw twenty-five overlapping plates.
		size_x = section_size
		size_z = section_size
	else:
		var extent: Dictionary = _data.get("extent_m", {})
		size_x = float(extent.get("x", 2000.0)) + 200.0
		size_z = float(extent.get("z", 2000.0)) + 200.0
	# The ground is one continuous surface in the world, so its texture is mapped
	# from world position rather than from the plate. A PlaneMesh carries UVs from
	# 0 to 1 across its own plate, so with per-plate UVs the texture phase jumps at
	# every tile boundary - 1024 m does not divide by the 60 m repeat - and a city
	# of tiles reads as a grid of plates however well the geometry joins. The UV
	# here is world metres divided by the repeat, so a boundary cannot fall inside
	# a change of texture. World triplanar would do the same thing but loses it to
	# float precision: the world is 490 km from the projection origin, and the
	# scaled UV there quantises into a flat average colour.
	var half_x := size_x * 0.5
	var half_z := size_z * 0.5
	# A section's plate is built in world metres: the node is placed at the section
	# offset and the whole builder is translated back by that offset, so the two
	# cancel and a corner's local coordinate is its world coordinate. A district
	# built whole is in its own local frame, so its plate is shifted by the anchor.
	var origin := Vector2.ZERO
	if not section_enabled:
		var anchor: Dictionary = _data.get("anchor_lonlat", {})
		if anchor.has("lon") and anchor.has("lat"):
			var projected: Vector3 = Geo.lonlat_to_world3(float(anchor["lon"]), float(anchor["lat"]))
			origin = Vector2(projected.x, projected.z)
	var corners := [
		Vector3(-half_x, 0.0, -half_z), Vector3(half_x, 0.0, -half_z),
		Vector3(half_x, 0.0, half_z), Vector3(-half_x, 0.0, half_z),
	]
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var verts := PackedVector3Array(corners)
	var normals := PackedVector3Array([
		Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	var uvs := PackedVector2Array()
	for corner in corners:
		uvs.append(Vector2((origin.x + corner.x) / GROUND_UV_METRES,
			(origin.y + corner.z) / GROUND_UV_METRES))
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	# Built-up ground keeps the paving slabs; open ground gets the flat tone,
	# because the paving texture's joints repeat as a grid across a field.
	var built_up := (_data.get("buildings", []) as Array).size() > 0
	var ground_material: StandardMaterial3D = _materials["ground" if built_up else "ground_open"]
	# The paving set draws slabs a metre or so across, so on a plate it has to
	# repeat every few metres. At one repeat per GROUND_UV_METRES the joints came
	# out ten metres apart and read as a lattice of straight lines across the city,
	# which is the same artefact the fields had, only larger.
	ground_material.uv1_scale = Vector3(10.0, 10.0, 1.0) if built_up else Vector3.ONE
	var node := MeshInstance3D.new()
	node.name = "Ground"
	node.mesh = mesh
	node.material_override = ground_material
	if section_enabled:
		node.position = Vector3(section_offset.x, 0.0, section_offset.y)
	add_child(node)
	draw_calls += 1
	triangle_count += 2


## Clip a polygon to one half-plane, keeping the side the bound is on.
## Sutherland-Hodgman, one edge at a time; the ring stays a ring, and its winding
## is preserved, which is what the triangulator and the culling rely on.
func _clip_polygon_edge(ring: PackedVector2Array, axis: int, bound: float, keep_greater: bool) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := ring.size()
	if n == 0:
		return out
	for i in range(n):
		var a: Vector2 = ring[i]
		var b: Vector2 = ring[(i + 1) % n]
		var av := a.x if axis == 0 else a.y
		var bv := b.x if axis == 0 else b.y
		var a_in := av >= bound if keep_greater else av <= bound
		var b_in := bv >= bound if keep_greater else bv <= bound
		if a_in:
			out.append(a)
			if not b_in and absf(bv - av) > 0.000001:
				out.append(a + (b - a) * ((bound - av) / (bv - av)))
		elif b_in and absf(bv - av) > 0.000001:
			out.append(a + (b - a) * ((bound - av) / (bv - av)))
	return out


## The part of a land polygon that belongs to this section, in district-local
## metres. A section draws only its own share, so a field lying across a tile
## boundary is drawn once on each side of it and the two halves meet exactly.
func _clip_polygon_to_section(ring: PackedVector2Array) -> PackedVector2Array:
	if not section_enabled:
		return ring
	var half := section_size * 0.5
	var clipped := _clip_polygon_edge(ring, 0, section_offset.x - half, true)
	clipped = _clip_polygon_edge(clipped, 0, section_offset.x + half, false)
	clipped = _clip_polygon_edge(clipped, 1, section_offset.y - half, true)
	clipped = _clip_polygon_edge(clipped, 1, section_offset.y + half, false)
	# Clipping a corner to a point leaves repeated vertices, and a repeated
	# vertex makes triangulate_polygon fail.
	var clean := PackedVector2Array()
	for point in clipped:
		if clean.is_empty() or not clean[clean.size() - 1].is_equal_approx(point):
			clean.append(point)
	if clean.size() > 1 and clean[0].is_equal_approx(clean[clean.size() - 1]):
		clean.remove_at(clean.size() - 1)
	return clean


## The land: one flat polygon per landuse/natural ring the extract carries, at
## LAND_Y, coloured by kind. The ring is the map's own outline, clipped to the
## section; nothing is scattered, resampled or filled in. Water is the same
## treatment as a field because at this height the difference is the colour.
func _build_land(areas: Array, start: int = 0) -> int:
	var tool := _tool("land")
	for idx in range(start, areas.size()):
		if idx > start and _out_of_budget():
			return idx
		var area = areas[idx]
		var outline: Array = area.get("outline", [])
		if outline.size() < 3:
			continue
		var ring := PackedVector2Array()
		for point in outline:
			ring.append(Vector2(float(point[0]), float(point[1])))
		ring = _clip_polygon_to_section(ring)
		if ring.size() < 3:
			continue
		if Geometry2D.is_polygon_clockwise(ring):
			ring.reverse()
		var indices := Geometry2D.triangulate_polygon(ring)
		if indices.is_empty():
			# A self-intersecting ring cannot be triangulated; a slightly fatter
			# field beats a hole in the ground, the same call the buildings make.
			ring = Geometry2D.convex_hull(ring)
			if ring.size() > 1 and ring[0].is_equal_approx(ring[ring.size() - 1]):
				ring.remove_at(ring.size() - 1)
			if ring.size() < 3:
				continue
			indices = Geometry2D.triangulate_polygon(ring)
			if indices.is_empty():
				continue
		var colour: Color = LAND_COLOUR.get(String(area.get("kind", "")), LAND_DEFAULT)
		for index in indices:
			var point := ring[index]
			tool.set_normal(Vector3.UP)
			tool.set_color(colour)
			tool.set_uv(Vector2(point.x * 0.05, point.y * 0.05))
			tool.add_vertex(Vector3(point.x, LAND_Y, point.y))
		land_count += 1
		triangle_count += indices.size() / 3
		if land_count % 400 == 0:
			_advance("land")
	return areas.size()


## Water lines: a ribbon along each centreline at CANAL_Y, width by waterway
## kind, clipped to the section like a road so a canal crossing a tile boundary
## is drawn once on each side and meets exactly at the seam.
func _build_canals(canals: Array, start: int = 0) -> int:
	var tool := _tool("water")
	for idx in range(start, canals.size()):
		if idx > start and _out_of_budget():
			return idx
		var canal = canals[idx]
		var points: Array = canal.get("centreline", [])
		if points.size() < 2:
			continue
		var width := float(CANAL_WIDTH.get(String(canal.get("kind", "canal")), 4.0))
		var half := width * 0.5
		for i in range(points.size() - 1):
			var a := Vector2(float(points[i][0]), float(points[i][1]))
			var b := Vector2(float(points[i + 1][0]), float(points[i + 1][1]))
			if section_enabled:
				var clipped := _clip_to_section(a, b)
				if clipped.is_empty():
					continue
				a = clipped[0]
				b = clipped[1]
			var direction := b - a
			if direction.length() < 0.01:
				continue
			var normal := Vector2(-direction.y, direction.x).normalized() * half
			var p0 := Vector3(a.x + normal.x, CANAL_Y, a.y + normal.y)
			var p1 := Vector3(b.x + normal.x, CANAL_Y, b.y + normal.y)
			var p2 := Vector3(b.x - normal.x, CANAL_Y, b.y - normal.y)
			var p3 := Vector3(a.x - normal.x, CANAL_Y, a.y - normal.y)
			for vertex in [p0, p2, p1, p0, p3, p2]:
				tool.set_normal(Vector3.UP)
				tool.set_uv(Vector2(vertex.x * 0.05, vertex.z * 0.05))
				tool.add_vertex(vertex)
			canal_count += 1
			triangle_count += 2
			if canal_count % ROADS_PER_CHUNK == 0:
				_advance("water")
	return canals.size()


## A ribbon of quads along each centreline, width from the road class. Segments
## are joined square rather than mitred: at this scale it reads, and a proper
## join belongs with the real road builder.
func _build_roads(segments: Array, start: int = 0) -> int:
	var tool := _tool("road")
	for idx in range(start, segments.size()):
		if idx > start and _out_of_budget():
			return idx
		var segment = segments[idx]
		var a: Vector2 = segment.get("a", Vector2.ZERO)
		var b: Vector2 = segment.get("b", Vector2.ZERO)
		var width := float(ROAD_WIDTH.get(String(segment.get("class", "residential")), 6.0))
		var half := width * 0.5
		# Each segment is clipped to the section rather than drawn whole by
		# whichever section its midpoint fell in: a way that runs a kilometre
		# would otherwise put a kilometre of ribbon in one section's draw call
		# and leave its neighbours with a road that ends at their edge.
		if section_enabled:
			var clipped := _clip_to_section(a, b)
			if clipped.is_empty():
				continue
			a = clipped[0]
			b = clipped[1]
		var direction := (b - a)
		if direction.length() < 0.01:
			continue
		var normal := Vector2(-direction.y, direction.x).normalized() * half
		var p0 := Vector3(a.x + normal.x, 0.02, a.y + normal.y)
		var p1 := Vector3(b.x + normal.x, 0.02, b.y + normal.y)
		var p2 := Vector3(b.x - normal.x, 0.02, b.y - normal.y)
		var p3 := Vector3(a.x - normal.x, 0.02, a.y - normal.y)
		# Counter-clockwise seen from above, or the quads are culled away.
		for vertex in [p0, p2, p1, p0, p3, p2]:
			tool.set_normal(Vector3.UP)
			tool.set_uv(Vector2(vertex.x * 0.05, vertex.z * 0.05))
			tool.add_vertex(vertex)
		road_count += 1
		triangle_count += 2
		if road_count % ROADS_PER_CHUNK == 0:
			_advance("road")
	return segments.size()


## One extruded prism per footprint: floor from the polygon, walls as quads, roof
## as the same polygon at height.
func _build_buildings(buildings: Array, start: int = 0) -> int:
	var keys := ["wall_a", "wall_b", "wall_c"]
	for idx in range(start, buildings.size()):
		if idx > start and _out_of_budget():
			return idx
		var building = buildings[idx]
		var outline: Array = building.get("outline", [])
		if outline.size() < 3:
			_stats["short"] = int(_stats.get("short", 0)) + 1
			continue
		var height := float(building.get("height_m", 12.0))
		var kind := String(building.get("kind", "yes"))
		var material_name: String = keys[absi(kind.hash()) % keys.size()]
		var seen_here := int(_built_per_material.get(material_name, 0))
		if seen_here > 0 and seen_here % BUILDINGS_PER_CHUNK == 0:
			_advance(material_name)
		_built_per_material[material_name] = seen_here + 1
		var tool := _tool(material_name)
		var polygon := PackedVector2Array()
		for point in outline:
			polygon.append(Vector2(float(point[0]), float(point[1])))
		if section_enabled:
			var centroid := Vector2.ZERO
			for point in polygon:
				centroid += point
			centroid /= float(polygon.size())
			if not _in_section(centroid):
				_stats["section"] = int(_stats.get("section", 0)) + 1
				if centroid.y > 30.0:
					_stats["section_north"] = int(_stats.get("section_north", 0)) + 1
				_log_building("skip", String(building.get("id", "?")), idx, centroid, material_name)
				continue
		if Geometry2D.is_polygon_clockwise(polygon):
			polygon.reverse()
		var indices := Geometry2D.triangulate_polygon(polygon)
		if indices.is_empty():
			# Real footprints self-intersect and repeat points, and a ring like
			# that cannot be triangulated. Fall back to the convex hull rather
			# than dropping the building: a slightly fatter massing beats a hole
			# in the block.
			polygon = Geometry2D.convex_hull(polygon)
			# convex_hull() returns a closed ring, and a duplicated closing point
			# makes triangulate_polygon fail, which is how 99 buildings went
			# missing in the first place.
			if polygon.size() > 1 and polygon[0].is_equal_approx(polygon[polygon.size() - 1]):
				polygon.remove_at(polygon.size() - 1)
			fallback_hulls += 1
			indices = Geometry2D.triangulate_polygon(polygon)
			if indices.is_empty():
				if skipped_polygons < 3:
					print("[osm] skipped ring n=%d pts=%s" % [polygon.size(), str(polygon)])
				skipped_polygons += 1
				_stats["tri"] = int(_stats.get("tri", 0)) + 1
				continue
		if not skip_collision:
			_build_collision(polygon, height)
		# Roof.
		for index in indices:
			var point := polygon[index]
			tool.set_normal(Vector3.UP)
			tool.set_uv(Vector2(point.x * 0.1, point.y * 0.1))
			tool.add_vertex(Vector3(point.x, height, point.y))
		# Walls.
		for i in range(polygon.size()):
			var a := polygon[i]
			var b := polygon[(i + 1) % polygon.size()]
			var edge := b - a
			if edge.length() < 0.05:
				continue
			var normal := Vector3(-edge.y, 0.0, edge.x).normalized()
			var a0 := Vector3(a.x, 0.0, a.y)
			var b0 := Vector3(b.x, 0.0, b.y)
			var a1 := Vector3(a.x, height, a.y)
			var b1 := Vector3(b.x, height, b.y)
			for vertex in [a0, b0, b1, a0, b1, a1]:
				tool.set_normal(normal)
				tool.set_uv(Vector2(vertex.x * 0.15, vertex.y * 0.15))
				tool.add_vertex(vertex)
			triangle_count += 2
		# Facade details are a separate merged surface. The actual footprint,
		# roof, collision and section ownership above remain unchanged.
		if FacadeDetail.should_detail(building, height, polygon):
			var detail_seen := int(_built_per_material.get("facade_detail", 0))
			if detail_seen > 0 and detail_seen % 30 == 0:
				_advance("facade_detail")
			var detail_tool := _tool("facade_detail")
			var detail_vertices := FacadeDetail.append_building(detail_tool, polygon, height, building)
			if detail_vertices > 0:
				_built_per_material["facade_detail"] = detail_seen + 1
				facade_detail_vertices += detail_vertices
				facade_detail_buildings += 1
				triangle_count += detail_vertices / 3
		triangle_count += indices.size() / 3
		building_count += 1
		_log_building("built", String(building.get("id", "?")), idx, Vector2(polygon[0].x, polygon[0].y), material_name)
		if section_enabled:
			if _in_section(Vector2(polygon[0].x, polygon[0].y)):
				_stats["built"] = int(_stats.get("built", 0)) + 1
				if polygon[0].y > 30.0:
					_stats["built_north"] = int(_stats.get("built_north", 0)) + 1
	if OS.has_environment("OSM_BUILD_STATS"):
		# Written to a file and flushed per line, not printed: Godot block-buffers
		# stdout when it is redirected, so the last lines of a run are the ones that
		# go missing and the one line that matters is usually the last.
		var stats_line := "[stats] seen=%d built=%d built_north=%d section_skipped=%d section_skipped_north=%d short=%d tri=%d section_offset=%s size=%.0f" % [
			buildings.size(), int(_stats.get("built", 0)), int(_stats.get("built_north", 0)),
			int(_stats.get("section", 0)), int(_stats.get("section_north", 0)),
			int(_stats.get("short", 0)), int(_stats.get("tri", 0)), str(section_offset), section_size]
		print(stats_line)
		var f := FileAccess.open("/downloads/osm_stats.log", FileAccess.READ_WRITE)
		if f == null:
			f = FileAccess.open("/downloads/osm_stats.log", FileAccess.WRITE)
		else:
			f.seek_end()
		if f != null:
			f.store_line(stats_line)
			f.flush()
			f.close()
	return buildings.size()


## One static body per section, holding one shape per footprint or per convex
## piece of one. A body per building would be 194 bodies in a real tile and
## about 1,700 across a loaded ring, and the physics broadphase pays for every
## one of them; the shapes are the part that actually does the work.
##
## The body is a child of this builder, which is a child of the chunk, so
## collision is built when the section is built and freed when the section is
## freed: a body that outlived its geometry would be an invisible wall where a
## building used to be.
func _collision_body() -> StaticBody3D:
	var existing := get_node_or_null("DistrictCollision") as StaticBody3D
	if existing != null:
		return existing
	var body := StaticBody3D.new()
	body.name = "DistrictCollision"
	body.collision_layer = 1
	body.collision_mask = 1
	add_child(body)
	collision_bodies += 1
	return body


func _build_collision(polygon: PackedVector2Array, height: float) -> void:
	if polygon.size() < 3:
		return
	var pieces: Array = Geometry2D.decompose_polygon_in_convex(polygon)
	if pieces.is_empty() or pieces.size() > MAX_COLLISION_PIECES:
		# A convex hull is the fallback rather than nothing: a slightly wrong
		# wall beats a building you can walk through.
		pieces = [Geometry2D.convex_hull(polygon)]
	var body := _collision_body()
	for piece in pieces:
		var ring: PackedVector2Array = piece
		if ring.size() > 1 and ring[0].is_equal_approx(ring[ring.size() - 1]):
			ring.remove_at(ring.size() - 1)
		if ring.size() < 3:
			continue
		var points := PackedVector3Array()
		for point in ring:
			points.append(Vector3(point.x, 0.0, point.y))
			points.append(Vector3(point.x, height, point.y))
		var shape := ConvexPolygonShape3D.new()
		shape.points = points
		var node := CollisionShape3D.new()
		node.shape = shape
		body.add_child(node)
		collision_shapes += 1
		# A prism of an n-gon costs about four triangles a side pair, which is
		# what the convex decomposition charges the physics server.
		collision_triangles += 4 * ring.size()


## Per-building trail, flushed per line, so a budgeted build can be compared with
## the same section built in one call: which ids arrived, which came twice, and
## which never came at all.
static var _building_log: FileAccess = null

func _log_building(what: String, id: String, cursor: int, at: Vector2, material_name: String) -> void:
	if not OS.has_environment("OSM_BUILDING_LOG"):
		return
	if _building_log == null:
		_building_log = FileAccess.open("/downloads/osm_buildings.log", FileAccess.WRITE)
		if _building_log == null:
			return
	_building_log.store_line("%s %s cursor=%d at=%.1f,%.1f tool=%s" % [what, id, cursor, at.x, at.y, material_name])
	_building_log.flush()


func _commit() -> void:
	for key in _tools.keys():
		var tool: SurfaceTool = _tools[key]
		var mesh: ArrayMesh = tool.commit()
		if mesh == null or mesh.get_surface_count() == 0:
			continue
		var material_name := String(_tool_material[key])
		if not _materials.has(material_name):
			# Named, counted, and not drawn. The alternative is the default white
			# material, which is a silent fallback: the frame looks like a design
			# choice instead of a bug, and every building that picked this key is
			# wrong for as long as nobody notices.
			push_error("[osm] missing material '%s' for mesh %s in district %s" % [
				material_name, key, String(_data.get("id", "?"))])
			missing_materials += 1
			continue
		mesh.surface_set_material(0, _materials[material_name])
		var node := MeshInstance3D.new()
		node.name = "Osm_%s" % key
		node.mesh = mesh
		add_child(node)
		draw_calls += 1
