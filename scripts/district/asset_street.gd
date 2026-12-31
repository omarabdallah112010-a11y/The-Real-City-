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
var model_count: int = 0
var model_triangles: int = 0

var _tools: Dictionary = {}
var _materials: Dictionary = {}
var _font: Font = null
var _rng := RandomNumberGenerator.new()
## Separate stream for rooftop clutter, so adding detail on the roofs does not
## shift the building widths that another contributor's shape work depends on.
var _clutter := RandomNumberGenerator.new()
var _box: BoxMesh = null
var _cylinder: CylinderMesh = null
var _shop_names: Array = []
var _colliders: Array = []
var _collision_body: StaticBody3D = null
var _model_transforms: Dictionary = {}
var _model_tris: Dictionary = {}
var _model_shadow: Dictionary = {}
var _model_path: Dictionary = {}
var _model_cell: Dictionary = {}
var _lod_cache: Dictionary = {}
const MeshLOD := preload("res://scripts/district/mesh_lod.gd")


func build(font: Font, shop_names: Array) -> void:
	_font = font
	_shop_names = shop_names
	_rng.seed = 99117
	_clutter.seed = 7717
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
	_build_props()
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
	_materials["dish"] = _flat_material(Color("#d8d4cc"), 0.6, 0.2)
	# Faded canvas, the way an awning looks after two summers on the corniche.
	_materials["awning_teal"] = _flat_material(Color("#5f8f8a"), 0.9)
	_materials["awning_maroon"] = _flat_material(Color("#8d5a52"), 0.9)
	_materials["awning_ochre"] = _flat_material(Color("#b99a63"), 0.9)
	_materials["awning_green"] = _flat_material(Color("#6f8460"), 0.9)
	_materials["cloth_0"] = _flat_material(Color("#d9d3c6"), 0.95)
	_materials["cloth_1"] = _flat_material(Color("#9db4c0"), 0.95)
	_materials["cloth_2"] = _flat_material(Color("#c2a48e"), 0.95)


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


func _add_cylinder(material_name: String, centre: Vector3, radius: float, height: float, yaw: float = 0.0, pitch: float = 0.0) -> void:
	var rot := Basis(Vector3.UP, yaw)
	if pitch != 0.0:
		rot = rot * Basis(Vector3.RIGHT, pitch)
	_tool(material_name).append_from(_cylinder, 0,
		Transform3D(rot.scaled(Vector3(radius * 2.0, height, radius * 2.0)), centre + Vector3(0.0, base_y, 0.0)))
	triangle_count += 60


## Every collider is a box: buildings, kerbs, parked cars, lamp posts, bins.
## Cheap for a phone and enough to keep a body out of a wall.
func _add_collider(centre: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	_colliders.append({"centre": centre + Vector3(0.0, base_y, 0.0), "size": size, "yaw": yaw})


## Queue a real imported glTF model (Poly Haven, CC0, see
## assets/models/<name>/SOURCE.md). Instances are collected here and baked into
## one mesh per material in _bake_models(), so 50 props cost a handful of draw
## calls instead of one per node, which is what an Android frame budget wants.
## `cell` is the vertex-clustering size in metres for this instance: 0 keeps the
## original mesh for a hero position, anything else uses a derived low-detail
## mesh. See scripts/district/mesh_lod.gd and the SOURCE.md of each model.
func _add_model(path: String, tris: int, pos: Vector3, yaw: float, scl: float, casts_shadow: bool = false,
		cell: float = 0.05) -> void:
	var key := "%s@%.3f" % [path, cell]
	if not _model_transforms.has(key):
		_model_transforms[key] = []
		_model_path[key] = path
		_model_cell[key] = cell
		_model_shadow[key] = casts_shadow
	elif casts_shadow:
		_model_shadow[key] = true
	_model_transforms[key].append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(scl, scl, scl)),
		pos + Vector3(0.0, base_y, 0.0)))
	model_count += 1
	model_triangles += tris


