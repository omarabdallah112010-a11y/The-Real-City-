class_name AlexandriaCornerMixedUse
extends Node3D

## Original four-storey corner shop/apartment typology for dense Alexandria blocks.
## Two street-facing elevations, a chamfer-like stepped corner composition,
## recessed glazing, continuous corner balcony and roof service details.
## This is an authored reusable prototype, not a scan of a named address.

const WIDTH := 18.0
const DEPTH := 16.0
const FLOOR_H := 3.15
const WALL := Color("#d5c4a5")
const TRIM := Color("#eee5d4")
const GLASS := Color("#263b46")
const METAL := Color("#343d43")
const WOOD := Color("#76543a")
const Content := preload("res://scripts/district/street_content.gd")

var _materials: Dictionary = {}

func _ready() -> void:
	_build()

func _build() -> void:
	_add_wall_panel("RearWall", Vector3(0, 6.6, DEPTH * 0.5), Vector3(WIDTH, 13.2, 0.28))
	_add_box("InnerWall", Vector3(-WIDTH * 0.5, 6.6, 0), Vector3(0.28, 13.2, DEPTH), WALL)
	_build_front()
	_build_side()
	_add_box("RoofSlab", Vector3(0, 12.95, 0), Vector3(WIDTH + 0.35, 0.3, DEPTH + 0.35), TRIM)
	_add_box("ParapetFront", Vector3(0, 13.55, -DEPTH * 0.5), Vector3(WIDTH, 0.9, 0.22), WALL)
	_add_box("ParapetSide", Vector3(WIDTH * 0.5, 13.55, 0), Vector3(0.22, 0.9, DEPTH), WALL)
	_add_box("CornerPilaster", Vector3(WIDTH * 0.5 - 0.22, 6.6, -DEPTH * 0.5 + 0.22), Vector3(0.42, 13.2, 0.42), TRIM)
	_add_box("CornerCornice", Vector3(0, 12.55, -DEPTH * 0.5), Vector3(WIDTH + 0.6, 0.28, 0.5), TRIM)
	_add_box("SideCornice", Vector3(WIDTH * 0.5, 12.55, 0), Vector3(0.5, 0.28, DEPTH + 0.6), TRIM)
	_build_roof_service()
	_build_facade_details()
	_add_box("CornerBalconySlab", Vector3(WIDTH * 0.5 + 0.85, 7.0, -DEPTH * 0.5 - 0.85), Vector3(2.0, 0.18, 2.0), TRIM)
	_add_box("CornerBalconyRailFront", Vector3(WIDTH * 0.5 + 0.85, 7.55, -DEPTH * 0.5 - 1.82), Vector3(2.0, 0.95, 0.08), METAL)
	_add_box("CornerBalconyRailSide", Vector3(WIDTH * 0.5 + 1.82, 7.55, -DEPTH * 0.5 - 0.85), Vector3(0.08, 0.95, 2.0), METAL)

