extends SceneTree

const CoordinatorScript := preload("res://scripts/save/game_session_save_coordinator.gd")
const StoreScript := preload("res://scripts/save/game_save_store.gd")
const ROOT := "user://game_session_save_coordinator_test"

class FakePlayer:
	extends Node3D
	var activity := {"running": {"level": 4, "minutes": 85}}

	func get_activity_progression_save_data() -> Dictionary:
		return activity.duplicate(true)

	func load_activity_progression_save_data(data: Dictionary) -> bool:
		activity = data.duplicate(true)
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
	_check(float(clock.state["minute_of_day"]) == 480.0
		and int(clock.state["day_index"]) == 2, "world clock is restored")
	_check(not bool(coordinator.load_session("../bad", player, clock).get("ok", true)),
		"invalid slot is rejected without applying state")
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
