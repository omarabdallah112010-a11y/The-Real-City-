class_name DistrictBuilder
extends Node3D

## Builds one authored district out of primitives and generated textures.
##
## Nothing here is a downloaded model or a traced map. Facade textures are drawn
## pixel by pixel at load time (greyscale, tinted per instance), signage is real
## Arabic text shaped by the engine's text server, and every repeated element is
## a MultiMesh so the whole district costs a couple of dozen draw calls.
##
## Layout, local to the tile centre: +X east, +Z south, sea to the north.

const TILE_SIZE := 1024.0
const SEA_EDGE := -455.0        ## where the water meets the quay
const PROMENADE_SOUTH := -410.0
const CORNICHE_ROAD_SOUTH := -385.0
const PAVEMENT_SOUTH := -372.0

var data: Dictionary = {}
var palette: Dictionary = {}
var base_y: float = 45.0
var triangle_count: int = 0
var building_count: int = 0
var sign_count: int = 0
var batch_count: int = 0
var landmark_count: int = 0
var details: Dictionary = {}

var _batches: Dictionary = {}
var _font: Font = null
var _rng := RandomNumberGenerator.new()
var _shop_index := 0
var _static_box: BoxMesh = null


func build(district_data: Dictionary, ground_y: float, font: Font) -> void:
	data = district_data
	palette = data.get("palette", {})
	base_y = ground_y
	_font = font
	_rng.seed = 424242
	_shop_index = 0
	if _static_box == null:
		_static_box = BoxMesh.new()
		_static_box.size = Vector3.ONE

	_build_sea()
	_build_ground()
	_build_promenade()
	_build_corniche_road()
	_build_blocks()
	_build_landmarks()
	_flush()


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


# ---------------------------------------------------------------- terrain

func _build_sea() -> void:
	var sea := PlaneMesh.new()
	sea.size = Vector2(9000.0, 9000.0)
	var node := MeshInstance3D.new()
	node.name = "Sea"
	node.mesh = sea
	node.position = Vector3(0.0, base_y - 2.2, -455.0 - 4300.0)
	var material := StandardMaterial3D.new()
	material.albedo_color = _color("sea", "#1b5c78")
	material.roughness = 0.22
	material.metallic = 0.2
	node.material_override = material
	add_child(node)


func _build_ground() -> void:
	# The district plate itself, so no generated terrain pokes through.
	var plate := PlaneMesh.new()
	plate.size = Vector2(TILE_SIZE, TILE_SIZE)
	var node := MeshInstance3D.new()
	node.name = "Ground"
	node.mesh = plate
	node.position = Vector3(0.0, base_y - 0.35, 0.0)
	var material := StandardMaterial3D.new()
	material.albedo_color = _color("pavement", "#cdc5b4")
	material.roughness = 1.0
	node.material_override = material
	add_child(node)
	triangle_count += 2

	# Quay wall along the water.
	_box("QuayWall", Vector3(0.0, -3.0, SEA_EDGE), Vector3(TILE_SIZE, 6.0, 6.0), _color("stone_dark", "#a8926f"))
	_box("QuayCap", Vector3(0.0, 0.15, SEA_EDGE), Vector3(TILE_SIZE, 0.5, 7.0), _color("stone", "#c9b79a"))


# ---------------------------------------------------------------- corniche

