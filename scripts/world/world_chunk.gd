class_name WorldChunk
extends Node3D

## One 1024 m x 1024 m piece of Egypt.
##
## A chunk is generated from its integer coordinates and the world seed, so it
## is identical every time it is built and can be thrown away and rebuilt
## without any saved state. Three detail tiers exist:
##
##   DETAIL  - real heightfield terrain, a road cross, and buildings drawn with
##             MultiMesh (near mesh + flat far mesh, switched by distance).
##   COARSE  - one flat quad plus a handful of flat building slabs. No roads.
##   STANDIN - one flat quad. The cheapest thing that still reads as ground.
##
## Buildings are never individual nodes: each tier draws all of its buildings
## through a MultiMesh, so a chunk costs a couple of draw calls, not dozens.

enum Lod { DETAIL = 0, COARSE = 1, STANDIN = 2 }

const Geo := preload("res://scripts/world/geo_project.gd")
const DistrictBuilderScript := preload("res://scripts/district/district_builder.gd")
const OsmDistrictScript := preload("res://scripts/district/osm_district.gd")
const DISTRICT_FONT_PATH := "res://assets/fonts/NotoSansArabic-Regular.ttf"
const TileNoiseLib := preload("res://scripts/world/tile_noise.gd")
const StreetContentScript := preload("res://scripts/district/street_content.gd")

const TILE_SIZE := 1024.0
const DETAIL_CELLS := 24
const ROAD_HALF_WIDTH := 14.0
## How far the road surface sits above the terrain it is sampled from. Enough to
## keep the two coplanar surfaces out of each other's depth values at a distance,
## small enough that the road is still on the ground.
const ROAD_LIFT := 0.2
## How close a procedural building box may be drawn. Inside this it is never drawn,
## whatever is loaded: at that range a box with no windows is visibly wrong, and a
## rule that does not consult load state cannot fall through to whichever check
## happens to run first when a district section is still building.
const PROXY_NEAR_RADIUS_M := 400.0
## Terrain sits above the far-land plate and well above the sea plane, which
## keeps the three ground layers from z-fighting at long range.
const GROUND_OFFSET := 0.0
## scripts/player.gd lifts its visual capsule by this much so the feet meet the
## road surface; authored districts are built at the same height for the same reason.
const FOOT_STAND_OFFSET := 0.12

static var _material_cache: Dictionary = {}

var coords := Vector2i.ZERO
var lod: int = Lod.STANDIN
var building_lod: int = -1
var triangle_count: int = 0
var building_count: int = 0
var build_usec: int = 0
## Where the last build's time went, in milliseconds, part by part. The spawn
## freeze was found with this: _build_detail on a chunk with no district data cost
## 3.5 s, and the breakdown named the part instead of the tier.
var part_ms: Dictionary = {}
## How much this chunk's terrain is pulled flat toward an authored district, from
## 0 (none) to 1 (it is one). Computed once per build: it depends only on the
## chunk's coordinates and the district set, and asking for it per height sample
## walked every district tile in the world - 625 samples x 19,000 tiles on the
## terrain surface, which was 2.4 s of the Delta's spawn freeze.
var _flatten: float = -1.0
## How much of a district section one call may build. Set by the streamer.
var district_step_usec: int = 0
## A section too big for one frame is finished over several. The chunk reports
## pending_district until the last piece is committed, and the builder is only
## attached then, so nothing pops in half-built.
var pending_district: bool = false
## A section can be prepared without being started: the streamer allows one
## section start per frame, because the setup (materials, ground plate, and the
## bucket pass over every footprint and road segment) is not inside the slice
## budget. Prepared sections wait in the streamer's incomplete queue and are
## started one per frame, so the frame that first asks for a district pays for one
## district and never for twenty-five.
var _pending_started: bool = true
var _pending_font: Font = null
var _pending_builder = null
var _pending_section_id := ""
var _pending_data: Dictionary = {}


## True when this chunk holds a prepared section that has not paid its setup yet.
func needs_section_start() -> bool:
	return _pending_builder != null and not _pending_started


func step_district(budget_usec: int) -> bool:
	if _pending_builder == null:
		return true
	if not _pending_started:
		_pending_started = true
		_pending_builder.begin_build(_pending_data, GROUND_OFFSET + FOOT_STAND_OFFSET, _pending_font)
	if _pending_builder.step_build(budget_usec):
		_finish_district()
		return true
	return false


