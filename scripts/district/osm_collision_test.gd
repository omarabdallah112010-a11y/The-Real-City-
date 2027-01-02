extends Node3D

## Collision for streamed district geometry, tested where it breaks.
##
##   xvfb-run -a -s "-screen 0 640x360x24" godot --path . \
##       --rendering-driver opengl3 --resolution 320x180 \
##       res://scenes/osm_collision_test.tscn
##
## Three shapes are probed, because they are the three ways a collision scheme
## fails: a plain rectangle (a box gets it right), an L-shaped block (a box puts
## a wall across the notch, and a single convex hull fills the notch with air
## nobody can walk through), and a shopfront recess (walls must stop you, the
## recess must not).
##
## Then the same building is probed across a tile seam, because a section owns
## the whole footprint of a building whose centroid is in it and the player
## walking in from the next tile must still be stopped. And the section is freed
## at the end, because collision that outlives its geometry is an invisible wall
## where a building used to be.

const ChunkScript := preload("res://scripts/world/world_chunk.gd")
const Registry := preload("res://scripts/district/district_registry.gd")

const TILE := 1024.0
const FIXTURE_DISTRICT := "user://collision_fixture.json"
const FIXTURE_INDEX := "user://collision_fixture_index.json"

var checks := 0
var failures: PackedStringArray = PackedStringArray()
var probe := BoxShape3D.new()
var home := Vector2i(0, 0)


func _ready() -> void:
	probe.size = Vector3(0.4, 1.4, 0.4)
	var district := _write_fixture()
	var registry = Registry.new()
	registry.load_all(FIXTURE_INDEX)
	var chunks := {}
	for tile in [[0, 0], [1, 0]]:
		var coords := Vector2i(int(tile[0]), int(tile[1]))
		var chunk = ChunkScript.new()
		chunk.districts = registry
		chunk.build(coords, 1, {}, ChunkScript.Lod.DETAIL)
		chunk.position = Vector3((float(coords.x) + 0.5) * TILE, 0.0, (float(coords.y) + 0.5) * TILE)
		add_child(chunk)
		chunks[coords] = chunk
	await get_tree().physics_frame
	await get_tree().physics_frame

	var space := get_world_3d().direct_space_state
	var origin := Vector3(TILE * 0.5, 0.0, TILE * 0.5)   # district-local (0,0)

	# A plain rectangle at local (-300, -300), 40 x 40.
	_expect_blocked(space, origin + Vector3(-300.0, 1.2, -300.0), "rectangle: inside the footprint")
	_expect_clear(space, origin + Vector3(-300.0, 1.2, -240.0), "rectangle: the street outside it")

	# An L at local (180..260, -220..-140) with the notch at (220..260, -180..-140).
	_expect_blocked(space, origin + Vector3(200.0, 1.2, -200.0), "L: long arm")
	_expect_blocked(space, origin + Vector3(240.0, 1.2, -200.0), "L: short arm")
	_expect_clear(space, origin + Vector3(240.0, 1.2, -160.0), "L: the notch stays walkable")

	# A recess: two side walls and a back wall, open to the south.
	_expect_blocked(space, origin + Vector3(-54.0, 1.2, 150.0), "recess: left wall")
	_expect_blocked(space, origin + Vector3(54.0, 1.2, 150.0), "recess: right wall")
	_expect_blocked(space, origin + Vector3(0.0, 1.2, 194.0), "recess: back wall")
	_expect_clear(space, origin + Vector3(0.0, 1.2, 150.0), "recess: the shopfront stays walkable")

	# A building straddling the seam at world x = 1024, local x 480..560.
	var seam := Vector3(TILE, 0.0, TILE * 0.5)
	_expect_blocked(space, seam + Vector3(-30.0, 1.2, -300.0), "seam: blocked from the home tile side")
	_expect_blocked(space, seam + Vector3(30.0, 1.2, -300.0), "seam: blocked from the neighbour tile side")

	_check_fixture_budget(chunks)
	_check_real_budget()

	# Free the neighbour section and confirm its collision went with it.
	chunks[Vector2i(1, 0)].free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	space = get_world_3d().direct_space_state
	_expect_clear(space, seam + Vector3(30.0, 1.2, -300.0), "collision is freed with its section")

	print("[collision] %d checks, %d failures" % [checks, failures.size()])
	for failure in failures:
		print("[collision] FAIL %s" % failure)
	print("[collision] %s" % ("PASS" if failures.is_empty() else "FAIL"))
	get_tree().quit(0 if failures.is_empty() else 1)


