extends SceneTree

const Store = preload("res://scripts/save/game_save_store.gd")
const TEST_ROOT := "user://game_save_store_test"
var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var store = Store.new(TEST_ROOT)
	_cleanup(store)
	var payload := {
		"player": {"position": [12.5, 0.0, -8.0], "cash": 275},
		"world": {"day": 3, "minute": 510},
		"inventory": ["water", "notebook"],
	}
	var saved: Dictionary = store.save_slot("slot_1", payload)
	_check(bool(saved.get("ok", false)), "save writes a valid slot")
	var loaded: Dictionary = store.load_slot("slot_1")
	_check(bool(loaded.get("ok", false)), "saved slot loads")
	_check(_variant_equal(loaded.get("payload", {}), payload), "payload round-trips without data loss")
	_check(int(loaded.get("saved_at_unix", 0)) > 0, "save records a timestamp")
	payload["player"]["cash"] = 0
	_check(int(loaded.get("payload", {}).get("player", {}).get("cash", -1)) == 275,
		"loaded payload is a defensive deep copy")
	_check(not bool(store.save_slot("../escape", {}).get("ok", true)),
		"slot traversal is rejected")
	_check(not bool(store.load_slot("../escape").get("ok", true)),
		"invalid slot cannot be loaded")
	var slots := store.list_slots()
	_check(slots == ["slot_1"], "slot listing is sorted and excludes temporary files")
	var updated_payload := {"player": {"cash": 640}, "world": {"minute": 720}}
	var updated_save: Dictionary = store.save_slot("slot_1", updated_payload)
	var updated_load: Dictionary = store.load_slot("slot_1")
	_check(bool(updated_save.get("ok", false))
		and _variant_equal(updated_load.get("payload", {}), updated_payload),
		"existing slot is atomically replaced with updated data")
	_check(not bool(store.load_slot("missing").get("ok", true)), "missing slot reports a clear result")
	var file := FileAccess.open(TEST_ROOT.path_join("broken.json"), FileAccess.WRITE)
	file.store_string("{not json")
	file.close()
	_check(not bool(store.load_slot("broken").get("ok", true)), "corrupt JSON is rejected")
	_check(bool(store.delete_slot("slot_1").get("ok", false)), "slot can be deleted")
	_check(not bool(store.load_slot("slot_1").get("ok", true)), "deleted slot is no longer loadable")
	_check(not bool(store.delete_slot("slot_1").get("ok", true)), "deleting a missing slot is reported")
	_cleanup(store)
	print("[save] %d checks, %d failures" % [checks, failures.size()])
	for failure in failures:
		push_error("[save] " + failure)
	quit(0 if failures.is_empty() else 1)


func _cleanup(store) -> void:
	for slot_id in store.list_slots():
		store.delete_slot(slot_id)
	var absolute := ProjectSettings.globalize_path(TEST_ROOT)
	if DirAccess.dir_exists_absolute(absolute):
		DirAccess.remove_absolute(absolute)


func _variant_equal(a: Variant, b: Variant) -> bool:
	if (a is int or a is float) and (b is int or b is float):
		return is_equal_approx(float(a), float(b))
	if a is Dictionary and b is Dictionary:
		if a.size() != b.size():
			return false
		for key in a:
			if not b.has(key) or not _variant_equal(a[key], b[key]):
				return false
		return true
	if a is Array and b is Array:
		if a.size() != b.size():
			return false
		for index in range(a.size()):
			if not _variant_equal(a[index], b[index]):
				return false
		return true
	return a == b


func _check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("[save] ok   " + label)
	else:
		failures.append(label)
		print("[save] FAIL " + label)
