extends SceneTree

## Headless checks for the district index and the registry that reads it.
##
##   godot --headless --path . -s res://scripts/district/registry_test.gd
##
## What it is for: a district may cover several tiles, and the streamer has to
## build one section per tile. If the registry hands out the whole district for
## every covered tile, the same geometry is built once per tile: duplicated draw
## calls nobody notices until a big district lands. So the checks here are about
## which tile resolves to what, not about how many districts were read.

const Registry := preload("res://scripts/district/district_registry.gd")
const Geo := preload("res://scripts/world/geo_project.gd")

const FIXTURE_INDEX := "user://fixture_index.json"
const FIXTURE_DISTRICT := "user://fixture_district.json"
const LEGACY_INDEX := "user://legacy_index.json"
const TILE := 1024.0
const MANIFEST_PATH := "res://world/osm/areas.json"

var checks := 0
var failures: PackedStringArray = PackedStringArray()


func _init() -> void:
	_check_real_index()
	_check_multi_tile_fixture()
	_check_section_sums()
	_check_cache()
	_check_format_two_still_loads()
	print("[registry] %d checks, %d failures" % [checks, failures.size()])
	for failure in failures:
		print("[registry] FAIL %s" % failure)
	print("[registry] %s" % ("PASS" if failures.is_empty() else "FAIL"))
	quit(0 if failures.is_empty() else 1)


