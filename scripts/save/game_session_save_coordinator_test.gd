extends SceneTree

const CoordinatorScript := preload("res://scripts/save/game_session_save_coordinator.gd")
const StoreScript := preload("res://scripts/save/game_save_store.gd")
const ROOT := "user://game_session_save_coordinator_test"

class FakePlayer:
	extends Node3D
	var activity := {"running": {"level": 4, "minutes": 85}}
	var reject_activity_load := false
	var wallet_state := {"version": 1, "balance": 3500, "transactions": []}
	var reject_wallet_load := false
	var inventory_state := {"version": 1, "items": {"water": 2}}
	var reject_inventory_load := false

	func get_inventory_save_data() -> Dictionary:
		return inventory_state.duplicate(true)

	func load_inventory_save_data(data: Dictionary) -> bool:
		inventory_state = data.duplicate(true)
		return not reject_inventory_load

	func get_wallet_save_data() -> Dictionary:
		return wallet_state.duplicate(true)

	func load_wallet_save_data(data: Dictionary) -> bool:
		wallet_state = data.duplicate(true)
		return not reject_wallet_load

	func get_activity_progression_save_data() -> Dictionary:
		return activity.duplicate(true)

	func load_activity_progression_save_data(data: Dictionary) -> bool:
		activity = data.duplicate(true)
		if reject_activity_load:
			return false
		return true


class FakeClock:
	extends Node
	var state := {"schema_version": 1, "minute_of_day": 480.0, "day_index": 2, "day_of_year": 120, "run_clock": true, "time_scale": 1.0}

	func to_save_data() -> Dictionary:
		return state.duplicate(true)

	func load_save_data(data: Dictionary) -> bool:
		if int(data.get("schema_version", -1)) != 1:
			return false
		var minute := float(data.get("minute_of_day", -1.0))
		if not is_finite(minute) or minute < 0.0 or minute >= 1440.0:
			return false
		state = data.duplicate(true)
		return true


