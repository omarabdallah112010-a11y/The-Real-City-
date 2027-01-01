class_name AlexandriaDetailedWalkup
extends Node3D

## Authored irregular Alexandrian walk-up: offset upper volumes, recessed entry,
## projecting balconies, deep window surrounds, varied roof services and a real
## shopfront. Front faces -Z. Original game geometry, not a traced property.

const FLOOR_H := 3.12
const FLOORS := 5
const WIDTH := 15.8
const DEPTH := 11.6
const FRONT := -DEPTH * 0.5
const StreetContent := preload("res://scripts/district/street_content.gd")

var _box := BoxMesh.new()
var _tools: Dictionary = {}
var _materials: Dictionary = {}

func _ready() -> void:
	build()

func build() -> void:
	_box.size = Vector3.ONE
	_setup_materials()
	# Main mass is deliberately stepped rather than one full-width cuboid.
	_add("plaster", Vector3(-2.2, 7.65, 0.0), Vector3(11.4, 15.3, DEPTH))
	_add("plaster_light", Vector3(5.5, 6.2, 0.55), Vector3(4.0, 12.4, 10.5))
	_add("plaster_warm", Vector3(-5.4, 2.0, 0.0), Vector3(4.8, 4.0, DEPTH))
	# Ground-floor plinth and separate shop / residential entrance.
	_add("stone", Vector3(-1.5, 0.22, FRONT - 0.08), Vector3(13.0, 0.44, 0.42))
	_add("dark", Vector3(-4.15, 1.48, FRONT + 0.16), Vector3(4.05, 2.45, 0.12))
	_add("metal", Vector3(-4.15, 1.48, FRONT - 0.05), Vector3(4.28, 2.68, 0.12))
	_add("timber", Vector3(3.55, 1.43, FRONT + 0.15), Vector3(1.55, 2.48, 0.16))
	_add("stone", Vector3(-4.15, 2.88, FRONT - 0.20), Vector3(4.65, 0.22, 0.52))
	_add("sign", Vector3(-4.15, 3.22, FRONT - 0.20), Vector3(4.35, 0.38, 0.24))
	_add("stone", Vector3(3.55, 2.88, FRONT - 0.30), Vector3(2.35, 0.18, 0.75))
	_add("metal", Vector3(3.55, 2.98, FRONT - 0.66), Vector3(2.0, 0.07, 0.07))
	# Upper floors: offset bay rhythm, deep reveals, lintels, sills and balconies.
	for floor in range(1, FLOORS):
		var base := float(floor) * FLOOR_H
		var y := base + 1.55
		_add("stone", Vector3(-2.2, base + 0.12, FRONT - 0.10), Vector3(11.45, 0.20, 0.38))
		_add("stone", Vector3(-2.2, base + 3.00, FRONT - 0.10), Vector3(11.45, 0.18, 0.38))
		var bays := [-6.0, -2.1, 2.0]
		for bay in range(bays.size()):
			var x := float(bays[bay]) + (0.18 if floor % 2 == 0 else -0.12)
			var w := 2.15 if bay == 1 else 1.85
			_add("reveal", Vector3(x, y, FRONT - 0.17), Vector3(w + 0.34, 2.30, 0.18))
			_add("glass", Vector3(x, y, FRONT + 0.08), Vector3(w, 1.98, 0.10))
			_add("metal", Vector3(x - w * 0.5, y, FRONT - 0.20), Vector3(0.09, 2.24, 0.18))
			_add("metal", Vector3(x + w * 0.5, y, FRONT - 0.20), Vector3(0.09, 2.24, 0.18))
			_add("stone_light", Vector3(x, y + 1.17, FRONT - 0.23), Vector3(w + 0.42, 0.16, 0.42))
			_add("stone", Vector3(x, y - 1.16, FRONT - 0.25), Vector3(w + 0.42, 0.18, 0.48))
			if (floor + bay) % 3 != 1:
				_add_balcony(x, base + 0.42, w + 0.55)
			elif floor % 2 == 0:
				_add_ac(x + 0.88, y - 0.60)
		# Vertical pilasters create shadow breaks and prevent a flat box silhouette.
		for x in [-7.35, 3.55]:
			_add("stone_light", Vector3(x, base + 1.55, FRONT - 0.18), Vector3(0.20, 2.65, 0.38))
	# A partial upper setback and projecting side bay.
	_add("plaster_light", Vector3(4.9, 15.9, 1.0), Vector3(3.0, 2.9, 8.2))
	_add("stone", Vector3(4.9, 17.38, FRONT - 0.1), Vector3(3.3, 0.18, 0.48))
	_add("glass", Vector3(4.9, 15.9, FRONT - 0.10), Vector3(2.15, 1.75, 0.10))
	_add("stone_light", Vector3(-2.2, 16.0, FRONT - 0.16), Vector3(11.7, 0.24, 0.58))
	# Roof parapet, service room, tanks, dishes and stair headhouse.
	_add("roof", Vector3(-2.2, 16.0, 0.0), Vector3(11.5, 0.22, 11.6))
	_add("stone", Vector3(-2.2, 16.72, FRONT - 0.12), Vector3(11.8, 1.25, 0.34))
	_add("roof", Vector3(-4.8, 17.05, 2.4), Vector3(2.8, 2.1, 3.0))
	_add("tank", Vector3(0.4, 17.0, 2.6), Vector3(1.25, 1.55, 1.25))
	_add("tank", Vector3(2.5, 17.0, 3.3), Vector3(1.1, 1.4, 1.1))
	_add("metal", Vector3(5.0, 17.0, 3.7), Vector3(0.10, 2.0, 0.10))
	# Service conduit and roof rail.
	_add("metal", Vector3(7.05, 8.1, FRONT - 0.25), Vector3(0.07, 15.6, 0.08))
	_add("metal", Vector3(-1.0, 17.15, -3.2), Vector3(5.2, 0.06, 0.06))
	_commit()
	_build_collision()

