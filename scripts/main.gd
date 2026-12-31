extends Node3D

const PLAYER_SCRIPT = preload("res://scripts/player.gd")

var ground_material: StandardMaterial3D
var road_material: StandardMaterial3D
var building_materials: Array[StandardMaterial3D] = []

func _ready() -> void:
	_setup_materials()
	_build_environment()
	_build_city()
	_spawn_player()

func _setup_materials() -> void:
	ground_material = _material(Color("#536b50"))
	road_material = _material(Color("#252a30"))
	for color in [Color("#aeb8c2"), Color("#c7b9a5"), Color("#8d9da8"), Color("#d0c9bd")]:
		building_materials.append(_material(color))

func _material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.88
	return material

func _build_environment() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY

	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#2877b8")
	sky_material.sky_horizon_color = Color("#b9d8ed")
	sky_material.ground_bottom_color = Color("#343b42")
	sky_material.ground_horizon_color = Color("#a5a39a")
	sky_material.sun_angle_max = 18.0
	sky.sky_material = sky_material
	environment.sky = sky

	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#b8c9dc")
	environment.ambient_light_energy = 0.65
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment = environment
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	add_child(sun)

func _build_city() -> void:
	_add_box("Ground", Vector3(0, -0.6, 0), Vector3(180, 1, 180), ground_material, true)
	for road_index in range(-2, 3):
		var offset := float(road_index) * 30.0
		_add_box("Road_NS_%d" % road_index, Vector3(offset, -0.04, 0), Vector3(8, 0.12, 180), road_material, false)
		_add_box("Road_EW_%d" % road_index, Vector3(0, -0.035, offset), Vector3(180, 0.12, 8), road_material, false)
	for x in range(-2, 2):
		for z in range(-2, 2):
			_build_block(Vector3(float(x) * 30.0 + 15.0, 0, float(z) * 30.0 + 15.0), x, z)

func _build_block(center: Vector3, block_x: int, block_z: int) -> void:
	var building_count: int = 2 + abs(block_x + block_z) % 2
	for index in range(building_count):
		var local_x := -5.0 + float(index) * 9.0
		var local_z := 0.0 if index % 2 == 0 else 7.0
		var height := 9.0 + float(abs(block_x * 3 + block_z * 5 + index) % 4) * 4.0
		var size := Vector3(6.5, height, 7.0)
		var building_position := center + Vector3(local_x, height * 0.5, local_z)
		var material := building_materials[abs(block_x + block_z + index) % building_materials.size()]
		_add_box("Building_%d_%d_%d" % [block_x, block_z, index], building_position, size, material, true)

func _add_box(node_name: String, box_position: Vector3, size: Vector3, material: Material, collision: bool) -> void:
	var body: Node3D = StaticBody3D.new() if collision else Node3D.new()
	body.name = node_name
	body.position = box_position
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.material_override = material
	body.add_child(mesh_instance)
	if collision:
		var shape := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = size
		shape.shape = box_shape
		body.add_child(shape)
	add_child(body)

func _spawn_player() -> void:
	var player := CharacterBody3D.new()
	player.name = "Player"
	player.set_script(PLAYER_SCRIPT)
	# Start at the center of the road intersection, away from building facades.
	player.position = Vector3(0.0, 1.2, 0.0)
	add_child(player)
