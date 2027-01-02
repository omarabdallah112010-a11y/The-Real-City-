extends SceneTree

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var checks := 0
	var scene := load("res://scenes/main.tscn") as PackedScene
	assert(scene != null, "Main scene resource loads")
	checks += 1

	var game := scene.instantiate()
	get_root().add_child(game)
	await process_frame
	await process_frame
	await process_frame

	var world := game.get_node_or_null("WorldRoot")
	var player := game.get_node_or_null("Player")
	var clock := game.get_node_or_null("WorldClock")
	assert(world != null, "Main scene creates WorldRoot")
	checks += 1
	assert(player != null, "Main scene creates the player")
	checks += 1
	assert(clock != null, "Main scene creates WorldClock")
	checks += 1
	assert(world != null and world.get("boundary") != null and world.boundary.loaded, "WorldRoot loads the Egypt boundary")
	checks += 1
	assert(player != null and player.get_node_or_null("Smartphone") != null, "Player creates the in-game smartphone")
	checks += 1
	assert(player != null and player.get_node_or_null("CameraOrbit/OrbitCamera") != null, "Player creates the gameplay camera")
	checks += 1

	print("Main scene smoke regression: %d checks, 0 failures" % checks)
	print("RESULT: PASS")
	game.queue_free()
	quit(0)
