class_name DistrictBuilder
extends Node3D

## Builds one authored district out of primitives and generated textures.
##
## Nothing here is a downloaded model or a traced map. Facade textures are drawn
## pixel by pixel at load time, signage is real Arabic text shaped by the
## engine's text server, and every repeated element is a MultiMesh so the whole
## district costs a couple of dozen draw calls.
##
## Layout, local to the tile centre: +X east, +Z south, sea to the north.

const TILE_SIZE := 1024.0
## The shared street content: the same CC0 PBR sets and prop catalogue the demo
## street uses, so the streamed district and the demo cannot drift apart.
const Content := preload("res://scripts/district/street_content.gd")
const CornicheWater := preload("res://scripts/district/corniche_water_surface.gd")
## Today's values are the fallback: a district JSON that says nothing about its
## street section builds exactly as it did before, and a district that does say
## something gets that section instead. Same for the typology below.
const DEFAULT_SEA_EDGE := -455.0        ## where the water meets the quay
const DEFAULT_PROMENADE_SOUTH := -428.0
const DEFAULT_CORNICHE_ROAD_SOUTH := -402.0
const DEFAULT_PAVEMENT_SOUTH := -389.0
const DEFAULT_FLOORS := Vector2i(4, 7)
const DEFAULT_FLOOR_HEIGHT := 3.1
const DEFAULT_WIDTH := Vector2(17.0, 26.0)
const DEFAULT_SPACING := Vector2(16.0, 34.0)

var sea_edge: float = DEFAULT_SEA_EDGE
var promenade_south: float = DEFAULT_PROMENADE_SOUTH
var corniche_road_south: float = DEFAULT_CORNICHE_ROAD_SOUTH
var pavement_south: float = DEFAULT_PAVEMENT_SOUTH
var floors_range: Vector2i = DEFAULT_FLOORS
var floor_height: float = DEFAULT_FLOOR_HEIGHT
var width_range: Vector2 = DEFAULT_WIDTH
var spacing_range: Vector2 = DEFAULT_SPACING

var data: Dictionary = {}
var palette: Dictionary = {}
var base_y: float = 0.0
var triangle_count: int = 0
var building_count: int = 0
var sign_count: int = 0
var batch_count: int = 0
var landmark_count: int = 0
var details: Dictionary = {}
## Collision, counted so a district's cost can be asserted rather than admired.
## Every building is an axis-aligned or yawed box, so one box shape each is the
## whole answer here: there are no L-shaped footprints on this street, which is
## the case osm_district has to decompose for.
var collision_shapes: int = 0
var collision_landmark_shapes: int = 0
var collision_prop_shapes: int = 0
## Every prop that got a shape, so a test can probe the props that exist rather
## than positions guessed from the placement code.
var prop_boxes: Array = []
var collision_triangles: int = 0
var collision_bodies: int = 0
## The boxes the buildings were drawn as, in world space, so a test can compare
## the collision against the geometry rather than against itself.
var building_boxes: Array = []
## Box shapes are shared by size: 346 buildings come from a handful of distinct
## sizes, and creating a new shape resource per building is most of what the
## collision pass costs.
var _shape_cache: Dictionary = {}

var _batches: Dictionary = {}
var _font: Font = null
var _rng := RandomNumberGenerator.new()
var _shop_index := 0
var _static_box: BoxMesh = null
var _textures: Dictionary = {}
## Which batches cast a shadow. Data, not a hardcoded exclusion: a district JSON
## can carry `shadow_policy.casting`, and the default below is the policy that
## was measured to be worth it - buildings and palms cast, street furniture does
## not. Shadows on furniture are a look, so the look's owner decides.
const DEFAULT_SHADOW_CASTERS := ["Buildings", "Palms"]
var shadow_casters: Array = DEFAULT_SHADOW_CASTERS


func build(district_data: Dictionary, ground_y: float, font: Font) -> void:
	data = district_data
	palette = data.get("palette", {})
	_read_section()
	var policy: Dictionary = data.get("shadow_policy", {})
	shadow_casters = policy.get("casting", DEFAULT_SHADOW_CASTERS)
	base_y = ground_y
	_font = font
	_rng.seed = 424242
	_shop_index = 0
	if _static_box == null:
		_static_box = BoxMesh.new()
		_static_box.size = Vector3.ONE

	var t0 := Time.get_ticks_usec()
	_build_sea()
	var t1 := Time.get_ticks_usec()
	_build_ground()
	_build_promenade()
	_build_corniche_road()
	var t2 := Time.get_ticks_usec()
	_build_blocks()
	var t3 := Time.get_ticks_usec()
	_build_landmarks()
	var t4 := Time.get_ticks_usec()
	_flush()
	var t5 := Time.get_ticks_usec()
	if OS.has_environment("DISTRICT_TIMING"):
		print("[timing] sea=%.0f ground+road=%.0f blocks=%.0f landmarks=%.0f flush=%.0f ms" % [
			float(t1 - t0) / 1000.0, float(t2 - t1) / 1000.0, float(t3 - t2) / 1000.0,
			float(t4 - t3) / 1000.0, float(t5 - t4) / 1000.0])


# ---------------------------------------------------------------- helpers

func _add(key: String, mesh: Mesh, xform: Transform3D, color: Color, tris: int) -> void:
	if not _batches.has(key):
		_batches[key] = {"mesh": mesh, "xforms": [], "colors": [], "tris": tris, "texture": null, "emissive": 0.0}
	var batch: Dictionary = _batches[key]
	batch["xforms"].append(xform)
	batch["colors"].append(color)


func _box(key: String, centre: Vector3, size: Vector3, color: Color, yaw: float = 0.0) -> void:
	var basis := Basis(Vector3.UP, yaw).scaled(size)
	_add(key, _static_box, Transform3D(basis, centre + Vector3(0.0, base_y, 0.0)), color, 12)


## A single textured slab: road, pavement, promenade. Its own node so the texture
## can tile at the right scale instead of stretching once across 1 km.
func _slab(node_name: String, centre: Vector3, size: Vector3, texture: Texture2D, uv_scale: Vector2, color: Color, roughness: float = 0.95) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	node.position = centre + Vector3(0.0, base_y, 0.0)
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.albedo_texture = texture
	material.uv1_scale = Vector3(uv_scale.x, uv_scale.y, 1.0)
	material.roughness = roughness
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	triangle_count += 12


## A slab surfaced with one of the shared CC0 PBR sets (asphalt, pavement) from
## scripts/district/street_content.gd, so road and pavement here are the same
## materials as the demo street's.
func _slab_pbr(node_name: String, centre: Vector3, size: Vector3, set_name: String,
		uv_scale: Vector2, normal_strength: float = 0.85) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	node.position = centre + Vector3(0.0, base_y, 0.0)
	node.material_override = Content.surface_material(set_name, uv_scale, normal_strength)
	# Ground surfaces cast nothing anyone can see - the buildings cast onto them -
	# and on a phone every shadow pass is another draw call.
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	triangle_count += 12


