extends Node3D

## Is the ground plate or its material what stalls the frame?
## OSM_GROUND_TEST = uv1 | plain | none

func _ready() -> void:
	var mode := OS.get_environment("OSM_GROUND_TEST")
	if mode == "":
		mode = "uv1"
	if mode != "none":
		var content = load("res://scripts/district/street_content.gd")
		var plane := PlaneMesh.new()
		plane.size = Vector2(1500.0, 1500.0)
		var node := MeshInstance3D.new()
		node.mesh = plane
		if mode == "uv1":
			node.material_override = content.surface_material("pavement", Vector2(1.0, 1.0), 0.6)
		elif mode == "uv60":
			node.material_override = content.surface_material("pavement", Vector2(60.0, 60.0), 0.6)
		elif mode == "uv60_noaniso":
			var material = content.surface_material("pavement", Vector2(60.0, 60.0), 0.6)
			material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			node.material_override = material
		else:
			var plain := StandardMaterial3D.new()
			plain.albedo_color = Color("#cdc5b4")
			node.material_override = plain
		add_child(node)
	var cam := Camera3D.new()
	cam.fov = 62.0
	cam.near = 0.1
	cam.far = 4000.0
	cam.current = true
	add_child(cam)
	cam.position = Vector3(0.0, 60.0, 120.0)
	cam.look_at(Vector3.ZERO)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40.0, -35.0, 0.0)
	sun.shadow_enabled = true
	add_child(sun)
	print("[ground] mode=%s built" % mode)
	for i in range(3):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	print("[ground] mode=%s FRAME ARRIVED draw_calls=%d" % [mode,
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))])
	get_tree().quit(0)
