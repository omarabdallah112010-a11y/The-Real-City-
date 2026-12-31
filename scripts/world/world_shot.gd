extends Node3D

## Dev tool: renders a few fixed views of the streamed world to PNG.
##
## Not part of the game. It exists so the world can be looked at, not only
## measured. Needs a real renderer (GL Compatibility works with software
## rendering under Xvfb):
##
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . \
##       --rendering-driver opengl3 res://scenes/world_shot.tscn

const Geo := preload("res://scripts/world/geo_project.gd")
const RootScript := preload("res://scripts/world/world_root.gd")

const OUT_DIR := "/downloads"

var world
var player: Node3D
var camera: Camera3D
var environment: Environment


func _ready() -> void:
	world = RootScript.new()
	world.name = "WorldRoot"
	add_child(world)
	player = Node3D.new()
	player.name = "TestPlayer"
	add_child(player)
	player.global_position = world.spawn_point
	world.attach_player(player)

	camera = Camera3D.new()
	camera.name = "ShotCamera"
	camera.fov = 60.0
	camera.near = 1.0
	camera.far = 4000000.0
	camera.current = true
	add_child(camera)

	var environment_node: Node = world.get_node_or_null("WorldEnvironment")
	if environment_node != null:
		environment = environment_node.environment

	await _frames(60)
	print("[shot] far land: %d cells / %d triangles" % [world.far_land_cells, world.far_land_triangles])
	print("[shot] streamed chunks at Cairo: %d" % world.streamer.chunks.size())

	var spawn: Vector3 = world.spawn_point
	await _shot("world_overview", Vector3(0.0, 1250000.0, 1.0), Vector3.ZERO, false, 60.0)
	await _shot("world_sinai", Vector3(307941.0, 420000.0, -240561.0), Vector3(307941.0, 0.0, -300561.0), false, 60.0)
	await _shot("cairo_4km", spawn + Vector3(0.0, 3800.0, 4600.0), spawn, true, 60.0)
	await _shot("cairo_street", spawn + Vector3(320.0, 75.0, 320.0), spawn + Vector3(0.0, 45.0, 0.0), true, 70.0)
	await _shot("coast_alexandria", Geo.lonlat_to_world3(29.9187, 31.2001) + Vector3(0.0, 52000.0, 34000.0),
		Geo.lonlat_to_world3(29.9187, 31.2001), false, 60.0)
	print("[shot] done")
	get_tree().quit(0)


func _shot(name: String, from: Vector3, target: Vector3, fog: bool, fov: float) -> void:
	camera.fov = fov
	camera.near = maxf(1.0, from.y * 0.005)
	camera.global_position = from
	camera.look_at(target, Vector3(0.0, 0.0, -1.0) if absf(from.y - target.y) > 1000.0 else Vector3.UP)
	if environment != null:
		environment.fog_enabled = fog
	await _frames(3)
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var path := "%s/%s.png" % [OUT_DIR, name]
	var error := image.save_png(path)
	print("[shot] %s -> %s (%dx%d) err=%d" % [path, name, image.get_width(), image.get_height(), error])


func _frames(count: int) -> void:
	for i in range(count):
		await get_tree().process_frame