## Bake every queued model instance into merged geometry, one surface per
## material. Keeps the models' own PBR materials, which is the whole point of
## using them, and keeps the draw-call count low.
func _bake_models() -> void:
	var tools: Dictionary = {}
	var shadow: Dictionary = {}
	model_triangles = 0
	for key in _model_transforms.keys():
		var path: String = String(_model_path[key])
		var cell: float = float(_model_cell[key])
		var scene: PackedScene = load(path)
		if scene == null:
			push_warning("street: model missing %s" % path)
			continue
		var root: Node = scene.instantiate()
		var casts: bool = bool(_model_shadow.get(key, false))
		for xf in _model_transforms[key]:
			_bake_node(root, xf, tools, cell)
		root.free()
		for material in tools.keys():
			shadow[material] = bool(shadow.get(material, false)) or casts
	for material in tools.keys():
		var tool: SurfaceTool = tools[material]
		var mesh: ArrayMesh = tool.commit()
		if mesh.get_surface_count() == 0:
			continue
		mesh.surface_set_material(0, material)
		var node := MeshInstance3D.new()
		node.name = "Props_%d" % merged_surfaces
		node.mesh = mesh
		# Small props do not need a shadow pass: on a phone that is a draw call
		# each. Lamp posts keep theirs because their shadow is the point.
		if not bool(shadow.get(material, false)):
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		for surface in range(mesh.get_surface_count()):
			var indices = mesh.surface_get_arrays(surface)[Mesh.ARRAY_INDEX]
			model_triangles += (indices.size() if indices != null else 0) / 3
		draw_calls += 1
		merged_surfaces += 1


func _lod_mesh(mesh: Mesh, cell: float) -> Mesh:
	if cell <= 0.0:
		return mesh
	if _lod_cache.has(mesh):
		return _lod_cache[mesh]
	var decimated: Mesh = MeshLOD.decimate(mesh, cell)
	_lod_cache[mesh] = decimated
	return decimated