var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var store = StoreScript.new(ROOT)
	for slot in store.list_slots():
		store.delete_slot(slot)
	var coordinator = CoordinatorScript.new(store)
	var player := FakePlayer.new()
	var clock := FakeClock.new()
	root.add_child(player)
	root.add_child(clock)
	player.global_position = Vector3(10.5, 1.2, -44.0)
	player.global_rotation = Vector3(0.0, 1.1, 0.0)
	var saved := coordinator.save_session("autosave", player, clock)
	_check(bool(saved.get("ok", false)), "session save writes player and clock state")
	player.global_position = Vector3.ZERO
	player.global_rotation = Vector3.ZERO
	player.activity = {"running": {"level": 1, "minutes": 0}}
	clock.state["minute_of_day"] = 1100.0
	clock.state["day_index"] = 9
	var loaded := coordinator.load_session("autosave", player, clock)
	_check(bool(loaded.get("ok", false)), "session load succeeds")
	_check(player.global_position.distance_to(Vector3(10.5, 1.2, -44.0)) < 0.001,
		"player position is restored")
	_check(absf(player.global_rotation.y - 1.1) < 0.001, "player rotation is restored")
	_check(int(player.activity["running"]["level"]) == 4
		and int(player.activity["running"]["minutes"]) == 85, "activity progression is restored")
	_check(int(player.wallet_state.get("balance", -1)) == 3500, "player wallet balance is restored")
	_check(int(player.inventory_state["items"].get("water", 0)) == 2,
		"player inventory is restored with the session")

	# Version-one saves created before the wallet field existed remain loadable.
	player.wallet_state = {"version": 1, "balance": 1234, "transactions": []}
	var legacy_payload := {
		"session_schema_version": 1,
		"player": {
			"position": [5.0, 1.0, -5.0],
			"rotation": [0.0, 0.2, 0.0],
			"activity_progression": player.get_activity_progression_save_data(),
		},
		"world_clock": clock.to_save_data(),
	}
	store.save_slot("legacy_without_wallet", legacy_payload)
	var legacy_result := coordinator.load_session("legacy_without_wallet", player, clock)
	_check(bool(legacy_result.get("ok", false)), "legacy session without wallet data remains loadable")
	_check(int(player.wallet_state.get("balance", -1)) == 1234,
		"legacy session load preserves the current wallet when no wallet was saved")
	_check(int(player.inventory_state["items"].get("water", 0)) == 2,
		"legacy session load preserves inventory when no inventory was saved")
	_check(float(clock.state["minute_of_day"]) == 480.0
		and int(clock.state["day_index"]) == 2, "world clock is restored")
	_check(not bool(coordinator.load_session("../bad", player, clock).get("ok", true)),
		"invalid slot is rejected without applying state")

	# Malformed payloads must be rejected before any live session state changes.
	player.global_position = Vector3(7.0, 8.0, 9.0)
	clock.state["minute_of_day"] = 615.0
	var invalid_transform_payload := {
		"session_schema_version": 1,
		"player": {"position": [1.0, 2.0], "rotation": [0.0, 0.0, 0.0],
			"activity_progression": {}},
		"world_clock": clock.to_save_data(),
	}
	store.save_slot("invalid_transform", invalid_transform_payload)
	var invalid_transform_result := coordinator.load_session("invalid_transform", player, clock)
	_check(not bool(invalid_transform_result.get("ok", true)),
		"malformed player transform is rejected")
	_check(player.global_position == Vector3(7.0, 8.0, 9.0)
		and float(clock.state["minute_of_day"]) == 615.0,
		"malformed player transform leaves live session unchanged")

	var invalid_clock_payload := {
		"session_schema_version": 1,
		"player": {"position": [1.0, 2.0, 3.0], "rotation": [0.0, 0.0, 0.0],
			"activity_progression": {}},
		"world_clock": {"schema_version": 1, "minute_of_day": 1440.0, "day_index": 0},
	}
	store.save_slot("invalid_clock", invalid_clock_payload)
	var invalid_clock_result := coordinator.load_session("invalid_clock", player, clock)
	_check(not bool(invalid_clock_result.get("ok", true)),
		"out-of-range world clock is rejected")
	_check(player.global_position == Vector3(7.0, 8.0, 9.0)
		and float(clock.state["minute_of_day"]) == 615.0,
		"malformed world clock leaves live session unchanged")

	# Simulate a component that mutates before reporting a restore failure.
	player.reject_activity_load = true
	player.activity = {"running": {"level": 7, "minutes": 210}}
	player.global_position = Vector3(31.0, 4.0, -8.0)
	player.global_rotation = Vector3(0.0, 0.7, 0.0)
	clock.state["minute_of_day"] = 725.0
	var rejected_activity_payload := {
		"session_schema_version": 1,
		"player": {"position": [100.0, 2.0, 100.0], "rotation": [0.0, 2.0, 0.0],
			"activity_progression": {"reject": true}},
		"world_clock": {"schema_version": 1, "minute_of_day": 900.0, "day_index": 12},
	}
	store.save_slot("rejected_activity", rejected_activity_payload)
	var rejected_activity_result := coordinator.load_session("rejected_activity", player, clock)
	_check(not bool(rejected_activity_result.get("ok", true)),
		"activity restore failure rejects the session load")
	_check(player.global_position == Vector3(31.0, 4.0, -8.0)
		and absf(player.global_rotation.y - 0.7) < 0.001,
		"failed activity restore rolls player transform back")
	_check(player.activity == {"running": {"level": 7, "minutes": 210}},
		"failed activity restore rolls progression back")
	_check(float(clock.state["minute_of_day"]) == 725.0
		and int(clock.state["day_index"]) == 2,
		"failed activity restore rolls world clock back")
	player.reject_activity_load = false

	# Wallet rejection must also roll back already-applied clock and skill state.
	player.reject_wallet_load = true
	player.wallet_state = {"version": 1, "balance": 777, "transactions": []}
	player.activity = {"running": {"level": 6, "minutes": 160}}
	player.global_position = Vector3(12.0, 3.0, -6.0)
	clock.state["minute_of_day"] = 830.0
	var rejected_wallet_payload := {
		"session_schema_version": 1,
		"player": {
			"position": [200.0, 2.0, 200.0],
			"rotation": [0.0, 1.5, 0.0],
			"activity_progression": {},
			"wallet": {"version": 1, "balance": 9900, "transactions": []},
		},
		"world_clock": {"schema_version": 1, "minute_of_day": 1000.0, "day_index": 20},
	}
	store.save_slot("rejected_wallet", rejected_wallet_payload)
	var rejected_wallet_result := coordinator.load_session("rejected_wallet", player, clock)
	_check(not bool(rejected_wallet_result.get("ok", true)), "wallet restore failure rejects session load")
	_check(int(player.wallet_state.get("balance", -1)) == 777,
		"failed wallet restore rolls wallet balance back")
	_check(player.activity == {"running": {"level": 6, "minutes": 160}}
		and float(clock.state["minute_of_day"]) == 830.0
		and int(clock.state["day_index"]) == 2,
		"failed wallet restore rolls activity and clock back")
	_check(player.global_position == Vector3(12.0, 3.0, -6.0),
		"failed wallet restore rolls player transform back")
	player.reject_wallet_load = false

	# Inventory restore failure happens after clock, skills, and wallet were applied.
	player.reject_inventory_load = true
	player.wallet_state = {"version": 1, "balance": 456, "transactions": []}
	player.inventory_state = {"version": 1, "items": {"bread": 4}}
	player.activity = {"running": {"level": 3, "minutes": 45}}
	clock.state["minute_of_day"] = 940.0
	var rejected_inventory_payload := {
		"session_schema_version": 1,
		"player": {
			"position": [300.0, 2.0, 300.0],
			"rotation": [0.0, 1.8, 0.0],
			"activity_progression": {},
			"wallet": {"version": 1, "balance": 900, "transactions": []},
			"inventory": {"version": 1, "items": {"juice": 8}},
		},
		"world_clock": {"schema_version": 1, "minute_of_day": 1110.0, "day_index": 30},
	}
	store.save_slot("rejected_inventory", rejected_inventory_payload)
	var rejected_inventory_result := coordinator.load_session("rejected_inventory", player, clock)
	_check(not bool(rejected_inventory_result.get("ok", true)),
		"inventory restore failure rejects session load")
	_check(int(player.inventory_state["items"].get("bread", 0)) == 4
		and not player.inventory_state["items"].has("juice"),
		"failed inventory restore rolls inventory back")
	_check(int(player.wallet_state.get("balance", -1)) == 456
		and int(player.activity["running"]["level"]) == 3
		and float(clock.state["minute_of_day"]) == 940.0,
		"failed inventory restore rolls wallet, skills, and clock back")
	player.reject_inventory_load = false

	for slot in store.list_slots():
		store.delete_slot(slot)
	var absolute := ProjectSettings.globalize_path(ROOT)
	if DirAccess.dir_exists_absolute(absolute):
		DirAccess.remove_absolute(absolute)
	print("[session-save] %d checks, %d failures" % [checks, failures.size()])
	for failure in failures:
		push_error("[session-save] " + failure)
	quit(0 if failures.is_empty() else 1)


func _check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("[session-save] ok   " + label)
	else:
		failures.append(label)
		print("[session-save] FAIL " + label)
