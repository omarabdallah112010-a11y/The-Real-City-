class_name AssetStreet
extends Node3D

## One Egyptian street built from four purpose-built assets (residential block,
## commercial block, palm, car) on top of a small PBR material set.
##
## Everything static is merged into one mesh per material, so the whole street
## costs roughly a dozen draw calls instead of one per object. Palms, cars and
## lamps repeat through MultiMesh. Geometry is real: window reveals, sills,
## shutters, balcony rails, cornices, roof tanks, shopfront frames, kerbs,
## crossings, bollards and bins.

const LENGTH := 260.0
const ROAD_HALF := 7.0
const PAVEMENT := 6.0
const BUILDING_SETBACK := 3.0

var base_y: float = 0.12
var triangle_count: int = 0
var building_count: int = 0
var sign_count: int = 0
var draw_calls: int = 0
var merged_surfaces: int = 0

var _tools: Dictionary = {}
var _materials: Dictionary = {}
var _font: Font = null
var _rng := RandomNumberGenerator.new()
var _box: BoxMesh = null
var _cylinder: CylinderMesh = null
var _shop_names: Array = []
var _colliders: Array = []
var _collision_body: StaticBody3D = null


func build(font: Font, shop_names: Array) -> void:
	_font = font
	_shop_names = shop_names
	_rng.seed = 99117
	if _box == null:
		_box = BoxMesh.new()
		_box.size = Vector3.ONE
	if _cylinder == null:
		_cylinder = CylinderMesh.new()
		_cylinder.top_radius = 0.5
		_cylinder.bottom_radius = 0.5
		_cylinder.height = 1.0
		_cylinder.radial_segments = 10
	_setup_materials()
	_build_road()
	_build_blocks()
	_build_furniture()
	_commit()


# ---------------------------------------------------------------- materials

func _setup_materials() -> void:
	_materials["wall_ochre"] = _wall_material(Color("#d9b98a"))
	_materials["wall_cream"] = _wall_material(Color("#e8ddc4"))
	_materials["wall_sand"] = _wall_material(Color("#cfb494"))
	_materials["wall_grey"] = _wall_material(Color("#b9bdb8"))
	_materials["trim"] = _flat_material(Color("#f3ede0"), 0.75)
	_materials["glass"] = _glass_material()
	_materials["wood"] = _flat_material(Color("#6a4a30"), 0.8)
	_materials["metal"] = _flat_material(Color("#3a4148"), 0.55, 0.35)
	_materials["roof"] = _flat_material(Color("#9c9488"), 0.95)


func _wall_material(color: Color) -> StandardMaterial3D:
	# One real CC0 plaster surface (Poly Haven, CC0 1.0, see
	# assets/textures/plastered_wall/SOURCE.md), tinted per wall material so the
	# street keeps four distinct building tones without four texture sets.
	# Verified first in scenes/wall_test.tscn, then here.
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.albedo_texture = load("res://assets/textures/plastered_wall/plastered_wall_diff_1k.jpg")
	material.normal_enabled = true
	material.normal_texture = load("res://assets/textures/plastered_wall/plastered_wall_nor_gl_1k.jpg")
	material.normal_scale = 0.5
	material.roughness_texture = load("res://assets/textures/plastered_wall/plastered_wall_rough_1k.jpg")
	material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GRAYSCALE
	material.roughness = 1.0
	material.uv1_scale = Vector3(3.0, 3.0, 1.0)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return material