func _add_balcony(x: float, y: float, width: float) -> void:
	_add("roof", Vector3(x, y, FRONT - 0.72), Vector3(width, 0.16, 1.30))
	_add("metal", Vector3(x, y + 0.52, FRONT - 1.34), Vector3(width - 0.12, 0.07, 0.07))
	_add("metal", Vector3(x - width * 0.5 + 0.04, y + 0.27, FRONT - 1.34), Vector3(0.07, 0.52, 0.07))
	_add("metal", Vector3(x + width * 0.5 - 0.04, y + 0.27, FRONT - 1.34), Vector3(0.07, 0.52, 0.07))
	var posts := maxi(7, int(width * 4.0))
	for i in range(posts):
		var px := x - width * 0.46 + float(i) * width * 0.92 / float(posts - 1)
		_add("metal", Vector3(px, y + 0.27, FRONT - 1.34), Vector3(0.035, 0.50, 0.035))

func _add_ac(x: float, y: float) -> void:
	_add("metal", Vector3(x, y, FRONT - 0.42), Vector3(0.72, 0.46, 0.54))
	_add("stone", Vector3(x, y - 0.28, FRONT - 0.40), Vector3(0.84, 0.08, 0.60))
	_add("dark", Vector3(x, y, FRONT - 0.705), Vector3(0.42, 0.24, 0.035))

func _build_collision() -> void:
	var body := StaticBody3D.new()
	body.name = "WalkupCollision"
	# Perimeter collision keeps the shop and residential doorway clear.
	_add_collision(body, Vector3(-2.2, 9.0, DEPTH * 0.5 - 0.16), Vector3(11.4, 18.0, 0.32))
	_add_collision(body, Vector3(-7.75, 9.0, 0.0), Vector3(0.32, 18.0, DEPTH))
	_add_collision(body, Vector3(7.75, 9.0, 0.0), Vector3(0.32, 18.0, DEPTH))
	for x in [-7.1, -6.0, -2.0, 2.2, 4.7, 7.1]:
		_add_collision(body, Vector3(x, 9.0, FRONT - 0.16), Vector3(0.22, 18.0, 0.32))
	add_child(body)

func _add_collision(body: StaticBody3D, centre: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = centre
	body.add_child(shape)

func _setup_materials() -> void:
	# Use the shared CC0 plaster PBR set on the large wall masses. The
	# albedo, normal and roughness maps give close facades real surface response
	# instead of a single flat colour; tint variation keeps the building local.
	_materials = {
		"plaster": StreetContent.wall_material(Color("#c9bba5"), 3.2, false),
		"plaster_light": StreetContent.wall_material(Color("#ded2bd"), 3.8, false),
		"plaster_warm": StreetContent.wall_material(Color("#bca88e"), 3.4, false),
		"stone": _mat("#a99b87", 0.86),
		"stone_light": _mat("#e1d5c1", 0.84),
		"reveal": _mat("#5d5a53", 0.94),
		"glass": _mat("#344a52", 0.26, 0.12),
		"dark": _mat("#17262b", 0.34),
		"metal": _mat("#424b4d", 0.58, 0.38),
		"timber": _mat("#654a35", 0.84),
		"sign": _mat("#8b5741", 0.82),
		"roof": _mat("#858078", 0.98),
		"tank": _mat("#a5aeaa", 0.72, 0.08),
	}
	
func _mat(hex: String, roughness: float, metallic: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(hex)
	material.roughness = roughness
	material.metallic = metallic
	return material

func _add(key: String, centre: Vector3, size: Vector3) -> void:
	if not _tools.has(key):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[key] = tool
	(_tools[key] as SurfaceTool).append_from(_box, 0, Transform3D(Basis().scaled(size), centre))

func _commit() -> void:
	for key in _tools:
		var mesh := (_tools[key] as SurfaceTool).commit()
		mesh.surface_set_material(0, _materials[key])
		var instance := MeshInstance3D.new()
		instance.name = "Walkup_" + String(key)
		instance.mesh = mesh
		add_child(instance)