## Street section and typology, from the district JSON when it has them and
## from the constants above when it does not.
func _read_section() -> void:
	var section: Dictionary = data.get("street_section", {})
	sea_edge = float(section.get("sea_edge_z", DEFAULT_SEA_EDGE))
	promenade_south = float(section.get("promenade_south_z", DEFAULT_PROMENADE_SOUTH))
	corniche_road_south = float(section.get("road_south_z", DEFAULT_CORNICHE_ROAD_SOUTH))
	pavement_south = float(section.get("pavement_south_z", DEFAULT_PAVEMENT_SOUTH))
	var typology: Dictionary = data.get("typology", {})
	var floors: Array = typology.get("floors", [DEFAULT_FLOORS.x, DEFAULT_FLOORS.y])
	if floors.size() == 2:
		floors_range = Vector2i(int(floors[0]), int(floors[1]))
	floor_height = float(typology.get("floor_height_m", DEFAULT_FLOOR_HEIGHT))
	var widths: Array = typology.get("building_width_m", [DEFAULT_WIDTH.x, DEFAULT_WIDTH.y])
	if widths.size() == 2:
		width_range = Vector2(float(widths[0]), float(widths[1]))
	var spacing: Array = typology.get("building_spacing_m", [DEFAULT_SPACING.x, DEFAULT_SPACING.y])
	if spacing.size() == 2:
		spacing_range = Vector2(float(spacing[0]), float(spacing[1]))


## True when this batch's name starts with one of the district's shadow casters.
func _casts_shadow(batch_name: String) -> bool:
	for prefix in shadow_casters:
		if batch_name.begins_with(String(prefix)):
			return true
	return false


func _flush() -> void:
	for key in _batches.keys():
		var batch: Dictionary = _batches[key]
		var xforms: Array = batch["xforms"]
		if xforms.is_empty():
			continue
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = true
		multimesh.mesh = batch["mesh"]
		multimesh.instance_count = xforms.size()
		var colors: Array = batch["colors"]
		for i in range(xforms.size()):
			multimesh.set_instance_transform(i, xforms[i])
			multimesh.set_instance_color(i, colors[i])
		var node := MultiMeshInstance3D.new()
		node.name = key
		node.multimesh = multimesh
		node.material_override = _material_for(batch)
		if not _casts_shadow(key):
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		triangle_count += int(batch["tris"]) * xforms.size()
		batch_count += 1


func _material_for(batch: Dictionary) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.85
	if batch["texture"] != null:
		material.albedo_texture = batch["texture"]
	if float(batch["emissive"]) > 0.0:
		material.emission_enabled = true
		material.emission = Color("#ffd9a0")
		material.emission_energy_multiplier = float(batch["emissive"])
	return material


func _color(name: String, fallback: String = "#cccccc") -> Color:
	return Color(String(palette.get(name, fallback)))


func _wall_color() -> Color:
	var walls: Array = palette.get("walls", ["#e9ddc4"])
	return Color(String(walls[_rng.randi_range(0, walls.size() - 1)]))


# ---------------------------------------------------------------- textures

## Patchy noise used as asphalt wear, concrete stain and sea ripple.
## Procedural surfaces are deterministic and identical for every district, so the
## cache is static: the second district built in a session reuses them instead of
## spending another two seconds generating the same pixels.
static var _noise_cache: Dictionary = {}


