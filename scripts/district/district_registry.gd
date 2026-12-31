class_name DistrictRegistry
extends RefCounted

## Maps a world tile to an authored district. A tile listed here is built by
## DistrictBuilder instead of the generic tile generator, and the streamer loads
## it even if its centre falls on water (harbours, corniches).

const INDEX_PATH := "res://world/districts/index.json"

var by_tile: Dictionary = {}
var load_errors: PackedStringArray = PackedStringArray()


func load_all() -> bool:
	by_tile.clear()
	load_errors.clear()
	if not FileAccess.file_exists(INDEX_PATH):
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(INDEX_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		load_errors.append("could not parse %s" % INDEX_PATH)
		return false
	var entries: Array = parsed.get("districts", [])
	for entry in entries:
		var tile: Array = entry.get("tile", [])
		if tile.size() != 2:
			load_errors.append("district %s has no tile" % str(entry.get("id", "?")))
			continue
		var path := String(entry.get("file", ""))
		if not FileAccess.file_exists(path):
			load_errors.append("missing %s" % path)
			continue
		var district: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if typeof(district) != TYPE_DICTIONARY:
			load_errors.append("could not parse %s" % path)
			continue
		var coords := Vector2i(int(tile[0]), int(tile[1]))
		by_tile[coords] = district
	return not by_tile.is_empty()


func has_tile(coords: Vector2i) -> bool:
	return by_tile.has(coords)


func district_for(coords: Vector2i) -> Dictionary:
	return by_tile.get(coords, {})


func ids() -> PackedStringArray:
	var out := PackedStringArray()
	for coords in by_tile.keys():
		out.append(String(by_tile[coords].get("id", "?")))
	return out
