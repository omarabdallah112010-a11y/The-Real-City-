extends Node3D

## Builds the OSM district and renders one frame, so its cost is a number.

func _ready() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://world/districts/alexandria_central.json"))
	if OS.has_environment("OSM_BUILDINGS"):
		data["buildings"] = data["buildings"].slice(0, int(OS.get_environment("OSM_BUILDINGS")))
	if OS.has_environment("OSM_NO_ROADS"):
		data["roads"] = []
	var builder = load("res://scripts/district/osm_district.gd").new()
	add_child(builder)
	var started := Time.get_ticks_usec()
	builder.build(data)
	print("[osm] built in %.0f ms: buildings=%d roads=%d triangles=%d draw_calls=%d" % [
		float(Time.get_ticks_usec() - started) / 1000.0, builder.building_count,
		builder.road_count, builder.triangle_count, builder.draw_calls])
	var cam := Camera3D.new()
	cam.fov = 62.0
	cam.near = 0.1
	cam.far = 12000.0
	cam.current = true
	add_child(cam)
	cam.position = Vector3(-900.0, 420.0, 700.0)
	cam.look_at(Vector3(0.0, 0.0, 0.0))
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40.0, -35.0, 0.0)
	sun.shadow_enabled = true
	add_child(sun)
	for i in range(3):
		await get_tree().process_frame
	print("[osm] frame draw_calls=%d primitives=%d" % [
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))])
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.save_png("/downloads/osm_district.png")
	print("[osm] shot /downloads/osm_district.png %dx%d" % [image.get_width(), image.get_height()])
	get_tree().quit(0)