func _bake_node(node: Node, parent_xf: Transform3D, tools: Dictionary, cell: float = 0.0) -> void:
	var xf := parent_xf
	if node is Node3D:
		xf = parent_xf * (node as Node3D).transform
	if node is MeshInstance3D:
		var mesh: Mesh = _lod_mesh((node as MeshInstance3D).mesh, cell)
		if mesh != null:
			for surface in range(mesh.get_surface_count()):
				var material: Material = mesh.surface_get_material(surface)
				if material == null:
					material = (node as MeshInstance3D).get_active_material(surface)
				if material == null:
					continue
				if not tools.has(material):
					var tool := SurfaceTool.new()
					tool.begin(Mesh.PRIMITIVE_TRIANGLES)
					tools[material] = tool
				tools[material].append_from(mesh, surface, xf)
	for child in node.get_children():
		_bake_node(child, xf, tools, cell)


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
	_bake_models()
	for material_name in _tools.keys():
		var tool: SurfaceTool = _tools[material_name]
		var mesh: ArrayMesh = tool.commit()
		if mesh.get_surface_count() == 0:
			continue
		mesh.surface_set_material(0, _materials[material_name])
		var node := MeshInstance3D.new()
		node.name = "Merged_%s" % material_name
		node.mesh = mesh
		# Glass, cloth, dishes and awnings cast no shadow anyone can see, and on
		# a phone every shadow pass is another draw call.
		if material_name.begins_with("glass") or material_name.begins_with("cloth") \
				or material_name.begins_with("awning") or material_name in ["dish", "wood"]:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
	# Roof clutter. A flat Alexandria roof is never empty: water tanks in every
	# size, satellite dishes, a stair box. All procedural.
	_add_box(wall, origin + Vector3(-width * 0.28, height + 1.2, 0.0), Vector3(3.0, 2.4, 3.2), yaw)
	for t in range(_clutter.randi_range(2, 4)):
		var tx := _clutter.randf_range(-width * 0.42, width * 0.42)
		var tz := _clutter.randf_range(-depth * 0.34, depth * 0.34)
		var tr := _clutter.randf_range(0.5, 0.95)
		var th := _clutter.randf_range(1.0, 1.9)
		_add_cylinder("roof", origin + Vector3(tx, height + th * 0.5 + 0.1, tz), tr, th, _clutter.randf_range(0.0, TAU))
	for d in range(_clutter.randi_range(1, 3)):
		var dx := _clutter.randf_range(-width * 0.4, width * 0.4)
		var dz := _clutter.randf_range(-depth * 0.3, depth * 0.3)
		_add_box("metal", origin + Vector3(dx, height + 0.3, dz), Vector3(0.07, 0.6, 0.07))
		_add_cylinder("dish", origin + Vector3(dx, height + 0.62, dz), 0.44, 0.05,
			_clutter.randf_range(0.0, TAU), deg_to_rad(38.0))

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
					# Window grille over the street-level glass.
					for g in range(4):
						_add_box("metal", centre + normal * 0.12 + right * (-0.45 + float(g) * 0.3),
							Vector3(0.05, 1.35, 0.05), yaw)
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
				# Washing line across the balcony, cloth hanging from it.
				var line := slab + normal * 0.55 + Vector3(0.0, 1.15, 0.0)
				_add_box("metal", line, Vector3(2.2, 0.02, 0.02), yaw)
				for c in range(3):
					_add_box("cloth_%d" % (c % 3), line + right * (-0.72 + float(c) * 0.72) + Vector3(0.0, -0.26, 0.0),
						Vector3(0.44, 0.48, 0.03), yaw)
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
		var awning_key: String = ["awning_teal", "awning_maroon", "awning_ochre", "awning_green"][(bay + int(origin.x)) % 4]
		_add_box(awning_key, awning_centre, Vector3(width / float(bays) * 0.8, 0.14, 2.0), yaw, deg_to_rad(-14.0))
		_add_box(awning_key, awning_centre + normal * 1.0 + Vector3(0.0, -0.3, 0.0),
			Vector3(width / float(bays) * 0.8, 0.42, 0.06), yaw)
		# Real roller shutter (Poly Haven, CC0) on some shops, some of them half open.
		if (bay + int(origin.x / 7.0)) % 3 != 1:
			var lift := 0.0 if (bay % 2 == 0) else 0.62
			_add_model("res://assets/models/rollershutter_window_01/rollershutter_window_01_1k.gltf", 1104,
				centre + normal * 0.2 - Vector3(0.0, 1.25 - lift, 0.0), atan2(normal.x, normal.z), 1.05, false, 0.0)
		if sign_count < 8 and _font != null and not _shop_names.is_empty():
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

	# Parked cars in four paints, plus taxis marked as taxis: white body, black
	# front and rear panels, a sign on the roof. All procedural, all our own mesh.
	var paints := [
		["car_light", Color("#cfcabd"), false],
		["taxi", Color("#e8e2d2"), true],
	]
	var car_transforms: Dictionary = {}
	for paint in paints:
		car_transforms[paint[0]] = []
	x = -LENGTH * 0.5 + 16.0
	while x < LENGTH * 0.5 - 10.0:
		var side := 1.0 if _rng.randf() < 0.5 else -1.0
		var basis := Basis(Vector3.UP, PI * 0.5 + _rng.randf_range(-0.02, 0.02))
		var car_pos := Vector3(x, base_y + 0.05, side * (ROAD_HALF - 1.4))
		var roll := _rng.randf()
		var key: String = "taxi" if roll > 0.72 else "car_light"
		car_transforms[key].append(Transform3D(basis, car_pos))
		_add_collider(car_pos + Vector3(0.0, 0.75, 0.0), Vector3(1.9, 1.5, 4.4), PI * 0.5)
		x += _rng.randf_range(14.0, 26.0)
	for paint in paints:
		_add_multimesh(String(paint[0]), _car_mesh(paint[1], paint[2]), car_transforms[paint[0]], 340, Color.BLACK)

	# Bollards are static merged geometry; lamp posts are real models, placed in
	# _build_props().
	x = -LENGTH * 0.5 + 6.0
	while x < LENGTH * 0.5:
		for side in [-1.0, 1.0]:
			_add_cylinder("metal", Vector3(x, 0.45, side * (ROAD_HALF + 0.6)), 0.12, 0.9)
			if int(x) % 3 == 0:
				_add_box("metal", Vector3(x + 2.0, 0.55, side * (ROAD_HALF + PAVEMENT - 0.8)), Vector3(0.5, 0.9, 0.5))
		x += 12.0


