extends Node3D

## Headless driver for the world streaming system.
##
## Run:
##   godot --headless --path . res://scenes/world_test.tscn
##
## It builds the world in code, drives a fake player through five positions and
## prints what the streamer actually did. Exit code 0 = every check passed,
## 1 = at least one check failed.

const Geo := preload("res://scripts/world/geo_project.gd")
const RootScript := preload("res://scripts/world/world_root.gd")

const SPAWN_LON := 31.2357
const SPAWN_LAT := 30.0444
const SETTLE_FRAMES := 40
const MOVE_FRAMES := 20

var world
var player: Node3D
var checks := 0
var failures: PackedStringArray = PackedStringArray()


func _ready() -> void:
	print("=== The Real City :: world streaming test ===")
	print("engine: %s" % str(Engine.get_version_info().get("string", "?")))
	print("renderer: %s | headless: %s" % [
		str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "?")),
		str(DisplayServer.get_name() == "headless"),
	])

	world = RootScript.new()
	world.name = "WorldRoot"
	add_child(world)
	player = Node3D.new()
	player.name = "TestPlayer"
	add_child(player)
	player.global_position = world.spawn_point
	world.attach_player(player)
	await get_tree().process_frame

	for line in world.load_report:
		print("[data] %s" % line)
	print("[data] spawn lon/lat %.4f/%.4f -> world %.0f, %.0f" % [
		SPAWN_LON, SPAWN_LAT, world.spawn_point.x, world.spawn_point.z])
	print("[data] border wall triangles: %d" % world.boundary_triangles)
	print("[data] far-land plate: %d cells / %d triangles (%.0f m cells)" % [
		world.far_land_cells, world.far_land_triangles, world.FAR_LAND_CELL])

	_check_boundary()
	_check_regions()
	await _check_spawn()
	await _check_hysteresis()
	await _check_teleport()
	await _check_sea()
	await _check_coast()

	print("")
	print("=== summary ===")
	print("checks=%d failures=%d" % [checks, failures.size()])
	if failures.is_empty():
		print("RESULT: PASS")
		get_tree().quit(0)
	else:
		for failure in failures:
			print("FAILED: %s" % failure)
		print("RESULT: FAIL")
		get_tree().quit(1)


# --- phases -----------------------------------------------------------------

func _check_boundary() -> void:
	print("")
	print("--- boundary shape ---")
	var cases := [
		["Cairo (Tahrir)", 31.2357, 30.0444, true],
		["Alexandria", 29.9187, 31.2001, true],
		["Luxor", 32.6396, 25.6872, true],
		["Aswan", 32.8998, 24.0889, true],
		["Sharm El-Sheikh (Sinai)", 34.3300, 27.9158, true],
		["Saint Catherine (Sinai)", 33.9500, 28.5500, true],
		["Farafra (Western Desert)", 27.9700, 27.0600, true],
		["Mediterranean water", 31.0000, 32.5000, false],
		["Libya", 23.5000, 27.0000, false],
		["Sudan", 30.0000, 21.0000, false],
		["Red Sea water", 35.5000, 26.0000, false],
		["Israel (Negev)", 34.8000, 30.9000, false],
		["Saudi Arabia", 36.5000, 28.0000, false],
	]
	var mismatches := 0
	for case in cases:
		var got: bool = world.boundary.contains_lonlat(float(case[1]), float(case[2]))
		var expected: bool = case[3]
		if got != expected:
			mismatches += 1
			print("[point] %-28s expected=%s got=%s  MISMATCH" % [case[0], str(expected), str(got)])
		else:
			print("[point] %-28s expected=%s got=%s" % [case[0], str(expected), str(got)])
	_check("every land/sea sample matches the expected side", mismatches == 0,
		"(%d mismatches)" % mismatches)

	# The fast native test and the readable GDScript one must agree everywhere.
	var lonlat := Geo.world_to_lonlat(world.spawn_point)
	var disagreements := 0
	var samples := 0
	for i in range(400):
		var lon := lerpf(24.0, 37.5, float(i % 20) / 19.0)
		var lat := lerpf(21.5, 32.0, float(i / 20) / 19.0)
		var p := Geo.lonlat_to_world(lon, lat)
		samples += 1
		if world.boundary.contains_point(p) != world.boundary.contains_point_manual(p):
			disagreements += 1
	_check("Geometry2D and manual point-in-polygon agree", disagreements == 0,
		"(%d/%d disagreements)" % [disagreements, samples])
	print("[data] spawn lon/lat back-conversion: %.4f/%.4f" % [lonlat.x, lonlat.y])
	var size: Vector2 = world.boundary.size_km()
	_check("boundary is country sized, not a rectangle",
		size.x > 1000.0 and size.y > 1000.0 and absf(size.x - size.y) > 50.0,
		"(%.0f km x %.0f km)" % [size.x, size.y])


