extends Node3D

## Small, fast visual check for the plastered wall material: one wall, one sun,
## one frame at 640x360. Exists so a material experiment can be looked at
## without the full street timing out on a software renderer.

const OUT := "/downloads/wall_test.png"

func _ready() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#8fb4d0")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#a9a49a")
	environment.ambient_light_energy = 0.55
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 0.95
	world.environment = environment
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-16.0, -58.0, 0.0)
	sun.light_color = Color("#ffd2a1")
	sun.light_energy = 1.7
	sun.shadow_enabled = true
	add_child(sun)

	var mesh := BoxMesh.new()
	mesh.size = Vector3(16.0, 14.0, 4.0)
	var wall := MeshInstance3D.new()
	wall.mesh = mesh
	wall.position = Vector3(0.0, 7.0, 0.0)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#d9b98a")
	material.albedo_texture = load("res://assets/textures/plastered_wall/plastered_wall_diff_1k.jpg")
	material.normal_enabled = true
	material.normal_texture = load("res://assets/textures/plastered_wall/plastered_wall_nor_gl_1k.jpg")
	material.normal_scale = 0.55
	material.roughness_texture = load("res://assets/textures/plastered_wall/plastered_wall_rough_1k.jpg")
	material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GRAYSCALE
	material.roughness = 1.0
	material.uv1_scale = Vector3(3.0, 3.0, 1.0)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	wall.material_override = material
	add_child(wall)

	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(120.0, 120.0)
	ground.mesh = plane
	var ground_material := StandardMaterial3D.new()
	ground_material.albedo_color = Color("#c9c0ad")
	ground.material_override = ground_material
	add_child(ground)

	var camera := Camera3D.new()
	camera.fov = 55.0
	camera.current = true
	camera.position = Vector3(-9.0, 6.0, 22.0)
	add_child(camera)
	camera.look_at(Vector3(0.0, 6.0, 0.0), Vector3.UP)

	for i in range(4):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var error := image.save_png(OUT)
	print("[shot] %s %dx%d err=%d" % [OUT, image.get_width(), image.get_height(), error])
	get_tree().quit(0)