func _noise_texture(base: Color, strength: float, size: int = 256, seed_value: int = 7, lines: int = 0) -> ImageTexture:
	var key := "%s|%.2f|%d|%d|%d" % [base.to_html(), strength, size, seed_value, lines]
	if _noise_cache.has(key):
		return _noise_cache[key]
	if _textures.has(key):
		return _textures[key]
	var image := Image.create(size, size, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	# Coarse blotches, then per-pixel grain, so it never reads as a flat colour.
	# The blotch field is soft and low-frequency, so it is computed on a quarter-
	# size grid and scaled up: the same look for a sixteenth of the work. Doing it
	# per pixel cost two seconds on the first district of a session.
	var coarse := maxi(4, size / 4)
	var blotches: Array = []
	for i in range(24):
		blotches.append(Vector3(rng.randf() * float(size), rng.randf() * float(size), rng.randf_range(8.0, 34.0)))
	var field := Image.create(coarse, coarse, false, Image.FORMAT_RGB8)
	for cy in range(coarse):
		for cx in range(coarse):
			var x := float(cx) * float(size) / float(coarse)
			var y := float(cy) * float(size) / float(coarse)
			var value := 1.0
			for blotch in blotches:
				var dx: float = fposmod(x - blotch.x + float(size) * 0.5, float(size)) - float(size) * 0.5
				var dy: float = fposmod(y - blotch.y + float(size) * 0.5, float(size)) - float(size) * 0.5
				var d := sqrt(dx * dx + dy * dy)
				if d < blotch.z:
					value -= (1.0 - d / blotch.z) * 0.10 * strength
			field.set_pixel(cx, cy, Color(value, value, value))
	field.resize(size, size, Image.INTERPOLATE_BILINEAR)
	for y in range(size):
		for x in range(size):
			var value := field.get_pixel(x, y).r
			value += rng.randf_range(-0.05, 0.05) * strength
			image.set_pixel(x, y, Color(base.r * value, base.g * value, base.b * value))
	if lines > 0:
		var step := size / lines
		for i in range(lines + 1):
			for x in range(size):
				var y0: int = mini(i * step, size - 1)
				var c := image.get_pixel(x, y0)
				image.set_pixel(x, y0, c.darkened(0.35))
			for y in range(size):
				var x0: int = mini(i * step, size - 1)
				var c2 := image.get_pixel(x0, y)
				image.set_pixel(x0, y, c2.darkened(0.30))
	var texture := ImageTexture.create_from_image(image)
	_textures[key] = texture
	_noise_cache[key] = texture
	return texture


# ---------------------------------------------------------------- terrain

func _build_sea() -> void:
	# The main Mediterranean surface uses the shared animated Corniche water
	# component. Keep the existing offshore extent and tile-centred placement.
	var node := CornicheWater.new()
	node.name = "Sea"
	node.water_size = Vector2(9000.0, 9000.0)
	node.subdivisions = 128
	node.wave_amplitude = 0.16
	node.wave_frequency = 0.028
	node.wave_speed = 0.8
	node.ripple_strength = 0.018
	node.position = Vector3(0.0, base_y - 2.2, sea_edge - 4300.0)
	add_child(node)
	# 128 x 128 plane cells, two triangles per cell.
	triangle_count += 128 * 128 * 2

	# Shallows: a lighter band hugging the quay so the water has depth near land.
	var shallow := PlaneMesh.new()
	shallow.size = Vector2(TILE_SIZE, 26.0)
	var shallow_node := MeshInstance3D.new()
	shallow_node.name = "Shallows"
	shallow_node.mesh = shallow
	shallow_node.position = Vector3(0.0, base_y - 2.05, sea_edge - 13.0)
	var shallow_material := StandardMaterial3D.new()
	shallow_material.albedo_color = Color("#4f9fa9")
	shallow_material.roughness = 0.32
	shallow_material.metallic = 0.0
	shallow_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shallow_material.albedo_color.a = 0.58
	shallow_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	shallow_node.material_override = shallow_material
	add_child(shallow_node)
	triangle_count += 4


func _build_ground() -> void:
	_slab("Ground", Vector3(0.0, -0.35, 0.0), Vector3(TILE_SIZE, 0.7, TILE_SIZE),
		_noise_texture(_color("pavement", "#cdc5b4"), 0.9, 256, 5, 8), Vector2(64.0, 64.0),
		_color("pavement", "#cdc5b4"))

	# Quay wall along the water, with a wet dark band where the sea meets it.
	_slab("QuayWall", Vector3(0.0, -3.0, sea_edge), Vector3(TILE_SIZE, 6.0, 6.0),
		_noise_texture(_color("stone_dark", "#a8926f"), 1.4, 256, 11, 6), Vector2(48.0, 1.0),
		_color("stone_dark", "#a8926f"), 0.9)
	_slab("QuayWet", Vector3(0.0, -0.4, sea_edge - 3.4), Vector3(TILE_SIZE, 1.6, 1.2), null, Vector2.ONE, Color("#2a3b3a"), 0.6)
	_slab("QuayCap", Vector3(0.0, 0.15, sea_edge), Vector3(TILE_SIZE, 0.5, 7.0),
		_noise_texture(_color("stone", "#c9b79a"), 1.0, 256, 3, 12), Vector2(64.0, 1.0),
		_color("stone", "#c9b79a"))


# ---------------------------------------------------------------- corniche

func _build_promenade() -> void:
	var paving := _color("pavement", "#cdc5b4")
	var concrete := _noise_texture(paving, 1.1, 256, 5, 10)
	var length := promenade_south - sea_edge
	_slab("Promenade", Vector3(0.0, 0.05, (sea_edge + promenade_south) * 0.5),
		Vector3(TILE_SIZE, 0.3, length), concrete, Vector2(48.0, length / 21.0), paving)

	# Fine recessed joints divide the long promenade into believable stone slabs.
	# They are batched as MultiMesh instances, so added detail costs one draw call.
	var joint_color := paving.darkened(0.24)
	var joint_x := -510.0
	while joint_x <= 510.0:
		_box("PromenadeCrossJoints",
			Vector3(joint_x, 0.205, (sea_edge + promenade_south) * 0.5),
			Vector3(0.025, 0.01, length - 0.8), joint_color)
		joint_x += 4.0
	for joint_z in [sea_edge + length / 3.0, sea_edge + length * 2.0 / 3.0]:
		_box("PromenadeLongJoints", Vector3(0.0, 0.205, joint_z),
			Vector3(TILE_SIZE - 1.0, 0.01, 0.025), joint_color)

	# Sea railing: top rail, mid rail, posts and a kick plate.
	var rail := _color("railing", "#1d3b46")
	_box("SeaRailTop", Vector3(0.0, 1.12, sea_edge + 1.2), Vector3(TILE_SIZE, 0.09, 0.09), rail)
	_box("SeaRailMid", Vector3(0.0, 0.62, sea_edge + 1.2), Vector3(TILE_SIZE, 0.07, 0.07), rail)
	_box("SeaRailKick", Vector3(0.0, 0.22, sea_edge + 1.2), Vector3(TILE_SIZE, 0.22, 0.05), rail)
	for i in range(int(TILE_SIZE / 3.2)):
		_box("SeaRailPosts", Vector3(-TILE_SIZE * 0.5 + 1.6 + float(i) * 3.2, 0.56, sea_edge + 1.2),
			Vector3(0.1, 1.12, 0.1), rail)
	# Closely spaced vertical iron balusters fill the railing bays. They share
	# one MultiMesh batch, avoiding a separate draw call for every spindle.
	var baluster_x := -510.0
	while baluster_x <= 510.0:
		_box("SeaRailBalusters", Vector3(baluster_x, 0.68, sea_edge + 1.2),
			Vector3(0.045, 0.78, 0.045), rail)
		baluster_x += 0.8

	# Kerbs.
	_slab("CurbNorth", Vector3(0.0, 0.2, promenade_south), Vector3(TILE_SIZE, 0.42, 0.55),
		_noise_texture(_color("curb", "#e4ddcd"), 0.7, 128, 9, 0), Vector2(120.0, 1.0),
		_color("curb", "#e4ddcd"), 0.9)
	_slab("CurbSouth", Vector3(0.0, 0.2, corniche_road_south), Vector3(TILE_SIZE, 0.42, 0.55),
		_noise_texture(_color("curb", "#e4ddcd"), 0.7, 128, 13, 0), Vector2(120.0, 1.0),
		_color("curb", "#e4ddcd"), 0.9)
	_slab_pbr("Pavement", Vector3(0.0, 0.12, (corniche_road_south + pavement_south) * 0.5),
		Vector3(TILE_SIZE, 0.36, pavement_south - corniche_road_south), "pavement",
		Vector2(48.0, 1.6), 0.8)

	# Palms.
	var palm := _palm_mesh()
	var x := -480.0
	while x < 480.0:
		var yaw := _rng.randf_range(-0.5, 0.5)
		var size_scale := _rng.randf_range(0.9, 1.3)
		var origin := Vector3(x + _rng.randf_range(-1.5, 1.5), 0.2, sea_edge + 9.0 + _rng.randf_range(-1.0, 1.0))
		var basis := Basis(Vector3.UP, yaw).scaled(Vector3(size_scale, size_scale, size_scale))
		_add("Palms", palm, Transform3D(basis, origin + Vector3(0.0, base_y, 0.0)),
			Color(1.0, 1.0, 1.0), 108)
		_prop_cylinder(origin + Vector3(0.0, base_y + 1.5, 0.0), 0.45, 3.0)
		x += 21.0

	# Lamp posts along the promenade.
	var pole := _lamp_mesh()
	x = -470.0
	while x < 480.0:
		var origin := Vector3(x, 0.2, promenade_south + 2.4)
		_add("Lamps", pole, Transform3D(Basis(), origin + Vector3(0.0, base_y, 0.0)), _color("lamp_pole", "#33393f"), 96)
		_prop_cylinder(origin + Vector3(0.0, base_y + 3.0, 0.0), 0.16, 6.0)
		_add("LampHeads", _static_box,
			Transform3D(Basis().scaled(Vector3(0.95, 0.2, 0.55)), origin + Vector3(0.0, base_y + 6.5, 0.0)),
			_color("lamp_pole", "#33393f"), 12)
		_add("LampHeadDiffusers", _static_box,
			Transform3D(Basis().scaled(Vector3(0.72, 0.055, 0.38)), origin + Vector3(0.0, base_y + 6.37, 0.0)),
			_color("lamp_light", "#ffd9a0"), 12)
		x += 32.0
	if _batches.has("LampHeadDiffusers"):
		_batches["LampHeadDiffusers"]["emissive"] = 3.8

	# Bollards along the road edge, planters and bins along the promenade.
	x = -480.0
	while x < 480.0:
		var bollard_pos := Vector3(x, 0.45, promenade_south - 1.1)
		_box("Bollards", bollard_pos, Vector3(0.22, 0.9, 0.22), Color("#2b3a3f"))
		# A pale reflective band and a shallow metal crown make the roadside
		# safety posts legible in daylight and under the Corniche lamps.
		_box("BollardReflectiveBands", bollard_pos + Vector3(0.0, 0.18, 0.0),
			Vector3(0.235, 0.12, 0.235), Color("#d8d1b8"))
		_box("BollardCaps", bollard_pos + Vector3(0.0, 0.47, 0.0),
			Vector3(0.25, 0.06, 0.25), Color("#71818a"))
		_prop_box(Vector3(x, base_y + 0.45, promenade_south - 1.1), Vector3(0.22, 0.9, 0.22))
		x += 8.0
	var shrub := SphereMesh.new()
	shrub.radius = 1.0
	shrub.height = 1.25
	shrub.radial_segments = 8
	shrub.rings = 4
	x = -460.0
	while x < 470.0:
		_box("Planters", Vector3(x, 0.45, sea_edge + 15.0), Vector3(2.6, 0.8, 1.1), Color("#b9b1a0"))
		_prop_box(Vector3(x, base_y + 0.45, sea_edge + 15.0), Vector3(2.6, 0.8, 1.1))
		_box("PlanterTops", Vector3(x, 0.92, sea_edge + 15.0), Vector3(2.3, 0.35, 0.85), Color("#3f6f3a"))
		# Three low-poly shrub crowns break up the flat green planter surface.
		for shrub_index in range(3):
			var shrub_x := x + float(shrub_index - 1) * 0.68
			var shrub_z := sea_edge + 15.0 + (0.12 if shrub_index == 1 else -0.08)
			var shrub_scale := Vector3(0.34, 0.28, 0.34)
			_add("PlanterShrubs", shrub,
				Transform3D(Basis().scaled(shrub_scale),
					Vector3(shrub_x, base_y + 1.28, shrub_z)),
				Color("#477d43") if shrub_index != 1 else Color("#5b8d4c"), 48)
		_box("Bins", Vector3(x + 4.5, 0.55, sea_edge + 15.0), Vector3(0.5, 0.9, 0.5), Color("#2f3a33"))
		_prop_box(Vector3(x + 4.5, base_y + 0.55, sea_edge + 15.0), Vector3(0.5, 0.9, 0.5))
		x += 46.0

	# Slatted timber-and-metal benches facing the sea. Separate slats catch
	# highlights and read as furniture instead of one solid rectangular block.
	x = -455.0
	while x < 470.0:
		var origin := Vector3(x, 0.2, sea_edge + 20.0)
		var timber := _color("shutter", "#5f4630")
		var frame := _color("lamp_pole", "#33393f")
		for slat in range(5):
			_box("BenchSeatSlats", origin + Vector3(0.0, 0.45, -0.16 + float(slat) * 0.08),
				Vector3(2.0, 0.075, 0.065), timber)
		for slat in range(3):
			_box("BenchBackSlats", origin + Vector3(0.0, 0.60 + float(slat) * 0.15, 0.25),
				Vector3(2.0, 0.105, 0.075), timber)
		for side in [-1.0, 1.0]:
			_box("BenchLegs", origin + Vector3(side * 0.78, 0.22, 0.0),
				Vector3(0.12, 0.44, 0.42), frame)
			_box("BenchArmSupports", origin + Vector3(side * 0.88, 0.53, 0.02),
				Vector3(0.09, 0.36, 0.09), frame)
			_box("BenchArmrests", origin + Vector3(side * 0.88, 0.73, 0.02),
				Vector3(0.11, 0.09, 0.58), frame)
		_prop_box(origin + Vector3(0.0, base_y + 0.5, 0.1), Vector3(2.0, 1.0, 0.6))
		x += 52.0


func _build_corniche_road() -> void:
	var length := corniche_road_south - promenade_south
	_slab_pbr("CornicheRoad", Vector3(0.0, 0.02, (promenade_south + corniche_road_south) * 0.5),
		Vector3(TILE_SIZE, 0.25, length), "asphalt", Vector2(40.0, length / 12.0), 0.9)
	# Lane dashes down the middle.
	var z_mid := (promenade_south + corniche_road_south) * 0.5
	var x := -490.0
	while x < 490.0:
		_box("LaneDashes", Vector3(x, 0.16, z_mid), Vector3(3.0, 0.02, 0.16), Color("#d9d2b8"))
		x += 9.0
	# Parked cars along the promenade side.
	var car := _car_mesh()
	x = -440.0
	while x < 440.0:
		var yaw := PI * 0.5 + _rng.randf_range(-0.02, 0.02)
		var origin := Vector3(x, 0.2, promenade_south + 5.0)
		var tint := Color(1, 1, 1).lerp(Color("#e8e2d6"), _rng.randf_range(0.0, 0.5))
		_add("Cars", car, Transform3D(Basis(Vector3.UP, yaw), origin + Vector3(0.0, base_y, 0.0)), tint, 156)
		x += _rng.randf_range(spacing_range.x, spacing_range.y)


# ---------------------------------------------------------------- city blocks

func _build_blocks() -> void:
	var columns := [Vector2(-480.0, -180.0), Vector2(-160.0, 140.0), Vector2(160.0, 480.0)]
	var rows := [Vector2(pavement_south, -140.0), Vector2(-120.0, 120.0), Vector2(140.0, 470.0)]

	for column in columns:
		_slab_pbr("StreetNS", Vector3((column.x + column.y) * 0.5, 0.01, 60.0),
			Vector3(column.y - column.x, 0.2, 1000.0), "asphalt", Vector2(20.0, 60.0), 0.9)
	for row in rows:
		_slab_pbr("StreetEW", Vector3(0.0, 0.01, (row.x + row.y) * 0.5),
			Vector3(1000.0, 0.2, row.y - row.x), "asphalt", Vector2(60.0, 20.0), 0.9)

	for row in rows:
		for column in columns:
			_block(Rect2(column.x, row.x, column.y - column.x, row.y - row.x))

	# Street name plates on a few corners, in Arabic.
	var names: Array = data.get("street_names", [])
	for i in range(mini(names.size(), 4)):
		var label := _sign(String(names[i]), Vector3(-150.0 + float(i) * 200.0, 4.6, pavement_south + 0.35), PI, Color("#f6f1e6"), 0.75)
		if label != null:
			_box("SignBoards", label.position - Vector3(0.0, 0.0, 0.1) - Vector3(0.0, base_y, 0.0),
				Vector3(6.4, 1.1, 0.12), Color("#1f4f8a"))


func _block(rect: Rect2) -> void:
	var depth := 17.0
	var edges := [
		[rect.position.x, rect.end.x, rect.position.y, PI, 1.0],      # north edge, faces north (-Z)
		[rect.position.x, rect.end.x, rect.end.y, 0.0, -1.0],        # south edge, faces south (+Z)
	]
	for edge in edges:
		var x := float(edge[0]) + 6.0
		var end := float(edge[1]) - 6.0
		while x < end - 12.0:
			var width := _rng.randf_range(width_range.x, width_range.y)
			if x + width > end:
				width = end - x
			if width < 11.0:
				break
			var centre_x := x + width * 0.5
			var z := float(edge[2]) + float(edge[4]) * depth * 0.5
			_building(Vector3(centre_x, 0.0, z), width, depth, float(edge[3]), float(edge[2]) < pavement_south + 1.0)
			x += width + _rng.randf_range(0.4, 2.2)
	var z := rect.position.y + 8.0
	while z < rect.end.y - 10.0:
		var width := _rng.randf_range(width_range.x, width_range.y - 2.0)
		if z + width > rect.end.y:
			width = rect.end.y - z
		if width < 11.0:
			break
		_building(Vector3(rect.position.x + depth * 0.5, 0.0, z + width * 0.5), depth, width, PI * 0.5, false)
		z += width + _rng.randf_range(0.4, 2.0)


func _building(origin: Vector3, width: float, depth: float, yaw: float, on_corniche: bool) -> void:
	var floors := _rng.randi_range(floors_range.x, floors_range.y)
	var height := float(floors) * floor_height + 1.4
	var wall := _wall_color()
	var variant := "Tall" if floors >= 6 else ("Mid" if floors >= 5 else "Short")
	var key := "Buildings" + variant
	if not _batches.has(key):
		var mesh := BoxMesh.new()
		mesh.size = Vector3.ONE
		_batches[key] = {"mesh": mesh, "xforms": [], "colors": [], "tris": 12, "texture": _facade_texture(floors), "emissive": 0.0}
	var basis := Basis(Vector3.UP, yaw).scaled(Vector3(width, height, depth))
	var box_centre := origin + Vector3(0.0, base_y + height * 0.5, 0.0)
	_add(key, _batches[key]["mesh"], Transform3D(basis, box_centre), wall, 12)
	_building_collision(box_centre, Vector3(width, height, depth), yaw)
	building_count += 1

	var normal := Vector3(sin(yaw), 0.0, cos(yaw))
	var facade := origin + normal * (depth * 0.5 + 0.05)
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var bays := maxi(2, int(width / 6.0))

	# Balconies on the upper floors.
	for floor_index in range(1, floors):
		if floor_index % 2 == 0:
			continue
		for bay in range(bays):
			var offset := (float(bay) + 0.5) / float(bays) - 0.5
			var centre := facade + right * (offset * width * 0.82) + Vector3(0.0, float(floor_index) * floor_height + 1.0, 0.0)
			var slab_size := Vector3(width / float(bays) * 0.7, 0.16, 1.35)
			var slab_basis := Basis(Vector3.UP, yaw).scaled(slab_size)
			_add("BalconySlabs", _static_box, Transform3D(slab_basis, centre + normal * 0.65 + Vector3(0.0, base_y, 0.0)), Color("#f2ece0"), 12)
			var rail_basis := Basis(Vector3.UP, yaw).scaled(Vector3(slab_size.x, 0.9, 0.1))
			_add("BalconyRails", _static_box,
				Transform3D(rail_basis, centre + normal * 1.28 + Vector3(0.0, base_y + 0.5, 0.0)),
				Color("#3c4a4f"), 12)

	# Real window reveals and sills on the two lowest floors of the buildings the
	# player can walk right past, so close-up facades are not just painted stripes.
	if on_corniche:
		for floor_index in range(0, 2):
			for bay in range(bays):
				var offset := (float(bay) + 0.5) / float(bays) - 0.5
				var window_centre := facade + right * (offset * width * 0.78) + Vector3(0.0, float(floor_index) * floor_height + 1.9, 0.0)
				if floor_index == 0:
					continue  # ground floor is shopfront, handled below
				var frame_basis := Basis(Vector3.UP, yaw).scaled(Vector3(1.35, 1.75, 0.18))
				_add("WindowReveals", _static_box,
					Transform3D(frame_basis, window_centre + normal * 0.02 + Vector3(0.0, base_y, 0.0)),
					Color("#e8e1d2"), 12)
				var glass_basis := Basis(Vector3.UP, yaw).scaled(Vector3(1.05, 1.45, 0.1))
				_add("WindowGlass", _static_box,
					Transform3D(glass_basis, window_centre - normal * 0.12 + Vector3(0.0, base_y, 0.0)),
					Color("#26333c"), 12)
				var sill_basis := Basis(Vector3.UP, yaw).scaled(Vector3(1.6, 0.09, 0.34))
				_add("Sills", _static_box,
					Transform3D(sill_basis, window_centre + Vector3(0.0, -0.95, 0.0) + normal * 0.12 + Vector3(0.0, base_y, 0.0)),
					Color("#f6f1e6"), 12)

	# Shopfront: awning, sign and a glazed front on the ground floor.
	var wants_sign := sign_count < 56 and _rng.randf() < 0.55
	if _rng.randf() < 0.72:
		var shops: Array = data.get("shops", [])
		var awnings: Array = palette.get("awning", ["#a8342a"])
		var shop: Dictionary = {}
		if not shops.is_empty():
			shop = shops[_shop_index % shops.size()]
			_shop_index += 1
		var shop_centre := facade + Vector3(0.0, 3.1, 0.0)
		var awning_color := Color(String(shop.get("color", awnings[0])))
		var awning_basis := Basis(Vector3.RIGHT, deg_to_rad(-16.0)) * Basis(Vector3.UP, yaw)
		var awning_size := Vector3(minf(width * 0.8, 9.0), 0.16, 2.4)
		_add("Awnings", _static_box,
			Transform3D(awning_basis.scaled(awning_size), shop_centre + normal * 1.45 + Vector3(0.0, base_y + 0.3, 0.0)),
			awning_color, 12)
		# Valance: the hanging flap on the front edge of the awning.
		_add("AwningValance", _static_box,
			Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(minf(width * 0.8, 9.0), 0.4, 0.06)),
				shop_centre + normal * 2.6 + Vector3(0.0, base_y - 0.05, 0.0)),
			awning_color.darkened(0.18), 12)
		# Glazed shop window with a frame.
		_add("ShopGlass", _static_box,
			Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(minf(width * 0.7, 8.0), 2.4, 0.12)),
				shop_centre + normal * 0.12 + Vector3(0.0, base_y - 0.35, 0.0)),
			Color("#2a3238"), 12)
		_add("ShopFrames", _static_box,
			Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(minf(width * 0.7, 8.0) + 0.3, 0.22, 0.2)),
				shop_centre + normal * 0.14 + Vector3(0.0, base_y + 0.95, 0.0)),
			Color("#e8e1d2"), 12)
		if not shop.is_empty() and wants_sign:
			var sign_pos := shop_centre + normal * 0.06 + Vector3(0.0, base_y + 2.55, 0.0)
			var text := String(shop.get("text", ""))
			var label := _sign(text, sign_pos + normal * 0.1, atan2(normal.x, normal.z), Color("#fdf6e3"), 0.8)
			if label != null:
				_box("SignBoards", sign_pos - Vector3(0.0, base_y, 0.0),
					Vector3(minf(width * 0.85, 8.0), 1.25, 0.14), Color(String(shop.get("color", "#a8342a"))))


