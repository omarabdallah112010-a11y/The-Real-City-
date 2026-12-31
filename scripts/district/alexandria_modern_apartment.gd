class_name AlexandriaModernApartment
extends Node3D

## Original contemporary mid-rise apartment typology for Smouha / Roushdy-like
## urban blocks. Front faces -Z. Four upper window bays per floor are real gaps.

const WIDTH := 20.0
const DEPTH := 14.0
const FLOOR_H := 3.2
const FLOORS := 6
const WALL_T := 0.34
const FRONT_Z := -DEPTH * 0.5

var _box := BoxMesh.new()
var _tools: Dictionary = {}
var _materials: Dictionary = {}

func _ready() -> void:
	build()

func build() -> void:
	_box.size = Vector3.ONE
	_setup_materials()
	var height := float(FLOORS) * FLOOR_H + 1.65
	_build_shell(height)
	_build_ground_floor()
	_build_upper_floors()
	_build_roof(height)
	_commit()
	_build_collision(height)

func _build_shell(height: float) -> void:
	_add_box("concrete", Vector3(0, height * 0.5, DEPTH * 0.5 - WALL_T * 0.5), Vector3(WIDTH, height, WALL_T))
	for side in [-1.0, 1.0]:
		_add_box("concrete", Vector3(side * (WIDTH * 0.5 - WALL_T * 0.5), height * 0.5, 0), Vector3(WALL_T, height, DEPTH))
	_add_box("roof", Vector3(0, height - 0.12, 0), Vector3(WIDTH, 0.24, DEPTH))

func _build_ground_floor() -> void:
	# Two retail/lobby bays and a central vehicle access portal.
	var opening_h := 2.85
	for spec in [[-8.0, 3.8], [-3.6, 3.0], [3.6, 3.0], [8.0, 3.8]]:
		_add_box("concrete", Vector3(spec[0], opening_h * 0.5, FRONT_Z - WALL_T * 0.5), Vector3(spec[1], opening_h, WALL_T))
	# Wide vehicle portal is intentionally open in the centre.
	_add_box("concrete", Vector3(0, opening_h + 0.18, FRONT_Z - WALL_T * 0.5), Vector3(4.0, 0.36, WALL_T))
	# Lobby glass door and shopfront glazing sit behind the wall plane.
	_add_box("glass", Vector3(-5.0, 1.42, FRONT_Z + 0.16), Vector3(3.55, 2.25, 0.10))
	_add_box("glass", Vector3(5.0, 1.42, FRONT_Z + 0.16), Vector3(3.55, 2.25, 0.10))
	_add_box("glass", Vector3(-8.0, 1.42, FRONT_Z + 0.16), Vector3(3.2, 2.25, 0.10))
	_add_box("glass", Vector3(8.0, 1.42, FRONT_Z + 0.16), Vector3(3.2, 2.25, 0.10))
	# Recessed garage darkness, side jambs and lintel; no collision across the portal.
	_add_box("garage", Vector3(0, 1.35, FRONT_Z + 0.20), Vector3(3.55, 2.55, 0.12))
	_add_box("stone", Vector3(0, 2.98, FRONT_Z - 0.16), Vector3(4.35, 0.22, 0.34))
	_add_box("stone", Vector3(0, 3.34, FRONT_Z - 0.14), Vector3(WIDTH + 0.3, 0.20, 0.34))
	# Tall vertical stone fins at the building edges.
	for x in [-9.55, 9.55]:
		_add_box("stone", Vector3(x, 1.55, FRONT_Z - 0.12), Vector3(0.34, 3.1, 0.30))

func _build_upper_floors() -> void:
	for floor_index in range(1, FLOORS):
		var base := float(floor_index) * FLOOR_H
		var y := base + 1.62
		_add_box("concrete", Vector3(0, base + 0.18, FRONT_Z - WALL_T * 0.5), Vector3(WIDTH, 0.36, WALL_T))
		_add_box("concrete", Vector3(0, base + 2.98, FRONT_Z - WALL_T * 0.5), Vector3(WIDTH, 0.40, WALL_T))
		# Four broad window bays; piers are placed only in the gaps.
		for x in [-7.5, -2.5, 2.5, 7.5]:
			_add_box("glass", Vector3(x, y, FRONT_Z + 0.18), Vector3(3.72, 2.15, 0.10))
			_add_box("stone", Vector3(x, y + 1.18, FRONT_Z - 0.16), Vector3(3.92, 0.16, 0.34))
			_add_box("stone", Vector3(x, y - 1.18, FRONT_Z - 0.16), Vector3(3.92, 0.18, 0.36))
			_add_box("metal", Vector3(x - 1.90, y, FRONT_Z - 0.12), Vector3(0.10, 2.20, 0.18))
			_add_box("metal", Vector3(x + 1.90, y, FRONT_Z - 0.12), Vector3(0.10, 2.20, 0.18))
			if (floor_index + int(x * 2.0)) % 3 != 0:
				_add_balcony(x, base + 0.44)
		for spec in [[-9.55, 0.9], [-5.0, 0.72], [0.0, 0.72], [5.0, 0.72], [9.55, 0.9]]:
			_add_box("concrete", Vector3(spec[0], y, FRONT_Z - WALL_T * 0.5), Vector3(spec[1], 2.62, WALL_T))
		# Alternating vertical fins create a contemporary but non-repetitive rhythm.
		if floor_index % 2 == 0:
			for x in [-4.95, 4.95]:
				_add_box("stone", Vector3(x, y, FRONT_Z - 0.28), Vector3(0.16, 2.7, 0.38))
		_add_box("stone", Vector3(0, base + FLOOR_H - 0.08, FRONT_Z - 0.14), Vector3(WIDTH + 0.22, 0.14, 0.30))

