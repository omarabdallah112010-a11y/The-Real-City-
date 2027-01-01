class_name WorldWeather
extends Node3D

## Lightweight, deterministic weather presentation controller.
## Drives sky/fog/ambient/sun response and a lightweight camera-following rain emitter.
## Rain also darkens and reduces the roughness of streamed procedural asphalt.

signal weather_changed(weather: int, weather_name: StringName)

enum Weather { CLEAR, CLOUDY, FOG, RAIN }

@export var world_environment_path: NodePath
@export var sun_path: NodePath
@export var start_weather: Weather = Weather.CLEAR
@export var transition_enabled := true
@export_range(0.1, 30.0, 0.1) var transition_seconds := 3.0

var current_weather: Weather = Weather.CLEAR
var _environment_node: WorldEnvironment
var _sun: DirectionalLight3D
var _base_ambient_energy := 0.7
var _base_sun_energy := 1.0
var _base_fog_enabled := false
var _base_fog_density := 0.0
var _base_fog_color := Color.WHITE
var _base_ambient_color := Color.WHITE
var _transition_elapsed := 0.0
var _transition_from_ambient := 0.7
var _transition_to_ambient := 0.7
var _transition_from_sun := 1.0
var _transition_to_sun := 1.0
var _transition_from_fog := 0.0
var _transition_to_fog := 0.0
var _transition_from_fog_color := Color.WHITE
var _transition_to_fog_color := Color.WHITE
var _transition_from_ambient_color := Color.WHITE
var _transition_to_ambient_color := Color.WHITE
var _rain_particles: GPUParticles3D
var _transition_from_wetness := 0.0
var _transition_to_wetness := 0.0
var _road_surfaces: Array[MeshInstance3D] = []
var _current_wetness := 0.0

func _ready() -> void:
	_environment_node = get_node_or_null(world_environment_path) as WorldEnvironment
	_sun = get_node_or_null(sun_path) as DirectionalLight3D
	if _environment_node != null and _environment_node.environment != null:
		var env := _environment_node.environment
		_base_ambient_energy = env.ambient_light_energy
		_base_ambient_color = env.ambient_light_color
		_base_fog_enabled = env.fog_enabled
		_base_fog_density = env.fog_density
		_base_fog_color = env.fog_light_color
	if _sun != null:
		_base_sun_energy = _sun.light_energy
	_build_rain_emitter()
	get_tree().node_added.connect(_on_scene_node_added)
	_register_existing_road_surfaces(get_tree().current_scene)
	set_weather(start_weather, true)

func _process(delta: float) -> void:
	_update_rain_emitter_follow()
	if not transition_enabled or _transition_elapsed >= transition_seconds:
		return
	_transition_elapsed = minf(_transition_elapsed + delta, transition_seconds)
	var weight := _smoothstep(0.0, transition_seconds, _transition_elapsed)
	_apply_values(
		lerpf(_transition_from_ambient, _transition_to_ambient, weight),
		lerpf(_transition_from_sun, _transition_to_sun, weight),
		lerpf(_transition_from_fog, _transition_to_fog, weight),
		_transition_from_fog_color.lerp(_transition_to_fog_color, weight),
		_transition_from_ambient_color.lerp(_transition_to_ambient_color, weight)
	)
	_apply_road_wetness(lerpf(_transition_from_wetness, _transition_to_wetness, weight))