## One static body per district holds every building's box. A body per building
## would be 346 bodies on this street and about 1,700 across a loaded ring, and
## the broadphase pays for all of them while the shapes are what does the work.
##
## The box matches the drawn massing exactly: same centre, same size, same yaw.
## Anything in front of it - the awning, the valance, the shop glass - is either
## above head height or flush with the facade, so a player can walk up to a
## shopfront and stand under the awning, and is stopped by the wall itself.
func _building_collision(centre: Vector3, size: Vector3, yaw: float) -> void:
	var body := _collision_body()
	var key := "%.2f|%.2f|%.2f" % [size.x, size.y, size.z]
	var box: BoxShape3D = _shape_cache.get(key)
	if box == null:
		box = BoxShape3D.new()
		box.size = size
		_shape_cache[key] = box
	var node := CollisionShape3D.new()
	node.name = "Building_%d" % collision_shapes
	node.shape = box
	node.transform = Transform3D(Basis(Vector3.UP, yaw), centre)
	body.add_child(node)
	collision_shapes += 1
	collision_triangles += 12
	# Recorded as centre, size and yaw rather than as one transform: the drawn
	# basis is scaled in world axes (Basis.scaled scales globally), so reading a
	# facade normal back out of it gives the wrong axis for a rotated building.
	building_boxes.append({"centre": centre, "size": size, "yaw": yaw})


