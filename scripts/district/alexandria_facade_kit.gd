class_name AlexandriaFacadeKit
extends Node3D

## Original reusable Alexandria mixed-use facade prototype.
## Front faces -Z. Window and shop openings are gaps in the front wall,
## with glazing set behind the facade plane rather than pasted over a solid wall.

const WIDTH := 18.0
const DEPTH := 12.0
const FLOOR_H := 3.15
const FLOORS := 5
const FRONT_Z := -DEPTH * 0.5
const WALL_T := 0.34

var _box := BoxMesh.new()
var _tools: Dictionary = {}
var _materials: Dictionary = {}

func _ready() -> void:
	build()

func build() -> void:
	_box.size = Vector3.ONE
	_setup_materials()
	var h := float(FLOORS) * FLOOR_H + 1.5
	_build_shell(h)
	_build_shopfront()
	_build_upper_facade()
	_build_roof(h)
	_commit()
	_build_collision(h)

func _build_shell(height: float) -> void:
	_add_box("plaster_sand", Vector3(0, height * 0.5, DEPTH * 0.5 - WALL_T * 0.5), Vector3(WIDTH, height, WALL_T))
	for side in [-1.0, 1.0]:
		_add_box("plaster_sand", Vector3(side * (WIDTH * 0.5 - WALL_T * 0.5), height * 0.5, 0), Vector3(WALL_T, height, DEPTH))
	_add_box("roof_concrete", Vector3(0, height - 0.12, 0), Vector3(WIDTH, 0.24, DEPTH))

func _build_shopfront() -> void:
	var opening_top := 2.78
	_add_box("stone_trim", Vector3(0, 0.22, FRONT_Z - WALL_T * 0.5), Vector3(WIDTH, 0.44, WALL_T))
	for bay in range(3):
		var x := -6.0 + float(bay) * 6.0
		_add_box("plaster_sand", Vector3(x, opening_top * 0.5, FRONT_Z - WALL_T * 0.5), Vector3(0.55, opening_top, WALL_T))
		_add_box("metal", Vector3(x - 2.72, 1.55, FRONT_Z - 0.30), Vector3(0.12, 2.55, 0.16))
		_add_box("metal", Vector3(x + 2.72, 1.55, FRONT_Z - 0.30), Vector3(0.12, 2.55, 0.16))
		_add_box("dark_glass", Vector3(x, 1.48, FRONT_Z + 0.18), Vector3(4.85, 2.38, 0.10))
		_add_box("stone_trim", Vector3(x, 2.72, FRONT_Z - 0.20), Vector3(5.05, 0.16, 0.42))
		_add_box("awning", Vector3(x, 3.35, FRONT_Z - 0.78), Vector3(5.05, 0.58, 1.12))
	_add_box("plaster_sand", Vector3(0, 3.05, FRONT_Z - WALL_T * 0.5), Vector3(WIDTH, 0.54, WALL_T))
	_add_box("sign_band", Vector3(0, 3.65, FRONT_Z - 0.18), Vector3(WIDTH - 0.4, 0.48, 0.22))

func _build_upper_facade() -> void:
	for floor in range(1, FLOORS):
		var floor_bottom := float(floor) * FLOOR_H
		var y := floor_bottom + 1.63
		_add_box("plaster_sand", Vector3(0, floor_bottom + 0.20, FRONT_Z - WALL_T * 0.5), Vector3(WIDTH, 0.40, WALL_T))
		_add_box("plaster_sand", Vector3(0, floor_bottom + 2.92, FRONT_Z - WALL_T * 0.5), Vector3(WIDTH, 0.46, WALL_T))
		for bay in range(5):
			var x := -7.0 + float(bay) * 3.5
			_add_box("plaster_sand", Vector3(x - 1.58, y, FRONT_Z - WALL_T * 0.5), Vector3(0.34, 2.30, WALL_T))
			_add_box("plaster_sand", Vector3(x + 1.58, y, FRONT_Z - WALL_T * 0.5), Vector3(0.34, 2.30, WALL_T))
			_add_box("dark_glass", Vector3(x, y, FRONT_Z + 0.18), Vector3(2.62, 1.78, 0.10))
			_add_box("stone_trim", Vector3(x, y + 0.98, FRONT_Z - 0.18), Vector3(2.82, 0.14, 0.34))
			_add_box("stone_trim", Vector3(x, y - 0.98, FRONT_Z - 0.18), Vector3(2.82, 0.16, 0.36))
			_add_box("metal", Vector3(x - 1.40, y, FRONT_Z - 0.19), Vector3(0.10, 2.02, 0.22))
			_add_box("metal", Vector3(x + 1.40, y, FRONT_Z - 0.19), Vector3(0.10, 2.02, 0.22))
			if (floor + bay) % 2 == 0:
				_add_balcony(x, floor_bottom + 0.46)
			if bay % 2 == 1:
				_add_ac_unit(x + 1.05, y - 0.66)
		_add_box("stone_trim", Vector3(0, floor_bottom + FLOOR_H - 0.08, FRONT_Z - 0.14), Vector3(WIDTH + 0.12, 0.12, 0.28))

