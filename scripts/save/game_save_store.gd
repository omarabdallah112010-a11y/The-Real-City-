extends RefCounted
class_name GameSaveStore

## Versioned, slot-based local save storage. This service owns only file
## persistence; gameplay systems supply and restore their own payload data.
const SCHEMA_VERSION := 1
const DEFAULT_ROOT := "user://saves"


var root_path: String


func _init(p_root_path: String = DEFAULT_ROOT) -> void:
	root_path = p_root_path


func save_slot(slot_id: String, payload: Dictionary) -> Dictionary:
	if not _valid_slot_id(slot_id):
		return {"ok": false, "error": "invalid_slot_id"}
	if not _ensure_root():
		return {"ok": false, "error": "save_directory_unavailable"}
	var target := _slot_path(slot_id)
	var temporary := target + ".tmp"
	var document := {
		"schema_version": SCHEMA_VERSION,
		"saved_at_unix": int(Time.get_unix_time_from_system()),
		"payload": payload.duplicate(true),
	}
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return {"ok": false, "error": "temporary_file_open_failed"}
	file.store_string(JSON.stringify(document))
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temporary))
		return {"ok": false, "error": "write_failed"}
	var rename_error := DirAccess.rename_absolute(
		ProjectSettings.globalize_path(temporary),
		ProjectSettings.globalize_path(target)
	)
	if rename_error != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temporary))
		return {"ok": false, "error": "commit_failed"}
	return {"ok": true, "slot_id": slot_id, "saved_at_unix": document["saved_at_unix"]}


func load_slot(slot_id: String) -> Dictionary:
	if not _valid_slot_id(slot_id):
		return {"ok": false, "error": "invalid_slot_id"}
	var path := _slot_path(slot_id)
	if not FileAccess.file_exists(path):
		return {"ok": false, "error": "slot_not_found"}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"ok": false, "error": "slot_unreadable"}
	var raw := file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(raw)
	if not parsed is Dictionary:
		return {"ok": false, "error": "invalid_save_document"}
	var document: Dictionary = parsed
	if int(document.get("schema_version", -1)) != SCHEMA_VERSION:
		return {"ok": false, "error": "unsupported_schema_version"}
	if not document.get("payload") is Dictionary:
		return {"ok": false, "error": "invalid_payload"}
	return {
		"ok": true,
		"slot_id": slot_id,
		"payload": document["payload"].duplicate(true),
		"saved_at_unix": int(document.get("saved_at_unix", 0)),
	}


func list_slots() -> Array[String]:
	var slots: Array[String] = []
	var directory := DirAccess.open(root_path)
	if directory == null:
		return slots
	directory.list_dir_begin()
	var entry := directory.get_next()
	while not entry.is_empty():
		if not directory.current_is_dir() and entry.ends_with(".json"):
			var slot_id := entry.trim_suffix(".json")
			if _valid_slot_id(slot_id):
				slots.append(slot_id)
		entry = directory.get_next()
	directory.list_dir_end()
	slots.sort()
	return slots


func delete_slot(slot_id: String) -> Dictionary:
	if not _valid_slot_id(slot_id):
		return {"ok": false, "error": "invalid_slot_id"}
	var path := _slot_path(slot_id)
	if not FileAccess.file_exists(path):
		return {"ok": false, "error": "slot_not_found"}
	var error := DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	return {"ok": error == OK, "error": "" if error == OK else "delete_failed"}


func _valid_slot_id(slot_id: String) -> bool:
	if slot_id.is_empty() or slot_id.length() > 32:
		return false
	for index in range(slot_id.length()):
		var code := slot_id.unicode_at(index)
		var allowed := (code >= 48 and code <= 57) or (code >= 65 and code <= 90) \
			or (code >= 97 and code <= 122) or code == 45 or code == 95
		if not allowed:
			return false
	return true


func _slot_path(slot_id: String) -> String:
	return root_path.path_join(slot_id + ".json")


func _ensure_root() -> bool:
	var absolute := ProjectSettings.globalize_path(root_path)
	return DirAccess.make_dir_recursive_absolute(absolute) == OK or DirAccess.dir_exists_absolute(absolute)
