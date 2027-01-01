extends Node3D

## Verifies that a one-tile OSM district with a non-centred geographic anchor
## is translated to its real world position without moving its tile ground.
##
## Run with:
## godot --path . --rendering-driver opengl3 --resolution 320x180 res://scenes/single_tile_anchor_test.tscn

const Registry := preload("res://scripts/district/district_registry.gd")
const WorldChunk := preload("res://scripts/world/world_chunk.gd")

const FIXTURE_DISTRICT := "user://single_tile_anchor_fixture.json"
const FIXTURE_INDEX := "user://single_tile_anchor_index.json"
const TILE := 1024.0
const TILE_CENTRE := Vector3(512.0, 0.0, 512.0)
const GEOGRAPHIC_ANCHOR := Vector3(600.0, 0.0, 600.0)
const SECTION_OFFSET := Vector2(-88.0, -88.0)

var checks := 0
var failures: PackedStringArray = PackedStringArray()

func _ready() -> void:
	_write_json(FIXTURE_DISTRICT, {
		"id": "single_anchor_fixture",
		"builder": "osm",
		"extent_m": {"x": 800.0, "z": 800.0},
		"buildings": [{
			"kind": "residential",
			"height_m": 12.0,
			"outline": [[-12.0, -10.0], [12.0, -10.0], [12.0, 10.0], [-12.0, 10.0]]
		}],
		"roads": []
	})
	_write_json(FIXTURE_INDEX, {
		"format": "the-real-city/districts/4",
		"districts": [{
			"id": "single_anchor_fixture",
			"builder": "osm",
			"file": FIXTURE_DISTRICT,
			"origin_m": [600.0, 600.0],
			"extent_m": {"x": 800.0, "z": 800.0},
			"home_tile": [0, 0],
			"tiles": [[0, 0]],
			"sections": [{"tile": [0, 0], "offset_m": [-88.0, -88.0]}]
		}]
	})

	var registry = Registry.new()
	_expect(registry.load_all(FIXTURE_INDEX), "single-tile fixture index loads")
	_expect(registry.section_count() == 1, "fixture is exactly one streamed tile")
	var section: Dictionary = registry.section_for(Vector2i.ZERO)
	_expect(not section.is_empty(), "the home tile resolves to its section")
	_expect(section.get("offset_m", Vector2.ZERO) == SECTION_OFFSET,
		"the one-tile OSM section keeps its non-zero anchor offset")

	var chunk = WorldChunk.new()
	chunk.name = "SingleTileAnchorChunk"
	chunk.position = TILE_CENTRE
	chunk.districts = registry
	add_child(chunk)
	chunk.build(Vector2i.ZERO, 20261231, {}, 0)

	var district_node := chunk.get_node_or_null("District") as Node3D
	_expect(district_node != null, "the streamed OSM builder is created")
	if district_node != null:
		var district_origin := district_node.global_position
		_expect(Vector2(district_origin.x, district_origin.z).distance_to(
			Vector2(GEOGRAPHIC_ANCHOR.x, GEOGRAPHIC_ANCHOR.z)) <= 0.001,
			"district local origin lands at the exact geographic anchor in X/Z")
		_expect(is_equal_approx(district_origin.y, 0.12),
			"district keeps the 0.12 m player foot-standing offset")
		var ground := district_node.get_node_or_null("Ground") as Node3D
		_expect(ground != null, "the one-tile ground surface is created")
		if ground != null:
			var ground_position := ground.global_position
			_expect(Vector2(ground_position.x, ground_position.z).distance_to(
				Vector2(TILE_CENTRE.x, TILE_CENTRE.z)) <= 0.001,
				"the ground remains centred on its actual world tile")

	print("[single-anchor] %d checks, %d failures" % [checks, failures.size()])
	for failure in failures:
		print("[single-anchor] FAIL %s" % failure)
	print("[single-anchor] %s" % ("PASS" if failures.is_empty() else "FAIL"))
	get_tree().quit(0 if failures.is_empty() else 1)

func _expect(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("[single-anchor] ok   %s" % label)
	else:
		failures.append(label)
		print("[single-anchor] FAIL %s" % label)

func _write_json(path: String, data: Dictionary) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(data, "  "))
	file.close()
