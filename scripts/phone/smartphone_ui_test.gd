extends SceneTree

class MockClock extends Node:
	signal time_changed(hour: int, minute: int, day_index: int)

	func get_time_string() -> String:
		return "08:00"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var checks := 0
	var root := Node3D.new()
	root.name = "TestRoot"
	get_root().add_child(root)

	var clock := MockClock.new()
	clock.name = "WorldClock"
	root.add_child(clock)

	var player := CharacterBody3D.new()
	player.name = "Player"
	player.set_script(load("res://scripts/player.gd"))
	root.add_child(player)

	await process_frame
	await process_frame

	var phone := player.get_node_or_null("Smartphone")
	assert(phone != null, "Player creates the in-game smartphone")
	checks += 1
	assert(phone.get("_clock") == clock, "Smartphone resolves the sibling WorldClock")
	checks += 1
	assert(phone.get("_clock_label").text == "08:00", "Smartphone displays the connected game time")
	checks += 1

	print("Smartphone UI regression: %d checks, 0 failures" % checks)
	print("RESULT: PASS")
	root.queue_free()
	quit(0)