func _build_roof(height: float) -> void:
	_add_box("stone", Vector3(0, height + 0.62, FRONT_Z - 0.02), Vector3(WIDTH + 0.42, 1.10, 0.46))
	# Screened service zone, solar hot-water collectors and tanks.
	_add_box("concrete", Vector3(-5.6, height + 1.15, 2.0), Vector3(5.2, 2.0, 4.0))
	for x in [-2.2, 2.2, 6.6]:
		_add_box("tank", Vector3(x, height + 1.28, 2.8), Vector3(1.35, 1.55, 1.35))
	for i in range(4):
		_add_box("metal", Vector3(6.7, height + 0.35 + float(i) * 0.34, 4.4), Vector3(0.85, 0.05, 0.05))
	# Low-profile solar collector panels on the roof plane.
	for x in [-5.2, -2.5, 0.2]:
		_add_box("solar", Vector3(x, height + 0.10, -2.4), Vector3(2.15, 0.10, 1.65))

func _build_collision(height: float) -> void:
	var body := StaticBody3D.new()
	body.name = "ModernApartmentCollision"
	_add_collision_box(body, Vector3(0, height * 0.5, DEPTH * 0.5 - WALL_T * 0.5), Vector3(WIDTH, height, WALL_T))
	for side in [-1.0, 1.0]:
		_add_collision_box(body, Vector3(side * (WIDTH * 0.5 - WALL_T * 0.5), height * 0.5, 0), Vector3(WALL_T, height, DEPTH))
	var front_z := FRONT_Z - WALL_T * 0.5
	# Ground piers only. The centre vehicle portal remains fully open.
	for spec in [[-8.0, 3.8], [-3.6, 3.0], [3.6, 3.0], [8.0, 3.8]]:
		_add_collision_box(body, Vector3(spec[0], opening_h_for_collision(), front_z), Vector3(spec[1], 2.85, WALL_T))
	_add_collision_box(body, Vector3(0, 3.03, front_z), Vector3(4.0, 0.30, WALL_T))
	for floor_index in range(1, FLOORS):
		var base := float(floor_index) * FLOOR_H
		var y := base + 1.62
		_add_collision_box(body, Vector3(0, base + 0.18, front_z), Vector3(WIDTH, 0.36, WALL_T))
		_add_collision_box(body, Vector3(0, base + 2.98, front_z), Vector3(WIDTH, 0.40, WALL_T))
		for spec in [[-9.55, 0.9], [-5.0, 0.72], [0.0, 0.72], [5.0, 0.72], [9.55, 0.9]]:
			_add_collision_box(body, Vector3(spec[0], y, front_z), Vector3(spec[1], 2.62, WALL_T))
	add_child(body)

func opening_h_for_collision() -> float:
	return 1.425

func _add_collision_box(body: StaticBody3D, centre: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = centre
	body.add_child(shape)

func _setup_materials() -> void:
	_materials["concrete"] = _mat(Color("#c5c2bb"), 0.92)
	_materials["stone"] = _mat(Color("#e1ddd2"), 0.78)
	_materials["glass"] = _mat(Color("#243b46"), 0.20, 0.24)
	_materials["metal"] = _mat(Color("#424b50"), 0.48, 0.52)
	_materials["garage"] = _mat(Color("#171d21"), 0.96)
	_materials["roof"] = _mat(Color("#85847f"), 0.98)
	_materials["tank"] = _mat(Color("#aeb6b4"), 0.68, 0.12)
	_materials["solar"] = _mat(Color("#253b4c"), 0.24, 0.38)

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
	_add_box("stone", Vector3(x, y, FRONT_Z - 0.76), Vector3(4.15, 0.16, 1.42))
	_add_box("metal", Vector3(x, y + 0.58, FRONT_Z - 1.42), Vector3(3.95, 0.075, 0.075))
	for i in range(15):
		var bx := x - 1.82 + float(i) * 0.26
		_add_box("metal", Vector3(bx, y + 0.30, FRONT_Z - 1.42), Vector3(0.045, 0.56, 0.045))
	for side in [-1.0, 1.0]:
		_add_box("metal", Vector3(x + side * 2.0, y + 0.30, FRONT_Z - 0.76), Vector3(0.05, 0.56, 1.25))

func _commit() -> void:
	for key in _tools.keys():
		var mesh := (_tools[key] as SurfaceTool).commit()
		if mesh.get_surface_count() == 0:
			continue
		mesh.surface_set_material(0, _materials[key])
		var instance := MeshInstance3D.new()
		instance.name = "Modern_" + String(key)
		instance.mesh = mesh
		add_child(instance)