func _build_promenade() -> void:
	var paving := _color("pavement", "#cdc5b4")
	var curb := _color("curb", "#e4ddcd")
	_box("Promenade", Vector3(0.0, 0.05, (SEA_EDGE + PROMENADE_SOUTH) * 0.5),
		Vector3(TILE_SIZE, 0.3, PROMENADE_SOUTH - SEA_EDGE), paving)
	# Sea railing: a rail and posts, cheap boxes.
	var rail := _color("railing", "#1d3b46")
	_box("SeaRailTop", Vector3(0.0, 1.1, SEA_EDGE + 1.2), Vector3(TILE_SIZE, 0.1, 0.1), rail)
	_box("SeaRailMid", Vector3(0.0, 0.65, SEA_EDGE + 1.2), Vector3(TILE_SIZE, 0.08, 0.08), rail)
	for i in range(int(TILE_SIZE / 4.0)):
		_box("SeaRailPosts", Vector3(-TILE_SIZE * 0.5 + 2.0 + float(i) * 4.0, 0.55, SEA_EDGE + 1.2),
			Vector3(0.12, 1.1, 0.12), rail)
	# Curb between promenade and road.
	_box("CurbNorth", Vector3(0.0, 0.2, PROMENADE_SOUTH), Vector3(TILE_SIZE, 0.4, 0.6), curb)
	_box("CurbSouth", Vector3(0.0, 0.2, CORNICHE_ROAD_SOUTH), Vector3(TILE_SIZE, 0.4, 0.6), curb)
	_box("Pavement", Vector3(0.0, 0.12, (CORNICHE_ROAD_SOUTH + PAVEMENT_SOUTH) * 0.5),
		Vector3(TILE_SIZE, 0.35, PAVEMENT_SOUTH - CORNICHE_ROAD_SOUTH), paving)

	# Palms along the promenade.
	var palm := _palm_mesh()
	var trunk_color := _color("palm_trunk", "#7d6549")
	var x := -480.0
	while x < 480.0:
		var yaw := _rng.randf_range(-0.4, 0.4)
		var scale := _rng.randf_range(0.85, 1.25)
		var origin := Vector3(x + _rng.randf_range(-1.5, 1.5), 0.2, SEA_EDGE + 12.0 + _rng.randf_range(-1.0, 1.0))
		var basis := Basis(Vector3.UP, yaw).scaled(Vector3(scale, scale, scale))
		_add("Palms", palm, Transform3D(basis, origin + Vector3(0.0, base_y, 0.0)), Color.WHITE, 84)
		x += 22.0

	# Lamp posts along the promenade.
	var pole := _lamp_mesh()
	x = -470.0
	while x < 480.0:
		var origin := Vector3(x, 0.2, PROMENADE_SOUTH + 3.0)
		_add("Lamps", pole, Transform3D(Basis(), origin + Vector3(0.0, base_y, 0.0)), _color("lamp_pole", "#33393f"), 96)
		_add("LampHeads", _static_box,
			Transform3D(Basis().scaled(Vector3(0.9, 0.18, 0.5)), origin + Vector3(0.0, base_y + 6.4, 0.0)),
			_color("lamp_light", "#ffd9a0"), 12)
		x += 34.0
	_batches["LampHeads"]["emissive"] = 2.4 if _batches.has("LampHeads") else 0.0

	# Benches facing the sea.
	x = -460.0
	while x < 470.0:
		var origin := Vector3(x, 0.2, SEA_EDGE + 18.0)
		_box("BenchSeat", origin + Vector3(0.0, 0.45, 0.0), Vector3(2.0, 0.1, 0.5), _color("shutter", "#5f4630"))
		_box("BenchBack", origin + Vector3(0.0, 0.75, 0.25), Vector3(2.0, 0.5, 0.08), _color("shutter", "#5f4630"))
		_box("BenchLegs", origin + Vector3(0.0, 0.2, 0.0), Vector3(1.8, 0.4, 0.4), _color("lamp_pole", "#33393f"))
		x += 60.0


func _build_corniche_road() -> void:
	var road := _color("road", "#3c3f45")
	_box("CornicheRoad", Vector3(0.0, 0.02, (PROMENADE_SOUTH + CORNICHE_ROAD_SOUTH) * 0.5),
		Vector3(TILE_SIZE, 0.25, CORNICHE_ROAD_SOUTH - PROMENADE_SOUTH), road)
	# Lane dashes down the middle.
	var z_mid := (PROMENADE_SOUTH + CORNICHE_ROAD_SOUTH) * 0.5
	var x := -490.0
	while x < 490.0:
		_box("LaneDashes", Vector3(x, 0.18, z_mid), Vector3(3.0, 0.02, 0.18), Color("#d9d2b8"))
		x += 9.0
	# Parked cars along the promenade side.
	var car := _car_mesh()
	x = -440.0
	while x < 440.0:
		var yaw := PI * 0.5 + _rng.randf_range(-0.02, 0.02)
		var origin := Vector3(x, 0.2, PROMENADE_SOUTH + 6.0)
		var tint := Color(1, 1, 1).lerp(Color("#e8e2d6"), _rng.randf_range(0.0, 0.5))
		_add("Cars", car, Transform3D(Basis(Vector3.UP, yaw), origin + Vector3(0.0, base_y, 0.0)), tint, 156)
		x += _rng.randf_range(16.0, 34.0)


