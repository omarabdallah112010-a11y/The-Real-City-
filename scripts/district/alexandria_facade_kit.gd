class_name AlexandriaFacadeKit
extends Node3D

## Authored Alexandria mid-rise facade prototype.
## Local front faces -Z. Geometry is merged per material for a compact asset.
## This is an original reusable kit, not a scan or copy of a specific property.

const WIDTH := 18.0
const DEPTH := 12.0
const FLOOR_H := 3.15
const FLOORS := 5
const FRONT_Z := -DEPTH * 0.5 - 0.04

var _box := BoxMesh.new()
var _tools: Dictionary = {}
var _materials: Dictionary = {}

func _ready() -> void:
	build()

func build() -> void:
	_box.size = Vector3.ONE
	_setup_materials()
	var h := float(FLOORS) * FLOOR_H + 1.5
	_add_box("plaster_sand", Vector3(0, h * 0.5, 0), Vector3(WIDTH, h, DEPTH))
	_add_box("stone_trim", Vector3(0, 0.22, FRONT_Z), Vector3(WIDTH + 0.18, 0.44, 0.28))

	# Ground-floor retail: recessed glazing, stone piers and a continuous sign band.
	for bay in range(3):
		var x := -5.8 + float(bay) * 5.8
		_add_box("dark_glass", Vector3(x, 1.65, FRONT_Z - 0.12), Vector3(4.45, 2.45, 0.10))
		_add_box("metal", Vector3(x - 2.28, 1.65, FRONT_Z - 0.22), Vector3(0.16, 2.75, 0.24))
		_add_box("metal", Vector3(x + 2.28, 1.65, FRONT_Z - 0.22), Vector3(0.16, 2.75, 0.24))
		_add_box("stone_trim", Vector3(x, 3.05, FRONT_Z - 0.2), Vector3(4.7, 0.18, 0.32))
		_add_box("awning", Vector3(x, 3.48, FRONT_Z - 0.65), Vector3(4.9, 0.62, 1.1))
	_add_box("sign_band", Vector3(0, 4.05, FRONT_Z - 0.18), Vector3(WIDTH - 0.4, 0.55, 0.3))

	# Upper residential floors: deep window reveals, sills, lintels and selected balconies.
	for floor in range(1, FLOORS):
		var y := float(floor) * FLOOR_H + 1.65
		for bay in range(5):
			var x := -7.0 + float(bay) * 3.5
			_add_box("dark_glass", Vector3(x, y, FRONT_Z - 0.10), Vector3(1.42, 1.72, 0.12))
			_add_box("stone_trim", Vector3(x, y + 0.94, FRONT_Z - 0.20), Vector3(1.72, 0.13, 0.28))
			_add_box("stone_trim", Vector3(x, y - 0.94, FRONT_Z - 0.20), Vector3(1.72, 0.16, 0.32))
			_add_box("metal", Vector3(x - 0.78, y, FRONT_Z - 0.21), Vector3(0.12, 1.92, 0.24))
			_add_box("metal", Vector3(x + 0.78, y, FRONT_Z - 0.21), Vector3(0.12, 1.92, 0.24))
			if (floor + bay) % 2 == 0:
				_add_balcony(x, y - 1.18)
			if bay % 2 == 1:
				_add_ac_unit(x + 1.12, y - 0.62)

		# A subtle horizontal floor band, not a repetitive oversized cornice.
		_add_box("stone_trim", Vector3(0, float(floor) * FLOOR_H + 0.10, FRONT_Z - 0.12),
			Vector3(WIDTH + 0.12, 0.16, 0.24))

	# Roof parapet and believable service clutter.
	_add_box("stone_trim", Vector3(0, h + 0.72, FRONT_Z), Vector3(WIDTH + 0.3, 1.25, 0.42))
	_add_box("roof_concrete", Vector3(0, h + 0.12, 0), Vector3(WIDTH + 0.1, 0.24, DEPTH + 0.1))
	for i in range(3):
		var x := -5.2 + float(i) * 5.2
		_add_box("water_tank", Vector3(x, h + 2.1, 1.5), Vector3(1.55, 2.1, 1.55))
		_add_box("metal", Vector3(x, h + 3.2, 1.5), Vector3(1.7, 0.12, 1.7))
	_add_box("metal", Vector3(6.7, h + 1.45, 3.8), Vector3(0.18, 2.2, 0.18))
	_add_box("metal", Vector3(6.7, h + 2.55, 3.8), Vector3(1.6, 0.12, 0.12))

	_commit()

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
	_add_box("roof_concrete", Vector3(x, y, FRONT_Z - 0.72), Vector3(2.35, 0.16, 1.35))
	_add_box("metal", Vector3(x, y + 0.55, FRONT_Z - 1.32), Vector3(2.25, 0.08, 0.08))
	for i in range(9):
		var bx := x - 1.05 + float(i) * 0.2625
		_add_box("metal", Vector3(bx, y + 0.28, FRONT_Z - 1.32), Vector3(0.055, 0.55, 0.055))
	_add_box("metal", Vector3(x - 1.1, y + 0.28, FRONT_Z - 0.72), Vector3(0.06, 0.55, 1.15))
	_add_box("metal", Vector3(x + 1.1, y + 0.28, FRONT_Z - 0.72), Vector3(0.06, 0.55, 1.15))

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
