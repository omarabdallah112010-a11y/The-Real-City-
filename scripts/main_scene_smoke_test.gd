extends SceneTree

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var checks := 0
	var store = preload("res://scripts/save/game_save_store.gd").new()
	if store.list_slots().has("autosave"):
		store.delete_slot("autosave")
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
	assert(game.get("save_coordinator") != null, "Main scene creates the session save coordinator")
	checks += 1
	var autosave_timer = game.get("autosave_timer")
	assert(autosave_timer != null and is_equal_approx(autosave_timer.wait_time, 60.0)
		and autosave_timer.is_stopped() == false, "Main scene starts the 60-second autosave timer")
	checks += 1
	assert(world != null and world.get("boundary") != null and world.boundary.loaded, "WorldRoot loads the Egypt boundary")
	checks += 1
	assert(player != null and player.get_node_or_null("Smartphone") != null, "Player creates the in-game smartphone")
	checks += 1
	assert(player != null and player.get_node_or_null("CameraOrbit/OrbitCamera") != null, "Player creates the gameplay camera")
	checks += 1

	# Exercise the real launch-scene integration, not only the save service.
	var wallet_credit: Dictionary = player.call("add_wallet_funds", 500, "smoke-test grant")
	assert(bool(wallet_credit.get("ok", false)), "Main scene player wallet accepts a test credit")
	checks += 1
	var saved_wallet_balance := int(player.call("get_wallet_balance"))
	var inventory_credit: Dictionary = player.call("add_inventory_item", "water", 3)
	assert(bool(inventory_credit.get("ok", false)), "Main scene player inventory accepts a test item")
	checks += 1
	var saved_water_quantity := int(player.call("get_inventory_quantity", "water"))
	var saved_position: Vector3 = player.global_position
	var saved_rotation: Vector3 = player.global_rotation
	game._save_session()
	assert(store.list_slots().has("autosave"), "Main scene writes its autosave slot")
	checks += 1
	player.global_position += Vector3(18.0, 0.0, 12.0)
	player.global_rotation.y += 0.5
	player.call("spend_wallet_funds", 100, "smoke-test debit")
	player.call("remove_inventory_item", "water", 2)
	game._restore_session()
	assert(player.global_position.distance_to(saved_position) < 0.01
		and absf(wrapf(player.global_rotation.y - saved_rotation.y, -PI, PI)) < 0.001,
		"Main scene restores the saved player transform")
	checks += 1
	assert(int(player.call("get_wallet_balance")) == saved_wallet_balance,
		"Main scene restores the player's saved wallet balance")
	checks += 1
	assert(int(player.call("get_inventory_quantity", "water")) == saved_water_quantity,
		"Main scene restores the player's saved inventory")
	checks += 1
	store.delete_slot("autosave")

	print("Main scene smoke regression: %d checks, 0 failures" % checks)
	print("RESULT: PASS")
	game.queue_free()
	quit(0)
