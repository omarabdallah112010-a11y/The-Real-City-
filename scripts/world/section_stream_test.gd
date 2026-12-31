extends Node3D

## Headless checks that a district covering several tiles streams as sections.
##
##   xvfb-run -a -s "-screen 0 640x360x24" godot --path . \
##       --rendering-driver opengl3 --resolution 320x180 \
##       res://scenes/section_stream_test.tscn
##
## Run it with a renderer, not --headless. Under the dummy renderer every
## mesh instance that outlives its mesh prints "Parameter m is null", about 135
## lines of it, and a test nobody can read is a test nobody trusts. With the
## opengl3 driver the same run prints none.
##
## It runs as a scene rather than a -s script because the checks read world
## transforms, and a node added to a script's root before the tree is live
## reports an identity transform: the first version of this test walked a player
## that never moved and passed its neighbour checks by never looking at anything.
##
## Two things are checked, and neither of them counts nodes.
##
## First, at the builder: nine sections of a 2048 m district must together hold
## the same buildings as the district built whole, and each section's geometry
## must stay inside its own tile. If a section quietly built the whole district,
## the building total would come out at nine times the district's, and the boxes
## would be 2 km wide.
##
## Second, at the streamer: walk the player across the district and assert the
## ground is under the player at every step and that the sections around the
## player are loaded, then walk out the far side and assert that the sections
## behind were freed while the ground under the player is still there. That is
## the failure this is here for: a section freed while its neighbour is still
## needed leaves a hole in the ground that a node count never shows.

const Streamer := preload("res://scripts/world/world_streamer.gd")
const OsmDistrict := preload("res://scripts/district/osm_district.gd")
const Registry := preload("res://scripts/district/district_registry.gd")

const TILE := 1024.0
const EXTENT := TILE * 2.0
const FIXTURE_DISTRICT := "user://section_fixture.json"
const FIXTURE_INDEX := "user://section_fixture_index.json"
const MARGIN_M := 60.0   ## a building may straddle a seam; its whole massing stays with its centroid

var checks := 0
var failures: PackedStringArray = PackedStringArray()


func _ready() -> void:
	var district := _write_fixture()
	_check_builder_sections(district)
	_check_streamed_sections(district)
	_check_ground_uv_continuity(district)
	print("[section] %d checks, %d failures" % [checks, failures.size()])
	for failure in failures:
		print("[section] FAIL %s" % failure)
	print("[section] %s" % ("PASS" if failures.is_empty() else "FAIL"))
	get_tree().quit(0 if failures.is_empty() else 1)


## The ground is one surface in the world, so two neighbouring sections must map
## their texture to the same point at the same world coordinate. With per-plate
## UVs they do not: 1024 m does not divide by the 60 m repeat, so the pattern
## jumps at every boundary and a city reads as a grid of plates however well the
## geometry joins. This reads the UVs out of the built meshes rather than trusting
## the formula, so reverting to a PlaneMesh fails here.
func _check_ground_uv_continuity(district: Dictionary) -> void:
	var left = _ground_uvs(district, Vector2(-TILE * 0.5, -TILE * 0.5))
	var right = _ground_uvs(district, Vector2(TILE * 0.5, -TILE * 0.5))
	var shared := 0
	var worst := 0.0
	for key in left.keys():
		if not right.has(key):
			continue
		shared += 1
		worst = maxf(worst, (left[key] - right[key]).length())
	_ok(shared >= 2, "two neighbouring sections share a ground edge (%d shared corners)" % shared)
	_ok(shared >= 2 and worst <= 0.0001,
		"the ground texture continues across the seam (worst UV difference %.6f at %d shared corners)" % [worst, shared])


## World position -> UV for one section's ground plate, keyed by rounded world XZ.
func _ground_uvs(district: Dictionary, offset: Vector2) -> Dictionary:
	var builder = OsmDistrict.new()
	builder.set_section(offset, TILE)
	builder.position = Vector3(-offset.x, 0.0, -offset.y)
	builder.build(district, 0.0, null)
	add_child(builder)
	var plate: MeshInstance3D = builder.get_node_or_null("Ground")
	var out := {}
	if plate != null and plate.mesh != null and plate.mesh.get_surface_count() > 0:
		var arrays := plate.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		for i in range(verts.size()):
			var world: Vector3 = plate.global_position + verts[i]
			out[Vector2i(roundi(world.x * 100.0), roundi(world.z * 100.0))] = uvs[i]
	_ok(out.size() >= 4, "the ground plate carries its own UVs (%d corners)" % out.size())
	builder.free()
	return out


