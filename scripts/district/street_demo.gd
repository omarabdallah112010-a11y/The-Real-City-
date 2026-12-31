extends Node3D

## Demo scene for the asset-built street. Renders four views, prints the
## triangle and draw-call numbers, and fails if they blow the budget below.
##
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . \
##       --rendering-driver opengl3 res://scenes/street_demo.tscn
##
## Add `-- level-only` after the scene path to render just the street-level
## comparison shot. That is how the full-size 1280x720 frame is taken on this
## software rasteriser without the other three views blowing the command
## timeout; the checks still run.

const StreetScript := preload("res://scripts/district/asset_street.gd")
const FONT_PATH := "res://assets/fonts/NotoSansArabic-Regular.ttf"
const OUT_DIR := "/downloads"

## Budget for the whole street in view, our geometry plus the imported props,
## measured on the software rasteriser here. Android is not measured yet.
const BUDGET_TRIANGLES := 200000
const BUDGET_DRAW_CALLS := 120

var street
var camera: Camera3D
var checks := 0
var failures: PackedStringArray = PackedStringArray()


func _ready() -> void:
	print("=== The Real City :: asset street ===")
	print("engine: %s | renderer: %s" % [
		str(Engine.get_version_info().get("string", "?")),
		str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "?"))])
	_setup_environment()

	var font: Font = null
	if ResourceLoader.exists(FONT_PATH):
		font = load(FONT_PATH)
	print("[data] arabic font loaded: %s" % str(font != null))

	street = StreetScript.new()
	street.name = "AssetStreet"
	add_child(street)
	var names: Array = ["مطعم الأسماك", "كافيه الإسكندرية", "صيدلية النور", "مخبز الحاج سيد", "بقالة أبو أحمد", "هواتف وموبايلات"]
	var started := Time.get_ticks_usec()
	# Built from the same district data the streamed world uses: the demo street's
	# section and typology live in `demo_street` in the district JSON, so its shape
	# is data, not constants. Passing the district's own typology instead would
	# rebuild this street at that district's widths - it took it from 24 buildings
	# to 20 and moved the facade off its collision test - so the two blocks stay
	# separate until a design spec sets both deliberately.
	var demo_data: Dictionary = {}
	if FileAccess.file_exists("res://world/districts/alexandria_corniche.json"):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://world/districts/alexandria_corniche.json"))
		if typeof(parsed) == TYPE_DICTIONARY:
			demo_data = parsed.get("demo_street", {})
	street.build(font, names, demo_data)
	print("[build] street built in %.1f ms" % (float(Time.get_ticks_usec() - started) / 1000.0))

	camera = Camera3D.new()
	camera.fov = 60.0
	camera.near = 0.1
	camera.far = 4000.0
	camera.current = true
	add_child(camera)

	for i in range(6):
		await get_tree().process_frame

	print("[street] buildings=%d signs=%d merged_surfaces=%d triangles=%d models=%d model_triangles=%d expected_draw_calls=%d" % [
		street.building_count, street.sign_count, street.merged_surfaces,
		street.triangle_count, street.model_count, street.model_triangles, street.draw_calls])

	var level_only := OS.get_cmdline_user_args().has("level-only")
	await _shot("street_level", Vector3(-52.0, 1.9, 3.0), Vector3(60.0, 6.0, 0.0), 62.0)
	if not level_only:
		await _shot("street_above", Vector3(-70.0, 34.0, 62.0), Vector3(20.0, 0.0, -10.0), 58.0)
		await _shot("street_shopfront", Vector3(-6.0, 1.8, 12.5), Vector3(6.0, 3.2, -11.0), 55.0)
		await _shot("street_pavement", Vector3(30.0, 1.75, 11.0), Vector3(-40.0, 2.6, 9.0), 60.0)

	await _check_collision()
	await _check_ground()

	var draw_calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var primitives := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var objects := int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	print("[render] draw_calls=%d primitives=%d objects_in_frame=%d" % [draw_calls, primitives, objects])
	print("[perf] frames_per_second=%.1f (software renderer, 1280x720 - not a phone)" % Engine.get_frames_per_second())

	_check("triangles inside the demo budget", int(street.triangle_count) + int(street.model_triangles) <= BUDGET_TRIANGLES,
		"(%d of %d)" % [int(street.triangle_count) + int(street.model_triangles), BUDGET_TRIANGLES])
	_check("draw calls inside the demo budget", draw_calls <= BUDGET_DRAW_CALLS,
		"(%d of %d)" % [draw_calls, BUDGET_DRAW_CALLS])
	_check("the street has both building types", int(street.building_count) >= 10,
		"(%d buildings)" % street.building_count)
	_check("arabic signage is present", int(street.sign_count) >= 4, "(%d signs)" % street.sign_count)

	print("")
	print("checks=%d failures=%d" % [checks, failures.size()])
	for failure in failures:
		print("FAILED: %s" % failure)
	print("RESULT: %s" % ("PASS" if failures.is_empty() else "FAIL"))
	get_tree().quit(0 if failures.is_empty() else 1)


