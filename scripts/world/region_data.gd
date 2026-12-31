class_name RegionData
extends RefCounted

## Region metadata for the whole country, loaded from world/regions/*.json.
##
## Regions are plain data, never baked into a scene: a designer can add a
## region by dropping a JSON file in world/regions and listing it in index.json.
## For now each region is a lon/lat rectangle plus an anchor city, a biome and
## generator hints. Priority order in index.json decides overlaps; a position
## outside every rectangle falls back to the nearest anchor.

const Geo := preload("res://scripts/world/geo_project.gd")

const REGION_DIR := "res://world/regions"
const INDEX_PATH := "res://world/regions/index.json"

var regions: Array = []        ## Array[Dictionary], in priority order
var loaded := false
var load_errors: PackedStringArray = PackedStringArray()


func load_all() -> bool:
	regions.clear()
	load_errors.clear()
	if not FileAccess.file_exists(INDEX_PATH):
		load_errors.append("missing %s" % INDEX_PATH)
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(INDEX_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		load_errors.append("could not parse %s" % INDEX_PATH)
		return false
	var ids: Array = parsed.get("regions", [])
	for id in ids:
		var path := "%s/%s.json" % [REGION_DIR, String(id)]
		if not FileAccess.file_exists(path):
			load_errors.append("missing %s" % path)
			continue
		var region: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if typeof(region) != TYPE_DICTIONARY:
			load_errors.append("could not parse %s" % path)
			continue
		regions.append(_prepare(region))
	loaded = not regions.is_empty()
	return loaded


func _prepare(region: Dictionary) -> Dictionary:
	var prepared := region.duplicate(true)
	var bounds: Dictionary = prepared.get("bounds_lonlat", {})
	var anchor: Dictionary = prepared.get("anchor_lonlat", {})
	var min_lon: float = float(bounds.get("min_lon", 0.0))
	var min_lat: float = float(bounds.get("min_lat", 0.0))
	var max_lon: float = float(bounds.get("max_lon", 0.0))
	var max_lat: float = float(bounds.get("max_lat", 0.0))
	prepared["_min"] = Geo.lonlat_to_world(min_lon, max_lat)
	prepared["_max"] = Geo.lonlat_to_world(max_lon, min_lat)
	prepared["_anchor"] = Geo.lonlat_to_world(float(anchor.get("lon", 0.0)), float(anchor.get("lat", 0.0)))
	return prepared


## Region that owns a world position. First rectangle that contains it wins;
## otherwise the region whose anchor is nearest.
func region_for_world(pos: Vector3) -> Dictionary:
	if regions.is_empty():
		return {}
	var p := Vector2(pos.x, pos.z)
	for region in regions:
		var lo: Vector2 = region["_min"]
		var hi: Vector2 = region["_max"]
		if p.x >= lo.x and p.x <= hi.x and p.y >= lo.y and p.y <= hi.y:
			return region
	var best: Dictionary = {}
	var best_distance := INF
	for region in regions:
		var anchor: Vector2 = region["_anchor"]
		var distance := anchor.distance_squared_to(p)
		if distance < best_distance:
			best_distance = distance
			best = region
	return best


func region_for_lonlat(lon: float, lat: float) -> Dictionary:
	return region_for_world(Geo.lonlat_to_world3(lon, lat))


func ids() -> PackedStringArray:
	var out := PackedStringArray()
	for region in regions:
		out.append(String(region.get("id", "?")))
	return out