func _finish_district() -> void:
	var builder = _pending_builder
	add_child(builder)
	if districts != null and districts.has_method("note_section_loaded"):
		districts.note_section_loaded(_pending_section_id)
	triangle_count = builder.triangle_count
	building_count = builder.building_count
	district_buildings = builder.building_count
	district_signs = builder.sign_count
	district_batches = builder.batch_count
	district_landmarks = builder.landmark_count
	ground_color = Color(String(_pending_data.get("palette", {}).get("pavement", "#cdc5b4")))
	building_lod = 0
	_pending_builder = null
	_pending_data = {}
	pending_district = false
var region_id: String = ""
var biome: String = "desert"
var ground_color := Color("#c9b98f")
var world_seed: int = 0
var districts = null
var district_id: String = ""
var district_signs: int = 0
var district_batches: int = 0
var district_buildings: int = 0
var district_landmarks: int = 0
var district_has_font: bool = false
## Which part of build() the time went to, so the worst chunk can be named.
var build_part: String = ""

var _building_near: MultiMeshInstance3D = null
var _building_far: MultiMeshInstance3D = null
## Where each proxy instance sits, in this chunk's local metres. The near-radius
## rule needs the distance to the nearest box, not to the tile centre: a player
## standing near a tile edge is 500 m from the centre of the tile he is standing
## in and 120 m from a box inside it, which is how a placeholder box came to be
## drawn close to the camera in empty land.
var _proxy_centres: PackedVector3Array = PackedVector3Array()
## Set by set_proxy_visible and applied by set_building_lod as well, so the two
## rules cannot undo each other depending on which happens to run last.
var _proxy_hidden: bool = false


func build(p_coords: Vector2i, p_world_seed: int, region: Dictionary, lod_level: int, start_section: bool = true) -> void:
	var started := Time.get_ticks_usec()
	coords = p_coords
	world_seed = p_world_seed
	# A tile is built as a district section, not as a whole district. For the two
	# single-tile districts in the tree the section is the whole district at
	# offset zero, so nothing about them changes.
	if districts != null and districts.has_section(p_coords):
		_build_district(p_coords, p_world_seed, districts.section_for(p_coords), start_section)
		build_usec = Time.get_ticks_usec() - started
		build_part = "district"
		return
	lod = lod_level
	region_id = String(region.get("id", "unknown"))
	biome = String(region.get("biome", "desert"))
	ground_color = Color(String(region.get("color", "#c9b98f")))
	var amplitude := float(region.get("terrain_amplitude_m", 6.0))
	var density := float(region.get("building_density", 0.2))
	_flatten = _compute_district_flatten()
	var rng := RandomNumberGenerator.new()
	rng.seed = TileNoiseLib.hash_int(p_world_seed, p_coords.x, p_coords.y) & 0x7FFFFFFF
	triangle_count = 0
	building_count = 0
	match lod:
		Lod.DETAIL:
			_build_detail(rng, amplitude, density)
			build_part = "detail"
		Lod.COARSE:
			_build_coarse(rng, amplitude, density)
			build_part = "coarse"
		_:
			_build_standin(amplitude)
			build_part = "standin"
	build_usec = Time.get_ticks_usec() - started


## Whether this chunk's procedural buildings are a placeholder that should not be
## drawn: they are, for any tile whose district section is streamed (the district
## draws its own geometry) and for any proxy box inside PROXY_NEAR_RADIUS_M.
## `distance_m` is the distance to the nearest proxy box, from
## nearest_proxy_distance(); passing the tile centre instead is what drew boxes
## 120 m from the camera.
func set_proxy_visible(distance_m: float, district_streamed: bool) -> void:
	_proxy_hidden = district_streamed or distance_m <= PROXY_NEAR_RADIUS_M
	_apply_proxy_visibility()


## Distance from a world point to the nearest procedural box this chunk draws,
## INF when the chunk holds no boxes. Horizontal only: a placeholder is drawn or
## hidden by how close it is on the ground, not by how high the player is.
func nearest_proxy_distance(from: Vector3) -> float:
	var nearest := INF
	var origin := global_position
	for centre in _proxy_centres:
		var d := Vector2(from.x - (origin.x + centre.x), from.z - (origin.z + centre.z)).length()
		nearest = minf(nearest, d)
	return nearest