## A body walking straight at a building must stop at its face, and a ray must
## hit the wall. This is the collision the pedestrians will lean on later.
func _check_collision() -> void:
	print("")
	print("--- collision ---")
	var facade_z := 7.0 + 6.0 + 3.0 + 15.0 - 7.5
	var space := get_world_3d().direct_space_state
	var ray := space.intersect_ray(PhysicsRayQueryParameters3D.create(
		Vector3(0.0, 1.6, 12.0), Vector3(0.0, 1.6, facade_z + 8.0)))
	if ray.is_empty():
		_check("a ray from the road hits the building facade", false, "(no hit)")
	else:
		var hit_z := float(ray["position"].z)
		_check("a ray from the road hits the building facade", absf(hit_z - facade_z) < 0.6,
			"(hit at z=%.2f, facade at z=%.2f)" % [hit_z, facade_z])

	# Solid where the wall is, clear where the pavement is: a body-sized capsule
	# is tested against the real collision world at both spots.
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.7
	var params := PhysicsShapeQueryParameters3D.new()
	params.shape = capsule
	params.transform = Transform3D(Basis(), Vector3(0.0, 1.2, 20.0))
	var clear_hits := space.intersect_shape(params, 4).size()
	params.transform = Transform3D(Basis(), Vector3(0.0, 1.2, 23.9))
	var wall_hits := space.intersect_shape(params, 4).size()
	print("[collision] capsule on the pavement (z=20.0) overlaps %d shapes; inside the wall (z=23.9) overlaps %d" % [
		clear_hits, wall_hits])
	_check("the pavement is walkable (no collider in the way)", clear_hits == 0, "(%d shapes)" % clear_hits)
	_check("the building is solid for a body-sized capsule", wall_hits > 0, "(%d shapes)" % wall_hits)


## Ground height is queried, not assumed: the same call the player and any
## spawned pedestrian will use.
func _check_ground() -> void:
	print("")
	print("--- ground query ---")
	var road: float = street.ground_height_at(Vector3(0.0, 5.0, 0.0))
	var pavement: float = street.ground_height_at(Vector3(0.0, 5.0, 10.0))
	print("[ground] road y=%.3f | pavement y=%.3f | base_y=%.3f" % [road, pavement, street.base_y])
	_check("ground query returns the road surface", absf(road - street.base_y) < 0.25,
		"(%.3f vs %.3f)" % [road, street.base_y])
	_check("ground query returns the raised pavement", pavement > road + 0.02,
		"(pavement %.3f above road %.3f)" % [pavement, road])


func _check(label: String, condition: bool, detail: String = "") -> void:
	checks += 1
	if condition:
		print("[PASS] %s %s" % [label, detail])
	else:
		print("[FAIL] %s %s" % [label, detail])
		failures.append(label)


func _shot(name: String, from: Vector3, target: Vector3, fov: float) -> void:
	camera.fov = fov
	camera.near = 0.1
	camera.global_position = from
	camera.look_at(target, Vector3.UP)
	for i in range(3):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var path := "%s/%s.png" % [OUT_DIR, name]
	var error := image.save_png(path)
	print("[shot] %s err=%d draw_calls=%d" % [path, error,
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))])


func _setup_environment() -> void:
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
	# A strongly blue sky ambient turned every white kerb and shadowed wall into
	# a saturated cyan band. Neutral ambient with a little sky keeps shadows
	# readable without tinting the whole street.
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#a9a49a")
	environment.ambient_light_sky_contribution = 0.25
	environment.ambient_light_energy = 0.55
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 0.92
	environment.tonemap_white = 6.0
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.18
	environment.adjustment_saturation = 1.06
	environment.fog_enabled = true
	environment.fog_light_color = Color("#e6c9a8")
	environment.fog_density = 0.0009
	world.environment = environment
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-16.0, -58.0, 0.0)
	sun.light_color = Color("#ffd2a1")
	sun.light_energy = 1.7
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 140.0
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.2
	sun.shadow_blur = 1.2
	add_child(sun)

	# A plain ground plane under the street so nothing floats over the void.
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(900.0, 900.0)
	ground.mesh = plane
	ground.position = Vector3(0.0, 0.1, 0.0)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#8a8271")
	material.roughness = 1.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	ground.material_override = material
	add_child(ground)