func _flat_material(color: Color, roughness: float, metallic: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material


func _glass_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#243038")
	material.roughness = 0.35
	material.metallic = 0.15
	material.metallic_specular = 0.35
	return material


## Tileable grain, used as a cheap albedo detail everywhere.
func _grain_texture(base: Color, strength: float, seed_value: int, size: int = 128) -> ImageTexture:
	var image := Image.create(size, size, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var blotches: Array = []
	for i in range(18):
		blotches.append(Vector3(rng.randf() * float(size), rng.randf() * float(size), rng.randf_range(6.0, 26.0)))
	for y in range(size):
		for x in range(size):
			var value := 1.0
			for blotch in blotches:
				var dx: float = fposmod(float(x) - blotch.x + float(size) * 0.5, float(size)) - float(size) * 0.5
				var dy: float = fposmod(float(y) - blotch.y + float(size) * 0.5, float(size)) - float(size) * 0.5
				var d := sqrt(dx * dx + dy * dy)
				if d < blotch.z:
					value -= (1.0 - d / blotch.z) * 0.09 * strength
			value += rng.randf_range(-0.04, 0.04) * strength
			image.set_pixel(x, y, Color(base.r * value, base.g * value, base.b * value))
	return ImageTexture.create_from_image(image)


## Normal map from the same grain, so surfaces catch the low sun.
func _normal_texture(seed_value: int, strength: float, size: int = 128) -> ImageTexture:
	var height := Image.create(size, size, false, Image.FORMAT_L8)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 977
	var blotches: Array = []
	for i in range(14):
		blotches.append(Vector3(rng.randf() * float(size), rng.randf() * float(size), rng.randf_range(4.0, 18.0)))
	for y in range(size):
		for x in range(size):
			var value := 0.5
			for blotch in blotches:
				var dx: float = fposmod(float(x) - blotch.x + float(size) * 0.5, float(size)) - float(size) * 0.5
				var dy: float = fposmod(float(y) - blotch.y + float(size) * 0.5, float(size)) - float(size) * 0.5
				var d := sqrt(dx * dx + dy * dy)
				if d < blotch.z:
					value += (1.0 - d / blotch.z) * 0.28 * strength
			height.set_pixel(x, y, Color(value, value, value))
	var normal := Image.create(size, size, false, Image.FORMAT_RGB8)
	for y in range(size):
		for x in range(size):
			var left := height.get_pixel((x - 1 + size) % size, y).r
			var right := height.get_pixel((x + 1) % size, y).r
			var up := height.get_pixel(x, (y - 1 + size) % size).r
			var down := height.get_pixel(x, (y + 1) % size).r
			var n := Vector3((left - right) * 2.0, (up - down) * 2.0, 1.0).normalized()
			normal.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5))
	return ImageTexture.create_from_image(normal)


# ---------------------------------------------------------------- geometry

func _tool(material_name: String) -> SurfaceTool:
	if not _tools.has(material_name):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[material_name] = tool
	return _tools[material_name]


func _add_box(material_name: String, centre: Vector3, size: Vector3, yaw: float = 0.0, pitch: float = 0.0) -> void:
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	_tool(material_name).append_from(_box, 0, Transform3D(basis.scaled(size), centre + Vector3(0.0, base_y, 0.0)))
	triangle_count += 12


func _add_cylinder(material_name: String, centre: Vector3, radius: float, height: float, yaw: float = 0.0) -> void:
	_tool(material_name).append_from(_cylinder, 0,
		Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(radius * 2.0, height, radius * 2.0)), centre + Vector3(0.0, base_y, 0.0)))
	triangle_count += 60


## Every collider is a box: buildings, kerbs, parked cars, lamp posts, bins.
## Cheap for a phone and enough to keep a body out of a wall.
func _add_collider(centre: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	_colliders.append({"centre": centre + Vector3(0.0, base_y, 0.0), "size": size, "yaw": yaw})


## Ground height at a world position, asked instead of assumed. Casts down
## through the real collision world; falls back to the street surface if the
## node is not in the tree yet or nothing is hit.
func ground_height_at(world_pos: Vector3) -> float:
	if is_inside_tree():
		var space := get_world_3d().direct_space_state
		var from := Vector3(world_pos.x, world_pos.y + 200.0, world_pos.z)
		var to := Vector3(world_pos.x, world_pos.y - 200.0, world_pos.z)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to))
		if not hit.is_empty():
			return float(hit["position"].y)
	return base_y