## The one place proxy visibility is decided, so the near/far building LOD and
## the near-radius rule cannot disagree.
func _apply_proxy_visibility() -> void:
	if is_instance_valid(_building_near):
		_building_near.visible = (not _proxy_hidden) and building_lod == 0
	if is_instance_valid(_building_far):
		_building_far.visible = (not _proxy_hidden) and building_lod == 1


## True when the procedural buildings are currently drawn.
func proxy_visible() -> bool:
	return (_building_near != null and _building_near.visible) \
		or (_building_far != null and _building_far.visible)


## Distance-based building LOD. 0 = full box mesh, 1 = flat slab.
func set_building_lod(level: int) -> void:
	if level == building_lod:
		return
	building_lod = level
	_apply_proxy_visibility()


func _build_district(p_coords: Vector2i, p_world_seed: int, section: Dictionary, start_section: bool = true) -> void:
	# The payload is loaded on demand and released when the last section using it
	# is freed, so a city does not hold every district's JSON in memory.
	var district_data: Dictionary = districts.load_district(String(section.get("id", ""))) if districts.has_method("load_district") else section.get("district", {})
	if district_data.is_empty():
		push_error("district %s could not be loaded for tile %s" % [String(section.get("id", "?")), str(p_coords)])
		return
	var offset: Vector2 = section.get("offset_m", Vector2.ZERO)
	lod = Lod.DETAIL
	world_seed = p_world_seed
	coords = p_coords
	district_id = String(district_data.get("id", "district"))
	region_id = district_id
	biome = "district"
	triangle_count = 0
	building_count = 0
	# The district names its builder. No content sniffing: a guess that works for
	# two kinds of district loads the wrong builder for the third, and there is
	# already a third kind in the tree.
	var builder
	match String(district_data.get("builder", "")):
		"corniche":
			builder = DistrictBuilderScript.new()
		"osm":
			builder = OsmDistrictScript.new()
		_:
			push_error("district %s names no known builder (%s)" % [
				String(district_data.get("id", "?")), str(district_data.get("builder"))])
			return
	builder.name = "District"
	var font: Font = null
	if ResourceLoader.exists(DISTRICT_FONT_PATH):
		font = load(DISTRICT_FONT_PATH)
	district_has_font = font != null
	# Section-capable builders must be sectioned even when a district occupies
	# only one tile: its exact geographic anchor is generally not the tile
	# centre, so the one section still needs a non-zero offset. The builder is
	# translated back by that offset so local (0, 0) lands on its real anchor.
	# Non-section builders (the authored Corniche blockout) keep their existing
	# zero-offset, home-tile behaviour.
	var section_capable: bool = builder.has_method("supports_sections") and builder.supports_sections()
	if section_capable:
		builder.set_section(offset, TILE_SIZE)
		builder.position = Vector3(-offset.x, 0.0, -offset.y)
	elif offset != Vector2.ZERO:
		push_error("district %s has a non-zero section offset but builder %s cannot build sections" % [
			district_id, String(district_data.get("builder", "?"))])
	_pending_builder = builder
	_pending_section_id = String(section.get("id", ""))
	_pending_data = district_data
	_pending_font = font
	_pending_started = start_section
	if not start_section:
		pending_district = true
		return
	builder.begin_build(district_data, GROUND_OFFSET + FOOT_STAND_OFFSET, font)
	# One step here pays for the setup and the first slice; the rest lands in the
	# next frames through step_district. With a budget of 0 it finishes now, which
	# is what the probes and the tests get.
	if builder.step_build(district_step_usec):
		_finish_district()
	else:
		pending_district = true


func lod_name() -> String:
	match lod:
		Lod.DETAIL:
			return "DETAIL"
		Lod.COARSE:
			return "COARSE"
		_:
			return "STANDIN"


# --- generation -------------------------------------------------------------