# ---------------------------------------------------------------- city blocks

func _build_blocks() -> void:
	var columns := [Vector2(-480.0, -180.0), Vector2(-160.0, 140.0), Vector2(160.0, 480.0)]
	var rows := [Vector2(PAVEMENT_SOUTH, -140.0), Vector2(-120.0, 120.0), Vector2(140.0, 470.0)]

	# Street surface between the blocks.
	for column in columns:
		_box("Streets", Vector3((column.x + column.y) * 0.5, 0.01, 60.0), Vector3(column.y - column.x, 0.2, 1000.0), _color("road", "#3c3f45"))
	for row in rows:
		_box("Streets", Vector3(0.0, 0.01, (row.x + row.y) * 0.5), Vector3(1000.0, 0.2, row.y - row.x), _color("road", "#3c3f45"))

	for row in rows:
		for column in columns:
			_block(Rect2(column.x, row.x, column.y - column.x, row.y - row.x))

	# Street name plates on a few corners, in Arabic.
	var names: Array = data.get("street_names", [])
	for i in range(mini(names.size(), 4)):
		var label := _sign(String(names[i]), Vector3(-150.0 + float(i) * 200.0, 4.6, -368.0), PI, Color("#f6f1e6"), 0.75)
		if label != null:
			_box("SignBoards", label.position - Vector3(0.0, 0.0, 0.14) - Vector3(0.0, base_y, 0.0),
				Vector3(6.4, 1.1, 0.12), Color("#1f4f8a"))


func _block(rect: Rect2) -> void:
	var depth := 17.0
	var edges := [
		# [along-axis start, end, fixed coordinate, facing yaw, inward sign]
		[rect.position.x, rect.end.x, rect.position.y, PI, 1.0],      # north edge, faces north (-Z)
		[rect.position.x, rect.end.x, rect.end.y, 0.0, -1.0],        # south edge, faces south (+Z)
	]
	for edge in edges:
		var x := float(edge[0]) + 6.0
		var end := float(edge[1]) - 6.0
		while x < end - 12.0:
			var width := _rng.randf_range(17.0, 26.0)
			if x + width > end:
				width = end - x
			if width < 11.0:
				break
			var centre_x := x + width * 0.5
			var z := float(edge[2]) + float(edge[4]) * depth * 0.5
			_building(Vector3(centre_x, 0.0, z), width, depth, float(edge[3]))
			x += width + _rng.randf_range(0.4, 2.2)
	# One side row per block, so corners read as streets rather than gaps.
	var z := rect.position.y + 8.0
	while z < rect.end.y - 10.0:
		var width := _rng.randf_range(17.0, 24.0)
		if z + width > rect.end.y:
			width = rect.end.y - z
		if width < 11.0:
			break
		_building(Vector3(rect.position.x + depth * 0.5, 0.0, z + width * 0.5), depth, width, PI * 0.5)
		z += width + _rng.randf_range(0.4, 2.0)