func _ok(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("[section] ok   %s" % label)
	else:
		failures.append(label)
		print("[section] FAIL %s" % label)


## A 2048 m district: a 5x5 grid of footprints 400 m apart, and two roads that
## cross the whole area, so every one of the nine sections has something in it.
func _write_fixture() -> Dictionary:
	var buildings: Array = []
	for gx in range(-2, 3):
		for gz in range(-2, 3):
			var cx := float(gx) * 400.0
			var cz := float(gz) * 400.0
			buildings.append({
				"kind": "residential",
				"height_m": 12.0,
				"outline": [[cx - 15.0, cz - 15.0], [cx + 15.0, cz - 15.0],
					[cx + 15.0, cz + 15.0], [cx - 15.0, cz + 15.0]],
			})
	var district := {
		"id": "fixture_wide",
		"builder": "osm",
		"extent_m": {"x": EXTENT, "z": EXTENT},
		"buildings": buildings,
		"roads": [
			{"class": "residential", "centreline": [[-1000.0, -200.0], [1000.0, -200.0]]},
			{"class": "residential", "centreline": [[-1000.0, 200.0], [1000.0, 200.0]]},
			{"class": "residential", "centreline": [[0.0, -1000.0], [0.0, 1000.0]]},
		],
	}
	_write_json(FIXTURE_DISTRICT, district)
	var home := Vector2i(0, 0)
	var sections: Array = []
	var tiles: Array = []
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var tile := [home.x + dx, home.y + dz]
			tiles.append(tile)
			sections.append({"tile": tile, "offset_m": [float(dx) * TILE, float(dz) * TILE]})
	_write_json(FIXTURE_INDEX, {
		"format": "the-real-city/districts/3",
		"districts": [{
			"id": "fixture_wide",
			"builder": "osm",
			"file": FIXTURE_DISTRICT,
			"origin_m": [0.0, 0.0],
			"extent_m": {"x": EXTENT, "z": EXTENT},
			"home_tile": [home.x, home.y],
			"tiles": tiles,
			"sections": sections,
		}],
	})
	return district


func _check_builder_sections(district: Dictionary) -> void:
	# Built outside the tree: a throwaway builder in the tree leaves its meshes to
	# the dummy renderer at teardown, which then emits a wall of "Parameter m is
	# null" errors. A test that prints a hundred errors is a test people stop
	# reading, and the AABB helper reads local transforms when a node is not in
	# the tree anyway.
	var whole = OsmDistrict.new()
	whole.build(district, 0.0, null)
	var whole_buildings: int = whole.building_count
	_ok(whole_buildings == 25, "the whole district builds its 25 buildings, got %d" % whole_buildings)
	whole.free()

	var total := 0
	var widest := 0.0
	var empty := 0
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var offset := Vector2(float(dx) * TILE, float(dz) * TILE)
			var section = OsmDistrict.new()
			section.set_section(offset, TILE)
			section.build(district, 0.0, null)
			total += section.building_count
			if section.building_count == 0:
				empty += 1
			var box: AABB = _geometry_aabb(section)
			var half := TILE * 0.5
			var fits := box.position.x >= offset.x - half - MARGIN_M \
				and box.position.x + box.size.x <= offset.x + half + MARGIN_M \
				and box.position.z >= offset.y - half - MARGIN_M \
				and box.position.z + box.size.z <= offset.y + half + MARGIN_M
			if not fits:
				print("[section] section at %s spans %s" % [str(offset), str(box)])
			widest = maxf(widest, maxf(box.size.x, box.size.z))
			_ok(fits, "section at %s stays inside its own tile" % str(offset))
			section.free()
	_ok(empty == 0, "every section has geometry in it (%d empty)" % empty)
	_ok(total == whole_buildings, "the nine sections hold the district's %d buildings exactly once, got %d" % [
		whole_buildings, total])
	_ok(widest <= TILE + MARGIN_M * 2.0, "no section draws more than a tile of geometry (widest %.0f m)" % widest)


func _check_streamed_sections(_district: Dictionary) -> void:
	var registry = Registry.new()
	_ok(registry.load_all(FIXTURE_INDEX), "the section fixture index loads")
	_ok(registry.section_count() == 9, "the fixture resolves to nine sections")

	var streamer = Streamer.new()
	streamer.name = "Streamer"
	streamer.load_radius_tiles = 1
	streamer.hysteresis_tiles = 1
	streamer.max_chunk_builds_per_frame = 9
	var player := Node3D.new()
	player.name = "Player"
	add_child(player)
	add_child(streamer)
	streamer.setup(player, null, null, registry)

	# Walk across the district from one edge to the other, then out the far side.
	var holes := 0
	var steps := 0
	var x := -TILE * 0.9
	while x <= TILE * 2.4:
		player.position = Vector3(x, 0.0, 0.0)
		# Driven by hand rather than by frames: a walk that awaits process_frame
		# ends the moment the main loop has nothing else to do, and a half-run
		# test that prints PASS for the part it reached is worse than no test.
		# Several ticks per step, because the streamer builds one district section
		# per frame and a step of 40 m is many frames of walking.
		for tick in range(6):
			streamer._process(0.016)
			if streamer.chunks.has(streamer.world_to_tile(player.position)):
				break
		if not _ground_under(streamer, player.position):
			holes += 1
			if holes <= 3:
				print("[section] no ground under the player at x=%.0f" % x)
		steps += 1
		x += 40.0
	print("[section] walk: %d loads, %d unloads, %d chunks resident, %d steps" % [
		streamer.loads_total, streamer.unloads_total, streamer.chunks.size(), steps])
	_ok(holes == 0, "the ground is under the player at all %d steps across the district (%d holes)" % [steps, holes])
	_ok(streamer.unloads_total > 0, "sections behind the player are freed as it walks out (%d unloads)" % streamer.unloads_total)

	# Where the player ends up, the tile under it and every tile within the load
	# radius that the district covers must be loaded, and each must have ground.
	var here: Vector2i = streamer.world_to_tile(player.position)
	_ok(streamer.chunks.has(here), "the tile under the player is loaded")
	_ok(_ground_under(streamer, player.position), "the ground is under the player after the walk")
	var missing := 0
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var coords := Vector2i(here.x + dx, here.y + dz)
			if not registry.has_section(coords):
				continue
			if not streamer.chunks.has(coords):
				missing += 1
				print("[section] neighbour %s of %s is not loaded" % [str(coords), str(here)])
	_ok(missing == 0, "every covered neighbour inside the load radius is loaded (%d missing)" % missing)

	# And the duplication check, on the streamed tree rather than the builder.
	var wide := 0
	for coords in streamer.chunks.keys():
		var chunk = streamer.chunks[coords]
		if String(chunk.district_id) == "":
			continue
		var box: AABB = _geometry_aabb(chunk)
		if box.size.x > TILE + MARGIN_M * 2.0 or box.size.z > TILE + MARGIN_M * 2.0:
			wide += 1
			print("[section] chunk %s draws %.0f x %.0f m" % [str(coords), box.size.x, box.size.z])
	_ok(wide == 0, "no streamed section draws more than its own tile (%d did)" % wide)
	# Hold the meshes until the nodes that draw them are gone, then release. The
	# dummy renderer prints "Parameter m is null" for every instance that
	# outlives its mesh, which is noise a reader has to wade through to find a
	# real failure.
	var keep: Array = []
	for coords in streamer.chunks.keys():
		for node in streamer.chunks[coords].get_children():
			if node is MeshInstance3D and node.mesh != null:
				keep.append(node.mesh)
	streamer.free()
	player.free()
	keep.clear()


## True when the chunk under this position has a ground surface whose world box
## contains the position. This is the "walk the geometry" check: a node can exist
## while the ground it should be drawing is not there.
func _ground_under(streamer, position: Vector3) -> bool:
	var coords: Vector2i = streamer.world_to_tile(position)
	if not streamer.chunks.has(coords):
		return false
	var chunk = streamer.chunks[coords]
	# A district section draws "District/Ground"; a procedural chunk draws "Ground".
	# Past the district's edge the walk is over generated tiles, and the check is
	# that ground is under the player there too, not that it came from a district.
	var ground: Node = chunk.get_node_or_null("District/Ground")
	if ground == null:
		ground = chunk.get_node_or_null("Ground")
	if ground == null:
		ground = chunk.get_node_or_null("Terrain")
	if ground == null:
		return false
	var box: AABB = _node_aabb(ground as Node3D)
	return box.position.x <= position.x and position.x <= box.position.x + box.size.x \
		and box.position.z <= position.z and position.z <= box.position.z + box.size.z


func _geometry_aabb(node: Node) -> AABB:
	var box := AABB()
	var first := true
	for child in node.get_children():
		if child is MeshInstance3D and child.mesh != null:
			var child_box: AABB = _node_aabb(child)
			box = child_box if first else box.merge(child_box)
			first = false
		elif child.get_child_count() > 0:
			var nested: AABB = _geometry_aabb(child)
			if nested.size != Vector3.ZERO:
				box = nested if first else box.merge(nested)
				first = false
	return box


func _node_aabb(node: Node3D) -> AABB:
	var mesh_instance := node as MeshInstance3D
	if mesh_instance == null or mesh_instance.mesh == null:
		return AABB()
	var local: AABB = mesh_instance.mesh.get_aabb()
	# A builder checked on its own is not in the tree, so its global transform is
	# identity and would hide the ground's offset. Use the local transform there
	# and the global one once the chunk is live.
	var xform: Transform3D = node.global_transform if node.is_inside_tree() else node.transform
	return AABB(xform * local.position, local.size)


func _write_json(path: String, data: Dictionary) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(data, "  "))
	file.close()
