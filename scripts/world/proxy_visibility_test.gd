extends Node3D

## A procedural building box must never be drawn inside PROXY_NEAR_RADIUS_M, and
## must still be drawn beyond it.
##
##   godot --headless --path . res://scenes/proxy_visibility_test.tscn
##
## With a renderer it also writes the two frames the fix is judged on:
##
##   SHOT=1 xvfb-run -a -s "-screen 0 1280x720x24" godot --path . \
##       --rendering-driver opengl3 res://scenes/proxy_visibility_test.tscn
##
## The player stands 500 m from the centre of the tile he is standing in and
## about 116 m from the nearest box inside it. That is the case the tile-centre
## distance test got wrong: the centre was 500 m away, so the near-radius rule
## said "far" and drew a placeholder box in front of the camera.

const BoundaryScript := preload("res://scripts/world/egypt_boundary.gd")
const RegionScript := preload("res://scripts/world/region_data.gd")
const RegistryScript := preload("res://scripts/district/district_registry.gd")
const StreamerScript := preload("res://scripts/world/world_streamer.gd")
const WorldChunkScript := preload("res://scripts/world/world_chunk.gd")

## Tile (23,-445), Delta farmland, in its north-east quadrant.
const PLAYER := Vector3(24564.0, 0.0, -455168.0)
const SETTLE_FRAMES := 40
const OUT_DIR := "/downloads"
const EXPECTED_CHECKS := 3

var streamer
var player: Node3D
var checks := 0
var failures: PackedStringArray = PackedStringArray()
var _finished := false


func _ready() -> void:
	print("=== The Real City :: procedural proxy visibility ===")
	print("engine: %s | headless: %s" % [
		str(Engine.get_version_info().get("string", "?")),
		str(DisplayServer.get_name() == "headless")])
	print("checks expected: %d" % EXPECTED_CHECKS)

	var boundary = BoundaryScript.new()
	print("[data] boundary loaded: %s" % str(boundary.load_from()))
	var regions = RegionScript.new()
	print("[data] regions loaded: %s" % str(regions.load_all()))
	# No district registry: this is empty land, the case Omar reported - a place
	# where no district has buildings, so every tile in the bubble is procedural
	# and the boxes on screen are the placeholders. It is also the cheap path: the
	# country's 13,097 district entries are not read to place one player.
	var registry = null
	print("[data] districts: none (procedural tiles only, the empty-land case)")

	streamer = StreamerScript.new()
	streamer.name = "WorldStreamer"
	add_child(streamer)
	player = Node3D.new()
	player.name = "TestPlayer"
	add_child(player)
	player.global_position = PLAYER
	streamer.setup(player, boundary, regions, registry)

	for i in range(SETTLE_FRAMES):
		await get_tree().process_frame

	if streamer == null:
		_abort("the streamer did not build")
		return

	var stats: Dictionary = streamer.get_stats()
	print("[stream] tile=%s loaded=%d detail=%d coarse=%d standin=%d" % [
		str(streamer.center_tile()), stats["loaded"], stats["lod_detail"],
		stats["lod_coarse"], stats["lod_standin"]])

	# Every chunk that holds boxes, with the two distances that matter: to the tile
	# centre (what the rule used to use) and to the nearest box (what it uses now).
	var with_proxies := 0
	var drawn := 0
	var closest_drawn := INF
	var closest_drawn_tile := Vector2i.ZERO
	var closest_hidden := INF
	var old_rule_would_draw := 0
	var district_chunks_drawing := 0
	print("[chunks] tile            centre_m   nearest_box_m  boxes  drawn  district")
	var coords_list: Array = streamer.loaded_coords()
	for coords in coords_list:
		var chunk = streamer.chunks[coords]
		var centre_distance: float = player.global_position.distance_to(chunk.position)
		var nearest: float = chunk.nearest_proxy_distance(player.global_position)
		var is_district := String(chunk.district_id) != ""
		var visible: bool = chunk.proxy_visible()
		if int(chunk.building_count) > 0 and not is_district:
			with_proxies += 1
			if centre_distance <= WorldChunkScript.PROXY_NEAR_RADIUS_M:
				old_rule_would_draw += 1
			if visible:
				drawn += 1
				if nearest < closest_drawn:
					closest_drawn = nearest
					closest_drawn_tile = coords
			else:
				closest_hidden = minf(closest_hidden, nearest)
		if is_district and visible:
			district_chunks_drawing += 1
		print("  (%4d,%4d)  %8.0f  %12.0f  %5d  %5s  %s" % [
			coords.x, coords.y, centre_distance, nearest, chunk.building_count,
			str(visible), "yes" if is_district else "-"])

	print("[proxy] %d chunks with procedural boxes, %d drawn, %d hidden" % [
		with_proxies, drawn, with_proxies - drawn])
	print("[proxy] nearest drawn box %s | nearest hidden box %s" % [
		"none" if drawn == 0 else "%.0f m at tile %s" % [closest_drawn, str(closest_drawn_tile)],
		"none" if closest_hidden == INF else "%.0f m" % closest_hidden])
	print("[proxy] near radius %.0f m; %d of the %d chunks with boxes were inside it by tile centre" % [
		WorldChunkScript.PROXY_NEAR_RADIUS_M, old_rule_would_draw, with_proxies])

	# A test that finds nothing has not tested anything: this is the control the
	# plan asks for, and it is the first check on purpose.
	_check("the test found chunks that actually hold procedural boxes",
		with_proxies >= 2, "(%d chunks, %d boxes in the nearest)" % [
			with_proxies, _nearest_box_count()])
	_check("no procedural box is drawn inside the near radius",
		drawn == 0 or closest_drawn > WorldChunkScript.PROXY_NEAR_RADIUS_M,
		"(nearest drawn %s, radius %.0f m)" % [
			"none" if drawn == 0 else "%.0f m" % closest_drawn, WorldChunkScript.PROXY_NEAR_RADIUS_M])
	_check("procedural boxes are still drawn beyond the near radius",
		drawn >= 1, "(%d chunks drawn, nearest %.0f m)" % [
			drawn, 0.0 if drawn == 0 else closest_drawn])

	if OS.get_environment("SHOT") != "":
		await _shots()

	print("")
	print("=== summary ===")
	print("checks=%d of %d expected failures=%d" % [checks, EXPECTED_CHECKS, failures.size()])
	_finished = true
	if checks != EXPECTED_CHECKS:
		print("[ABORT] the run made %d of %d checks" % [checks, EXPECTED_CHECKS])
		print("RESULT: FAIL")
		get_tree().quit(1)
		return
	if failures.is_empty():
		print("RESULT: PASS")
		get_tree().quit(0)
	else:
		for failure in failures:
			print("FAILED: %s" % failure)
		print("RESULT: FAIL")
		get_tree().quit(1)


