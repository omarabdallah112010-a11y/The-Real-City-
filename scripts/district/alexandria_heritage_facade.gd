class_name AlexandriaHeritageFacade
extends Node3D

## Original narrow-frontage central Alexandria / Bahary-inspired facade.
## Front faces -Z. Openings are true gaps in the masonry; glazing and shutters
## sit behind the facade plane. This is a separate typology, not a reskin of
## AlexandriaFacadeKit.

const WIDTH := 12.0
const DEPTH := 9.0
const FLOOR_H := 3.35
const FLOORS := 3
const FRONT_Z := -DEPTH * 0.5
const WALL_T := 0.32

var _box := BoxMesh.new()
var _tools: Dictionary = {}
var _materials: Dictionary = {}

func _ready() -> void:
	build()

func build() -> void:
	_box.size = Vector3.ONE
	_setup_materials()
	var height := float(FLOORS) * FLOOR_H + 1.25
	_build_shell(height)
	_build_ground_floor()
	_build_upper_floors()
	_build_roof(height)
	_commit()
	_build_collision(height)

func _build_shell(height: float) -> void:
	_add_box("plaster", Vector3(0, height * 0.5, DEPTH * 0.5 - WALL_T * 0.5), Vector3(WIDTH, height, WALL_T))
	for side in [-1.0, 1.0]:
		_add_box("plaster", Vector3(side * (WIDTH * 0.5 - WALL_T * 0.5), height * 0.5, 0), Vector3(WALL_T, height, DEPTH))
	_add_box("roof", Vector3(0, height - 0.12, 0), Vector3(WIDTH, 0.24, DEPTH))

func _build_ground_floor() -> void:
	# A single narrow shop opening with a recessed timber door and side display.
	var opening_width := 5.2
	var opening_height := 2.85
	for spec in [[-5.7625, 0.475], [-3.5625, 1.925], [3.5625, 1.925], [5.7625, 0.475]]:
		_add_box("plaster", Vector3(spec[0], opening_height * 0.5, FRONT_Z - WALL_T * 0.5), Vector3(spec[1], opening_height, WALL_T))
	_add_box("stone", Vector3(0, opening_height + 0.10, FRONT_Z - WALL_T * 0.5), Vector3(opening_width + 0.55, 0.20, WALL_T + 0.18))
	_add_box("timber", Vector3(-1.25, 1.38, FRONT_Z + 0.16), Vector3(2.35, 2.55, 0.12))
	_add_box("glass", Vector3(1.35, 1.42, FRONT_Z + 0.18), Vector3(2.05, 2.45, 0.10))
	_add_box("timber", Vector3(0.05, 1.42, FRONT_Z - 0.04), Vector3(0.10, 2.45, 0.10))
	# Timber sign fascia and a restrained metal canopy.
	_add_box("stone", Vector3(0, 3.18, FRONT_Z - 0.20), Vector3(6.1, 0.42, 0.34))
	_add_box("timber", Vector3(0, 3.23, FRONT_Z - 0.40), Vector3(5.65, 0.22, 0.10))
	_add_box("metal", Vector3(0, 3.48, FRONT_Z - 0.62), Vector3(5.8, 0.10, 0.85))
	# Shuttered narrow windows at both sides of the shop.
	for x in [-5.0, 5.0]:
		_add_box("glass", Vector3(x, 1.62, FRONT_Z + 0.15), Vector3(1.05, 1.35, 0.10))
		_add_box("timber", Vector3(x, 1.62, FRONT_Z - 0.02), Vector3(1.18, 1.48, 0.10))
		for slat in range(7):
			_add_box("metal", Vector3(x, 1.10 + float(slat) * 0.17, FRONT_Z - 0.10), Vector3(1.08, 0.035, 0.045))
	# Stone plinth and corner quoins add the older masonry rhythm.
	_add_box("stone", Vector3(0, 0.18, FRONT_Z - 0.05), Vector3(WIDTH, 0.36, 0.22))
	for x in [-5.72, 5.72]:
		for y in [0.78, 1.52, 2.26]:
			_add_box("stone", Vector3(x, y, FRONT_Z - 0.06), Vector3(0.42, 0.58, 0.24))

func _build_upper_floors() -> void:
	for floor_index in range(1, FLOORS):
		var base := float(floor_index) * FLOOR_H
		var centre_y := base + 1.78
		# Broad masonry piers separate three openings; no continuous front slab.
		_add_box("plaster", Vector3(0, base + 0.18, FRONT_Z - WALL_T * 0.5), Vector3(WIDTH, 0.36, WALL_T))
		_add_box("plaster", Vector3(0, base + 3.12, FRONT_Z - WALL_T * 0.5), Vector3(WIDTH, 0.42, WALL_T))
		for x in [-4.0, 0.0, 4.0]:
			_add_box("glass", Vector3(x, centre_y, FRONT_Z + 0.16), Vector3(2.82, 2.05, 0.10))
			_add_box("stone", Vector3(x, centre_y + 1.12, FRONT_Z - 0.16), Vector3(3.02, 0.16, 0.32))
			_add_box("stone", Vector3(x, centre_y - 1.12, FRONT_Z - 0.20), Vector3(3.10, 0.18, 0.40))
			# Deep timber shutters, split into leaves to read clearly from street level.
			for side in [-1.0, 1.0]:
				_add_box("timber", Vector3(x + side * 0.92, centre_y, FRONT_Z - 0.05), Vector3(0.42, 1.92, 0.12))
				for slat in range(8):
					_add_box("metal", Vector3(x + side * 0.92, centre_y - 0.78 + float(slat) * 0.22, FRONT_Z - 0.13), Vector3(0.36, 0.035, 0.04))
			if (floor_index + int(x)) % 2 == 0:
				_add_balcony(x, base + 0.48)
		# Masonry piers sit between the three openings, never through their centres.
		for spec in [[-5.7, 0.6], [-2.0, 1.18], [2.0, 1.18], [5.7, 0.6]]:
			_add_box("plaster", Vector3(spec[0], centre_y, FRONT_Z - WALL_T * 0.5), Vector3(spec[1], 2.55, WALL_T))
		# Continuous shallow belt course between storeys.
		_add_box("stone", Vector3(0, base + FLOOR_H - 0.06, FRONT_Z - 0.14), Vector3(WIDTH + 0.25, 0.14, 0.30))
	# Corner pilasters frame the whole facade.
	for x in [-5.72, 5.72]:
		_add_box("stone", Vector3(x, 6.0, FRONT_Z - 0.12), Vector3(0.34, 6.0, 0.28))