func _check_regions() -> void:
	print("")
	print("--- regions ---")
	for entry in [["Cairo", 31.2357, 30.0444], ["Aswan", 32.8998, 24.0889],
			["Sharm El-Sheikh", 34.33, 27.9158], ["Farafra", 27.97, 27.06]]:
		var region: Dictionary = world.regions.region_for_lonlat(float(entry[1]), float(entry[2]))
		print("[region] %-16s -> %-14s biome=%s" % [
			entry[0], str(region.get("id", "?")), str(region.get("biome", "?"))])
	var cairo_region: Dictionary = world.regions.region_for_lonlat(31.2357, 30.0444)
	_check("Cairo maps to the greater_cairo region", str(cairo_region.get("id", "")) == "greater_cairo",
		"(got %s)" % str(cairo_region.get("id", "?")))


func _check_spawn() -> void:
	print("")
	print("--- phase 1: spawn at Cairo, %d frames ---" % SETTLE_FRAMES)
	world.set_player_lonlat(SPAWN_LON, SPAWN_LAT)
	var started := Time.get_ticks_usec()
	await _frames(SETTLE_FRAMES)
	var elapsed_usec := Time.get_ticks_usec() - started
	var stats: Dictionary = world.streamer.get_stats()
	print("[stream] tile=%s loaded=%d (detail=%d coarse=%d standin=%d)" % [
		str(world.streamer.center_tile()), stats["loaded"], stats["lod_detail"],
		stats["lod_coarse"], stats["lod_standin"]])
	print("[stream] triangles=%d buildings=%d building_lod_near=%d building_lod_far=%d" % [
		stats["triangles"], stats["buildings"], stats["building_lod_near"], stats["building_lod_far"]])
	print("[stream] loads=%d unloads=%d peak=%d off_land_tiles_skipped=%d" % [
		stats["loads_total"], stats["unloads_total"], stats["peak_loaded"], stats["off_land_tiles_seen"]])
	print("[perf] %d frames in %.1f ms (%.2f ms/frame incl. chunk builds); avg chunk build %.2f ms, worst frame %.2f ms" % [
		SETTLE_FRAMES, float(elapsed_usec) / 1000.0,
		float(elapsed_usec) / 1000.0 / float(SETTLE_FRAMES),
		stats["avg_build_ms"], stats["max_tick_ms"]])
	_dump_chunks()

	var expected := 25
	_check("spawn loads a full 5x5 tile bubble", int(stats["loaded"]) == expected,
		"(loaded %d, expected %d)" % [stats["loaded"], expected])
	_check("at least one full-detail tile at the player", int(stats["lod_detail"]) >= 1,
		"(detail %d)" % stats["lod_detail"])
	# Cairo is districts all the way out to the edge of the bubble now that the
	# areas cover 724 more tiles, so there is no procedural far tile left to fall
	# back to here. That is the world, not the streaming: the stand-in tier is
	# checked where procedural terrain still is, in the desert at Farafra.
	_check("a dense-city spawn is district chunks to the edge of the bubble",
		int(stats["lod_detail"]) == int(stats["loaded"]) and int(stats["lod_standin"]) == 0,
		"(detail %d, coarse %d, standin %d of %d loaded)"
		% [stats["lod_detail"], stats["lod_coarse"], stats["lod_standin"], stats["loaded"]])
	_check("buildings are drawn through MultiMesh", int(stats["buildings"]) > 0,
		"(%d instances across %d chunks)" % [stats["buildings"], stats["loaded"]])


func _check_hysteresis() -> void:
	print("")
	print("--- phase 2: hysteresis (small move, then one tile) ---")
	var before: Dictionary = world.streamer.get_stats()
	var start: Vector3 = world.streamer.player.global_position
	world.streamer.player.global_position = start + Vector3(300.0, 0.0, 0.0)
	await _frames(MOVE_FRAMES)
	var after_small: Dictionary = world.streamer.get_stats()
	print("[stream] after +300 m in X: tile=%s loaded=%d loads=%d unloads=%d" % [
		str(world.streamer.center_tile()), after_small["loaded"],
		after_small["loads_total"], after_small["unloads_total"]])
	# chunk_loads_total, not loads_total: the latter also counts a district section
	# finishing its stepped build, so it was still climbing from the spawn and read
	# as three new chunks for a move that loaded none.
	_check("a 300 m move inside a tile loads nothing new",
		int(after_small["chunk_loads_total"]) == int(before["chunk_loads_total"]),
		"(%d -> %d chunks)" % [before["chunk_loads_total"], after_small["chunk_loads_total"]])

	world.streamer.player.global_position = start + Vector3(1024.0, 0.0, 0.0)
	await _frames(MOVE_FRAMES)
	var after_tile: Dictionary = world.streamer.get_stats()
	print("[stream] after +1024 m in X: tile=%s loaded=%d loads=%d unloads=%d" % [
		str(world.streamer.center_tile()), after_tile["loaded"],
		after_tile["loads_total"], after_tile["unloads_total"]])
	_check("crossing one tile loads the new edge column",
		int(after_tile["loads_total"]) > int(after_small["loads_total"]),
		"(%d -> %d)" % [after_small["loads_total"], after_tile["loads_total"]])
	_check("crossing one tile frees nothing (hysteresis holds the far column)",
		int(after_tile["unloads_total"]) == int(after_small["unloads_total"]),
		"(unloads %d -> %d)" % [after_small["unloads_total"], after_tile["unloads_total"]])