func _build_detail(rng: RandomNumberGenerator, amplitude: float, density: float) -> void:
	part_ms = {}
	var t := Time.get_ticks_usec()
	_add_terrain_surface(DETAIL_CELLS, amplitude)
	part_ms["terrain"] = float(Time.get_ticks_usec() - t) / 1000.0
	t = Time.get_ticks_usec()
	_add_roads(amplitude)
	part_ms["roads"] = float(Time.get_ticks_usec() - t) / 1000.0
	t = Time.get_ticks_usec()

	var target := int(round(lerpf(8.0, 34.0, clampf(density, 0.0, 1.0))))
	var near: Array = []
	var far: Array = []
	var cell := TILE_SIZE / 4.0
	for gx in range(4):
		if near.size() >= target:
			break
		for gz in range(4):
			if near.size() >= target:
				break
			var cx := -TILE_SIZE * 0.5 + cell * (float(gx) + 0.5)
			var cz := -TILE_SIZE * 0.5 + cell * (float(gz) + 0.5)
			# Keep the road cross clear.
			if absf(cx) < ROAD_HALF_WIDTH + 30.0 or absf(cz) < ROAD_HALF_WIDTH + 30.0:
				continue
			if rng.randf() > clampf(density, 0.05, 1.0):
				continue
			var width := rng.randf_range(38.0, 88.0)
			var depth := rng.randf_range(38.0, 88.0)
			var height := rng.randf_range(12.0, 74.0) * lerpf(0.6, 1.4, density)
			var jitter_x := rng.randf_range(-cell * 0.22, cell * 0.22)
			var jitter_z := rng.randf_range(-cell * 0.22, cell * 0.22)
			var px := cx + jitter_x
			var pz := cz + jitter_z
			var ground := _height_at(px, pz, amplitude)
			near.append(Transform3D(
				Basis.from_scale(Vector3(width, height, depth)),
				Vector3(px, ground + height * 0.5, pz)
			))
			far.append(Transform3D(
				Basis.from_scale(Vector3(width, 7.0, depth)),
				Vector3(px, ground + 3.5, pz)
			))
	part_ms["buildings"] = float(Time.get_ticks_usec() - t) / 1000.0
	building_count = near.size()
	for transform in near:
		_proxy_centres.append(transform.origin)
	if building_count > 0:
		var box := BoxMesh.new()
		box.size = Vector3.ONE
		_building_near = _make_multimesh(box, near, Color("#cfc6b6"))
		_building_near.name = "BuildingsNear"
		add_child(_building_near)
		_building_far = _make_multimesh(box, far, Color("#b6ab98"))
		_building_far.name = "BuildingsFar"
		_building_far.visible = false
		add_child(_building_far)
		building_lod = 0
		triangle_count += building_count * 12


func _build_coarse(rng: RandomNumberGenerator, amplitude: float, density: float) -> void:
	_add_flat_ground_patch(amplitude)
	var slabs: Array = []
	var target := int(round(lerpf(2.0, 10.0, clampf(density, 0.0, 1.0))))
	for i in range(target):
		var px := rng.randf_range(-TILE_SIZE * 0.42, TILE_SIZE * 0.42)
		var pz := rng.randf_range(-TILE_SIZE * 0.42, TILE_SIZE * 0.42)
		var ground := _height_at(px, pz, amplitude)
		slabs.append(Transform3D(
			Basis.from_scale(Vector3(rng.randf_range(60.0, 120.0), 7.0, rng.randf_range(60.0, 120.0))),
			Vector3(px, ground + 3.5, pz)
		))
	building_count = slabs.size()
	for transform in slabs:
		_proxy_centres.append(transform.origin)
	if building_count > 0:
		var box := BoxMesh.new()
		box.size = Vector3.ONE
		_building_far = _make_multimesh(box, slabs, Color("#b6ab98"))
		_building_far.name = "BuildingsFar"
		add_child(_building_far)
		building_lod = 1
		triangle_count += building_count * 12


func _build_standin(amplitude: float) -> void:
	_add_flat_ground_patch(amplitude)


# --- mesh helpers -----------------------------------------------------------

func _add_terrain_surface(cells: int, amplitude: float) -> void:
	var side := cells + 1
	var step := TILE_SIZE / float(cells)
	var half := TILE_SIZE * 0.5
	var heights := PackedFloat32Array()
	heights.resize(side * side)
	var vertices := PackedVector3Array()
	vertices.resize(side * side)
	for iz in range(side):
		for ix in range(side):
			var lx := -half + float(ix) * step
			var lz := -half + float(iz) * step
			var h := _height_at(lx, lz, amplitude)
			heights[iz * side + ix] = h
			vertices[iz * side + ix] = Vector3(lx, h, lz)

	var normals := PackedVector3Array()
	normals.resize(side * side)
	for iz in range(side):
		for ix in range(side):
			var h_left := heights[iz * side + maxi(ix - 1, 0)]
			var h_right := heights[iz * side + mini(ix + 1, cells)]
			var h_back := heights[maxi(iz - 1, 0) * side + ix]
			var h_front := heights[mini(iz + 1, cells) * side + ix]
			normals[iz * side + ix] = Vector3(h_left - h_right, 2.0 * step, h_back - h_front).normalized()

	var indices := PackedInt32Array()
	for iz in range(cells):
		for ix in range(cells):
			var a := iz * side + ix
			var b := a + 1
			var c := a + side
			var d := c + 1
			indices.append_array([a, b, c, b, d, c])

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var node := MeshInstance3D.new()
	node.name = "Terrain"
	node.mesh = mesh
	node.material_override = _ground_material(ground_color, false)
	add_child(node)
	triangle_count += cells * cells * 2


