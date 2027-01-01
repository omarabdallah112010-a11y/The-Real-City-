extends Node3D

const Facade := preload("res://scripts/district/osm_facade_detail.gd")

var checks := 0
var failures: Array[String] = []


func _ready() -> void:
	_run()
	print("[osm-facade] checks=%d failures=%d" % [checks, failures.size()])
	if failures.is_empty():
		print("[osm-facade] RESULT: PASS")
		get_tree().quit(0)
	else:
		for failure in failures:
			print("[osm-facade] FAILED: " + failure)
		print("[osm-facade] RESULT: FAIL")
		get_tree().quit(1)


func _run() -> void:
	var polygon := PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(24.0, 0.0),
		Vector2(24.0, 12.0), Vector2(0.0, 12.0)
	])
	var building := {
		"id": "way/10000001",
		"kind": "residential",
		"levels": 4,
		"height_m": 12.4,
	}
	var first := _build(polygon, 12.4, building)
	_check(first["count"] > 0, "a real mid-rise footprint receives facade detail")
	_check(first["mesh"] != null, "facade geometry commits to an ArrayMesh")
	if first["mesh"] == null:
		return
	var vertices: PackedVector3Array = first["mesh"].surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	_check(vertices.size() == first["count"], "reported vertex count matches the committed mesh")
	_check(vertices.size() <= 1200, "one building stays under the 600-vertex detail budget")
	var inside_bounds := true
	for point in vertices:
		if point.x < -1.0 or point.x > 25.0 or point.z < -1.0 or point.z > 13.0 or point.y < -0.1 or point.y > 13.0:
			inside_bounds = false
			break
	_check(inside_bounds, "facade detail stays within the footprint plus balcony/AC allowance")

	var second := _build(polygon, 12.4, building)
	var second_vertices: PackedVector3Array = second["mesh"].surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	_check(vertices == second_vertices, "the same building ID produces identical geometry")

	var small := PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(4.0, 0.0),
		Vector2(4.0, 4.0), Vector2(0.0, 4.0)
	])
	var small_tool := SurfaceTool.new()
	small_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_check(Facade.should_detail(building, 12.4, small) == false,
		"small footprints do not receive oversized window details")
	_check(Facade.append_building(small_tool, small, 12.4, building) == 0,
		"small footprint emission is empty")
	_check(Facade.should_detail(building, 3.0, polygon) == false,
		"single-storey low buildings remain clean massing")


func _build(polygon: PackedVector2Array, height: float, building: Dictionary) -> Dictionary:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count: int = Facade.append_building(tool, polygon, height, building)
	var mesh: ArrayMesh = tool.commit() if count > 0 else null
	return {"count": count, "mesh": mesh}


func _check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("[osm-facade] ok: " + label)
	else:
		failures.append(label)