## Landmarks are composite: a hall, a minaret, four walls and a keep, a disc on
## a plinth. They get one shape per solid mass rather than one box round the lot,
## because a box round a courtyard fort walls off the courtyard and a box round
## the mosque swallows the street beside the minaret.
func _landmark_box(centre: Vector3, size: Vector3) -> void:
	var body := _collision_body()
	var key := "box|%.2f|%.2f|%.2f" % [size.x, size.y, size.z]
	var box: BoxShape3D = _shape_cache.get(key)
	if box == null:
		box = BoxShape3D.new()
		box.size = size
		_shape_cache[key] = box
	var node := CollisionShape3D.new()
	node.shape = box
	node.transform = Transform3D(Basis.IDENTITY, centre)
	body.add_child(node)
	collision_shapes += 1
	collision_landmark_shapes += 1
	collision_triangles += 12


## Street furniture: a shape per prop, sized to the prop and no bigger. A lamp
## post is a pole you walk round, not a wall; a planter is a low box you cannot
## walk through but can see over.
func _prop_box(centre: Vector3, size: Vector3) -> void:
	_landmark_box(centre, size)
	collision_landmark_shapes -= 1
	collision_prop_shapes += 1
	prop_boxes.append({"centre": centre, "size": size, "kind": "box"})


