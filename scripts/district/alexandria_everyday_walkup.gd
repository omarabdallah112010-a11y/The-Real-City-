class_name AlexandriaEverydayWalkup
extends Node3D

## Modest dense-neighbourhood mixed-use walk-up for everyday Alexandria streets.
## Front faces -Z. Shop, entry and upper windows are real front-wall openings.

const WIDTH := 14.0
const DEPTH := 11.0
const FLOOR_H := 3.10
const FLOORS := 4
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
	var height := float(FLOORS) * FLOOR_H + 1.25
	_build_shell(height)
	_build_ground(height)
	_build_upper()
	_build_roof(height)
	_commit()
	_build_collision(height)

func _build_shell(height: float) -> void:
	_add_box("plaster", Vector3(0, height * 0.5, DEPTH * 0.5 - WALL_T * 0.5), Vector3(WIDTH, height, WALL_T))
	for side in [-1.0, 1.0]:
		_add_box("plaster", Vector3(side * (WIDTH * 0.5 - WALL_T * 0.5), height * 0.5, 0), Vector3(WALL_T, height, DEPTH))
	_add_box("roof", Vector3(0, height - 0.12, 0), Vector3(WIDTH, 0.24, DEPTH))

func _build_ground(_height: float) -> void:
	# Left shopfront and a separate residential entrance on the right.
	for spec in [[-6.35, 1.3], [0.4, 3.0], [5.55, 2.9]]:
		_add_box("plaster", Vector3(spec[0], 1.42, FRONT_Z - WALL_T * 0.5), Vector3(spec[1], 2.84, WALL_T))
	_add_box("glass", Vector3(-3.4, 1.40, FRONT_Z + 0.16), Vector3(4.35, 2.25, 0.10))
	_add_box("timber", Vector3(3.0, 1.38, FRONT_Z + 0.12), Vector3(1.48, 2.48, 0.12))
	_add_box("glass", Vector3(4.65, 1.40, FRONT_Z + 0.16), Vector3(0.78, 2.18, 0.10))
	_add_box("metal", Vector3(-3.4, 2.66, FRONT_Z - 0.34), Vector3(4.75, 0.12, 0.72))
	_add_box("stone", Vector3(0, 2.98, FRONT_Z - 0.12), Vector3(WIDTH + 0.22, 0.22, 0.28))
	_add_box("sign", Vector3(-3.4, 3.20, FRONT_Z - 0.16), Vector3(4.65, 0.36, 0.22))
	# A shallow residential entry canopy and a small wall-mounted light.
	_add_box("roof", Vector3(3.0, 2.82, FRONT_Z - 0.62), Vector3(2.35, 0.14, 1.0))
	_add_box("metal", Vector3(3.0, 2.62, FRONT_Z - 0.18), Vector3(0.18, 0.08, 0.08))
	# Stone plinth, repaired render patches and service conduits.
	_add_box("stone", Vector3(0, 0.16, FRONT_Z - 0.04), Vector3(WIDTH, 0.32, 0.18))
	for x in [-6.4, 6.4]:
		_add_box("stone", Vector3(x, 1.5, FRONT_Z - 0.07), Vector3(0.20, 2.8, 0.20))
	_add_box("metal", Vector3(6.55, 2.05, FRONT_Z - 0.18), Vector3(0.06, 1.1, 0.08))

func _build_upper() -> void:
	for floor_index in range(1, FLOORS):
		var base := float(floor_index) * FLOOR_H
		var y := base + 1.58
		_add_box("plaster", Vector3(0, base + 0.18, FRONT_Z - WALL_T * 0.5), Vector3(WIDTH, 0.36, WALL_T))
		_add_box("plaster", Vector3(0, base + 2.88, FRONT_Z - WALL_T * 0.5), Vector3(WIDTH, 0.40, WALL_T))
		for x in [-3.3, 3.3]:
			_add_box("glass", Vector3(x, y, FRONT_Z + 0.16), Vector3(2.9, 2.05, 0.10))
			_add_box("stone", Vector3(x, y + 1.12, FRONT_Z - 0.16), Vector3(3.08, 0.15, 0.30))
			_add_box("stone", Vector3(x, y - 1.12, FRONT_Z - 0.16), Vector3(3.08, 0.17, 0.32))
			_add_box("metal", Vector3(x - 1.48, y, FRONT_Z - 0.12), Vector3(0.08, 2.12, 0.16))
			_add_box("metal", Vector3(x + 1.48, y, FRONT_Z - 0.12), Vector3(0.08, 2.12, 0.16))
			if (floor_index + int(x)) % 2 == 0:
				_add_balcony(x, base + 0.42)
			else:
				_add_ac_unit(x + 1.12, y - 0.65)
		# Three broad piers between the two openings and at the facade edges.
		for spec in [[-5.9, 2.2], [0.0, 3.6], [5.9, 2.2]]:
			_add_box("plaster", Vector3(spec[0], y, FRONT_Z - WALL_T * 0.5), Vector3(spec[1], 2.52, WALL_T))
		_add_box("stone", Vector3(0, base + FLOOR_H - 0.07, FRONT_Z - 0.12), Vector3(WIDTH + 0.20, 0.14, 0.26))
	# A few exposed conduits and a clothesline rail add lived-in detail without cluttering every bay.
	for floor_index in [1, 3]:
		var y := float(floor_index) * FLOOR_H + 2.55
		_add_box("metal", Vector3(5.35, y, FRONT_Z - 0.22), Vector3(0.06, 0.06, 0.55))
		_add_box("metal", Vector3(6.15, y, FRONT_Z - 0.22), Vector3(0.06, 0.06, 0.55))

