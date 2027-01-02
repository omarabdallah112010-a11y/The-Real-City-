class_name AlexandriaVerifiedShopSign
extends Node3D

## A storefront sign that displays only a supplied, evidence-backed POI name.
## This helper never invents a business name, translates a brand, or assigns a
## real name to an unverified building. Placement/streaming remain caller-owned.

const ACCEPTED_EVIDENCE := ["verified_osm", "verified_secondary"]

var _board: MeshInstance3D
var _label: Label3D
var _poi_id := ""

func configure(poi: Dictionary) -> bool:
	_clear_visuals()
	_poi_id = ""
	var evidence := String(poi.get("evidence", "")).strip_edges()
	if not ACCEPTED_EVIDENCE.has(evidence):
		return false
	var source_id := String(poi.get("source_id", "")).strip_edges()
	if source_id.is_empty():
		return false
	var display_name := _get_display_name(poi)
	if display_name.is_empty():
		return false

	_poi_id = source_id
	var width := clampf(float(display_name.length()) * 0.34 + 1.4, 2.4, 8.0)
	var board_mesh := BoxMesh.new()
	board_mesh.size = Vector3(width, 0.82, 0.12)
	_board = MeshInstance3D.new()
	_board.name = "VerifiedBusinessSignBoard"
	_board.mesh = board_mesh
	var board_material := StandardMaterial3D.new()
	board_material.albedo_color = Color("#183b4a")
	board_material.roughness = 0.68
	_board.material_override = board_material
	add_child(_board)

	_label = Label3D.new()
	_label.name = "VerifiedBusinessName"
	_label.text = display_name
	_label.font_size = 48
	_label.pixel_size = 0.012
	_label.outline_size = 8
	_label.modulate = Color("#f4eee2")
	_label.position = Vector3(0.0, 0.0, -0.071)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.no_depth_test = false
	add_child(_label)
	return true

func get_poi_id() -> String:
	return _poi_id

func get_displayed_name() -> String:
	return _label.text if _label != null else ""

func _get_display_name(poi: Dictionary) -> String:
	for key in ["name:ar", "name", "name:en"]:
		var value := String(poi.get(key, "")).strip_edges()
		if not value.is_empty():
			return value
	return ""

func _clear_visuals() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_board = null
	_label = null
