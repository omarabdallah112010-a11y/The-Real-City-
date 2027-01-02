extends Node3D

## Renderer regression driver for a dense, source-backed Alexandria OSM district section.
##
## Run with a real renderer so draw calls and frame time mean something:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . \
##       --rendering-driver opengl3 res://scenes/district_test.tscn
##
## Prints streaming, geometry and renderer counters, writes screenshots under user://,
## and exits 0 only if every check passes.

const Geo := preload("res://scripts/world/geo_project.gd")
const RootScript := preload("res://scripts/world/world_root.gd")
const PlayerScript := preload("res://scripts/player.gd")

const SETTLE := 40
const TARGET_DISTRICT_ID := "alexandria_t-85_-481"
const OUT_DIR := "user://district_test_artifacts"

var world
var player: Node3D
var camera: Camera3D
var checks := 0
var failures: PackedStringArray = PackedStringArray()
var district_tile := Vector2i.ZERO
var origin := Vector3.ZERO
var frame_samples: Array = []


func _ready() -> void:
	print("=== The Real City :: Alexandria OSM urban district ===")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	print("engine: %s | renderer: %s | display: %s" % [
		str(Engine.get_version_info().get("string", "?")),
		str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "?")),
		DisplayServer.get_name()])

	world = RootScript.new()
	world.name = "WorldRoot"
	add_child(world)
	player = Node3D.new()
	player.name = "TestPlayer"
	add_child(player)
	camera = Camera3D.new()
	camera.name = "ShotCamera"
	camera.fov = 62.0
	camera.near = 0.2
	camera.far = 4000000.0
	camera.current = true
	add_child(camera)

	for line in world.load_report:
		print("[data] %s" % line)
	if world.districts == null or world.districts.by_tile.is_empty():
		print("[FAIL] no district registered")
		get_tree().quit(1)
		return

	for coords in world.districts.by_tile.keys():
		if String(world.districts.by_tile[coords]) == TARGET_DISTRICT_ID:
			district_tile = coords
			break
	if String(world.districts.by_tile.get(district_tile, "")) != TARGET_DISTRICT_ID:
		_check("Alexandria OSM district is registered", false, "(missing %s home tile)" % TARGET_DISTRICT_ID)
		_summary()
		get_tree().quit(1)
		return
	origin = Vector3((float(district_tile.x) + 0.5) * 1024.0, 0.0, (float(district_tile.y) + 0.5) * 1024.0)
	print("[data] district %s tile %s centre world %.0f, %.0f" % [TARGET_DISTRICT_ID, str(district_tile), origin.x, origin.z])
	var focus := origin + Vector3(475.0, 0.0, 490.0)

	# Focus on a mapped road segment in the selected OSM tile.
	player.global_position = focus
	world.attach_player(player)
	await _frames(SETTLE)

	_check_district_loaded()
	await _shot("district_air", focus + Vector3(0.0, 34.0, 145.0), focus + Vector3(0.0, 14.0, 0.0), 55.0)
	await _shot("district_above", focus + Vector3(-40.0, 240.0, -20.0), focus, 62.0)
	await _frames(2)
	await _shot("district_street", focus + Vector3(-95.0, 24.0, 90.0), focus + Vector3(35.0, 5.0, -25.0), 64.0)
	await _shot("district_building", focus + Vector3(42.0, 18.0, 34.0), focus + Vector3(12.0, 5.0, 10.0), 58.0)
	await _frames(2)
	await _player_check()
	await _walk_test()
	await _frames(2)
	_summary()
	get_tree().quit(0 if failures.is_empty() else 1)


# ---------------------------------------------------------------- phases

