extends Node3D
## Dev tool: one frame of the built city where four 1 km tiles meet.
##
## Not part of the game. It puts the player on the shared corner of four dense
## Alexandria tiles, lets the streamer fill in, and renders two views of that
## corner: one from above looking straight down the seam, one from eye height
## standing on the corner. The point is to look at whether ground, roads and
## buildings actually join across the boundary, which no count can tell you.
##
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . \
##       --rendering-driver opengl3 --resolution 1280x720 res://scenes/city_seam_shot.tscn

const RootScript := preload("res://scripts/world/world_root.gd")
const TILE := 1024.0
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
	camera = Camera3D.new()
	camera.name = "ShotCamera"
	camera.far = 4000000.0
	camera.current = true
	add_child(camera)
	var environment_node: Node = world.get_node_or_null("WorldEnvironment")
	if environment_node != null:
		environment = environment_node.environment

	# The corner shared by tiles (-82,-482), (-81,-482), (-82,-481), (-81,-481):
	# the densest quarter of the city, where four sections have to agree.
	var corner := Vector3(-81.0 * TILE, 0.0, -481.0 * TILE)
	player.global_position = corner
	world.attach_player(player)
	await _frames(240)
	print("[seam] chunks live around the corner: %d" % world.streamer.chunks.size())

	_mark_seam(corner)
	await _shot("city_seam_above", corner + Vector3(-150.0, 420.0, 150.0), corner, false, 60.0)
	await _shot("city_seam_top", corner + Vector3(0.0, 620.0, 0.01), corner, false, 55.0)
	await _shot("city_seam_close", corner + Vector3(-90.0, 150.0, 90.0), corner, false, 60.0)
	await _shot("city_seam_eye", corner + Vector3(30.0, 8.0, 30.0), corner + Vector3(-90.0, 4.0, -90.0), true, 70.0)
	print("[seam] done")
	get_tree().quit(0)


## Small red cubes along both tile boundary lines through the corner, so the
## seam is a visible line in the frame instead of something to be guessed at.
func _mark_seam(corner: Vector3) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.9, 0.05, 0.05)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mesh := BoxMesh.new()
	mesh.size = Vector3(4.0, 4.0, 4.0)
	for i in range(-30, 31):
		for axis in [Vector3(1.0, 0.0, 0.0), Vector3(0.0, 0.0, 1.0)]:
			var cube := MeshInstance3D.new()
			cube.mesh = mesh
			cube.material_override = material
			cube.position = corner + axis * float(i) * 10.0 + Vector3(0.0, 3.0, 0.0)
			add_child(cube)


func _shot(name: String, from: Vector3, target: Vector3, fog: bool, fov: float) -> void:
	camera.fov = fov
	camera.near = maxf(0.5, from.y * 0.002)
	camera.global_position = from
	camera.look_at(target, Vector3.UP)
	if environment != null:
		environment.fog_enabled = fog
	await _frames(6)
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var path := "%s/%s.png" % [OUT_DIR, name]
	var error := image.save_png(path)
	print("[seam] %s (%dx%d) err=%d" % [path, image.get_width(), image.get_height(), error])


func _frames(count: int) -> void:
	for i in range(count):
		await get_tree().process_frame