func _build_roof(height: float) -> void:
	_add_box("stone_trim", Vector3(0, height + 0.66, FRONT_Z - 0.02), Vector3(WIDTH + 0.3, 1.15, 0.42))
	for i in range(3):
		var x := -5.2 + float(i) * 5.2
		_add_box("water_tank", Vector3(x, height + 1.35, 1.5), Vector3(1.55, 1.9, 1.55))
		_add_box("metal", Vector3(x, height + 2.32, 1.5), Vector3(1.7, 0.12, 1.7))
	_add_box("metal", Vector3(6.7, height + 1.05, 3.8), Vector3(0.12, 2.0, 0.12))
	for i in range(5):
		_add_box("metal", Vector3(6.7, height + 0.28 + float(i) * 0.38, 3.8), Vector3(0.72, 0.055, 0.055))

func _build_collision(height: float) -> void:
	var body := StaticBody3D.new()
	body.name = "FacadeCollision"
	# Keep the shopfront bays open for later door/interior integration. Side and
	# rear walls are solid. Front collision follows the actual masonry strips so
	# window openings remain passable instead of being blocked by an invisible slab.
	_add_collision_box(body, Vector3(0, height * 0.5, DEPTH * 0.5 - WALL_T * 0.5), Vector3(WIDTH, height, WALL_T))
	for side in [-1.0, 1.0]:
		_add_collision_box(body, Vector3(side * (WIDTH * 0.5 - WALL_T * 0.5), height * 0.5, 0), Vector3(WALL_T, height, DEPTH))

	var front_wall_z := FRONT_Z - WALL_T * 0.5
	# Ground-floor masonry piers only; the three shopfront bays stay open.
	for x in [-6.0, 0.0, 6.0]:
		_add_collision_box(body, Vector3(x, 1.45, front_wall_z), Vector3(0.55, 2.9, WALL_T))

	# Match the five real window openings on every upper floor.
	for floor in range(1, FLOORS):
		var floor_bottom := float(floor) * FLOOR_H
		_add_collision_box(body, Vector3(0, floor_bottom + 0.20, front_wall_z), Vector3(WIDTH, 0.40, WALL_T))
		_add_collision_box(body, Vector3(0, floor_bottom + 2.92, front_wall_z), Vector3(WIDTH, 0.46, WALL_T))
		for bay in range(5):
			var x := -7.0 + float(bay) * 3.5
			for side in [-1.0, 1.0]:
				_add_collision_box(body, Vector3(x + side * 1.58, floor_bottom + 1.63, front_wall_z), Vector3(0.34, 2.30, WALL_T))
	add_child(body)

func _add_collision_box(body: StaticBody3D, centre: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = centre
	body.add_child(shape)

func _setup_materials() -> void:
	_materials["plaster_sand"] = _mat(Color("#cdb99a"), 0.94)
	_materials["stone_trim"] = _mat(Color("#e5d8c2"), 0.82)
	_materials["dark_glass"] = _mat(Color("#263943"), 0.24, 0.18)
	_materials["metal"] = _mat(Color("#41494a"), 0.58, 0.42)
	_materials["awning"] = _mat(Color("#9a6756"), 0.92)
	_materials["sign_band"] = _mat(Color("#d4c3a5"), 0.88)
	_materials["roof_concrete"] = _mat(Color("#8d877d"), 1.0)
	_materials["water_tank"] = _mat(Color("#9ca5a5"), 0.72, 0.12)

func _mat(color: Color, roughness: float, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	return m

func _add_box(material_name: String, centre: Vector3, size: Vector3) -> void:
	if not _tools.has(material_name):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[material_name] = st
	var xf := Transform3D(Basis().scaled(size), centre)
	(_tools[material_name] as SurfaceTool).append_from(_box, 0, xf)

func _add_balcony(x: float, y: float) -> void:
	_add_box("roof_concrete", Vector3(x, y, FRONT_Z - 0.72), Vector3(2.95, 0.16, 1.35))
	_add_box("metal", Vector3(x, y + 0.55, FRONT_Z - 1.32), Vector3(2.82, 0.08, 0.08))
	for i in range(11):
		var bx := x - 1.32 + float(i) * 0.264
		_add_box("metal", Vector3(bx, y + 0.28, FRONT_Z - 1.32), Vector3(0.055, 0.55, 0.055))
	for side in [-1.0, 1.0]:
		_add_box("metal", Vector3(x + side * 1.38, y + 0.28, FRONT_Z - 0.72), Vector3(0.06, 0.55, 1.15))

func _add_ac_unit(x: float, y: float) -> void:
	_add_box("metal", Vector3(x, y, FRONT_Z - 0.46), Vector3(0.72, 0.48, 0.55))
	_add_box("stone_trim", Vector3(x, y - 0.29, FRONT_Z - 0.43), Vector3(0.82, 0.08, 0.58))

func _commit() -> void:
	for key in _tools.keys():
		var mesh := (_tools[key] as SurfaceTool).commit()
		mesh.surface_set_material(0, _materials[key])
		var mi := MeshInstance3D.new()
		mi.name = "Facade_" + String(key)
		mi.mesh = mesh
		add_child(mi)
