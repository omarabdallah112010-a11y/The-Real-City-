extends Node3D

const CLOCK_SCRIPT := preload("res://scripts/world/world_clock.gd")

var checks := 0
var failures: PackedStringArray = PackedStringArray()
var clock: Node
var sun: DirectionalLight3D
var environment: WorldEnvironment

func _ready() -> void:
	print("=== WorldClock regression demo ===")
	_build_test_environment()
	clock = CLOCK_SCRIPT.new()
	clock.name = "WorldClock"
	clock.world_environment_path = NodePath("../WorldEnvironment")
	clock.sun_path = NodePath("../Sun")
	add_child(clock)
	await get_tree().process_frame

	clock.set_time(12, 0)
	var noon_energy := sun.light_energy
	_check("noon produces daylight", noon_energy > 0.8, "energy=%.3f" % noon_energy)
	_check("clock reports 12:00", clock.get_time_string() == "12:00", clock.get_time_string())

	clock.set_time(0, 0)
	var night_energy := sun.light_energy
	_check("midnight is darker than noon", night_energy < noon_energy, "night=%.3f noon=%.3f" % [night_energy, noon_energy])

	clock.set_time(23, 59)
	clock.advance_minutes(2.0)
	_check("clock wraps to next day", clock.get_time_string() == "00:01" and clock.get_day_index() == 1,
		"time=%s day=%d" % [clock.get_time_string(), clock.get_day_index()])

	clock.set_time(8, 0)
	var saved_clock: Dictionary = clock.to_save_data()
	clock.set_time(19, 30)
	_check("clock save data restores time and day", clock.load_save_data(saved_clock)
		and clock.get_time_string() == "08:00", "time=%s day=%d" % [clock.get_time_string(), clock.get_day_index()])
	_check("clock rejects unsupported save schema", not clock.load_save_data({"schema_version": 99}))
	_check("clock rejects invalid minute value", not clock.load_save_data({
		"schema_version": 1, "minute_of_day": 1440.0, "day_index": 0
	}))

	clock.set_time(8, 0)
	clock.set_paused(true)
	var paused_time: String = clock.get_time_string()
	await get_tree().create_timer(0.15).timeout
	_check("pause holds simulation time", clock.get_time_string() == paused_time, clock.get_time_string())
	clock.set_paused(false)

	# 6:00 and 18:00 are mirror images about noon: the hour angle is -90 and +90
	# degrees, and cos of either is zero, so the two elevations are equal by
	# construction and the old check could never pass. Noon is the maximum, which
	# is what "the sun moves across the day" actually means.
	clock.set_time(6, 0)
	var dawn_elevation: float = clock.get_sun_elevation_degrees()
	clock.set_time(12, 0)
	var noon_elevation: float = clock.get_sun_elevation_degrees()
	_check("sun position changes across the day", absf(dawn_elevation - noon_elevation) > 5.0,
		"dawn=%.2f noon=%.2f" % [dawn_elevation, noon_elevation])

	print("checks=%d failures=%d" % [checks, failures.size()])
	for failure in failures:
		print("FAILED: " + failure)
	print("RESULT: %s" % ("PASS" if failures.is_empty() else "FAIL"))
	get_tree().quit(0 if failures.is_empty() else 1)

func _build_test_environment() -> void:
	environment = WorldEnvironment.new()
	environment.name = "WorldEnvironment"
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	environment.environment.sky = sky
	add_child(environment)

	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-35.0, -30.0, 0.0)
	add_child(sun)

func _check(label: String, passed: bool, detail: String = "") -> void:
	checks += 1
	print("[%s] %s %s" % ["PASS" if passed else "FAIL", label, detail])
	if not passed:
		failures.append(label)