func _commit() -> void:
	for material_name in _tools.keys():
		var tool: SurfaceTool = _tools[material_name]
		var mesh: ArrayMesh = tool.commit()
		if mesh.get_surface_count() == 0:
			continue
		mesh.surface_set_material(0, _materials[material_name])
		var node := MeshInstance3D.new()
		node.name = "Merged_%s" % material_name
		node.mesh = mesh
		add_child(node)
		draw_calls += 1
		merged_surfaces += 1

	if not _colliders.is_empty():
		_collision_body = StaticBody3D.new()
		_collision_body.name = "StreetCollision"
		for spec in _colliders:
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = spec["size"]
			shape.shape = box
			shape.transform = Transform3D(Basis(Vector3.UP, float(spec["yaw"])), spec["centre"])
			_collision_body.add_child(shape)
		add_child(_collision_body)


# ---------------------------------------------------------------- street

func _build_road() -> void:
	var asphalt := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(LENGTH, ROAD_HALF * 2.0)
	asphalt.mesh = plane
	asphalt.position = Vector3(0.0, base_y + 0.01, 0.0)
	asphalt.material_override = _pbr_surface_material(
		"res://assets/textures/asphalt_02/asphalt_02_diff_1k.jpg",
		"res://assets/textures/asphalt_02/asphalt_02_nor_gl_1k.jpg",
		"res://assets/textures/asphalt_02/asphalt_02_rough_1k.jpg",
		Vector2(64.0, 3.4), 0.9)
	add_child(asphalt)
	draw_calls += 1
	triangle_count += 2

	for side in [-1.0, 1.0]:
		var pavement := MeshInstance3D.new()
		var slab := PlaneMesh.new()
		slab.size = Vector2(LENGTH, PAVEMENT + BUILDING_SETBACK + 3.0)
		pavement.mesh = slab
		pavement.position = Vector3(0.0, base_y + 0.11, side * (ROAD_HALF + (PAVEMENT + BUILDING_SETBACK + 3.0) * 0.5))
		pavement.material_override = _pbr_surface_material(
			"res://assets/textures/concrete_pavement/concrete_pavement_diff_1k.jpg",
			"res://assets/textures/concrete_pavement/concrete_pavement_nor_gl_1k.jpg",
			"res://assets/textures/concrete_pavement/concrete_pavement_rough_1k.jpg",
			Vector2(43.0, 2.0), 0.8)
		add_child(pavement)
		draw_calls += 1
		triangle_count += 2
		_add_collider(Vector3(0.0, -0.5, 0.0), Vector3(LENGTH, 1.0, ROAD_HALF * 2.0))
		_add_collider(Vector3(0.0, -0.11, side * (ROAD_HALF + (PAVEMENT + BUILDING_SETBACK + 3.0) * 0.5)),
			Vector3(LENGTH, 0.5, PAVEMENT + BUILDING_SETBACK + 3.0))
		# Kerb along the road edge.
		_add_box("trim", Vector3(0.0, 0.09, side * ROAD_HALF), Vector3(LENGTH, 0.34, 0.4))
		_add_collider(Vector3(0.0, 0.09, side * ROAD_HALF), Vector3(LENGTH, 0.34, 0.4))
		# Lane dashes.
	for i in range(int(LENGTH / 9.0)):
		_add_box("trim", Vector3(-LENGTH * 0.5 + 4.0 + float(i) * 9.0, 0.02, 0.0), Vector3(3.0, 0.02, 0.14))
	# Zebra crossing near the middle.
	for i in range(7):
		_add_box("trim", Vector3(-4.0 + float(i) * 1.3, 0.02, 0.0), Vector3(0.6, 0.02, ROAD_HALF * 1.9))