func _check_teleport() -> void:
	print("")
	print("--- phase 3: teleport 340 km to the Western Desert ---")
	var previous: Array = world.streamer.loaded_coords()
	var before: Dictionary = world.streamer.get_stats()
	var position: Vector3 = world.set_player_lonlat(27.97, 27.06)
	print("[stream] player now at world %.0f, %.0f (Farafra)" % [position.x, position.z])
	await _frames(SETTLE_FRAMES)
	var stats: Dictionary = world.streamer.get_stats()
	print("[stream] tile=%s loaded=%d loads=%d unloads=%d freed_this_phase=%d" % [
		str(world.streamer.center_tile()), stats["loaded"], stats["loads_total"],
		stats["unloads_total"], int(stats["unloads_total"]) - int(before["unloads_total"])])
	_dump_chunks()

	var still_loaded := 0
	for coords in previous:
		if world.streamer.chunks.has(coords):
			still_loaded += 1
	_check("every tile from the old position was freed", still_loaded == 0,
		"(%d of %d still loaded)" % [still_loaded, previous.size()])
	_check("the new position has its own bubble", int(stats["loaded"]) == 25,
		"(loaded %d)" % stats["loaded"])
	# The desert is where the procedural tiers still are, so the stand-in fallback
	# and the triangle ordering are checked here rather than in the city.
	_check("far desert tiles fall back to stand-ins", int(stats["lod_standin"]) >= 1,
		"(detail %d, coarse %d, standin %d)"
		% [stats["lod_detail"], stats["lod_coarse"], stats["lod_standin"]])
	_check("detail tiles cost more triangles than stand-in tiles",
		_detail_triangles() > 0 and _standin_triangles() > 0
			and _detail_triangles() > _standin_triangles(),
		"(detail %d vs standin %d per tile)" % [_detail_triangles(), _standin_triangles()])


func _check_sea() -> void:
	print("")
	print("--- phase 4: teleport into the Mediterranean ---")
	world.set_player_lonlat(31.0, 32.5)
	await _frames(SETTLE_FRAMES)
	var stats: Dictionary = world.streamer.get_stats()
	print("[stream] tile=%s loaded=%d off_land_tiles_skipped_total=%d" % [
		str(world.streamer.center_tile()), stats["loaded"], stats["off_land_tiles_seen"]])
	_check("open water loads no tiles at all", int(stats["loaded"]) == 0,
		"(loaded %d)" % stats["loaded"])


func _check_coast() -> void:
	print("")
	print("--- phase 5: coastal position, Alexandria ---")
	var before: Dictionary = world.streamer.get_stats()
	world.set_player_lonlat(29.9187, 31.2001)
	await _frames(SETTLE_FRAMES)
	var stats: Dictionary = world.streamer.get_stats()
	print("[stream] tile=%s loaded=%d off_land_skipped_this_phase=%d" % [
		str(world.streamer.center_tile()), stats["loaded"],
		int(stats["off_land_tiles_seen"]) - int(before["off_land_tiles_seen"])])
	_dump_chunks()
	_check("the sea is culled from a coastal bubble",
		int(stats["loaded"]) > 0 and int(stats["loaded"]) < 25,
		"(loaded %d of 25 candidate tiles)" % stats["loaded"])

	var final_stats: Dictionary = world.streamer.get_stats()
	print("")
	print("[totals] loads=%d unloads=%d lod_rebuilds=%d peak=%d avg_build_ms=%.2f" % [
		final_stats["loads_total"], final_stats["unloads_total"],
		final_stats["lod_rebuilds_total"], final_stats["peak_loaded"],
		final_stats["avg_build_ms"]])


# --- helpers ----------------------------------------------------------------

func _frames(count: int) -> void:
	for i in range(count):
		await get_tree().process_frame


func _check(label: String, condition: bool, detail: String = "") -> void:
	checks += 1
	if condition:
		print("[PASS] %s %s" % [label, detail])
	else:
		print("[FAIL] %s %s" % [label, detail])
		failures.append(label)


func _detail_triangles() -> int:
	for coords in world.streamer.chunks.keys():
		var chunk = world.streamer.chunks[coords]
		if chunk.lod == 0:
			return chunk.triangle_count
	return -1


func _standin_triangles() -> int:
	for coords in world.streamer.chunks.keys():
		var chunk = world.streamer.chunks[coords]
		if chunk.lod == 2:
			return chunk.triangle_count
	return 10 ** 9


func _dump_chunks() -> void:
	var coords_list: Array = world.streamer.loaded_coords()
	print("[chunks] %d loaded" % coords_list.size())
	for coords in coords_list:
		var chunk = world.streamer.chunks[coords]
		var distance: float = world.streamer.player.global_position.distance_to(chunk.position) / 1000.0
		print("  tile=(%4d,%4d) %.2f km  %-7s tris=%5d buildings=%2d blod=%d region=%s" % [
			coords.x, coords.y, distance, chunk.lod_name(), chunk.triangle_count,
			chunk.building_count, chunk.building_lod, chunk.region_id])
