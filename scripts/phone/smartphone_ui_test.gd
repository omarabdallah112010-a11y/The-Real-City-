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

	var wallet_credit: Dictionary = player.add_wallet_funds(1200, "اختبار دخل")
	assert(bool(wallet_credit.get("ok", false)), "Player wallet accepts a valid credit")
	checks += 1
	phone.call("_show_wallet")
	await process_frame
	var wallet_content: VBoxContainer = phone.get("_content")
	var wallet_text := ""
	for child in wallet_content.get_children():
		if child is Label:
			wallet_text += child.text + "\\n"
	assert(wallet_text.contains("1,200 جنيه مصري"),
		"Wallet page displays the player's authoritative balance")
	checks += 1
	assert(wallet_text.contains("اختبار دخل"),
		"Wallet page displays the latest real ledger transaction")
	checks += 1

	print("Smartphone UI regression: %d checks, 0 failures" % checks)
	print("RESULT: PASS")
	root.queue_free()
	quit(0)
