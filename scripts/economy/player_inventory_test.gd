extends SceneTree

const Inventory = preload("res://scripts/economy/player_inventory.gd")
var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var inventory = Inventory.new()
	_check(inventory.get_quantity("water") == 0, "inventory starts empty")
	_check(bool(inventory.add_item("water", 3).get("ok", false)), "valid item stack is added")
	_check(inventory.get_quantity("water") == 3, "item quantity is updated")
	_check(not bool(inventory.add_item("../water", 1).get("ok", true)), "path-like item IDs are rejected")
	_check(not bool(inventory.add_item("bread", 0).get("ok", true)), "zero item quantity is rejected")
	_check(not bool(inventory.remove_item("water", 4).get("ok", true)), "inventory cannot remove more than owned")
	_check(inventory.get_quantity("water") == 3, "failed removal leaves inventory unchanged")
	_check(bool(inventory.remove_item("water", 1).get("ok", false)), "valid item removal succeeds")
	_check(inventory.get_quantity("water") == 2, "item removal decrements quantity")
	var copy: Dictionary = inventory.get_items()
	copy["water"] = 99
	_check(inventory.get_quantity("water") == 2, "inventory getter returns a defensive copy")
	var saved: Dictionary = inventory.to_save_data()
	var restored = Inventory.new()
	_check(restored.load_save_data(saved), "inventory save data restores")
	_check(restored.get_quantity("water") == 2, "inventory quantity round-trips")
	var invalid := saved.duplicate(true)
	invalid["items"]["water"] = -1
	_check(not restored.load_save_data(invalid) and restored.get_quantity("water") == 2,
		"negative saved quantity is rejected without changing live inventory")
	invalid = saved.duplicate(true)
	invalid["items"]["water"] = "two"
	_check(not restored.load_save_data(invalid) and restored.get_quantity("water") == 2,
		"non-integer saved quantity is rejected")
	var capped = Inventory.new()
	_check(bool(capped.add_item("snack", Inventory.MAX_STACK).get("ok", false)),
		"maximum stack can be stored")
	_check(not bool(capped.add_item("snack", 1).get("ok", true)),
		"stack overflow is rejected")
	print("[inventory] %d checks, %d failures" % [checks, failures.size()])
	for failure in failures:
		push_error("[inventory] " + failure)
	quit(0 if failures.is_empty() else 1)


func _check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("[inventory] ok   " + label)
	else:
		failures.append(label)
		print("[inventory] FAIL " + label)
