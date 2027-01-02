extends Node3D

const Geo := preload("res://scripts/world/geo_project.gd")
const RootScript := preload("res://scripts/world/world_root.gd")

const EXPECTED_LON := 29.9187
const EXPECTED_LAT := 31.2001

var checks := 0
var failures: PackedStringArray = PackedStringArray()

func _ready() -> void:
	print("=== Alexandria default spawn regression ===")
	var world = RootScript.new()
	world.name = "WorldRoot"
	add_child(world)
	await get_tree().process_frame

	var actual := Geo.world_to_lonlat(world.spawn_point)
	_check("default spawn longitude is central Alexandria",
		absf(actual.x - EXPECTED_LON) < 0.00001, "lon=%.5f" % actual.x)
	_check("default spawn latitude is central Alexandria",
		absf(actual.y - EXPECTED_LAT) < 0.00001, "lat=%.5f" % actual.y)
	_check("default spawn lies inside the Egypt boundary",
		world.boundary != null and world.boundary.contains_lonlat(actual.x, actual.y),
		"boundary_loaded=%s" % str(world.boundary != null))
	_check("world data loaded without boundary failure",
		not world.load_report.is_empty() and not world.load_report[0].contains("FAILED"),
		"; ".join(world.load_report))
	var weather = world.get_node_or_null("WorldWeather")
	_check("world root attaches the weather presentation controller", weather != null)
	_check("weather controller resolves the live sky and sun", weather != null and weather._environment_node != null and weather._sun != null)
	var police = world.get_node_or_null("PoliceSystem")
	_check("world root owns the police wanted system", police != null)
	world.report_police_incident(1, 1)
	_check("world root forwards gameplay reports to police", police != null and police.wanted_level == 1)
	if police != null:
		police.set_wanted_level(0)

	var player := CharacterBody3D.new()
	player.name = "Player"
	add_child(player)
	world.attach_player(player)
	var population = world.get_node_or_null("NPCPopulation")
	_check("world root creates its pedestrian population director", population != null)
	_check("world root connects the spawned player to pedestrian population", population != null and population.player == player)
	_check("world streamer and pedestrian population share the player", world.streamer != null and world.streamer.player == player and population != null and population.player == player)

	print("checks=%d failures=%d" % [checks, failures.size()])
	for failure in failures:
		print("FAILED: " + failure)
	print("RESULT: %s" % ("PASS" if failures.is_empty() else "FAIL"))
	get_tree().quit(0 if failures.is_empty() else 1)

func _check(label: String, passed: bool, detail: String = "") -> void:
	checks += 1
	print("[%s] %s %s" % ["PASS" if passed else "FAIL", label, detail])
	if not passed:
		failures.append(label)