func _add_flat_ground_patch(amplitude: float = 0.0) -> void:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(TILE_SIZE, TILE_SIZE)
	var node := MeshInstance3D.new()
	node.name = "Ground"
	node.mesh = mesh
	node.position = Vector3(0.0, _tile_mean_height(amplitude), 0.0)
	node.material_override = _ground_material(ground_color, false)
	add_child(node)
	triangle_count += 2


func _add_roads(amplitude: float) -> void:
	# The road is a surface on the ground, not a slab above it. It used to be two
	# 1024 m x 0.6 m boxes parked at the tile's mean height: on a rolling
	# heightfield that is a flat plate which floats above the ground and cuts
	# through it at the high points. In this tile (23,-445) the plate sits at
	# -5.27 m while the terrain runs -8.80 to -5.39 m, so it hovers up to 3.4 m
	# over the ground for its whole kilometre. At eye height, looking along it,
	# that plate reads as a black wedge running from the bottom of the frame to
	# the horizon - the defect Omar reported. Sampling the strip from the terrain
	# surface itself puts the road back on the ground it belongs to.
	# The same asphalt the authored districts draw, not a flat near-black tint. A
	# horizontal face under this project's sun (14 degrees above the horizon) gets
	# a quarter of the light a slope does, and #2a2f36 then renders at about 5% of
	# white: a road that reads as a black wedge rather than as a road. The
	# procedural tile is a placeholder, but its surface set should be the city's.
	# Anisotropic filtering stays off: this project lost two rounds to it on large
	# ground surfaces (docs/world-plan.md, "Traps").
	var asphalt := StreetContentScript.surface_material(
		"asphalt", Vector2(1.0 / 8.0, 1.0 / 8.0), 0.6, false)
	for axis in range(2):
		var node := MeshInstance3D.new()
		node.name = "RoadNS" if axis == 0 else "RoadEW"
		var mesh := _road_strip_mesh(axis, amplitude)
		node.mesh = mesh
		node.material_override = asphalt
		add_child(node)
		# Count the triangles the strip actually holds instead of a formula that has
		# to be kept in step with it: the formula here was twice the real number and
		# nothing compared it against the meshes.
		triangle_count += int(mesh.get_faces().size() / 3)