## Budget, asserted against the whole city rather than against one district.
##
## The first version of this ceiling was measured on central Alexandria alone:
## 48 sections, densest 476 buildings, 834 collision shapes, 11,558 triangles,
## ceiling 1,000 shapes and 15,000 triangles. Applied to a city of 1 km tiles it
## was a per-district number measuring a per-tile thing, and it was wrong by a
## factor of three: the densest real tile in Alexandria is 2,946 buildings,
## 3,141 collision shapes and 32,964 triangles.
##
## These ceilings are re-derived from the built cities. Alexandria and Cairo
## together are 257 sections, 53,040 buildings, 1,361,928 triangles and 81,903
## collision shapes; the densest tile is still alexandria_t-81_-481 at 3,137
## shapes and 32,938 triangles, with Cairo's densest below it. The ceiling
## sits about 25% above that: enough that a slightly denser block than anything
## in Alexandria today does not fail the build, close enough that a tile carrying
## a quarter again as much collision as the worst real one does fail it. That is
## the point of the number: it describes the city we have built and still breaks
## if a tile goes far beyond it.
const MAX_SHAPES_PER_TILE := 4000
const MAX_TRIANGLES_PER_TILE := 42000


## Every section of every OSM district in the index, densest tracked and printed.
## This is the assertion that can fail: it fails on any tile that goes past the
## ceiling, and it fails if the walk stops finding sections to look at.
func _check_real_budget() -> void:
	var registry = Registry.new()
	if not registry.load_all():
		_ok(false, "the real district index loads for the budget check")
		return
	var osm = load("res://scripts/district/osm_district.gd")
	var worst_shapes := 0
	var worst_shape_id := ""
	var worst_shape_buildings := 0
	var worst_collision_tris := 0
	var worst_collision_id := ""
	var worst_collision_shapes := 0
	var worst_collision_buildings := 0
	var worst_render_tris_at_collision_max := 0
	var sections := 0
	var missing := 0
	var over_shapes := 0
	var over_tris := 0
	var total_buildings := 0
	var total_collision_tris := 0
	var total_render_tris := 0
	var total_shapes := 0
	for coords in registry.sections_by_tile.keys():
		var section: Dictionary = registry.section_for(coords)
		var data: Dictionary = registry.load_district(String(section["id"]))
		if String(data.get("builder", "")) != "osm":
			continue
		var builder = osm.new()
		builder.set_section(section["offset_m"], 1024.0)
		builder.build(data, 0.0, null)
		sections += 1
		total_buildings += builder.building_count
		# Physics complexity and rendered mesh triangles are distinct metrics.
		total_collision_tris += builder.collision_triangles
		total_render_tris += builder.triangle_count
		total_shapes += builder.collision_shapes
		if builder.building_count > 0 and builder.collision_shapes == 0:
			missing += 1
		if builder.building_count == 0 and builder.collision_shapes > 0:
			missing += 1
		if builder.collision_shapes > MAX_SHAPES_PER_TILE:
			over_shapes += 1
		if builder.collision_triangles > MAX_TRIANGLES_PER_TILE:
			over_tris += 1
		if builder.collision_shapes > worst_shapes:
			worst_shapes = builder.collision_shapes
			worst_shape_id = String(section["id"])
			worst_shape_buildings = builder.building_count
		if builder.collision_triangles > worst_collision_tris:
			worst_collision_tris = builder.collision_triangles
			worst_collision_id = String(section["id"])
			worst_collision_shapes = builder.collision_shapes
			worst_collision_buildings = builder.building_count
			worst_render_tris_at_collision_max = builder.triangle_count
		builder.free()
	print("[collision] city: %d sections, %d buildings, %d collision triangles, %d render triangles, %d shapes; max-shape tile %s (%d buildings, %d shapes); max-collision tile %s (%d buildings, %d shapes, %d collision triangles, %d render triangles)" % [
		sections, total_buildings, total_collision_tris, total_render_tris, total_shapes,
		worst_shape_id, worst_shape_buildings, worst_shapes,
		worst_collision_id, worst_collision_buildings, worst_collision_shapes,
		worst_collision_tris, worst_render_tris_at_collision_max])
	_ok(sections > 80, "the budget check walks the whole city (%d sections)" % sections)
	_ok(total_buildings > 17000, "the walk found the city's buildings (%d)" % total_buildings)
	_ok(missing == 0, "every section's collision matches its buildings (%d sections disagree)" % missing)
	_ok(over_shapes == 0, "no tile is past the shape ceiling (%d tiles over %d)" % [over_shapes, MAX_SHAPES_PER_TILE])
	_ok(over_tris == 0, "no tile is past the triangle ceiling (%d tiles over %d)" % [over_tris, MAX_TRIANGLES_PER_TILE])
	_ok(worst_shapes <= MAX_SHAPES_PER_TILE, "the densest real tile is inside the shape ceiling (%d of %d)" % [
		worst_shapes, MAX_SHAPES_PER_TILE])
	_ok(worst_collision_tris <= MAX_TRIANGLES_PER_TILE, "the densest real tile is inside the triangle ceiling (%d of %d)" % [
		worst_collision_tris, MAX_TRIANGLES_PER_TILE])


