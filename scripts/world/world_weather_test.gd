extends Node3D

const WeatherScript := preload("res://scripts/world/world_weather.gd")
const EXPECTED_CHECKS := 17

var checks := 0
var failures: PackedStringArray = PackedStringArray()

func _ready() -> void:
	print("=== WorldWeather regression ===")
	var environment_node := WorldEnvironment.new()
	environment_node.name = "WorldEnvironment"
	environment_node.environment = Environment.new()
	environment_node.environment.ambient_light_energy = 0.8
	environment_node.environment.ambient_light_color = Color("#b8c9dc")
	add_child(environment_node)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_energy = 1.4
	add_child(sun)
	var road := MeshInstance3D.new()
	road.name = "RoadNS"
	var road_mesh := PlaneMesh.new()
	road.mesh = road_mesh
	var asphalt := StandardMaterial3D.new()
	asphalt.roughness = 0.82
	asphalt.metallic = 0.02
	road.material_override = asphalt
	add_child(road)
	var weather = WeatherScript.new()
	weather.name = "WorldWeather"
	weather.world_environment_path = NodePath("../WorldEnvironment")
	weather.sun_path = NodePath("../Sun")
	weather.transition_enabled = false
	add_child(weather)
	await get_tree().process_frame

	_expect(weather.current_weather == WeatherScript.Weather.CLEAR, "clear is the default weather")
	_expect(weather.get_node_or_null("RainParticles") is GPUParticles3D, "rain emitter is created as a GPU particle system")
	_expect(not (weather.get_node("RainParticles") as GPUParticles3D).emitting, "rain emitter is idle in clear weather")
	_expect(is_equal_approx(sun.light_energy, 1.4), "clear weather preserves baseline sunlight")
	weather.set_weather(WeatherScript.Weather.CLOUDY, true)
	_expect(weather.get_weather_name() == &"cloudy", "cloudy weather state is reported")
	_expect(sun.light_energy < 1.4, "clouds reduce direct sunlight")
	_expect(environment_node.environment.fog_enabled, "cloudy atmosphere enables light haze")
	weather.set_weather(WeatherScript.Weather.FOG, true)
	_expect(environment_node.environment.fog_density > 0.001, "fog state applies dense atmospheric fog")
	_expect(sun.light_energy < 1.4 * 0.5, "fog reduces direct sunlight")
	weather.set_weather(WeatherScript.Weather.RAIN, true)
	_expect(weather.get_weather_name() == &"rain", "rain weather state is reported")
	_expect((weather.get_node("RainParticles") as GPUParticles3D).emitting, "rain enables visible precipitation emission")
	_expect((road.material_override as StandardMaterial3D).roughness < 0.4, "rain makes existing asphalt strongly wet and smoother")
	_expect(environment_node.environment.ambient_light_energy < 0.8, "rain darkens ambient lighting")
	weather.set_weather(WeatherScript.Weather.CLEAR, true)
	_expect(is_equal_approx(environment_node.environment.ambient_light_energy, 0.8)
		and is_equal_approx(sun.light_energy, 1.4) and not environment_node.environment.fog_enabled, "clear weather restores baseline lighting and fog state")
	_expect(is_equal_approx((road.material_override as StandardMaterial3D).roughness, 0.82), "clear weather restores dry asphalt roughness")
	var late_road := MeshInstance3D.new()
	late_road.name = "RoadEW"
	late_road.mesh = PlaneMesh.new()
	var late_asphalt := StandardMaterial3D.new()
	late_asphalt.roughness = 0.75
	late_road.material_override = late_asphalt
	weather.set_weather(WeatherScript.Weather.RAIN, true)
	add_child(late_road)
	_expect((late_road.material_override as StandardMaterial3D).roughness < 0.4, "new streamed road surfaces inherit active rain wetness")
	weather.set_weather(WeatherScript.Weather.CLEAR, true)
	_expect(is_equal_approx((late_road.material_override as StandardMaterial3D).roughness, 0.75), "new streamed road surfaces restore their own dry baseline")

	print("[weather] checks=%d/%d failures=%d" % [checks, EXPECTED_CHECKS, failures.size()])
	for failure in failures:
		print("[weather] FAIL %s" % failure)
	print("RESULT: %s" % ("PASS" if failures.is_empty() and checks == EXPECTED_CHECKS else "FAIL"))
	get_tree().quit(0 if failures.is_empty() and checks == EXPECTED_CHECKS else 1)

func _expect(condition: bool, label: String) -> void:
	checks += 1
	print("[weather] %s %s" % ["PASS" if condition else "FAIL", label])
	if not condition:
		failures.append(label)