## Real CC0 models along the street: lamp posts, benches, bins, planters and
## cafe sets. Poly Haven, glTF, recorded in assets/models/<name>/SOURCE.md.
## Roller shutters are placed on the shopfronts in _commercial().
func _build_props() -> void:
	var pavement_y := 0.14
	var x := -LENGTH * 0.5 + 24.0
	while x < LENGTH * 0.5 - 12.0:
		for side in [-1.0, 1.0]:
			var yaw := 0.0 if side > 0.0 else PI
			# The two lamps nearest the comparison camera keep the full mesh; the
			# rest use the derived low-detail one.
			var cell := 0.0 if (x > -60.0 and x < 0.0) else 0.05
			_add_model("res://assets/models/street_lamp_01/street_lamp_01_1k.gltf", 30610,
				Vector3(x, pavement_y, side * (ROAD_HALF + 0.85)), yaw, 1.55, true, cell)
			_add_collider(Vector3(x, 3.2, side * (ROAD_HALF + 0.85)), Vector3(0.5, 6.4, 0.5))
		x += 78.0

	# Benches on the residential pavement, facing the road.
	x = -LENGTH * 0.5 + 44.0
	while x < LENGTH * 0.5 - 30.0:
		_add_model("res://assets/models/modular_street_seating/modular_street_seating_1k.gltf", 25156,
			Vector3(x, pavement_y + 0.29, ROAD_HALF + 4.6), PI, 1.0)
		_add_collider(Vector3(x, pavement_y + 0.35, ROAD_HALF + 4.6), Vector3(1.9, 0.7, 1.2), PI)
		x += 132.0

	x = -LENGTH * 0.5 + 50.0
	while x < LENGTH * 0.5 - 20.0:
		for side in [-1.0, 1.0]:
			_add_model("res://assets/models/metal_trash_can/metal_trash_can_1k.gltf", 13960,
				Vector3(x, pavement_y + 0.08, side * (ROAD_HALF + 1.7)), _rng.randf_range(0.0, TAU), 1.0)
			_add_collider(Vector3(x, pavement_y + 0.5, side * (ROAD_HALF + 1.7)), Vector3(0.7, 1.0, 0.7))
		x += 104.0

	x = -LENGTH * 0.5 + 34.0
	while x < LENGTH * 0.5 - 20.0:
		_add_model("res://assets/models/planter_box_02/planter_box_02_1k.gltf", 10944,
			Vector3(x, pavement_y, -(ROAD_HALF + PAVEMENT + 0.4)), 0.0, 1.1)
		_add_collider(Vector3(x, pavement_y + 0.25, -(ROAD_HALF + PAVEMENT + 0.4)), Vector3(1.4, 0.5, 0.6))
		x += 78.0

	x = -LENGTH * 0.5 + 62.0
	while x < LENGTH * 0.5 - 20.0:
		_add_model("res://assets/models/outdoor_table_chair_set_01/outdoor_table_chair_set_01_1k.gltf", 9828,
			Vector3(x, pavement_y, ROAD_HALF + 5.4), _rng.randf_range(-0.4, 0.4), 1.0)
		_add_collider(Vector3(x, pavement_y + 0.4, ROAD_HALF + 5.4), Vector3(1.0, 0.9, 1.8))
		x += 120.0