func _build_roof(height: float) -> void:
	_add_box("stone", Vector3(0, height + 0.55, FRONT_Z - 0.03), Vector3(WIDTH + 0.35, 0.92, 0.42))
	# A compact stair head and two rooftop water tanks, typical service clutter.
	_add_box("plaster", Vector3(-3.2, height + 1.0, 1.8), Vector3(3.0, 2.0, 3.0))
	for x in [-1.5, 3.8]:
		_add_box("tank", Vector3(x, height + 1.35, 1.5), Vector3(1.35, 1.7, 1.35))
		_add_box("metal", Vector3(x, height + 2.22, 1.5), Vector3(1.48, 0.10, 1.48))
	for i in range(4):
		_add_box("metal", Vector3(5.2, height + 0.25 + float(i) * 0.34, 3.0), Vector3(0.68, 0.045, 0.05))

func _build_collision(height: float) -> void:
	var body := StaticBody3D.new()
	body.name = "HeritageFacadeCollision"
	_add_collision_box(body, Vector3(0, height * 0.5, DEPTH * 0.5 - WALL_T * 0.5), Vector3(WIDTH, height, WALL_T))
	for side in [-1.0, 1.0]:
		_add_collision_box(body, Vector3(side * (WIDTH * 0.5 - WALL_T * 0.5), height * 0.5, 0), Vector3(WALL_T, height, DEPTH))
	var front_z := FRONT_Z - WALL_T * 0.5
	# Shop piers and lintel; central entrance remains open.
	for spec in [[-5.7625, 0.475], [-3.5625, 1.925], [3.5625, 1.925], [5.7625, 0.475]]:
		_add_collision_box(body, Vector3(spec[0], 1.425, front_z), Vector3(spec[1], 2.85, WALL_T))
	_add_collision_box(body, Vector3(0, 2.95, front_z), Vector3(5.2, 0.20, WALL_T))
	for floor_index in range(1, FLOORS):
		var base := float(floor_index) * FLOOR_H
		var y := base + 1.78
		_add_collision_box(body, Vector3(0, base + 0.18, front_z), Vector3(WIDTH, 0.36, WALL_T))
		_add_collision_box(body, Vector3(0, base + 3.12, front_z), Vector3(WIDTH, 0.42, WALL_T))
		for spec in [[-5.7, 0.6], [-2.0, 1.18], [2.0, 1.18], [5.7, 0.6]]:
			_add_collision_box(body, Vector3(spec[0], y, front_z), Vector3(spec[1], 2.55, WALL_T))
	add_child(body)

func _add_collision_box(body: StaticBody3D, centre: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = centre
	body.add_child(shape)

func _setup_materials() -> void:
	_materials["plaster"] = _mat(Color("#b8a58d"), 0.96)
	_materials["stone"] = _mat(Color("#d4c4a8"), 0.86)
	_materials["glass"] = _mat(Color("#293b42"), 0.24, 0.16)
	_materials["timber"] = _mat(Color("#654832"), 0.88)
	_materials["metal"] = _mat(Color("#41494a"), 0.55, 0.38)
	_materials["roof"] = _mat(Color("#8d877d"), 0.98)
	_materials["tank"] = _mat(Color("#9ca5a5"), 0.72, 0.10)

func _mat(color: Color, roughness: float, metallic: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material

func _add_box(material_name: String, centre: Vector3, size: Vector3) -> void:
	if not _tools.has(material_name):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[material_name] = tool
	var transform := Transform3D(Basis().scaled(size), centre)
	(_tools[material_name] as SurfaceTool).append_from(_box, 0, transform)

func _add_balcony(x: float, y: float) -> void:
	_add_box("stone", Vector3(x, y, FRONT_Z - 0.62), Vector3(3.18, 0.16, 1.18))
	_add_box("metal", Vector3(x, y + 0.52, FRONT_Z - 1.18), Vector3(3.0, 0.075, 0.075))
	for i in range(13):
		var bx := x - 1.38 + float(i) * 0.23
		_add_box("metal", Vector3(bx, y + 0.27, FRONT_Z - 1.18), Vector3(0.045, 0.50, 0.045))
	for side in [-1.0, 1.0]:
		_add_box("metal", Vector3(x + side * 1.48, y + 0.27, FRONT_Z - 0.62), Vector3(0.05, 0.50, 1.08))

func _commit() -> void:
	for key in _tools.keys():
		var mesh := (_tools[key] as SurfaceTool).commit()
		if mesh.get_surface_count() == 0:
			continue
		mesh.surface_set_material(0, _materials[key])
		var instance := MeshInstance3D.new()
		instance.name = "Heritage_" + String(key)
		instance.mesh = mesh
		add_child(instance)