func _prop_cylinder(centre: Vector3, radius: float, height: float) -> void:
	_landmark_cylinder(centre, radius, height)
	collision_landmark_shapes -= 1
	collision_prop_shapes += 1
	prop_boxes.append({"centre": centre, "size": Vector3(radius * 2.0, height, radius * 2.0), "kind": "cylinder"})


func _landmark_cylinder(centre: Vector3, radius: float, height: float, tilt: Basis = Basis.IDENTITY) -> void:
	var body := _collision_body()
	var key := "cyl|%.2f|%.2f" % [radius, height]
	var cylinder: CylinderShape3D = _shape_cache.get(key)
	if cylinder == null:
		cylinder = CylinderShape3D.new()
		cylinder.radius = radius
		cylinder.height = height
		_shape_cache[key] = cylinder
	var node := CollisionShape3D.new()
	node.shape = cylinder
	node.transform = Transform3D(tilt, centre)
	body.add_child(node)
	collision_shapes += 1
	collision_landmark_shapes += 1
	collision_triangles += 64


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


func _sign(text: String, world_pos: Vector3, yaw: float, color: Color, glyph_size: float) -> Label3D:
	if _font == null or text.is_empty():
		return null
	var label := Label3D.new()
	label.text = text
	label.font = _font
	label.font_size = 64
	label.pixel_size = glyph_size / 64.0
	label.modulate = color
	label.outline_size = 4
	label.outline_modulate = Color(0.0, 0.0, 0.0, 0.55)
	label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	label.double_sided = false
	label.shaded = false
	label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	label.transform = Transform3D(Basis(Vector3.UP, yaw), world_pos)
	add_child(label)
	sign_count += 1
	return label


# ---------------------------------------------------------------- landmarks

func _build_landmarks() -> void:
	var landmarks: Dictionary = data.get("landmarks", {})
	if landmarks.has("mosque"):
		var spec: Dictionary = landmarks["mosque"]
		_mosque(Vector3(float(spec.get("x", 0.0)), 0.0, float(spec.get("z", 0.0))))
	if landmarks.has("fort"):
		var spec: Dictionary = landmarks["fort"]
		_fort(Vector3(float(spec.get("x", 0.0)), 0.0, float(spec.get("z", 0.0))))
	if landmarks.has("library"):
		var spec: Dictionary = landmarks["library"]
		_library(Vector3(float(spec.get("x", 0.0)), 0.0, float(spec.get("z", 0.0))))


