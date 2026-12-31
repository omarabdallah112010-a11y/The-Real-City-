extends Node3D

## What the district frame costs, measured rather than assumed:
## the shadow pass, the overdraw suspects (palm fronds, awnings), and the
## texture sets the district actually pulls.
##
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . \
##       --rendering-driver opengl3 --resolution 640x360 res://scenes/district_shot_probe.tscn
##
## The frame times are the software rasteriser's, so they are a fill-rate proxy,
## not a phone measurement. The differences between variants are the useful part.

var sun: DirectionalLight3D
var palms: Array = []
var awnings: Array = []


func _ready() -> void:
	var font = load("res://assets/fonts/NotoSansArabic-Regular.ttf")
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://world/districts/alexandria_corniche.json"))
	var builder = load("res://scripts/district/district_builder.gd").new()
	add_child(builder)
	builder.build(data, 0.0, font)
	# BOTH=1 loads the OSM district alongside the corniche, 1.2 km to the south,
	# so the shadow pass is measured with two districts resident instead of one.
	if OS.get_environment("BOTH") == "1":
		var other = load("res://scripts/district/osm_district.gd").new()
		other.position = Vector3(0.0, 0.0, 1200.0)
		add_child(other)
		other.build(JSON.parse_string(FileAccess.get_file_as_string("res://world/districts/alexandria_central.json")), 0.0, font)
		print("[probe] two districts resident")
	var cam := Camera3D.new()
	cam.fov = 64.0
	cam.near = 0.1
	cam.far = 4000.0
	cam.current = true
	add_child(cam)
	if OS.get_environment("BOTH") == "1":
		cam.position = Vector3(-300.0, 60.0, -395.0)
		cam.look_at(Vector3(120.0, 6.0, 700.0))
	else:
		cam.position = Vector3(-300.0, 2.2, -395.0)
		cam.look_at(Vector3(190.0, 4.2, -392.0))
	var environment := WorldEnvironment.new()
	var settings := Environment.new()
	settings.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	settings.sky = sky
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	settings.ambient_light_sky_contribution = 0.25
	settings.ambient_light_color = Color("#a9a49a")
	settings.ambient_light_energy = 0.5
	environment.environment = settings
	add_child(environment)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38.0, -35.0, 0.0)
	sun.shadow_enabled = true
	add_child(sun)
	for child in builder.get_children():
		var name := String(child.name)
		if name.begins_with("Palms"):
			palms.append(child)
		elif name.begins_with("Awning"):
			awnings.append(child)
	print("[probe] palm nodes=%d awning nodes=%d" % [palms.size(), awnings.size()])

	var both := OS.get_environment("BOTH") == "1"
	# A two-district frame costs several seconds per frame in software, so the
	# early variants can be skipped when they were already sampled in the same
	# scene and camera: PROBE_SKIP=early keeps only the reduced-policy sample.
	var skip_early := OS.get_environment("PROBE_SKIP") == "early"
	if not skip_early:
		await _measure("all casting")
	sun.shadow_enabled = false
	if not skip_early:
		await _measure("shadow pass off")
	sun.shadow_enabled = true
	if not both:
		_set_visible(palms, false)
		await _measure("palm fronds hidden")
		_set_visible(palms, true)
		_set_visible(awnings, false)
		await _measure("awnings hidden")
		_set_visible(awnings, true)
	# Only buildings and palms cast: everything else is railings, bollards,
	# awnings and street furniture whose shadow nobody will miss.
	var turned_off := 0
	for node in _all(self):
		if node is MultiMeshInstance3D:
			var name := String(node.name)
			if not (name.begins_with("Buildings") or name.begins_with("Palms")):
				(node as MultiMeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				turned_off += 1
	print("[probe] shadow casting left on buildings and palms only (%d batches off)" % turned_off)
	await _measure("buildings+palms only")
	if not both:
		# The district's own policy is the baseline above; this forces every batch
		# to cast so the policy has something to be measured against.
		for node in _all(self):
			if node is MultiMeshInstance3D:
				(node as MultiMeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		await _measure("all casting (forced)")
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/downloads/district_street.png")
	print("[probe] shot /downloads/district_street.png")
	_audit_textures()
	get_tree().quit(0)


func _measure(label: String) -> void:
	# A single monitor read lands a frame out of step with the change just made,
	# which on this scene is a coin toss that costs a minute. Discard the frames
	# straight after the change, then take the median of a fixed sample count and
	# print how many samples the number came from.
	var warm := _env_int("PROBE_WARM", 4)
	var samples := _env_int("PROBE_SAMPLES", 9)
	for i in range(warm):
		await get_tree().process_frame
	var calls: Array = []
	var prims: Array = []
	var times: Array = []
	for i in range(samples):
		var start := Time.get_ticks_usec()
		await get_tree().process_frame
		times.append(float(Time.get_ticks_usec() - start) / 1000.0)
		calls.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		prims.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	print("[probe] %-22s draw_calls=%3d primitives=%7d frame_ms=%6.1f  (median of %d, warm %d)" % [
		label, _median(calls), _median(prims), _median(times), samples, warm])


func _env_int(key: String, fallback: int) -> int:
	var raw := OS.get_environment(key)
	return int(raw) if raw != "" else fallback


func _median(values: Array) -> int:
	if values.is_empty():
		return 0
	var sorted := values.duplicate()
	sorted.sort()
	return int(sorted[sorted.size() / 2])


func _set_visible(nodes: Array, visible: bool) -> void:
	for node in nodes:
		(node as Node3D).visible = visible


func _audit_textures() -> void:
	var seen := {}
	var total := 0
	for node in _all(self):
		var material: Material = null
		if node is MeshInstance3D:
			material = (node as MeshInstance3D).material_override
		elif node is MultiMeshInstance3D:
			material = (node as MultiMeshInstance3D).material_override
		elif node is Label3D:
			continue
		if material is StandardMaterial3D:
			for texture in [(material as StandardMaterial3D).albedo_texture,
					(material as StandardMaterial3D).normal_texture,
					(material as StandardMaterial3D).roughness_texture]:
				if texture is Texture2D:
					var path := (texture as Texture2D).resource_path
					var key := path if path != "" else str((texture as Texture2D).get_rid())
					if not seen.has(key):
						var image: Image = (texture as Texture2D).get_image()
						var bytes := image.get_data().size() if image != null else 0
						seen[key] = bytes
						total += bytes
	print("[probe] texture sets in the district: %d textures, %.1f MB of image data" % [seen.size(), float(total) / 1048576.0])
	for key in seen.keys():
		print("  %s  %.2f MB" % [key, float(seen[key]) / 1048576.0])


func _all(node: Node) -> Array:
	var out: Array = [node]
	for child in node.get_children():
		out.append_array(_all(child))
	return out