func _building(origin: Vector3, width: float, depth: float, yaw: float) -> void:
	var floors := _rng.randi_range(4, 7)
	var floor_height := 3.1
	var height := float(floors) * floor_height + 1.4
	var wall := _wall_color()
	var variant := "Tall" if floors >= 6 else ("Mid" if floors >= 5 else "Short")
	var key := "Buildings" + variant
	if not _batches.has(key):
		var mesh := BoxMesh.new()
		mesh.size = Vector3.ONE
		_batches[key] = {"mesh": mesh, "xforms": [], "colors": [], "tris": 12, "texture": _facade_texture(floors), "emissive": 0.0}
	_batches[key]["mesh"].size = Vector3.ONE
	var basis := Basis(Vector3.UP, yaw).scaled(Vector3(width, height, depth))
	_add(key, _batches[key]["mesh"], Transform3D(basis, origin + Vector3(0.0, base_y + height * 0.5, 0.0)), wall, 12)
	building_count += 1

	var normal := Vector3(sin(yaw), 0.0, cos(yaw))
	var facade := origin + normal * (depth * 0.5 + 0.05)
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))

	# Balconies on the upper floors.
	var bays := maxi(2, int(width / 6.0))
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

	# Shopfront: awning, sign and a lit window band on the ground floor.
	# Signs are individual Label3D nodes (one draw call each), so they are
	# rationed: a sign on roughly half the shopfronts, hard cap on the district.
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
		var awning_basis := Basis(Vector3.RIGHT, deg_to_rad(-18.0)) * Basis(Vector3.UP, yaw)
		var awning_size := Vector3(minf(width * 0.8, 9.0), 0.12, 2.2)
		_add("Awnings", _static_box,
			Transform3D(awning_basis.scaled(awning_size), shop_centre + normal * 1.3 + Vector3(0.0, base_y + 0.35, 0.0)),
			awning_color, 12)
		# Glazed shop window behind the awning.
		_add("ShopGlass", _static_box,
			Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(minf(width * 0.7, 8.0), 2.4, 0.12)),
				shop_centre + normal * 0.12 + Vector3(0.0, base_y - 0.35, 0.0)),
			Color("#2a3238"), 12)
		if not shop.is_empty() and wants_sign:
			var sign_pos := shop_centre + normal * 0.35 + Vector3(0.0, base_y + 2.55, 0.0)
			var text := String(shop.get("text", ""))
			var label := _sign(text, sign_pos + normal * 0.16, atan2(normal.x, normal.z), Color("#fdf6e3"), 0.78)
			if label != null:
				_box("SignBoards", sign_pos - Vector3(0.0, base_y, 0.0),
					Vector3(minf(width * 0.85, 8.0), 1.25, 0.1), Color(String(shop.get("color", "#a8342a"))))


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
	# Arched entrance: three dark insets.
	for i in range(3):
		_box("MosqueArches", origin + Vector3(-6.0 + float(i) * 6.0, 3.4, -11.1), Vector3(2.6, 6.4, 0.5), Color("#4a3b2a"))
	# Dome.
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
	# Minaret.
	_box("MinaretShaft", origin + Vector3(12.0, 15.0, 6.0), Vector3(3.2, 30.0, 3.2), _color("minaret", "#e2d9c6"))
	_box("MinaretBalcony", origin + Vector3(12.0, 24.0, 6.0), Vector3(4.6, 0.6, 4.6), trim)
	_box("MinaretTop", origin + Vector3(12.0, 31.0, 6.0), Vector3(2.2, 3.0, 2.2), _color("minaret", "#e2d9c6"))
	_box("MinaretCap", origin + Vector3(12.0, 33.0, 6.0), Vector3(0.5, 2.2, 0.5), Color("#c9a227"))
	landmark_count += 1


func _fort(origin: Vector3) -> void:
	var stone := _color("stone_dark", "#a8926f")
	var wall_height := 12.0
	var side := 64.0
	_box("FortWallN", origin + Vector3(0.0, wall_height * 0.5, -side * 0.5), Vector3(side, wall_height, 6.0), stone)
	_box("FortWallS", origin + Vector3(0.0, wall_height * 0.5, side * 0.5), Vector3(side, wall_height, 6.0), stone)
	_box("FortWallE", origin + Vector3(side * 0.5, wall_height * 0.5, 0.0), Vector3(6.0, wall_height, side), stone)
	_box("FortWallW", origin + Vector3(-side * 0.5, wall_height * 0.5, 0.0), Vector3(6.0, wall_height, side), stone)
	# Corner towers.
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
	# Crenellations along the north wall.
	var x := -side * 0.5 + 2.0
	while x < side * 0.5:
		_box("FortCrenels", origin + Vector3(x, wall_height + 0.7, -side * 0.5), Vector3(1.6, 1.4, 1.6), stone)
		x += 4.0
	# Inner keep.
	_box("FortKeep", origin + Vector3(0.0, 9.0, 6.0), Vector3(22.0, 18.0, 20.0), stone)
	_box("FortKeepTrim", origin + Vector3(0.0, 18.4, 6.0), Vector3(23.0, 0.8, 21.0), _color("trim", "#f6f1e6"))
	landmark_count += 1


func _library(origin: Vector3) -> void:
	var plinth := _color("stone", "#c9b79a")
	_box("LibraryPlinth", origin + Vector3(0.0, 0.8, 0.0), Vector3(96.0, 1.6, 78.0), plinth)
	# Reflecting pool.
	_box("LibraryPool", origin + Vector3(0.0, 1.0, -52.0), Vector3(70.0, 0.4, 18.0), Color("#1d4a63"))
	# The tilted disc: a wide cylinder laid at an angle, half sunk into the plinth.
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
	# Ribs across the disc face, so it reads as a patterned drum, not a barrel.
	for i in range(9):
		var t := -1.0 + 2.0 * float(i) / 8.0
		var rib := Vector3(t * 30.0, 0.0, 0.0)
		_box("LibraryRibs", origin + rib + Vector3(0.0, 20.0, 12.5), Vector3(1.2, 22.0, 0.6), Color("#8f979c"))
	landmark_count += 1


