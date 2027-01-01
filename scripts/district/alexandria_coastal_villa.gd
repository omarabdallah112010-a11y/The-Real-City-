class_name AlexandriaCoastalVilla
extends Node3D

## Original low-rise coastal villa typology for Agami / Biṭṭāsh / Mandara-like
## residential pockets. Front faces -Z. Openings are true gaps in the wall.

const WIDTH := 16.0
const DEPTH := 12.0
const FLOOR_H := 3.25
const WALL_T := 0.32
const FRONT_Z := -DEPTH * 0.5

var _box := BoxMesh.new()
var _tools: Dictionary = {}
var _materials: Dictionary = {}

func _ready() -> void:
	build()

func build() -> void:
	_box.size = Vector3.ONE
	_setup_materials()
	var height := FLOOR_H * 2.0 + 1.15
	_build_shell(height)
	_build_ground()
	_build_upper()
	_build_roof(height)
	_commit()
	_build_collision(height)

func _build_shell(height: float) -> void:
	_add_box("plaster", Vector3(0, height * 0.5, DEPTH * 0.5 - WALL_T * 0.5), Vector3(WIDTH, height, WALL_T))
	for side in [-1.0, 1.0]:
		_add_box("plaster", Vector3(side * (WIDTH * 0.5 - WALL_T * 0.5), height * 0.5, 0), Vector3(WALL_T, height, DEPTH))
	_add_box("roof", Vector3(0, height - 0.12, 0), Vector3(WIDTH, 0.24, DEPTH))

func _build_ground() -> void:
	var y := 1.42
	# Two broad picture windows and a recessed central entrance.
	for x in [-4.6, 4.6]:
		_add_box("glass", Vector3(x, y, FRONT_Z + 0.16), Vector3(2.85, 2.05, 0.10))
		_add_box("stone", Vector3(x, y + 1.12, FRONT_Z - 0.15), Vector3(3.05, 0.16, 0.32))
		_add_box("stone", Vector3(x, y - 1.12, FRONT_Z - 0.15), Vector3(3.05, 0.18, 0.34))
		for side in [-1.0, 1.0]:
			_add_box("metal", Vector3(x + side * 1.48, y, FRONT_Z - 0.12), Vector3(0.10, 2.18, 0.20))
	# Masonry piers between the windows and door.
	for spec in [[-7.25, 1.5], [-2.0, 2.0], [2.0, 2.0], [7.25, 1.5]]:
		_add_box("plaster", Vector3(spec[0], 1.55, FRONT_Z - WALL_T * 0.5), Vector3(spec[1], 3.1, WALL_T))
	_add_box("timber", Vector3(0, 1.35, FRONT_Z + 0.12), Vector3(1.65, 2.55, 0.12))
	_add_box("stone", Vector3(0, 2.72, FRONT_Z - 0.14), Vector3(2.0, 0.18, 0.32))
	_add_box("stone", Vector3(0, 3.16, FRONT_Z - 0.14), Vector3(WIDTH + 0.24, 0.18, 0.34))
	# Shallow entry canopy and two square columns.
	_add_box("roof", Vector3(0, 3.42, FRONT_Z - 0.82), Vector3(3.4, 0.18, 1.55))
	for x in [-1.45, 1.45]:
		_add_box("stone", Vector3(x, 1.72, FRONT_Z - 1.35), Vector3(0.22, 2.9, 0.22))

func _build_upper() -> void:
	var base := FLOOR_H
	var y := base + 1.72
	# Two large terrace doors/windows separated by a broad central pier.
	for x in [-4.2, 4.2]:
		_add_box("glass", Vector3(x, y, FRONT_Z + 0.16), Vector3(3.35, 2.12, 0.10))
		_add_box("stone", Vector3(x, y + 1.16, FRONT_Z - 0.16), Vector3(3.55, 0.16, 0.34))
		_add_box("stone", Vector3(x, y - 1.16, FRONT_Z - 0.16), Vector3(3.55, 0.18, 0.36))
		_add_box("timber", Vector3(x - 1.45, y, FRONT_Z - 0.02), Vector3(0.42, 2.0, 0.12))
		_add_box("timber", Vector3(x + 1.45, y, FRONT_Z - 0.02), Vector3(0.42, 2.0, 0.12))
		_add_balcony(x, base + 0.42)
	# Four wall piers keep the two upper openings clear.
	for spec in [[-6.94, 2.12], [0.0, 5.05], [6.94, 2.12]]:
		_add_box("plaster", Vector3(spec[0], y, FRONT_Z - WALL_T * 0.5), Vector3(spec[1], 2.62, WALL_T))
	_add_box("plaster", Vector3(0, base + 0.18, FRONT_Z - WALL_T * 0.5), Vector3(WIDTH, 0.36, WALL_T))
	_add_box("plaster", Vector3(0, base + 3.08, FRONT_Z - WALL_T * 0.5), Vector3(WIDTH, 0.34, WALL_T))
	_add_box("stone", Vector3(0, base + FLOOR_H - 0.06, FRONT_Z - 0.14), Vector3(WIDTH + 0.30, 0.16, 0.34))