func _shots() -> void:
	# The test builds a bare streamer, not WorldRoot, so there is no sun and no
	# sky: the first attempt at these frames came out as black geometry on the
	# clear colour, which proves nothing about a white placeholder box. Same light
	# and ambient as WorldRoot so the frames match what the player sees.
	_build_lighting()
	var camera := Camera3D.new()
	camera.name = "ShotCamera"
	camera.fov = 65.0
	camera.near = 0.5
	camera.far = 400000.0
	camera.current = true
	add_child(camera)
	# Close: eye height, looking west across the tile the player is standing in.
	await _shot(camera, "proxy_close", PLAYER + Vector3(0.0, 8.0, 0.0),
		PLAYER + Vector3(-400.0, 8.0, 0.0))
	# Far: 150 m up, looking east at the next tile's boxes.
	await _shot(camera, "proxy_far", PLAYER + Vector3(0.0, 150.0, 0.0),
		PLAYER + Vector3(900.0, 0.0, 0.0))


func _shot(camera: Camera3D, name: String, from: Vector3, target: Vector3) -> void:
	camera.global_position = from
	camera.look_at(target, Vector3.UP)
	for i in range(4):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var path := "%s/%s.png" % [OUT_DIR, name]
	var error := image.save_png(path)
	print("[shot] %s (%dx%d) err=%d" % [path, image.get_width(), image.get_height(), error])


func _nearest_box_count() -> int:
	var best := 0
	var best_distance := INF
	for coords in streamer.chunks.keys():
		var chunk = streamer.chunks[coords]
		var nearest: float = chunk.nearest_proxy_distance(player.global_position)
		if nearest < best_distance:
			best_distance = nearest
			best = int(chunk.building_count)
	return best


func _abort(reason: String) -> void:
	_finished = true
	print("")
	print("[ABORT] %s" % reason)
	print("RESULT: FAIL")
	get_tree().quit(1)


func _check(label: String, condition: bool, detail: String = "") -> void:
	checks += 1
	if condition:
		print("[PASS] %s %s" % [label, detail])
	else:
		print("[FAIL] %s %s" % [label, detail])
		failures.append(label)

## Sun and sky for the frames only; the checks do not depend on either.
func _build_lighting() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#2f6cae")
	sky_material.sky_horizon_color = Color("#f0cfa4")
	sky_material.sky_curve = 0.12
	sky_material.ground_bottom_color = Color("#6b5f4c")
	sky_material.ground_horizon_color = Color("#e2c39a")
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#a9a49a")
	environment.ambient_light_sky_contribution = 0.25
	environment.ambient_light_energy = 0.555
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 1.05
	environment.tonemap_white = 6.0
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.18
	environment.adjustment_saturation = 1.06
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-14.0, -58.0, 0.0)
	sun.light_color = Color("#ffd2a1")
	sun.light_energy = 2.3
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 160.0
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.6
	sun.shadow_blur = 1.4
	sun.shadow_opacity = 0.9
	add_child(sun)