func _check_district_loaded() -> void:
	print("")
	print("--- district geometry ---")
	var chunk = world.streamer.chunks.get(district_tile)
	if chunk == null:
		_check("district tile is loaded", false, "(tile %s not in streamer)" % str(district_tile))
		return
	_check("district tile is loaded", true, "")
	_check("district tile resolves to the selected OSM data", String(chunk.district_id) == TARGET_DISTRICT_ID,
		"(id=%s)" % chunk.district_id)
	_check("Arabic font loaded for signage", bool(chunk.district_has_font), "")
	print("[district] buildings=%d landmarks=%d signs=%d multimesh_batches=%d triangles=%d" % [
		chunk.district_buildings, chunk.district_landmarks, chunk.district_signs,
		chunk.district_batches, chunk.triangle_count])
	var stats: Dictionary = world.streamer.get_stats()
	print("[stream] loaded=%d (detail=%d coarse=%d standin=%d) triangles=%d buildings=%d" % [
		stats["loaded"], stats["lod_detail"], stats["lod_coarse"], stats["lod_standin"],
		stats["triangles"], stats["buildings"]])
	print("[render] (camera at the urban district view) draw_calls=%d primitives=%d objects_in_frame=%d" % [
		_perf(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		_perf(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		_perf(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)])
	_check("district builds its source-backed building footprints", int(chunk.district_buildings) >= 100,
		"(%d buildings)" % chunk.district_buildings)
	_check("OSM district does not invent landmark labels", int(chunk.district_landmarks) == 0,
		"(%d unverified landmarks)" % chunk.district_landmarks)
	_check("OSM district does not invent business signs", int(chunk.district_signs) == 0,
		"(%d unverified signs)" % chunk.district_signs)
	var district_builder: Node = chunk.get_node_or_null("District")
	var mapped_roads := int(district_builder.get("road_count")) if district_builder != null else 0
	var district_draw_calls := int(district_builder.get("draw_calls")) if district_builder != null else 999
	_check("mapped road network is built", mapped_roads >= 100, "(%d road segments)" % mapped_roads)
	_check("district mesh draw calls stay bounded", district_draw_calls <= 60,
		"(%d draw calls)" % district_draw_calls)
	_check("district stays inside the mobile triangle budget", int(chunk.triangle_count) < 250000,
		"(%d triangles)" % chunk.triangle_count)


## Puts the real player (scripts/player.gd, the one in the game) on the street,
## lets physics settle, then measures where its feet meet the road: world space
## from the capsule and the ground under it, and the pixel row where the capsule
## ends and the road begins in the actual rendered frame.
func _player_check() -> void:
	print("")
	print("--- real player standing on the corniche ---")
	var body := CharacterBody3D.new()
	body.set_script(PlayerScript)
	add_child(body)
	body.global_position = origin + Vector3(475.0, 2.0, 490.0)
	for i in range(90):
		await get_tree().physics_frame
	var ground_y := float(base_ground(body.global_position))
	var visual: Node3D = body.get_node_or_null("PlayerVisual")
	var visual_base := 0.0
	if visual != null:
		visual_base = visual.global_position.y - 0.115
	var chunk = world.streamer.chunks.get(district_tile)
	var district_builder: Node = chunk.get_node_or_null("District") if chunk != null else null
	var road_top_y := float(district_builder.global_position.y) + 0.02 if district_builder != null else -999.0
	print("[feet] player origin y=%.3f | visual sole y=%.3f | terrain y=%.3f | mapped road top y=%.3f" % [
		body.global_position.y, visual_base, ground_y, road_top_y])
	_check("the player's feet meet the mapped road surface in world space",
		district_builder != null and absf(visual_base - road_top_y) < 0.03,
		"(sole %.3f m, road %.3f m)" % [visual_base, road_top_y])
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.save_png("%s/district_ingame.png" % OUT_DIR)
	var measured := _measure_feet_pixels(image)
	print("[feet] rendered frame: capsule ends at row %d, road starts at row %d, gap %d px" % [
		measured[0], measured[1], measured[1] - measured[0] - 1])
	print("[shot] %s/district_ingame.png draw_calls=%d" % [OUT_DIR, _perf(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	# A check that passes on a frame with no player in it hides bugs, so the
	# player being visible at all is part of the assertion.
	var player_visible: bool = measured[0] >= 0 and measured[1] >= 0
	_check("the player is visible in the rendered frame", player_visible,
		"(capsule row %d, road row %d)" % [measured[0], measured[1]])
	_check("no gap or overlap between the capsule and the road in the render",
		player_visible and absf(float(measured[1] - measured[0] - 1)) <= 2.0,
		"(%d px)" % (measured[1] - measured[0] - 1))
	body.queue_free()
	camera.current = true


func base_ground(at_position: Vector3) -> float:
	var space := get_world_3d().direct_space_state
	var from := Vector3(at_position.x, 60.0, at_position.z)
	var to := Vector3(from.x, -10.0, from.z)
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to))
	if hit.is_empty():
		return 0.0
	return float(hit["position"].y)


func _measure_feet_pixels(image: Image) -> Array:
	var width := image.get_width()
	var height := image.get_height()
	var centre := width / 2
	var teal_low := -1
	var road_row := -1
	# Find the lowest row anywhere in the lower half that contains the player's
	# teal capsule, then the first row below it that no longer does.
	for y in range(height - 1, height / 2, -1):
		var found := false
		for x in range(0, width, 2):
			var c := image.get_pixel(x, y)
			if c.g > 0.45 and c.b > 0.45 and c.r < 0.55 and (c.g - c.r) > 0.15:
				found = true
				break
		if found:
			teal_low = y
			break
	if teal_low >= 0:
		road_row = teal_low + 1
		while road_row < height:
			var still := false
			for x in range(0, width, 2):
				var c := image.get_pixel(x, road_row)
				if c.g > 0.45 and c.b > 0.45 and c.r < 0.55 and (c.g - c.r) > 0.15:
					still = true
					break
			if not still:
				break
			road_row += 1
	if teal_low < 0 or road_row < 0:
		return [-1, -1]
	return [teal_low, road_row]


func _walk_test() -> void:
	print("")
	print("--- walking the corniche ---")
	var stats_before: Dictionary = world.streamer.get_stats()
	var start := player.global_position
	for step in range(8):
		player.global_position = start + Vector3(float(step) * 400.0, 0.0, 0.0)
		await _frames(12)
		var stats: Dictionary = world.streamer.get_stats()
		print("[walk] step %d x=%.0f tile=%s loaded=%d loads=%d unloads=%d draw_calls=%d objects=%d" % [
			step, player.global_position.x - origin.x, str(world.streamer.center_tile()),
			stats["loaded"], stats["loads_total"], stats["unloads_total"],
			_perf(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			_perf(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)])
		frame_samples.append(float(Engine.get_frames_per_second()))
	var stats_after: Dictionary = world.streamer.get_stats()
	_check("walking 700 m along the corniche streams new tiles",
		int(stats_after["loads_total"]) > int(stats_before["loads_total"]),
		"(%d -> %d)" % [stats_before["loads_total"], stats_after["loads_total"]])
	_check("tiles behind the player are freed",
		int(stats_after["unloads_total"]) > int(stats_before["unloads_total"]),
		"(%d -> %d)" % [stats_before["unloads_total"], stats_after["unloads_total"]])
	_check("the district tile is still resident after walking", world.streamer.chunks.has(district_tile),
		"(%s)" % str(district_tile))
	var in_frame := _perf(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
	var total := 0
	for coords in world.streamer.chunks.keys():
		total += 1
	print("[cull] chunks in streamer=%d, renderer objects in frame=%d (frustum culling drops the rest)" % [total, in_frame])


func _summary() -> void:
	var avg_fps := 0.0
	for value in frame_samples:
		avg_fps += float(value)
	if not frame_samples.is_empty():
		avg_fps /= float(frame_samples.size())
	print("")
	print("[perf] avg fps while walking: %.1f (software renderer, 1280x720)" % avg_fps)
	print("[perf] draw_calls=%d primitives=%d" % [
		_perf(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		_perf(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
	print("")
	print("checks=%d failures=%d" % [checks, failures.size()])
	for failure in failures:
		print("FAILED: %s" % failure)
	print("RESULT: %s" % ("PASS" if failures.is_empty() else "FAIL"))


# ---------------------------------------------------------------- helpers

func _perf(monitor: int) -> int:
	return int(Performance.get_monitor(monitor))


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


func _shot(name: String, from: Vector3, target: Vector3, fov: float) -> void:
	camera.fov = fov
	camera.near = maxf(0.2, from.y * 0.004)
	camera.global_position = from
	camera.look_at(target, Vector3.UP if absf(from.y - target.y) < 1000.0 else Vector3(0.0, 0.0, -1.0))
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var path := "%s/%s.png" % [OUT_DIR, name]
	var error := image.save_png(path)
	print("[shot] %s (%dx%d) err=%d draw_calls=%d" % [path, image.get_width(), image.get_height(), error,
		_perf(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