func _add_multimesh(node_name: String, mesh: Mesh, transforms: Array, tris_per_instance: int,
		emission: Color = Color(0.10, 0.16, 0.06)) -> void:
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
	# Palms carry a little green bounce light; cars must not, or the paint
	# turns green.
	material.emission_enabled = emission != Color.BLACK
	material.emission = emission
	material.emission_energy_multiplier = 1.0
	node.material_override = material
	add_child(node)
	draw_calls += 1
	triangle_count += tris_per_instance * transforms.size()


# ---------------------------------------------------------------- assets

## Coloured mesh builder. SurfaceTool.set_color() does not reach geometry added
## with append_from(), so a mesh built that way carries no vertex colours and
## renders black under a material that uses vertex colour as albedo. This writes
## the colour array itself, part by part.
class MeshBuilder:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()

	func add(source: Mesh, xform: Transform3D, colour: Color) -> void:
		var arrays := source.surface_get_arrays(0)
		var src_v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var src_n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var src_uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var src_i: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var normal_basis := xform.basis.inverse().transposed()
		var base := verts.size()
		for i in range(src_v.size()):
			verts.append(xform * src_v[i])
			norms.append((normal_basis * src_n[i]).normalized())
			uvs.append(src_uv[i] if i < src_uv.size() else Vector2.ZERO)
			cols.append(colour)
		if src_i.is_empty():
			for i in range(src_v.size()):
				idx.append(base + i)
		else:
			for i in src_i:
				idx.append(base + i)

	func build() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_COLOR] = cols
		arrays[Mesh.ARRAY_INDEX] = idx
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh


func _palm_mesh() -> ArrayMesh:
	var builder := MeshBuilder.new()
	var y := 0.0
	var radius := 0.4
	for segment in range(4):
		var trunk := CylinderMesh.new()
		trunk.top_radius = radius * 0.82
		trunk.bottom_radius = radius
		trunk.height = 2.0
		trunk.radial_segments = 7
		builder.add(trunk, Transform3D(Basis(), Vector3(0.05 * float(segment), y + 1.0, 0.0)),
			Color("#7a6247").darkened(0.1 * float(segment)))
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
			builder.add(frond, Transform3D(basis, basis.z * 1.6 + Vector3(0.15, y + 0.3 + float(row) * 0.22, 0.0)),
				leaf_a if (i + row) % 2 == 0 else leaf_b)
	return builder.build()


func _car_mesh(paint: Color = Color("#c9c2b4"), taxi: bool = false) -> ArrayMesh:
	var builder := MeshBuilder.new()
	var body := BoxMesh.new()
	body.size = Vector3(1.8, 0.7, 4.3)
	builder.add(body, Transform3D(Basis(), Vector3(0.0, 0.6, 0.0)), paint)
	var cabin := BoxMesh.new()
	cabin.size = Vector3(1.66, 0.6, 2.0)
	builder.add(cabin, Transform3D(Basis(), Vector3(0.0, 1.24, -0.1)), Color("#2c3a42"))
	var wheel := CylinderMesh.new()
	wheel.top_radius = 0.32
	wheel.bottom_radius = 0.32
	wheel.height = 0.22
	wheel.radial_segments = 8
	for sx in [-0.9, 0.9]:
		for sz in [-1.3, 1.3]:
			builder.add(wheel, Transform3D(Basis(Vector3.FORWARD, deg_to_rad(90.0)), Vector3(sx, 0.32, sz)), Color("#1c2026"))
	if taxi:
		# The black panels front and rear that make an Egyptian taxi a taxi,
		# and the lit sign on the roof.
		var panel := BoxMesh.new()
		panel.size = Vector3(1.82, 0.46, 0.6)
		builder.add(panel, Transform3D(Basis(), Vector3(0.0, 0.34, 1.9)), Color("#20242a"))
		builder.add(panel, Transform3D(Basis(), Vector3(0.0, 0.34, -1.9)), Color("#20242a"))
		var sign := BoxMesh.new()
		sign.size = Vector3(0.62, 0.2, 0.26)
		builder.add(sign, Transform3D(Basis(), Vector3(0.0, 1.64, -0.1)), Color("#f0c33c"))
	return builder.build()