## One road of the cross as a strip that follows the terrain. `axis` 0 runs north
## to south, 1 runs east to west. Sampled on the terrain's own grid lines along
## the road and across it (the cross-section is narrow enough that at most one
## grid line falls inside it), so every vertex lies on the surface the terrain
## mesh draws and the strip cannot hover or sink.
func _road_strip_mesh(axis: int, amplitude: float) -> ArrayMesh:
	var step := TILE_SIZE / float(DETAIL_CELLS)
	var half := TILE_SIZE * 0.5
	var across := PackedFloat32Array()
	across.append(-ROAD_HALF_WIDTH)
	for k in range(DETAIL_CELLS + 1):
		var line := -half + float(k) * step
		if line > -ROAD_HALF_WIDTH + 0.001 and line < ROAD_HALF_WIDTH - 0.001:
			across.append(line)
	across.append(ROAD_HALF_WIDTH)
	var rows := across.size()
	var columns := DETAIL_CELLS + 1

	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in range(columns):
		var along := -half + float(i) * step
		for j in range(rows):
			var x := along if axis == 1 else across[j]
			var z := across[j] if axis == 1 else along
			vertices.append(Vector3(x, _terrain_surface_height(x, z, amplitude) + ROAD_LIFT, z))
			normals.append(Vector3.UP)
			# The road material carries no texture; the uv is the world position in
			# metres so a later road texture tiles with the ground it sits on.
			uvs.append(Vector2(x, z))
	for i in range(columns - 1):
		for j in range(rows - 1):
			var a := i * rows + j
			var b := a + 1
			var c := a + rows
			var d := c + 1
			indices.append_array([a, c, b, b, c, d])

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Height of the surface the terrain mesh actually draws at a local point: the
## same 24 x 24 grid and the same two triangles per cell as _add_terrain_surface,
## so a road vertex lands exactly on the ground instead of on the smooth noise
## function underneath it. The cell is split a-b-c / b-d-c, so the diagonal is
## u + v = 1.
func _terrain_surface_height(local_x: float, local_z: float, amplitude: float) -> float:
	var step := TILE_SIZE / float(DETAIL_CELLS)
	var half := TILE_SIZE * 0.5
	var fx := (local_x + half) / step
	var fz := (local_z + half) / step
	var ix := clampi(int(floor(fx)), 0, DETAIL_CELLS - 1)
	var iz := clampi(int(floor(fz)), 0, DETAIL_CELLS - 1)
	var u := clampf(fx - float(ix), 0.0, 1.0)
	var v := clampf(fz - float(iz), 0.0, 1.0)
	var x0 := -half + float(ix) * step
	var z0 := -half + float(iz) * step
	var h00 := _height_at(x0, z0, amplitude)
	var h10 := _height_at(x0 + step, z0, amplitude)
	var h01 := _height_at(x0, z0 + step, amplitude)
	var h11 := _height_at(x0 + step, z0 + step, amplitude)
	if u + v <= 1.0:
		return h00 + (h10 - h00) * u + (h01 - h00) * v
	return h11 + (h01 - h11) * (1.0 - u) + (h10 - h11) * (1.0 - v)


func _make_multimesh(mesh: Mesh, transforms: Array, color: Color) -> MultiMeshInstance3D:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	for i in range(transforms.size()):
		multimesh.set_instance_transform(i, transforms[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = multimesh
	node.material_override = _ground_material(color, true)
	return node


static func _ground_material(color: Color, cull_disabled: bool) -> StandardMaterial3D:
	var key := "%s|%s" % [color.to_html(), str(cull_disabled)]
	if _material_cache.has(key):
		return _material_cache[key]
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.92
	if not cull_disabled:
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material_cache[key] = material
	return material


# --- geometry ---------------------------------------------------------------

func world_origin() -> Vector3:
	return Vector3((float(coords.x) + 0.5) * TILE_SIZE, 0.0, (float(coords.y) + 0.5) * TILE_SIZE)


func _height_at(local_x: float, local_z: float, amplitude: float) -> float:
	var origin := world_origin()
	var wx := origin.x + local_x
	var wz := origin.z + local_z
	var broad := (TileNoiseLib.fbm(world_seed, wx / 9000.0, wz / 9000.0, 2) - 0.5) * 70.0
	var fine := (TileNoiseLib.fbm(world_seed + 7717, wx / 700.0, wz / 700.0, 3) - 0.5) * amplitude * 2.0
	var height := broad + fine + GROUND_OFFSET
	# Authored districts are built flat, so the ring of generated tiles around
	# one is pulled toward the same height. Without this the district sits in a
	# hole or under a step of procedural terrain.
	var blend := _district_flatten()
	if blend > 0.0:
		height = lerpf(height, GROUND_OFFSET, blend)
	return height


func _district_flatten() -> float:
	if _flatten >= 0.0:
		return _flatten
	_flatten = _compute_district_flatten()
	return _flatten


func _compute_district_flatten() -> float:
	if districts == null or districts.by_tile.is_empty():
		return 0.0
	var best := 0.0
	# Every tile a district covers, not only the tile it is built from: a district
	# spanning several tiles needs the ground flattened around all of them or the
	# procedural terrain steps up through its outer sections.
	var district_tiles: Array = districts.covered_tiles() if districts.has_method("covered_tiles") else districts.by_tile.keys()
	for district_coords in district_tiles:
		var distance: int = maxi(absi(district_coords.x - coords.x), absi(district_coords.y - coords.y))
		if distance == 0:
			return 1.0
		if distance <= 1:
			best = maxf(best, 1.0)
		elif distance == 2:
			best = maxf(best, 0.75)
		elif distance == 3:
			best = maxf(best, 0.35)
	return best


func _tile_mean_height(amplitude: float) -> float:
	var half := TILE_SIZE * 0.5
	var total := 0.0
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			total += _height_at(sx * half, sz * half, amplitude)
	return total / 4.0