# ---------------------------------------------------------------- meshes

func _palm_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.22
	trunk.bottom_radius = 0.38
	trunk.height = 7.5
	trunk.radial_segments = 6
	tool.set_color(_color("palm_trunk", "#7d6549"))
	tool.append_from(trunk, 0, Transform3D(Basis(), Vector3(0.0, 3.75, 0.0)))
	var frond := BoxMesh.new()
	frond.size = Vector3(0.35, 0.08, 3.4)
	var leaf := _color("palm_leaf", "#3f6f3a")
	for i in range(7):
		var angle := TAU * float(i) / 7.0
		var basis := Basis(Vector3.UP, angle) * Basis(Vector3.RIGHT, deg_to_rad(-24.0))
		tool.set_color(leaf)
		tool.append_from(frond, 0, Transform3D(basis, Vector3(0.0, 7.4, 0.0) + basis.z * 1.6))
	return tool.commit()


func _lamp_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pole := CylinderMesh.new()
	pole.top_radius = 0.09
	pole.bottom_radius = 0.14
	pole.height = 6.4
	pole.radial_segments = 8
	tool.set_color(Color("#33393f"))
	tool.append_from(pole, 0, Transform3D(Basis(), Vector3(0.0, 3.2, 0.0)))
	var arm := BoxMesh.new()
	arm.size = Vector3(1.4, 0.1, 0.1)
	tool.append_from(arm, 0, Transform3D(Basis(), Vector3(0.6, 6.35, 0.0)))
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


## Greyscale facade, tinted per building instance. Drawn once per height variant.
func _facade_texture(floors: int) -> ImageTexture:
	var width := 256
	var height := 512
	var image := Image.create(width, height, false, Image.FORMAT_RGBA8)
	image.fill(Color(1.0, 1.0, 1.0))
	var shop_height := int(float(height) / float(floors + 1))
	# Ground floor band, at the bottom of the texture.
	var shop_top := height - shop_height
	image.fill_rect(Rect2i(0, shop_top, width, shop_height), Color(0.42, 0.40, 0.37))
	image.fill_rect(Rect2i(int(width * 0.08), shop_top + int(shop_height * 0.18), int(width * 0.84), int(shop_height * 0.62)),
		Color(0.16, 0.18, 0.20))
	# Upper floors.
	var floor_height := float(shop_top) / float(floors)
	for floor_index in range(floors):
		var top := int(float(floor_index) * floor_height)
		var bottom := int(float(floor_index + 1) * floor_height)
		# Floor slab line.
		image.fill_rect(Rect2i(0, bottom - 3, width, 3), Color(0.80, 0.78, 0.74))
		var window_h := int(float(bottom - top) * 0.44)
		var window_w := int(float(width) * 0.13)
		for bay in range(3):
			var centre_x := int(float(width) * (0.22 + 0.28 * float(bay)))
			var x0 := centre_x - window_w / 2
			var y0 := top + int(float(bottom - top) * 0.22)
			# Frame then glass.
			image.fill_rect(Rect2i(x0 - 3, y0 - 3, window_w + 6, window_h + 6), Color(0.86, 0.85, 0.82))
			image.fill_rect(Rect2i(x0, y0, window_w, window_h), Color(0.13, 0.16, 0.18))
			# Shutter beside the window on some floors.
			if floor_index % 2 == 1:
				image.fill_rect(Rect2i(x0 + window_w + 2, y0, int(float(window_w) * 0.45), window_h),
					Color(0.34, 0.28, 0.22))
		# Air-conditioning box.
		if floor_index % 2 == 0:
			var ac_x := int(float(width) * 0.72)
			image.fill_rect(Rect2i(ac_x, top + int(float(bottom - top) * 0.62), 14, 9), Color(0.55, 0.55, 0.54))
	# Parapet at the very top.
	image.fill_rect(Rect2i(0, 0, width, 8), Color(0.90, 0.89, 0.86))
	return ImageTexture.create_from_image(image)