func set_weather(next_weather: Weather, instant: bool = false) -> void:
	if next_weather < Weather.CLEAR or next_weather > Weather.RAIN:
		return
	current_weather = next_weather
	if _rain_particles != null:
		_rain_particles.emitting = next_weather == Weather.RAIN
	var target := _preset(next_weather)
	_transition_from_ambient = _current_ambient_energy()
	_transition_from_sun = _current_sun_energy()
	_transition_from_fog = _current_fog_density()
	_transition_from_fog_color = _current_fog_color()
	_transition_from_ambient_color = _current_ambient_color()
	_transition_to_ambient = float(target["ambient_energy"])
	_transition_to_sun = float(target["sun_energy"])
	_transition_to_fog = float(target["fog_density"])
	_transition_to_fog_color = target["fog_color"]
	_transition_to_ambient_color = target["ambient_color"]
	_transition_from_wetness = _current_wetness
	_transition_to_wetness = float(target["wetness"])
	_transition_elapsed = transition_seconds if instant or not transition_enabled else 0.0
	if _transition_elapsed >= transition_seconds:
		_apply_values(_transition_to_ambient, _transition_to_sun, _transition_to_fog,
			_transition_to_fog_color, _transition_to_ambient_color)
		_apply_road_wetness(_transition_to_wetness)
	weather_changed.emit(current_weather, get_weather_name())

func _preset(weather: Weather) -> Dictionary:
	match weather:
		Weather.CLEAR:
			return {"ambient_energy": _base_ambient_energy, "sun_energy": _base_sun_energy,
				"fog_density": _base_fog_density, "fog_color": _base_fog_color,
				"ambient_color": _base_ambient_color, "wetness": 0.0}
		Weather.CLOUDY:
			return {"ambient_energy": _base_ambient_energy * 0.84, "sun_energy": _base_sun_energy * 0.62,
				"fog_density": maxf(_base_fog_density, 0.00009), "fog_color": Color("#aab6c0"),
				"ambient_color": Color("#8d9ba9"), "wetness": 0.12}
		Weather.FOG:
			return {"ambient_energy": _base_ambient_energy * 0.72, "sun_energy": _base_sun_energy * 0.38,
				"fog_density": 0.0011, "fog_color": Color("#b9c3c9"),
				"ambient_color": Color("#a1abb2"), "wetness": 0.18}
		Weather.RAIN:
			return {"ambient_energy": _base_ambient_energy * 0.58, "sun_energy": _base_sun_energy * 0.28,
				"fog_density": 0.00042, "fog_color": Color("#7d8995"),
				"ambient_color": Color("#758391"), "wetness": 0.82}
	return {}

func _apply_values(ambient_energy: float, sun_energy: float, fog_density: float,
		fog_color: Color, ambient_color: Color) -> void:
	if _environment_node != null and _environment_node.environment != null:
		var env := _environment_node.environment
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_energy = ambient_energy
		env.ambient_light_color = ambient_color
		env.fog_enabled = current_weather != Weather.CLEAR or _base_fog_enabled or _transition_elapsed < transition_seconds
		env.fog_density = fog_density
		env.fog_light_color = fog_color
	if _sun != null:
		_sun.light_energy = sun_energy
		_sun.shadow_enabled = sun_energy > _base_sun_energy * 0.12

func _current_ambient_energy() -> float:
	if _environment_node != null and _environment_node.environment != null:
		return _environment_node.environment.ambient_light_energy
	return _base_ambient_energy

func _current_sun_energy() -> float:
	return _sun.light_energy if _sun != null else _base_sun_energy

func _current_fog_density() -> float:
	if _environment_node != null and _environment_node.environment != null:
		return _environment_node.environment.fog_density if _environment_node.environment.fog_enabled else 0.0
	return _base_fog_density

func _current_fog_color() -> Color:
	if _environment_node != null and _environment_node.environment != null:
		return _environment_node.environment.fog_light_color
	return _base_fog_color

func _current_ambient_color() -> Color:
	if _environment_node != null and _environment_node.environment != null:
		return _environment_node.environment.ambient_light_color
	return _base_ambient_color

func get_weather_name() -> StringName:
	match current_weather:
		Weather.CLEAR:
			return &"clear"
		Weather.CLOUDY:
			return &"cloudy"
		Weather.FOG:
			return &"fog"
		Weather.RAIN:
			return &"rain"
	return &"unknown"