func _build_front() -> void:
	# Ground-floor shop opening is left of the corner; upper floors have paired bays.
	var z := -DEPTH * 0.5
	_add_wall_panel("FrontGroundLeft", Vector3(-9.0, 1.55, z), Vector3(3.0, 3.1, 0.28))
	_add_wall_panel("FrontGroundPier", Vector3(-3.0, 1.55, z), Vector3(3.0, 3.1, 0.28))
	_add_wall_panel("FrontGroundRight", Vector3(4.5, 1.55, z), Vector3(9.0, 3.1, 0.28))
	_add_box("ShopGlass", Vector3(-6.0, 1.55, z + 0.12), Vector3(2.7, 2.55, 0.08), GLASS)
	_add_box("ShopDoorFrame", Vector3(-1.5, 1.5, z + 0.12), Vector3(0.12, 2.8, 0.12), WOOD)
	_add_box("ShopSignBand", Vector3(-6.0, 3.0, z - 0.05), Vector3(5.8, 0.7, 0.24), Color("#9b4e37"))
	for floor in range(1, 4):
		var y := float(floor) * FLOOR_H + 1.55
		_add_wall_panel("FrontLeftPier%d" % floor, Vector3(-4.5, y, z), Vector3(2.0, 3.1, 0.28))
		_add_wall_panel("FrontCentrePier%d" % floor, Vector3(2.5, y, z), Vector3(2.0, 3.1, 0.28))
		_add_wall_panel("FrontRightPier%d" % floor, Vector3(8.0, y, z), Vector3(2.0, 3.1, 0.28))
		_add_wall_panel("FrontEndPier%d" % floor, Vector3(-8.0, y, z), Vector3(1.0, 3.1, 0.28))
		for x in [-1.0, 5.5]:
			_add_window("FrontWindow_%d_%s" % [floor, str(x)], Vector3(x, y, z), true)
			_add_balcony("FrontBalcony_%d_%s" % [floor, str(x)], Vector3(x, float(floor) * FLOOR_H + 0.28, z - 0.62), true)
		_add_box("FrontBelt%d" % floor, Vector3(0, float(floor) * FLOOR_H, z - 0.05), Vector3(WIDTH, 0.16, 0.42), TRIM)

func _build_side() -> void:
	var x := WIDTH * 0.5
	_add_wall_panel("SideGroundBack", Vector3(x, 1.55, 5.0), Vector3(0.28, 3.1, 6.0))
	_add_wall_panel("SideGroundFront", Vector3(x, 1.55, -5.0), Vector3(0.28, 3.1, 6.0))
	_add_box("SideShopGlass", Vector3(x - 0.12, 1.55, 0.0), Vector3(0.08, 2.5, 3.6), GLASS)
	for floor in range(1, 4):
		var y := float(floor) * FLOOR_H + 1.55
		_add_wall_panel("SidePierA_%d" % floor, Vector3(x, y, -6.9), Vector3(0.28, 1.1, 2.2))
		_add_wall_panel("SidePierB_%d" % floor, Vector3(x, y, -1.8), Vector3(0.28, 3.0, 2.2))
		_add_wall_panel("SidePierC_%d" % floor, Vector3(x, y, 3.5), Vector3(0.28, 2.0, 2.2))
		_add_wall_panel("SidePierD_%d" % floor, Vector3(x, y, 7.5), Vector3(0.28, 1.0, 2.2))
		for z in [-4.7, 1.0, 6.0]:
			_add_window("SideWindow_%d_%s" % [floor, str(z)], Vector3(x, y, z), false)
			_add_box("SideAC_%d_%s" % [floor, str(z)], Vector3(x + 0.34, y - 0.92, z + 1.35), Vector3(0.55, 0.48, 0.9), METAL)
		_add_box("SideBelt%d" % floor, Vector3(x + 0.05, float(floor) * FLOOR_H, 0), Vector3(0.42, 0.16, DEPTH), TRIM)

func _build_facade_details() -> void:
	# Service pipe on the side elevation, with brackets and a visible rain shoe.
	_add_box("SideDownpipe", Vector3(WIDTH * 0.5 + 0.22, 6.1, -7.2), Vector3(0.12, 12.0, 0.12), METAL)
	for y in [2.0, 5.2, 8.4, 11.6]:
		_add_box("DownpipeBracket_%s" % str(y), Vector3(WIDTH * 0.5 + 0.30, y, -7.2), Vector3(0.22, 0.08, 0.32), TRIM)
	_add_box("ShopAwning", Vector3(-6.0, 2.85, -9.05), Vector3(5.8, 0.16, 1.0), Color("#5f8f8a"))
	_add_box("ShopAwningFront", Vector3(-6.0, 2.72, -9.52), Vector3(5.8, 0.12, 0.12), WOOD)
	_add_box("ShopDoorHandle", Vector3(-1.35, 1.55, -8.30), Vector3(0.05, 0.28, 0.05), TRIM)
	# Simple rooftop parapet posts and a compact service railing.
	for x in [-7.0, -4.0, -1.0, 2.0, 5.0, 8.0]:
		_add_box("RoofRailPost_%s" % str(x), Vector3(x, 14.15, -7.9), Vector3(0.08, 0.7, 0.08), METAL)
	_add_box("RoofRailTop", Vector3(0.5, 14.5, -7.9), Vector3(16.0, 0.08, 0.08), METAL)

