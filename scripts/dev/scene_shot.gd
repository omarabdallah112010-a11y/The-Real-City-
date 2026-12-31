extends Node3D

## Dev tool: loads the main scene, waits for it to settle, and writes a wide
## shot of the horizon so the edge of the world can be compared before/after.

const OUT := "/downloads/edge.png"

func _ready() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	var scene: Node = packed.instantiate()
	add_child(scene)
	for i in range(90):
		await get_tree().process_frame
	var camera := Camera3D.new()
	camera.fov = 70.0
	camera.near = 0.5
	camera.far = 6000.0
	camera.current = true
	add_child(camera)
	camera.global_position = Vector3(0.0, 22.0, 70.0)
	camera.look_at(Vector3(0.0, 0.0, -400.0), Vector3.UP)
	for i in range(4):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var err := image.save_png(OUT)
	print("[shot] %s err=%d draw_calls=%d" % [OUT, err, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))])
	get_tree().quit(0)