func _smoothstep(edge_a: float, edge_b: float, value: float) -> float:
	if edge_b <= edge_a:
		return 1.0
	var t := clampf((value - edge_a) / (edge_b - edge_a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)



func _on_scene_node_added(node: Node) -> void:
	if node is MeshInstance3D and (node.name == "RoadNS" or node.name == "RoadEW"):
		_register_road_surface(node as MeshInstance3D)

func _register_existing_road_surfaces(root: Node) -> void:
	if root == null:
		return
	if root is MeshInstance3D and (root.name == "RoadNS" or root.name == "RoadEW"):
		_register_road_surface(root as MeshInstance3D)
	for child in root.get_children():
		_register_existing_road_surfaces(child)

func _register_road_surface(road: MeshInstance3D) -> void:
	if _road_surfaces.has(road):
		return
	var source := road.material_override as StandardMaterial3D
	if source == null:
		return
	var material := source.duplicate() as StandardMaterial3D
	road.material_override = material
	road.set_meta("weather_base_roughness", material.roughness)
	road.set_meta("weather_base_metallic", material.metallic)
	road.set_meta("weather_base_color", material.albedo_color)
	_road_surfaces.append(road)
	_apply_road_wetness(_current_wetness)

func _apply_road_wetness(wetness: float) -> void:
	_current_wetness = clampf(wetness, 0.0, 1.0)
	for index in range(_road_surfaces.size() - 1, -1, -1):
		var road := _road_surfaces[index]
		if not is_instance_valid(road):
			_road_surfaces.remove_at(index)
			continue
		var material := road.material_override as StandardMaterial3D
		if material == null:
			continue
		var base_roughness := float(road.get_meta("weather_base_roughness", material.roughness))
		var base_metallic := float(road.get_meta("weather_base_metallic", material.metallic))
		var base_color: Color = road.get_meta("weather_base_color", material.albedo_color)
		material.roughness = lerpf(base_roughness, minf(base_roughness, 0.28), _current_wetness)
		material.metallic = lerpf(base_metallic, maxf(base_metallic, 0.18), _current_wetness)
		material.albedo_color = base_color.lerp(base_color * Color(0.78, 0.82, 0.88, 1.0), _current_wetness)

func _build_rain_emitter() -> void:
	_rain_particles = GPUParticles3D.new()
	_rain_particles.name = "RainParticles"
	_rain_particles.amount = 700
	_rain_particles.lifetime = 1.35
	_rain_particles.explosiveness = 0.0
	_rain_particles.randomness = 0.35
	_rain_particles.local_coords = false
	_rain_particles.emitting = false
	_rain_particles.visibility_aabb = AABB(Vector3(-20.0, -8.0, -20.0), Vector3(40.0, 24.0, 40.0))

	var process_material := ParticleProcessMaterial.new()
	process_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process_material.emission_box_extents = Vector3(17.0, 1.0, 17.0)
	process_material.direction = Vector3(0.0, -1.0, 0.0)
	process_material.spread = 5.0
	process_material.gravity = Vector3(0.0, -9.8, 0.0)
	process_material.initial_velocity_min = 17.0
	process_material.initial_velocity_max = 23.0
	process_material.scale_min = 0.8
	process_material.scale_max = 1.2
	_rain_particles.process_material = process_material

	var streak := QuadMesh.new()
	streak.size = Vector2(0.025, 0.34)
	var streak_material := StandardMaterial3D.new()
	streak_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	streak_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	streak_material.albedo_color = Color(0.68, 0.78, 0.9, 0.48)
	streak_material.no_depth_test = false
	streak.material = streak_material
	_rain_particles.draw_pass_1 = streak
	add_child(_rain_particles)

func _update_rain_emitter_follow() -> void:
	if _rain_particles == null:
		return
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		_rain_particles.global_position = camera.global_position + Vector3(0.0, 10.0, 0.0)