func _add_balcony(label: String, centre: Vector3, front: bool) -> void:
	var slab_size := Vector3(2.7, 0.16, 0.85) if front else Vector3(0.85, 0.16, 2.7)
	var rail_size := Vector3(2.7, 0.82, 0.08) if front else Vector3(0.08, 0.82, 2.7)
	var rail_offset := Vector3(0.0, 0.48, -0.43) if front else Vector3(0.43, 0.48, 0.0)
	_add_box(label + "_Slab", centre, slab_size, TRIM)
	_add_box(label + "_Rail", centre + rail_offset, rail_size, METAL)
	for i in range(5):
		var t := float(i) / 4.0 - 0.5
		var post_pos := centre + (Vector3(t * 2.7, 0.48, -0.42) if front else Vector3(0.42, 0.48, t * 2.7))
		_add_box(label + "_Post_%d" % i, post_pos, Vector3(0.06, 0.82, 0.06), TRIM)

func _add_window(label: String, centre: Vector3, front: bool) -> void:
	var frame_size := Vector3(2.1, 2.0, 0.22) if front else Vector3(0.22, 2.0, 2.1)
	var glass_size := Vector3(1.65, 1.55, 0.08) if front else Vector3(0.08, 1.55, 1.65)
	var offset := Vector3(0, 0, 0.12) if front else Vector3(-0.12, 0, 0)
	_add_box(label + "_Frame", centre + offset, frame_size, TRIM)
	_add_box(label + "_Glass", centre - offset, glass_size, GLASS)
	_add_box(label + "_Sill", centre + Vector3(0, -1.05, 0), Vector3(2.3, 0.12, 0.38) if front else Vector3(0.38, 0.12, 2.3), TRIM)
	_add_box(label + "_Shutter", centre + (Vector3(0.9, 0, 0.16) if front else Vector3(-0.16, 0, 0.9)),
		Vector3(0.42, 1.65, 0.08) if front else Vector3(0.08, 1.65, 0.42), WOOD)

func _add_wall_panel(label: String, centre: Vector3, size: Vector3) -> void:
	_add_box(label, centre, size, WALL)
	_add_collision(label + "_Collision", centre, size)

func _add_box(label: String, centre: Vector3, size: Vector3, colour: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	var key := colour.to_html(false)
	var material: StandardMaterial3D
	if _materials.has(key):
		material = _materials[key]
	else:
		if colour == WALL:
			material = Content.wall_material(colour, 2.2, false)
		else:
			material = StandardMaterial3D.new()
			material.albedo_color = colour
			material.roughness = 0.82
			if colour == GLASS:
				material.metallic = 0.12
				material.roughness = 0.28
		_materials[key] = material
	node.material_override = material
	node.position = centre
	add_child(node)

func _add_collision(label: String, centre: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = label
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.position = centre
	body.add_child(shape)
	add_child(body)

func _build_roof_service() -> void:
	_add_box("StairHead", Vector3(-5.0, 14.1, 3.0), Vector3(4.0, 1.0, 4.0), Color("#b7aa94"))
	for i in range(3):
		var x := -1.0 + float(i) * 3.0
		_add_box("WaterTank%d" % i, Vector3(x, 14.0, 5.0), Vector3(1.6, 1.8, 1.6), Color("#8c9698"))
	_add_box("SolarPanelFrame", Vector3(5.0, 13.85, 4.0), Vector3(4.0, 0.12, 2.5), METAL)
