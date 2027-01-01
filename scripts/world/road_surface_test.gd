extends Node3D

## Regression for the procedural road surface: both strips must follow the exact
## triangulated terrain surface used by WorldChunk, rather than a floating slab.
##
## Run:
##   godot --headless --path . res://scenes/road_surface_test.tscn

const WorldChunkScript := preload("res://scripts/world/world_chunk.gd")
const TEST_TILE := Vector2i(23, -445)
const TERRAIN_AMPLITUDE := 6.0
const EXPECTED_CHECKS := 10

var checks := 0
var failures: PackedStringArray = PackedStringArray()


func _ready() -> void:
	print("=== The Real City :: procedural road surface regression ===")
	var chunk = WorldChunkScript.new()
	chunk.name = "RoadSurfaceFixture"
	add_child(chunk)
	chunk.build(TEST_TILE, 20261231, {
		"id": "road_surface_fixture",
		"biome": "temperate",
		"color": "#b9ad91",
		"terrain_amplitude_m": TERRAIN_AMPLITUDE,
		"building_density": 0.0,
	}, WorldChunkScript.Lod.DETAIL)

	var road_names := ["RoadNS", "RoadEW"]
	for road_name in road_names:
		var road := chunk.get_node_or_null(road_name) as MeshInstance3D
		_expect(road != null, "%s is created" % road_name)
		if road == null:
			continue
		var mesh := road.mesh as ArrayMesh
		_expect(mesh != null, "%s uses an indexed terrain-following mesh" % road_name)
		if mesh == null or mesh.get_surface_count() == 0:
			continue
		var arrays: Array = mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		_expect(vertices.size() >= 50, "%s contains a continuous sampled strip (%d vertices)" % [
			road_name, vertices.size()])
		var max_error := 0.0
		for vertex in vertices:
			var expected_y: float = chunk._terrain_surface_height(
				vertex.x, vertex.z, TERRAIN_AMPLITUDE) + WorldChunkScript.ROAD_LIFT
			max_error = maxf(max_error, absf(vertex.y - expected_y))
		_expect(max_error <= 0.001, "%s follows the rendered terrain surface (max error %.6f m)" % [
			road_name, max_error])
		_expect(road.material_override is StandardMaterial3D,
			"%s uses the shared authored asphalt material" % road_name)

	print("[road-surface] checks=%d of %d failures=%d" % [
		checks, EXPECTED_CHECKS, failures.size()])
	for failure in failures:
		print("[road-surface] FAIL %s" % failure)
	print("RESULT: %s" % ("PASS" if failures.is_empty() and checks == EXPECTED_CHECKS else "FAIL"))
	get_tree().quit(0 if failures.is_empty() and checks == EXPECTED_CHECKS else 1)


func _expect(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("[road-surface] PASS %s" % label)
	else:
		print("[road-surface] FAIL %s" % label)
		failures.append(label)