func _build_roof(height: float) -> void:
	_add_box("stone", Vector3(0, height + 0.52, FRONT_Z - 0.02), Vector3(WIDTH + 0.30, 0.90, 0.38))
	_add_box("plaster", Vector3(-3.6, height + 0.95, 1.5), Vector3(2.6, 1.8, 2.8))
	for x in [-1.0, 3.4, 5.2]:
		_add_box("tank", Vector3(x, height + 1.25, 2.4), Vector3(1.15, 1.45, 1.15))
	_add_box("metal", Vector3(5.8, height + 0.9, 3.8), Vector3(0.08, 1.8, 0.08))
	for i in range(4):
		_add_box("metal", Vector3(5.8, height + 0.25 + float(i) * 0.36, 3.8), Vector3(0.65, 0.045, 0.045))

func _build_collision(height: float) -> void:
	var body := StaticBody3D.new()
	body.name = "EverydayWalkupCollision"
	_add_collision_box(body, Vector3(0, height * 0.5, DEPTH * 0.5 - WALL_T * 0.5), Vector3(WIDTH, height, WALL_T))
	for side in [-1.0, 1.0]:
		_add_collision_box(body, Vector3(side * (WIDTH * 0.5 - WALL_T * 0.5), height * 0.5, 0), Vector3(WALL_T, height, DEPTH))
	var front_z := FRONT_Z - WALL_T * 0.5
	for spec in [[-6.35, 1.3], [0.4, 3.0], [5.55, 2.9]]:
		_add_collision_box(body, Vector3(spec[0], 1.42, front_z), Vector3(spec[1], 2.84, WALL_T))
	_add_collision_box(body, Vector3(0, 2.98, front_z), Vector3(WIDTH, 0.22, WALL_T))
	for floor_index in range(1, FLOORS):
		var base := float(floor_index) * FLOOR_H
		var y := base + 1.58
		_add_collision_box(body, Vector3(0, base + 0.18, front_z), Vector3(WIDTH, 0.36, WALL_T))
		_add_collision_box(body, Vector3(0, base + 2.88, front_z), Vector3(WIDTH, 0.40, WALL_T))
		for spec in [[-5.9, 2.2], [0.0, 3.6], [5.9, 2.2]]:
			_add_collision_box(body, Vector3(spec[0], y, front_z), Vector3(spec[1], 2.52, WALL_T))
	add_child(body)

func _add_collision_box(body: StaticBody3D, centre: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = centre
	body.add_child(shape)

func _setup_materials() -> void:
	_materials["plaster"] = _mat(Color("#c5b7a0"), 0.96)
	_materials["stone"] = _mat(Color("#d8cbb5"), 0.88)
	_materials["glass"] = _mat(Color("#2c3c42"), 0.28, 0.12)
	_materials["timber"] = _mat(Color("#624b37"), 0.88)
	_materials["metal"] = _mat(Color("#4b5050"), 0.62, 0.28)
	_materials["roof"] = _mat(Color("#938b7f"), 0.98)
	_materials["tank"] = _mat(Color("#a4aaa8"), 0.76, 0.08)
	_materials["sign"] = _mat(Color("#a56d4c"), 0.90)
	_materials["garage"] = _mat(Color("#20272a"), 0.96)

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
	_add_box("stone", Vector3(x, y, FRONT_Z - 0.62), Vector3(3.25, 0.15, 1.12))
	_add_box("metal", Vector3(x, y + 0.50, FRONT_Z - 1.16), Vector3(3.05, 0.07, 0.07))
	for i in range(13):
		var bx := x - 1.40 + float(i) * 0.233
		_add_box("metal", Vector3(bx, y + 0.25, FRONT_Z - 1.16), Vector3(0.045, 0.48, 0.045))
	for side in [-1.0, 1.0]:
		_add_box("metal", Vector3(x + side * 1.55, y + 0.25, FRONT_Z - 0.62), Vector3(0.05, 0.48, 1.0))

func _add_ac_unit(x: float, y: float) -> void:
	_add_box("metal", Vector3(x, y, FRONT_Z - 0.42), Vector3(0.68, 0.44, 0.50))
	_add_box("stone", Vector3(x, y - 0.26, FRONT_Z - 0.40), Vector3(0.78, 0.07, 0.52))

func _commit() -> void:
	for key in _tools.keys():
		var mesh := (_tools[key] as SurfaceTool).commit()
		if mesh.get_surface_count() == 0:
			continue
		mesh.surface_set_material(0, _materials[key])
		var instance := MeshInstance3D.new()
		instance.name = "Walkup_" + String(key)
		instance.mesh = mesh
		add_child(instance)