## Real PBR surface from a CC0 texture set (see assets/textures/*/SOURCE.md).
func _pbr_surface_material(albedo_path: String, normal_path: String, roughness_path: String,
		uv: Vector2, normal_strength: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = load(albedo_path)
	material.normal_enabled = true
	material.normal_texture = load(normal_path)
	material.normal_scale = normal_strength
	material.roughness_texture = load(roughness_path)
	material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GRAYSCALE
	material.roughness = 1.0
	material.uv1_scale = Vector3(uv.x, uv.y, 1.0)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return material


func _surface_material(color: Color, roughness: float, metallic: float, seed_value: int, uv: float, lines: int = 0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.albedo_texture = _grain_texture(color, 1.2, seed_value, 256)
	material.uv1_scale = Vector3(uv, uv * 0.35, 1.0)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.roughness = roughness
	material.metallic = metallic
	material.normal_enabled = false
	return material


func _build_blocks() -> void:
	var wall_keys := ["wall_ochre", "wall_cream", "wall_sand", "wall_grey"]
	var x := -LENGTH * 0.5 + 14.0
	var index := 0
	while x < LENGTH * 0.5 - 16.0:
		var width := _rng.randf_range(15.0, 22.0)
		var wall: String = wall_keys[index % wall_keys.size()]
		# North side: commercial, facing the street (+Z).
		_commercial(Vector3(x + width * 0.5, 0.0, -ROAD_HALF - PAVEMENT - BUILDING_SETBACK), width, 16.0, wall, 0.0)
		# South side: residential, facing the street (-Z).
		var wall2: String = wall_keys[(index + 2) % wall_keys.size()]
		var floors := _rng.randi_range(4, 6)
		_residential(Vector3(x + width * 0.5 + 2.0, 0.0, ROAD_HALF + PAVEMENT + BUILDING_SETBACK + 15.0),
			width, 15.0, floors, PI, wall2)
		x += width + _rng.randf_range(2.0, 4.0)
		index += 1


func _residential(origin: Vector3, width: float, depth: float, floors: int, yaw: float, wall: String) -> void:
	var floor_height := 3.2
	var height := float(floors) * floor_height + 1.2
	_add_box(wall, origin + Vector3(0.0, height * 0.5, 0.0), Vector3(width, height, depth), yaw)
	_add_collider(origin + Vector3(0.0, height * 0.5, 0.0), Vector3(width, height, depth), yaw)
	building_count += 1
	_add_box("wall_sand", origin + Vector3(0.0, 0.55, 0.0), Vector3(width + 0.25, 1.1, depth + 0.25), yaw)
	_add_box("roof", origin + Vector3(0.0, height - 0.1, 0.0), Vector3(width + 0.2, 0.22, depth + 0.2), yaw)
	# Cornice and parapet.
	_add_box("trim", origin + Vector3(0.0, height + 0.15, 0.0), Vector3(width + 0.5, 0.35, depth + 0.5), yaw)
	_add_box(wall, origin + Vector3(0.0, height + 0.7, -depth * 0.5 + 0.2), Vector3(width, 1.0, 0.35), yaw)
	# Roof furniture: water tanks and a stair box.
	_add_cylinder("roof", origin + Vector3(width * 0.22, height + 1.4, depth * 0.15), 1.1, 1.9)
	_add_cylinder("roof", origin + Vector3(width * 0.05, height + 1.3, -depth * 0.2), 0.9, 1.6)
	_add_box(wall, origin + Vector3(-width * 0.28, height + 1.2, 0.0), Vector3(3.0, 2.4, 3.2), yaw)

	var normal := Vector3(sin(yaw), 0.0, cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var facade := origin + normal * (depth * 0.5)
	var bays := maxi(2, int(width / 4.2))

	for floor_index in range(floors):
		var y := float(floor_index) * floor_height + 1.9
		for bay in range(bays):
			var offset := (float(bay) + 0.5) / float(bays) - 0.5
			var centre := facade + right * (offset * width * 0.8) + Vector3(0.0, y, 0.0)
			if floor_index == 0:
				# Ground floor: a door and shuttered windows.
				if bay == 0:
					_add_box("wood", centre + normal * 0.06, Vector3(1.2, 2.3, 0.14), yaw)
				else:
					_add_box("glass", centre - normal * 0.06, Vector3(1.1, 1.3, 0.1), yaw)
					_add_box("wood", centre + right * 0.75 + normal * 0.02, Vector3(0.5, 1.3, 0.08), yaw)
				continue
			# Reveal, glass, sill and a shutter half the time.
			_add_box("trim", centre + normal * 0.03, Vector3(1.4, 1.8, 0.22), yaw)
			_add_box("glass", centre - normal * 0.1, Vector3(1.1, 1.5, 0.12), yaw)
			_add_box("trim", centre + normal * 0.16 + Vector3(0.0, -0.98, 0.0), Vector3(1.6, 0.1, 0.34), yaw)
			if (bay + floor_index) % 3 == 0:
				_add_box("wood", centre + right * 0.85 + normal * 0.1, Vector3(0.55, 1.5, 0.08), yaw)
			if floor_index % 2 == 1 and bay % 2 == 0:
				# Balcony: slab, front rail, two side rails.
				var slab := centre + normal * 0.7 + Vector3(0.0, -0.75, 0.0)
				_add_box("trim", slab, Vector3(2.4, 0.16, 1.4), yaw)
				_add_box("metal", slab + normal * 0.66 + Vector3(0.0, 0.5, 0.0), Vector3(2.4, 0.85, 0.08), yaw)
				_add_box("metal", slab + right * 1.16 + Vector3(0.0, 0.5, 0.0), Vector3(0.08, 0.85, 1.4), yaw)
				_add_box("metal", slab - right * 1.16 + Vector3(0.0, 0.5, 0.0), Vector3(0.08, 0.85, 1.4), yaw)
			# Air-conditioning box on some windows.
			if (bay * 3 + floor_index) % 4 == 1:
				_add_box("metal", centre + right * 0.95 + normal * 0.2 + Vector3(0.0, -0.55, 0.0), Vector3(0.7, 0.5, 0.35), yaw)


func _commercial(origin: Vector3, width: float, depth: float, wall: String, yaw: float) -> void:
	var floor_height := 3.4
	var floors := 3
	var height := float(floors) * floor_height + 1.4
	_add_box(wall, origin + Vector3(0.0, height * 0.5, 0.0), Vector3(width, height, depth), yaw)
	_add_collider(origin + Vector3(0.0, height * 0.5, 0.0), Vector3(width, height, depth), yaw)
	building_count += 1
	_add_box("wall_sand", origin + Vector3(0.0, 0.45, 0.0), Vector3(width + 0.25, 0.9, depth + 0.25), yaw)
	_add_box("roof", origin + Vector3(0.0, height - 0.1, 0.0), Vector3(width + 0.2, 0.22, depth + 0.2), yaw)
	_add_box("trim", origin + Vector3(0.0, height + 0.2, 0.0), Vector3(width + 0.6, 0.4, depth + 0.6), yaw)

	var normal := Vector3(sin(yaw), 0.0, cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var facade := origin + normal * (depth * 0.5)
	var bays := maxi(2, int(width / 5.5))

	# Ground floor: glazed shopfronts with a frame, a sign band and an awning.
	for bay in range(bays):
		var offset := (float(bay) + 0.5) / float(bays) - 0.5
		var centre := facade + right * (offset * width * 0.84) + Vector3(0.0, 1.55, 0.0)
		_add_box("glass", centre + normal * 0.06, Vector3(width / float(bays) * 0.78, 2.6, 0.12), yaw)
		_add_box("metal", centre + normal * 0.14 + Vector3(0.0, 1.35, 0.0), Vector3(width / float(bays) * 0.82, 0.12, 0.22), yaw)
		_add_box("metal", centre + normal * 0.14 + Vector3(0.0, -1.35, 0.0), Vector3(width / float(bays) * 0.82, 0.12, 0.22), yaw)
		# Sign band above the shopfront.
		_add_box("trim", centre + normal * 0.1 + Vector3(0.0, 1.75, 0.0), Vector3(width / float(bays) * 0.86, 0.9, 0.18), yaw)
		# Awning with thickness and a hanging valance.
		var awning_centre := centre + normal * 1.1 + Vector3(0.0, 1.05, 0.0)
		_add_box("wall_ochre", awning_centre, Vector3(width / float(bays) * 0.8, 0.14, 2.0), yaw, deg_to_rad(-14.0))
		_add_box("wall_ochre", awning_centre + normal * 1.0 + Vector3(0.0, -0.3, 0.0),
			Vector3(width / float(bays) * 0.8, 0.42, 0.06), yaw)
		if sign_count < 12 and _font != null and not _shop_names.is_empty():
			var text := String(_shop_names[sign_count % _shop_names.size()])
			var label := Label3D.new()
			label.text = text
			label.font = _font
			label.font_size = 64
			label.pixel_size = 0.0125
			label.modulate = Color("#fdf6e3")
			label.outline_size = 4
			label.outline_modulate = Color(0.0, 0.0, 0.0, 0.6)
			label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
			label.double_sided = false
			label.shaded = false
			label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
			label.transform = Transform3D(Basis(Vector3.UP, atan2(normal.x, normal.z)),
				centre + normal * 0.22 + Vector3(0.0, base_y + 1.75, 0.0))
			add_child(label)
			sign_count += 1

	# Upper floors: horizontal window bands.
	for floor_index in range(1, floors):
		var y := float(floor_index) * floor_height + 1.8
		for bay in range(bays):
			var offset := (float(bay) + 0.5) / float(bays) - 0.5
			var centre := facade + right * (offset * width * 0.84) + Vector3(0.0, y, 0.0)
			_add_box("trim", centre + normal * 0.03, Vector3(width / float(bays) * 0.6, 1.6, 0.2), yaw)
			_add_box("glass", centre - normal * 0.08, Vector3(width / float(bays) * 0.55, 1.35, 0.12), yaw)
			_add_box("trim", centre + normal * 0.14 + Vector3(0.0, -0.86, 0.0), Vector3(width / float(bays) * 0.64, 0.1, 0.3), yaw)


func _build_furniture() -> void:
	# Palms along both pavements.
	var palm := _palm_mesh()
	var palm_transforms: Array = []
	var x := -LENGTH * 0.5 + 8.0
	while x < LENGTH * 0.5:
		for side in [-1.0, 1.0]:
			var scale := _rng.randf_range(0.85, 1.2)
			var basis := Basis(Vector3.UP, _rng.randf_range(-0.6, 0.6)).scaled(Vector3(scale, scale, scale))
			palm_transforms.append(Transform3D(basis, Vector3(x + _rng.randf_range(-1.0, 1.0),
				base_y + 0.15, side * (ROAD_HALF + 2.2))))
		x += 18.0
	_add_multimesh("Palms", palm, palm_transforms, 260)

	# Parked cars.
	var car := _car_mesh()
	var car_transforms: Array = []
	x = -LENGTH * 0.5 + 16.0
	while x < LENGTH * 0.5 - 10.0:
		var side := 1.0 if _rng.randf() < 0.5 else -1.0
		var basis := Basis(Vector3.UP, PI * 0.5 + _rng.randf_range(-0.02, 0.02))
		var car_pos := Vector3(x, base_y + 0.05, side * (ROAD_HALF - 1.4))
		car_transforms.append(Transform3D(basis, car_pos))
		_add_collider(car_pos + Vector3(0.0, 0.75, 0.0), Vector3(1.9, 1.5, 4.4), PI * 0.5)
		x += _rng.randf_range(14.0, 26.0)
	_add_multimesh("Cars", car, car_transforms, 300)

	# Lamp posts, bollards and bins are static merged geometry.
	x = -LENGTH * 0.5 + 12.0
	while x < LENGTH * 0.5:
		for side in [-1.0, 1.0]:
			var base := Vector3(x, 0.0, side * (ROAD_HALF + 0.9))
			_add_cylinder("metal", base + Vector3(0.0, 3.2, 0.0), 0.09, 6.4)
			_add_collider(base + Vector3(0.0, 3.2, 0.0), Vector3(0.3, 6.4, 0.3))
			_add_box("metal", base + Vector3(0.0, 6.3, 0.0), Vector3(1.2, 0.12, 0.12))
			_add_box("trim", base + Vector3(0.55, 6.2, 0.0), Vector3(0.5, 0.22, 0.3))
		x += 26.0
	x = -LENGTH * 0.5 + 6.0
	while x < LENGTH * 0.5:
		for side in [-1.0, 1.0]:
			_add_cylinder("metal", Vector3(x, 0.45, side * (ROAD_HALF + 0.6)), 0.12, 0.9)
			if int(x) % 3 == 0:
				_add_box("metal", Vector3(x + 2.0, 0.55, side * (ROAD_HALF + PAVEMENT - 0.8)), Vector3(0.5, 0.9, 0.5))
		x += 12.0


func _add_multimesh(node_name: String, mesh: Mesh, transforms: Array, tris_per_instance: int) -> void:
	if transforms.is_empty():
		return
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	for i in range(transforms.size()):
		multimesh.set_instance_transform(i, transforms[i])
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = multimesh
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.95
	material.emission_enabled = true
	material.emission = Color(0.10, 0.16, 0.06)
	material.emission_energy_multiplier = 1.0
	node.material_override = material
	add_child(node)
	draw_calls += 1
	triangle_count += tris_per_instance * transforms.size()


# ---------------------------------------------------------------- assets

func _palm_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y := 0.0
	var radius := 0.4
	for segment in range(4):
		var trunk := CylinderMesh.new()
		trunk.top_radius = radius * 0.82
		trunk.bottom_radius = radius
		trunk.height = 2.0
		trunk.radial_segments = 7
		tool.set_color(Color("#7a6247").darkened(0.1 * float(segment)))
		tool.append_from(trunk, 0, Transform3D(Basis(), Vector3(0.05 * float(segment), y + 1.0, 0.0)))
		y += 2.0
		radius *= 0.82
	var frond := BoxMesh.new()
	frond.size = Vector3(0.5, 0.05, 3.4)
	var leaf_a := Color("#8cbb5f")
	var leaf_b := Color("#a3cd74")
	for row in range(3):
		var count := 9 + row * 2
		for i in range(count):
			var angle := TAU * float(i) / float(count) + float(row) * 0.42
			var droop := -42.0 + float(row) * 16.0
			var basis := Basis(Vector3.UP, angle) * Basis(Vector3.RIGHT, deg_to_rad(droop))
			tool.set_color(leaf_a if (i + row) % 2 == 0 else leaf_b)
			tool.append_from(frond, 0, Transform3D(basis, basis.z * 1.6 + Vector3(0.15, y + 0.3 + float(row) * 0.22, 0.0)))
	return tool.commit()


func _car_mesh() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := BoxMesh.new()
	body.size = Vector3(1.8, 0.7, 4.3)
	tool.set_color(Color("#c9c2b4"))
	tool.append_from(body, 0, Transform3D(Basis(), Vector3(0.0, 0.6, 0.0)))
	var cabin := BoxMesh.new()
	cabin.size = Vector3(1.66, 0.6, 2.0)
	tool.set_color(Color("#2c3a42"))
	tool.append_from(cabin, 0, Transform3D(Basis(), Vector3(0.0, 1.24, -0.1)))
	var wheel := CylinderMesh.new()
	wheel.top_radius = 0.32
	wheel.bottom_radius = 0.32
	wheel.height = 0.22
	wheel.radial_segments = 8
	tool.set_color(Color("#1c2026"))
	for sx in [-0.9, 0.9]:
		for sz in [-1.3, 1.3]:
			tool.append_from(wheel, 0, Transform3D(Basis(Vector3.FORWARD, deg_to_rad(90.0)), Vector3(sx, 0.32, sz)))
	return tool.commit()