func _build_roof(height: float) -> void:
	_add_box("stone", Vector3(0, height + 0.52, FRONT_Z - 0.02), Vector3(WIDTH + 0.35, 0.92, 0.42))
	# Pergola and shaded roof terrace.
	for x in [-5.2, -1.75, 1.75, 5.2]:
		_add_box("timber", Vector3(x, height + 1.55, -1.2), Vector3(0.16, 2.0, 0.16))
	for z in [-3.1, -1.2, 0.7]:
		_add_box("timber", Vector3(0, height + 2.48, z), Vector3(11.0, 0.14, 0.16))
	for x in [-5.6, 5.6]:
		_add_box("tank", Vector3(x, height + 1.35, 3.0), Vector3(1.25, 1.55, 1.25))

func _build_collision(height: float) -> void:
	var body := StaticBody3D.new()
	body.name = "CoastalVillaCollision"
	_add_collision_box(body, Vector3(0, height * 0.5, DEPTH * 0.5 - WALL_T * 0.5), Vector3(WIDTH, height, WALL_T))
	for side in [-1.0, 1.0]:
		_add_collision_box(body, Vector3(side * (WIDTH * 0.5 - WALL_T * 0.5), height * 0.5, 0), Vector3(WALL_T, height, DEPTH))
	# Ground-floor piers, leaving both windows and the entry passage clear.
	for spec in [[-7.25, 1.5], [-2.0, 2.0], [2.0, 2.0], [7.25, 1.5]]:
		_add_collision_box(body, Vector3(spec[0], 1.55, FRONT_Z - WALL_T * 0.5), Vector3(spec[1], 3.1, WALL_T))
	# Upper floor piers and horizontal masonry bands.
	var base := FLOOR_H
	var y := base + 1.72
	# Match the visible upper-floor masonry panels exactly. The previous narrow
	# inner collision piers left the broad central rendered wall non-solid.
	for spec in [[-6.94, 2.12], [0.0, 5.05], [6.94, 2.12]]:
		_add_collision_box(body, Vector3(spec[0], y, FRONT_Z - WALL_T * 0.5), Vector3(spec[1], 2.62, WALL_T))
	_add_collision_box(body, Vector3(0, base + 0.18, FRONT_Z - WALL_T * 0.5), Vector3(WIDTH, 0.36, WALL_T))
	_add_collision_box(body, Vector3(0, base + 3.08, FRONT_Z - WALL_T * 0.5), Vector3(WIDTH, 0.34, WALL_T))
	add_child(body)

func _add_collision_box(body: StaticBody3D, centre: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = centre
	body.add_child(shape)

func _setup_materials() -> void:
	_materials["plaster"] = _mat(Color("#d8cbb2"), 0.94)
	_materials["stone"] = _mat(Color("#eee2cc"), 0.82)
	_materials["glass"] = _mat(Color("#2e454b"), 0.22, 0.18)
	_materials["timber"] = _mat(Color("#76543a"), 0.82)
	_materials["metal"] = _mat(Color("#48545a"), 0.55, 0.42)
	_materials["roof"] = _mat(Color("#a69d8e"), 0.96)
	_materials["tank"] = _mat(Color("#aab5b4"), 0.72, 0.10)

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
	_add_box("stone", Vector3(x, y, FRONT_Z - 0.68), Vector3(3.65, 0.16, 1.28))
	_add_box("metal", Vector3(x, y + 0.55, FRONT_Z - 1.30), Vector3(3.45, 0.075, 0.075))
	for i in range(15):
		var bx := x - 1.55 + float(i) * 0.22
		_add_box("metal", Vector3(bx, y + 0.28, FRONT_Z - 1.30), Vector3(0.045, 0.52, 0.045))
	for side in [-1.0, 1.0]:
		_add_box("metal", Vector3(x + side * 1.72, y + 0.28, FRONT_Z - 0.68), Vector3(0.05, 0.52, 1.18))

func _commit() -> void:
	for key in _tools.keys():
		var mesh := (_tools[key] as SurfaceTool).commit()
		if mesh.get_surface_count() == 0:
			continue
		mesh.surface_set_material(0, _materials[key])
		var instance := MeshInstance3D.new()
		instance.name = "Villa_" + String(key)
		instance.mesh = mesh
		add_child(instance)