func _ok(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("[registry] ok   %s" % label)
	else:
		failures.append(label)


## A tile district's id ends in _t<tx>_<tz>. The manifest counts them; this reads
## the same shape out of the id so the two can be compared.
func _is_tile_district(district_id: String) -> bool:
	var marker := district_id.rfind("_t")
	if marker <= 0 or marker + 2 >= district_id.length():
		return false
	var rest := district_id.substr(marker + 2)
	var parts := rest.split("_")
	if parts.size() != 2:
		return false
	for part in parts:
		var text := String(part)
		if text.is_empty():
			return false
		var start := 1 if text.begins_with("-") else 0
		if start >= text.length():
			return false
		for i in range(start, text.length()):
			if not "0123456789".contains(text[i]):
				return false
	return true


func _check_real_index() -> void:
	var registry = Registry.new()
	_ok(registry.load_all(), "the committed index loads")
	_ok(registry.load_errors.is_empty(), "the committed index loads without errors: %s" % str(registry.load_errors))
	# The world is a list of areas of 1 km tile districts, and the list is the
	# manifest written when each area was split. Counting from hard-coded city
	# prefixes was true when there were two cities and went stale the moment there
	# were ten - the world was right and the assertion was wrong, which is the
	# worst way for a test to fail. It counts from the manifest now, so city
	# number eleven needs no edit here.
	var manifest: Dictionary = {}
	if FileAccess.file_exists(MANIFEST_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
		if typeof(parsed) == TYPE_DICTIONARY:
			manifest = parsed.get("areas", {})
	var expected_tiles := 0
	for area in manifest.keys():
		expected_tiles += int(manifest[area].get("tile_count", 0))
	_ok(expected_tiles > 0, "the area manifest lists its tiles (%d)" % expected_tiles)
	var city := 0
	for district_id in registry.ids():
		if _is_tile_district(String(district_id)):
			city += 1
	_ok(city == expected_tiles, "every tile in the manifest has an indexed district (%d of %d)" % [city, expected_tiles])
	_ok(registry.ids().size() == city + 1, "the cities plus the one hand-run district left standing, and nothing else: %d" % registry.ids().size())
	_ok(registry.tiles_of("alexandria_corniche").is_empty(),
		"the authored corniche yields its tile to the city rather than drawing over it (%d)" % registry.tiles_of("alexandria_corniche").size())
	_ok(registry.tiles_of("alexandria_central").is_empty(),
		"the fully superseded hand-run district is out of the index (%d)" % registry.tiles_of("alexandria_central").size())
	_ok(registry.tiles_of("alexandria_sidigaber").size() > 0, "Sidi Gaber keeps the ground the city does not cover (%d tiles)" % registry.tiles_of("alexandria_sidigaber").size())
	for coords in registry.by_tile.keys():
		var section: Dictionary = registry.section_for(coords)
		_ok(not section.is_empty(), "the home tile %s resolves to a section" % str(coords))
		if not section.is_empty():
			var offset: Vector2 = section["offset_m"]
			var origin: Vector2 = section["origin_m"]
			var tile_centre := Vector2((float(coords.x) + 0.5) * TILE,
				(float(coords.y) + 0.5) * TILE)
			_ok((tile_centre - offset).distance_to(origin) <= 0.00001,
				"home section %s preserves the exact district origin (origin=%s offset=%s)" %
				[str(coords), str(origin), str(offset)])
			var covered := registry.tiles_of(String(section["id"])).size()
			_ok(covered >= 1, "district %s covers %d tile(s)" % [String(section["id"]), covered])


func _check_multi_tile_fixture() -> void:
	# A district 2048 m on a side, anchored inside one tile: it covers 2x2 tiles.
	var home := Vector2i(-87, -479)
	var district := {
		"id": "fixture_wide",
		"builder": "corniche",
		"anchor_lonlat": {"lon": 29.9, "lat": 31.2},
		"extent_m": {"x": TILE * 2.0, "z": TILE * 2.0},
	}
	_write_json(FIXTURE_DISTRICT, district)
	var origin := Vector2((float(home.x) + 0.5) * TILE, (float(home.y) + 0.5) * TILE)
	var tiles: Array = []
	var sections: Array = []
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var tile := [home.x + dx, home.y + dz]
			var centre := Vector2((float(tile[0]) + 0.5) * TILE, (float(tile[1]) + 0.5) * TILE)
			tiles.append(tile)
			sections.append({"tile": tile, "offset_m": [centre.x - origin.x, centre.y - origin.y]})
	_write_json(FIXTURE_INDEX, {
		"format": "the-real-city/districts/3",
		"districts": [{
			"id": "fixture_wide",
			"builder": "corniche",
			"file": FIXTURE_DISTRICT,
			"origin_m": [origin.x, origin.y],
			"extent_m": {"x": TILE * 2.0, "z": TILE * 2.0},
			"home_tile": [home.x, home.y],
			"tiles": tiles,
			"sections": sections,
		}],
	})
	var registry = Registry.new()
	_ok(registry.load_all(FIXTURE_INDEX), "a multi-tile index loads")
	_ok(registry.section_count() == 9, "the 2x2 district contributes nine tile sections, got %d" % registry.section_count())
	_ok(registry.multi_tile_ids().size() == 1, "the fixture reports itself as spanning tiles")
	_ok(registry.has_tile(home), "the home tile is still the tile the chunk builds")
	# The other eight tiles must resolve to a section, and must not be home tiles:
	# if they were, the streamer would build the whole district once per tile.
	var wrong := 0
	var missing := 0
	for tile in tiles:
		var coords := Vector2i(int(tile[0]), int(tile[1]))
		if not registry.has_section(coords):
			missing += 1
		if coords != home and registry.has_tile(coords):
			wrong += 1
	_ok(missing == 0, "every covered tile resolves to a section (%d missing)" % missing)
	_ok(wrong == 0, "only the home tile builds the district (%d neighbours would duplicate it)" % wrong)
	var far: Dictionary = registry.section_for(Vector2i(home.x + 1, home.y))
	_ok(far["offset_m"] == Vector2(TILE, 0.0), "a neighbour section carries its tile offset, got %s" % str(far.get("offset_m", "none")))
	_ok(String(far["id"]) == "fixture_wide", "a neighbour section names its district")
	_ok(registry.tiles_of("fixture_wide").size() == 9, "tiles_of reports all nine tiles")


## The loader has to be observable, not just believed: a district is parsed when
## a section needs it, held while sections use it, and dropped when the last one
## goes. At a few hundred districts a leak here kills the game after ten minutes
## of walking and never shows up in a frame time.
## Every district's sections must account for every building it declares.
##
## This is the check that catches a silent hole: with the origin moved to the
## exact anchor and the bucketing still on the tile centre, central Alexandria
## placed 4,164 of its 5,983 buildings and Sidi Gaber 967 of 1,016, with nothing
## erroring. A spot check would have missed both. Buildings whose centroid falls
## in a tile the district does not own - central yields one tile to the authored
## corniche - are counted and must explain the difference exactly.
func _check_section_sums() -> void:
	var registry = Registry.new()
	registry.load_all()
	var osm = load("res://scripts/district/osm_district.gd")
	for district_id in registry.ids():
		var data: Dictionary = registry.load_district(String(district_id))
		if String(data.get("builder", "")) != "osm":
			continue
		var placed := 0
		var sections := 0
		for coords in registry.sections_by_tile.keys():
			var section: Dictionary = registry.section_for(coords)
			if String(section["id"]) != String(district_id):
				continue
			var builder = osm.new()
			builder.set_section(section["offset_m"], 1024.0)
			builder.build(data, 0.0, null)
			placed += builder.building_count
			sections += 1
			builder.free()
		var declared: int = data["buildings"].size()
		var outside := _buildings_outside(district_id, data, registry)
		print("[registry] %s: %d sections placed %d of %d buildings (%d outside its tiles)" % [
			String(district_id), sections, placed, declared, outside])
		_ok(placed == declared - outside,
			"%s accounts for every building: %d placed, %d declared, %d outside its tiles" % [
				String(district_id), placed, declared, outside])


## Buildings whose centroid lands in a tile this district does not build.
func _buildings_outside(district_id: String, data: Dictionary, registry) -> int:
	var anchor_data: Dictionary = data.get("anchor_lonlat", {})
	if anchor_data.is_empty():
		return 0
	var anchor: Vector2 = Geo.lonlat_to_world(float(anchor_data["lon"]), float(anchor_data["lat"]))
	var outside := 0
	for building in data.get("buildings", []):
		var outline: Array = building.get("outline", [])
		if outline.is_empty():
			continue
		var centroid := Vector2.ZERO
		for point in outline:
			centroid += Vector2(float(point[0]), float(point[1]))
		centroid /= float(outline.size())
		var tile := Vector2i(floori((anchor.x + centroid.x) / 1024.0), floori((anchor.y + centroid.y) / 1024.0))
		var section: Dictionary = registry.section_for(tile)
		if section.is_empty() or String(section["id"]) != district_id:
			outside += 1
	return outside


func _check_cache() -> void:
	var registry = Registry.new()
	registry.load_all()
	var empty: Dictionary = registry.cache_stats()
	_ok(empty["districts_loaded"] == 0, "loading the index parses no district payloads (%d)" % empty["districts_loaded"])
	_ok(empty["bytes_loaded"] == 0, "and holds no bytes (%d)" % empty["bytes_loaded"])
	var loaded: Dictionary = registry.load_district("alexandria_t-87_-479")
	_ok(not loaded.is_empty(), "a district loads on demand")
	var after: Dictionary = registry.cache_stats()
	_ok(after["districts_loaded"] == 1, "exactly one district is cached after one load (%d)" % after["districts_loaded"])
	_ok(after["bytes_loaded"] > 100000, "the cache reports the bytes it holds (%d)" % after["bytes_loaded"])
	registry.note_section_loaded("alexandria_t-87_-479")
	registry.note_section_freed("alexandria_t-87_-479")
	var released: Dictionary = registry.cache_stats()
	_ok(released["districts_loaded"] == 0, "the payload is released when its last section frees (%d)" % released["districts_loaded"])
	_ok(released["bytes_loaded"] == 0, "and the bytes go with it (%d)" % released["bytes_loaded"])
	# Two sections holding the same district: the first free must not drop it.
	registry.load_district("alexandria_t-87_-479")
	registry.note_section_loaded("alexandria_t-87_-479")
	registry.note_section_loaded("alexandria_t-87_-479")
	registry.note_section_freed("alexandria_t-87_-479")
	_ok(registry.cache_stats()["districts_loaded"] == 1, "one free of two does not release the payload")
	registry.note_section_freed("alexandria_t-87_-479")
	_ok(registry.cache_stats()["districts_loaded"] == 0, "the second free does")


func _check_format_two_still_loads() -> void:
	_write_json(LEGACY_INDEX, {
		"format": "the-real-city/districts/2",
		"districts": [{
			"id": "fixture_wide",
			"builder": "corniche",
			"file": FIXTURE_DISTRICT,
			"tiles": [[-87, -479]],
		}],
	})
	var registry = Registry.new()
	_ok(registry.load_all(LEGACY_INDEX), "a format 2 index still loads")
	_ok(registry.section_count() == 1, "a format 2 entry is one section")
	_ok(registry.has_section(Vector2i(-87, -479)), "its only tile resolves")


func _write_json(path: String, data: Dictionary) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(data, "  "))
	file.close()
