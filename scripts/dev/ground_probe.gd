extends Node3D

## Dev probe for the dark ground wedge at eye height.
##
##   PROBE_VARIANT=base xvfb-run -a -s "-screen 0 1280x720x24" godot --path . \
##       --rendering-driver opengl3 res://scenes/ground_probe.tscn
##
## Same camera and same streamer as scripts/world/proxy_visibility_test.gd, so a
## frame here is the frame Omar reported. PROBE_VARIANT picks what is changed
## before the shot, so the wedge can be attributed to a node instead of guessed
## at. Every variant prints the same diagnostics, so the numbers travel with the
## picture.

const BoundaryScript := preload("res://scripts/world/egypt_boundary.gd")
const RegionScript := preload("res://scripts/world/region_data.gd")
const StreamerScript := preload("res://scripts/world/world_streamer.gd")

const PLAYER := Vector3(24564.0, 0.0, -455168.0)
const SETTLE_FRAMES := 40
const OUT_DIR := "/downloads"

var streamer
var sun: DirectionalLight3D = null


func _ready() -> void:
	var variant := OS.get_environment("PROBE_VARIANT")
	if variant == "":
		variant = "base"
	print("=== ground wedge probe :: variant=%s ===" % variant)

	var boundary = BoundaryScript.new()
	print("[data] boundary loaded: %s" % str(boundary.load_from()))
	var regions = RegionScript.new()
	print("[data] regions loaded: %s" % str(regions.load_all()))

	streamer = StreamerScript.new()
	streamer.name = "WorldStreamer"
	add_child(streamer)
	var player := Node3D.new()
	player.name = "TestPlayer"
	add_child(player)
	player.global_position = PLAYER
	streamer.setup(player, boundary, regions, null)
	for i in range(SETTLE_FRAMES):
		await get_tree().process_frame

	_build_lighting()
	_dump()
	_apply_variant(variant)
	# The frame Omar reported: eye height on the east-west road, looking west.
	await _shot(variant, "close", PLAYER + Vector3(0.0, 8.0, 0.0),
		PLAYER + Vector3(-400.0, 8.0, 0.0))
	# Second angle: 6 m over the ground 120 m north of the road, looking down its
	# length from the side, which is where a plate that does not sit on the ground
	# shows its gap.
	await _shot(variant, "side", Vector3(PLAYER.x, -2.0, PLAYER.z + 120.0),
		Vector3(PLAYER.x - 700.0, -8.0, PLAYER.z))
	get_tree().quit(0)


func _dump() -> void:
	var stats: Dictionary = streamer.get_stats()
	print("[stream] tile=%s loaded=%d detail=%d coarse=%d standin=%d" % [
		str(streamer.center_tile()), stats["loaded"], stats["lod_detail"],
		stats["lod_coarse"], stats["lod_standin"]])
	var home = streamer.chunks.get(streamer.center_tile(), null)
	if home == null:
		print("[dump] no home chunk")
		return
	var local: Vector3 = home.to_local(PLAYER)
	print("[home] tile=%s lod=%s region=%s biome=%s ground_color=%s" % [
		str(home.coords), home.lod_name(), home.region_id, home.biome,
		str(home.ground_color.to_html())])
	print("[home] node_position=%s camera_y=8.0 camera_local=%s" % [
		str(home.position), str(local)])
	for child in home.get_children():
		var extra := ""
		if child is MeshInstance3D:
			var mi: MeshInstance3D = child
			extra = "mesh=%s aabb=%s" % [
				mi.mesh.get_class() if mi.mesh != null else "null",
				str(mi.get_aabb()) if mi.mesh != null else "?"]
			if mi.material_override is StandardMaterial3D:
				var mat: StandardMaterial3D = mi.material_override
				extra += " albedo=%s shading=%d cull=%d" % [
					mat.albedo_color.to_html(), mat.shading_mode, mat.cull_mode]
		print("  child %s %s %s" % [child.name, child.get_class(), extra])
	# The terrain under the camera and along the view axis, in world metres.
	var amp := 6.0
	print("[heights] local x from camera, terrain y, road-ish mean y")
	var mean_y: float = home._tile_mean_height(amp)
	print("[heights] tile mean height %.2f m; road box top %.2f m" % [mean_y, mean_y + 0.7])
	for dx in [0.0, -10.0, -30.0, -60.0, -120.0, -250.0, -500.0, -900.0]:
		var lx: float = local.x + dx
		var h: float = home._height_at(lx, local.z, amp)
		print("[heights] dx=%7.1f local_x=%8.1f terrain_y=%7.2f" % [dx, lx, h])


func _apply_variant(variant: String) -> void:
	match variant:
		"base":
			pass
		"noroads":
			for coords in streamer.chunks.keys():
				var chunk = streamer.chunks[coords]
				for child in chunk.get_children():
					if String(child.name) in ["RoadNS", "RoadEW"]:
						child.visible = false
		"noterrain":
			for coords in streamer.chunks.keys():
				var chunk = streamer.chunks[coords]
				for child in chunk.get_children():
					if String(child.name) == "Terrain":
						child.visible = false
		"magenta":
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(1, 0, 1)
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			for coords in streamer.chunks.keys():
				var chunk = streamer.chunks[coords]
				for child in chunk.get_children():
					if String(child.name) == "Terrain":
						child.material_override = mat
		"flatterrain":
			# Same material as the ground, but unshaded: if the wedge is shading,
			# this removes it and leaves a flat coloured plate.
			for coords in streamer.chunks.keys():
				var chunk = streamer.chunks[coords]
				for child in chunk.get_children():
					if String(child.name) == "Terrain":
						var mat := StandardMaterial3D.new()
						mat.albedo_color = chunk.ground_color
						mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
						child.material_override = mat
		"redroad":
			var red := StandardMaterial3D.new()
			red.albedo_color = Color(1, 0, 0)
			red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			for coords in streamer.chunks.keys():
				var chunk = streamer.chunks[coords]
				for child in chunk.get_children():
					if String(child.name) in ["RoadNS", "RoadEW"]:
						child.material_override = red
		"noshadow":
			if sun != null:
				sun.shadow_enabled = false
		"nosun":
			if sun != null:
				sun.visible = false
		_:
			print("[probe] unknown variant %s" % variant)


func _shot(tag: String, view: String, from: Vector3, target: Vector3) -> void:
	var camera := Camera3D.new()
	camera.name = "ShotCamera"
	camera.fov = 65.0
	camera.near = 0.5
	camera.far = 400000.0
	camera.current = true
	add_child(camera)
	camera.global_position = from
	camera.look_at(target, Vector3.UP)
	for i in range(4):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var path := "%s/ground_%s_%s.png" % [OUT_DIR, tag, view]
	var error := image.save_png(path)
	print("[shot] %s (%dx%d) err=%d" % [path, image.get_width(), image.get_height(), error])
	camera.queue_free()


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
	sun = DirectionalLight3D.new()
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