func _mosque(origin: Vector3) -> void:
	var stone := _color("stone", "#c9b79a")
	var trim := _color("trim", "#f6f1e6")
	_box("MosqueBase", origin + Vector3(0.0, 5.0, 0.0), Vector3(26.0, 10.0, 22.0), stone)
	_box("MosqueTrim", origin + Vector3(0.0, 10.2, 0.0), Vector3(27.0, 0.5, 23.0), trim)
	for i in range(3):
		_box("MosqueArches", origin + Vector3(-6.0 + float(i) * 6.0, 3.4, -11.1), Vector3(2.6, 6.4, 0.5), Color("#4a3b2a"))
	var dome := SphereMesh.new()
	dome.radius = 8.0
	dome.height = 9.0
	dome.radial_segments = 24
	dome.rings = 10
	var dome_node := MeshInstance3D.new()
	dome_node.name = "MosqueDome"
	dome_node.mesh = dome
	dome_node.position = origin + Vector3(0.0, base_y + 11.0, 0.0)
	var dome_material := StandardMaterial3D.new()
	dome_material.albedo_color = _color("dome", "#d8d2c2")
	dome_material.roughness = 0.5
	dome_material.metallic = 0.15
	dome_node.material_override = dome_material
	add_child(dome_node)
	triangle_count += 24 * 10 * 2
	_box("MinaretShaft", origin + Vector3(12.0, 15.0, 6.0), Vector3(3.2, 30.0, 3.2), _color("minaret", "#e2d9c6"))
	_box("MinaretBalcony", origin + Vector3(12.0, 24.0, 6.0), Vector3(4.6, 0.6, 4.6), trim)
	_box("MinaretTop", origin + Vector3(12.0, 31.0, 6.0), Vector3(2.2, 3.0, 2.2), _color("minaret", "#e2d9c6"))
	_box("MinaretCap", origin + Vector3(12.0, 33.0, 6.0), Vector3(0.5, 2.2, 0.5), Color("#c9a227"))
	# The hall and the minaret are solid; the dome, the arches and the balcony
	# above head height are not worth shapes.
	_landmark_box(origin + Vector3(0.0, base_y + 5.0, 0.0), Vector3(26.0, 10.0, 22.0))
	_landmark_box(origin + Vector3(12.0, base_y + 15.0, 6.0), Vector3(3.2, 30.0, 3.2))
	landmark_count += 1


func _fort(origin: Vector3) -> void:
	var stone := _color("stone_dark", "#a8926f")
	var wall_height := 12.0
	var side := 64.0
	_box("FortWallN", origin + Vector3(0.0, wall_height * 0.5, -side * 0.5), Vector3(side, wall_height, 6.0), stone)
	_box("FortWallS", origin + Vector3(0.0, wall_height * 0.5, side * 0.5), Vector3(side, wall_height, 6.0), stone)
	_box("FortWallE", origin + Vector3(side * 0.5, wall_height * 0.5, 0.0), Vector3(6.0, wall_height, side), stone)
	_box("FortWallW", origin + Vector3(-side * 0.5, wall_height * 0.5, 0.0), Vector3(6.0, wall_height, side), stone)
	var tower := CylinderMesh.new()
	tower.top_radius = 6.0
	tower.bottom_radius = 6.6
	tower.height = 16.0
	tower.radial_segments = 14
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var node := MeshInstance3D.new()
			node.mesh = tower
			node.position = origin + Vector3(sx * side * 0.5, base_y + 8.0, sz * side * 0.5)
			var material := StandardMaterial3D.new()
			material.albedo_color = stone
			node.material_override = material
			add_child(node)
			triangle_count += 14 * 2 * 4
	var x := -side * 0.5 + 2.0
	while x < side * 0.5:
		_box("FortCrenels", origin + Vector3(x, wall_height + 0.7, -side * 0.5), Vector3(1.6, 1.4, 1.6), stone)
		x += 4.0
	_box("FortKeep", origin + Vector3(0.0, 9.0, 6.0), Vector3(22.0, 18.0, 20.0), stone)
	_box("FortKeepTrim", origin + Vector3(0.0, 18.4, 6.0), Vector3(23.0, 0.8, 21.0), _color("trim", "#f6f1e6"))
	# Walls and towers block, the courtyard between them stays walkable, and the
	# keep is a solid mass inside it.
	for wall in [[Vector3(0.0, wall_height * 0.5, -side * 0.5), Vector3(side, wall_height, 6.0)],
			[Vector3(0.0, wall_height * 0.5, side * 0.5), Vector3(side, wall_height, 6.0)],
			[Vector3(side * 0.5, wall_height * 0.5, 0.0), Vector3(6.0, wall_height, side)],
			[Vector3(-side * 0.5, wall_height * 0.5, 0.0), Vector3(6.0, wall_height, side)]]:
		_landmark_box(origin + wall[0] + Vector3(0.0, base_y, 0.0), wall[1])
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_landmark_cylinder(origin + Vector3(sx * side * 0.5, base_y + 8.0, sz * side * 0.5), 6.6, 16.0)
	_landmark_box(origin + Vector3(0.0, base_y + 9.0, 6.0), Vector3(22.0, 18.0, 20.0))
	landmark_count += 1


func _library(origin: Vector3) -> void:
	var plinth := _color("stone", "#c9b79a")
	_box("LibraryPlinth", origin + Vector3(0.0, 0.8, 0.0), Vector3(96.0, 1.6, 78.0), plinth)
	_box("LibraryPool", origin + Vector3(0.0, 1.0, -52.0), Vector3(70.0, 0.4, 18.0), Color("#1d4a63"))
	var disc := CylinderMesh.new()
	disc.top_radius = 34.0
	disc.bottom_radius = 34.0
	disc.height = 16.0
	disc.radial_segments = 40
	var node := MeshInstance3D.new()
	node.name = "LibraryDisc"
	node.mesh = disc
	node.position = origin + Vector3(0.0, base_y + 12.0, 0.0)
	node.rotation_degrees = Vector3(24.0, 0.0, 0.0)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#b9bec2")
	material.roughness = 0.45
	material.metallic = 0.35
	node.material_override = material
	add_child(node)
	triangle_count += 40 * 2 * 4
	for i in range(9):
		var t := -1.0 + 2.0 * float(i) / 8.0
		_box("LibraryRibs", origin + Vector3(t * 30.0, 20.0, 12.5), Vector3(1.2, 22.0, 0.6), Color("#8f979c"))
	# The plinth is a solid base and the disc sits tilted on it; both get a shape,
	# the ribs do not, being decoration on the disc's face.
	_landmark_box(origin + Vector3(0.0, base_y + 0.8, 0.0), Vector3(96.0, 1.6, 78.0))
	# The reflecting pool is a solid edge with no path through the water.
	_landmark_box(origin + Vector3(0.0, base_y + 1.0, -52.0), Vector3(70.0, 0.4, 18.0))
	_landmark_cylinder(origin + Vector3(0.0, base_y + 12.0, 0.0), 34.0, 16.0, Basis(Vector3.RIGHT, deg_to_rad(24.0)))
	landmark_count += 1