func _check_fixture_budget(chunks: Dictionary) -> void:
	for coords in chunks.keys():
		var chunk = chunks[coords]
		var builder: Node = chunk.get_node_or_null("District")
		if builder == null:
			continue
		var shapes: int = int(builder.get("collision_shapes"))
		var tris: int = int(builder.get("collision_triangles"))
		var bodies: int = int(builder.get("collision_bodies"))
		print("[collision] tile %s: %d bodies, %d shapes, %d triangles" % [str(coords), bodies, shapes, tris])
		_ok(shapes > 0, "tile %s has collision (%d shapes)" % [str(coords), shapes])
		_ok(bodies == 1, "tile %s carries one collision body, not one per building (%d)" % [str(coords), bodies])
		_ok(shapes <= MAX_SHAPES_PER_TILE, "tile %s stays inside the shape budget (%d of %d)" % [
			str(coords), shapes, MAX_SHAPES_PER_TILE])
		_ok(tris <= MAX_TRIANGLES_PER_TILE, "tile %s stays inside the triangle budget (%d of %d)" % [
			str(coords), tris, MAX_TRIANGLES_PER_TILE])


func _expect_clear(space: PhysicsDirectSpaceState3D, at: Vector3, label: String) -> void:
	var hits := _query(space, at)
	_ok(hits.is_empty(), "%s (found %d)" % [label, hits.size()])


func _expect_blocked(space: PhysicsDirectSpaceState3D, at: Vector3, label: String) -> void:
	var hits := _query(space, at)
	_ok(not hits.is_empty(), label)


func _query(space: PhysicsDirectSpaceState3D, at: Vector3) -> Array:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = probe
	query.transform = Transform3D(Basis.IDENTITY, at)
	query.collision_mask = 0xFFFFFFFF
	query.collide_with_bodies = true
	query.collide_with_areas = false
	query.margin = 0.01
	return space.intersect_shape(query)


func _ok(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("[collision] ok   %s" % label)
	else:
		failures.append(label)
		print("[collision] FAIL %s" % label)


func _write_fixture() -> Dictionary:
	var buildings: Array = [
		{"kind": "residential", "height_m": 12.0,
			"outline": [[-320.0, -320.0], [-280.0, -320.0], [-280.0, -280.0], [-320.0, -280.0]]},
		{"kind": "residential", "height_m": 14.0,
			"outline": [[180.0, -220.0], [260.0, -220.0], [260.0, -180.0], [220.0, -180.0],
				[220.0, -140.0], [180.0, -140.0]]},
		{"kind": "shop", "height_m": 8.0,
			"outline": [[-60.0, 100.0], [-48.0, 100.0], [-48.0, 200.0], [-60.0, 200.0]]},
		{"kind": "shop", "height_m": 8.0,
			"outline": [[48.0, 100.0], [60.0, 100.0], [60.0, 200.0], [48.0, 200.0]]},
		{"kind": "shop", "height_m": 8.0,
			"outline": [[-60.0, 188.0], [60.0, 188.0], [60.0, 200.0], [-60.0, 200.0]]},
		# Straddles the tile seam at local x 512.
		{"kind": "residential", "height_m": 12.0,
			"outline": [[480.0, -320.0], [560.0, -320.0], [560.0, -280.0], [480.0, -280.0]]},
	]
	var district := {"id": "collision_fixture", "builder": "osm",
		"extent_m": {"x": TILE, "z": TILE}, "buildings": buildings, "roads": []}
	var file := FileAccess.open(FIXTURE_DISTRICT, FileAccess.WRITE)
	file.store_string(JSON.stringify(district, "  "))
	file.close()
	var sections: Array = []
	var tiles: Array = []
	for tile in [[0, 0], [1, 0]]:
		tiles.append(tile)
		sections.append({"tile": tile, "offset_m": [float(tile[0]) * TILE, float(tile[1]) * TILE]})
	var index := FileAccess.open(FIXTURE_INDEX, FileAccess.WRITE)
	index.store_string(JSON.stringify({
		"format": "the-real-city/districts/3",
		"districts": [{
			"id": "collision_fixture", "builder": "osm", "file": FIXTURE_DISTRICT,
			"origin_m": [TILE * 0.5, TILE * 0.5],
			"extent_m": {"x": TILE * 2.0, "z": TILE},
			"home_tile": [0, 0], "tiles": tiles, "sections": sections,
		}],
	}, "  "))
	index.close()
	return district
