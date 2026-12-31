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
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://world/districts/alexandria_corniche.json"))
	var builder = load("res://scripts/district/district_builder.gd").new()
	add_child(builder)
	builder.build(data, 0.0, load("res://assets/fonts/NotoSansArabic-Regular.ttf"))
	var cam := Camera3D.new()
	cam.fov = 64.0
	cam.near = 0.1
	cam.far = 4000.0
	cam.current = true
	add_child(cam)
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

	await _measure("baseline")
	sun.shadow_enabled = false
	await _measure("shadow pass off")
	sun.shadow_enabled = true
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
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/downloads/district_street.png")
	print("[probe] shot /downloads/district_street.png")
	_audit_textures()
	get_tree().quit(0)


func _measure(label: String) -> void:
	for i in range(4):
		await get_tree().process_frame
	var calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var prims := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	var start := Time.get_ticks_usec()
	var frames := 10
	for i in range(frames):
		await get_tree().process_frame
	var ms := float(Time.get_ticks_usec() - start) / 1000.0 / float(frames)
	print("[probe] %-22s draw_calls=%3d primitives=%7d frame_ms=%6.1f" % [label, calls, prims, ms])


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