# ---------------------------------------------------------------- meshes

func _palm_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Trunk: three tapering segments with a slight lean, plus ring texture bands.
	var trunk_color := _color("palm_trunk", "#7d6549")
	var y := 0.0
	var radius := 0.42
	for segment in range(3):
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = radius * 0.78
		cylinder.bottom_radius = radius
		cylinder.height = 2.6
		cylinder.radial_segments = 7
		tool.set_color(trunk_color.darkened(0.12 * float(segment)))
		tool.append_from(cylinder, 0, Transform3D(Basis(), Vector3(0.06 * float(segment), y + 1.3, 0.0)))
		y += 2.6
		radius *= 0.8
	# Crown.
	var crown := SphereMesh.new()
	crown.radius = 0.55
	crown.height = 0.9
	crown.radial_segments = 8
	crown.rings = 4
	tool.set_color(trunk_color.darkened(0.3))
	tool.append_from(crown, 0, Transform3D(Basis(), Vector3(0.18, y + 0.2, 0.0)))
	# Fronds: two rows of tapered leaves, angled down, two greens.
	var frond := BoxMesh.new()
	frond.size = Vector3(0.42, 0.06, 3.6)
	var leaf_a := _color("palm_leaf", "#3f6f3a")
	var leaf_b := leaf_a.lightened(0.18)
	for row in range(2):
		var count := 7 + row * 2
		for i in range(count):
			var angle := TAU * float(i) / float(count) + float(row) * 0.4
			var droop := -34.0 + float(row) * 16.0
			var basis := Basis(Vector3.UP, angle) * Basis(Vector3.RIGHT, deg_to_rad(droop))
			var offset := basis.z * 1.7 + Vector3(0.18, y + 0.35 + float(row) * 0.25, 0.0)
			tool.set_color(leaf_a if (i + row) % 2 == 0 else leaf_b)
			tool.append_from(frond, 0, Transform3D(basis, offset))
	return tool.commit()


func _lamp_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pole := CylinderMesh.new()
	pole.top_radius = 0.09
	pole.bottom_radius = 0.16
	pole.height = 6.4
	pole.radial_segments = 8
	tool.set_color(Color("#33393f"))
	tool.append_from(pole, 0, Transform3D(Basis(), Vector3(0.0, 3.2, 0.0)))
	var arm := BoxMesh.new()
	arm.size = Vector3(1.4, 0.1, 0.1)
	tool.append_from(arm, 0, Transform3D(Basis(), Vector3(0.6, 6.35, 0.0)))
	var base := CylinderMesh.new()
	base.top_radius = 0.24
	base.bottom_radius = 0.3
	base.height = 0.5
	base.radial_segments = 8
	tool.append_from(base, 0, Transform3D(Basis(), Vector3(0.0, 0.25, 0.0)))
	return tool.commit()


func _car_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := BoxMesh.new()
	body.size = Vector3(1.85, 0.75, 4.35)
	tool.set_color(Color(1, 1, 1))
	tool.append_from(body, 0, Transform3D(Basis(), Vector3(0.0, 0.62, 0.0)))
	var cabin := BoxMesh.new()
	cabin.size = Vector3(1.7, 0.62, 2.15)
	tool.set_color(Color("#8f9aa3"))
	tool.append_from(cabin, 0, Transform3D(Basis(), Vector3(0.0, 1.28, -0.15)))
	var wheel := CylinderMesh.new()
	wheel.top_radius = 0.33
	wheel.bottom_radius = 0.33
	wheel.height = 0.24
	wheel.radial_segments = 8
	tool.set_color(Color("#20242a"))
	for sx in [-0.92, 0.92]:
		for sz in [-1.35, 1.35]:
			var basis := Basis(Vector3.FORWARD, deg_to_rad(90.0))
			tool.append_from(wheel, 0, Transform3D(basis, Vector3(sx, 0.33, sz)))
	return tool.commit()


## Greyscale facade, tinted per building instance. Drawn once per height variant,
## and cached statically for the same reason the noise textures are.
static var _facade_cache: Dictionary = {}


func _facade_texture(floors: int) -> ImageTexture:
	if _facade_cache.has(floors):
		return _facade_cache[floors]
	var width := 256
	var height := 512
	var image := Image.create(width, height, false, Image.FORMAT_RGBA8)
	image.fill(Color(1.0, 1.0, 1.0))
	var shop_height := int(float(height) / float(floors + 1))
	var shop_top := height - shop_height
	image.fill_rect(Rect2i(0, shop_top, width, shop_height), Color(0.42, 0.40, 0.37))
	image.fill_rect(Rect2i(int(width * 0.08), shop_top + int(shop_height * 0.18), int(width * 0.84), int(shop_height * 0.62)),
		Color(0.16, 0.18, 0.20))
	var floor_height := float(shop_top) / float(floors)
	for floor_index in range(floors):
		var top := int(float(floor_index) * floor_height)
		var bottom := int(float(floor_index + 1) * floor_height)
		image.fill_rect(Rect2i(0, bottom - 3, width, 3), Color(0.80, 0.78, 0.74))
		var window_h := int(float(bottom - top) * 0.44)
		var window_w := int(float(width) * 0.13)
		for bay in range(3):
			var centre_x := int(float(width) * (0.22 + 0.28 * float(bay)))
			var x0 := centre_x - window_w / 2
			var y0 := top + int(float(bottom - top) * 0.22)
			image.fill_rect(Rect2i(x0 - 3, y0 - 3, window_w + 6, window_h + 6), Color(0.86, 0.85, 0.82))
			image.fill_rect(Rect2i(x0, y0, window_w, window_h), Color(0.13, 0.16, 0.18))
			if floor_index % 2 == 1:
				image.fill_rect(Rect2i(x0 + window_w + 2, y0, int(float(window_w) * 0.45), window_h),
					Color(0.34, 0.28, 0.22))
		if floor_index % 2 == 0:
			var ac_x := int(float(width) * 0.72)
			image.fill_rect(Rect2i(ac_x, top + int(float(bottom - top) * 0.62), 14, 9), Color(0.55, 0.55, 0.54))
	image.fill_rect(Rect2i(0, 0, width, 8), Color(0.90, 0.89, 0.86))
	var texture := ImageTexture.create_from_image(image)
	_facade_cache[floors] = texture
	return texture
