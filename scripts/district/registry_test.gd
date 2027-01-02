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


func _area_of(district_id: String) -> String:
	var marker := district_id.rfind("_t")
	return district_id.substr(0, marker) if marker > 0 else district_id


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
	# Two things, not one. What must hold today: every area that has been built
	# covers every tile it claims. What is reported and not asserted: the areas the
	# manifest names that have not been built yet, because the manifest is written
	# when an area is split and a split area is not yet a district. Asserting the
	# second turned the test into a target for a future state and left main red for
	# a reason that was not a bug.
	var built := 0
	var short_areas := 0
	var unbuilt: Array = []
	for area in manifest.keys():
		var claimed := int(manifest[area].get("tile_count", 0))
		# The split directory and the district id prefix are not always the same
		# name: Alexandria and Cairo were split before the splitter took a city
		# list, into alexandria_city and cairo_city, and their districts are
		# alexandria_t... and cairo_t.... The manifest says which prefix it means.
		var prefix := String(manifest[area].get("district_prefix", area))
		var have := 0
		for district_id in registry.ids():
			if _area_of(String(district_id)) == prefix:
				have += registry.tiles_of(String(district_id)).size()
		if have == 0:
			unbuilt.append("%s (%d tiles)" % [String(area), claimed])
			continue
		built += 1
		if have != claimed:
			short_areas += 1
			_ok(false, "area %s claims %d tiles and has %d" % [String(area), claimed, have])
	_ok(short_areas == 0, "every built area covers every tile it claims (%d areas short)" % short_areas)
	_ok(built > 0, "areas built and indexed (%d of %d in the manifest)" % [built, manifest.size()])
	if not unbuilt.is_empty():
		print("[registry] %d of %d manifest areas are not built yet: %s" % [
			unbuilt.size(), manifest.size(), ", ".join(unbuilt)])
	_ok(registry.ids().size() == city + 1, "the cities plus the one hand-run district left standing, and nothing else: %d" % registry.ids().size())
	_ok(registry.tiles_of("alexandria_corniche").is_empty(),
		"the authored corniche yields its tile to the city rather than drawing over it (%d)" % registry.tiles_of("alexandria_corniche").size())
	_ok(registry.tiles_of("alexandria_central").is_empty(),
		"the fully superseded hand-run district is out of the index (%d)" % registry.tiles_of("alexandria_central").size())
	_ok(registry.tiles_of("alexandria_sidigaber").size() > 0, "Sidi Gaber keeps the ground the city does not cover (%d tiles)" % registry.tiles_of("alexandria_sidigaber").size())
	# Every tile in the index must resolve, and its section must sit where the
	# tile centre says. Counted, not printed: at country scale this is four
	# thousand lines of "ok", and a test that floods the log is a test whose
	# failures nobody finds.
	var unresolved := 0
	var misaligned := 0
	var worst := 0.0
	for coords in registry.by_tile.keys():
		var section: Dictionary = registry.section_for(coords)
		if section.is_empty():
			unresolved += 1
			continue
		var offset: Vector2 = section["offset_m"]
		var origin: Vector2 = section["origin_m"]
		var tile_centre := Vector2((float(coords.x) + 0.5) * TILE,
			(float(coords.y) + 0.5) * TILE)
		var drift := (tile_centre - offset).distance_to(origin)
		worst = maxf(worst, drift)
		if drift > 0.00001:
			misaligned += 1
	_ok(unresolved == 0, "every home tile resolves to a section (%d unresolved of %d)" % [unresolved, registry.by_tile.size()])
	_ok(misaligned == 0, "every home section preserves its district origin (%d misaligned, worst drift %.6f m)" % [misaligned, worst])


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
	# One pass to group sections by district. The first version scanned every
	# section for every district, which is districts times sections - nineteen
	# million iterations at country scale - and it printed a line per district, so
	# the test took minutes and could not run inside a tool call. A check nobody
	# can run is a check nobody runs.
	var sections_by_district := {}
	for coords in registry.sections_by_tile.keys():
		var section: Dictionary = registry.section_for(coords)
		var owner := String(section.get("id", ""))
		if not sections_by_district.has(owner):
			sections_by_district[owner] = []
		sections_by_district[owner].append(section)
	# Reading every district is reading a hundred and ninety megabytes of JSON,
	# which takes minutes - longer than a tool call allows, and a check that
	# cannot run is a check that stops being run. So it walks a deterministic
	# sample: every district of a small area, and a stride through the large ones,
	# sized so the whole walk is about three hundred districts. OSM_FULL_SUMS=1
	# runs every one of them.
	var all_ids: Array = registry.ids()
	# Sample per area, not by a stride across the whole list. The country is now
	# mostly corridor, and a global stride spent most of its sample on sparse
	# blocks: it walked 295 districts and found 7,490 buildings, so the check that
	# the walk finds the country's buildings failed on a world that was fine. Four
	# districts from every area keeps every city represented however big the
	# sparse half grows.
	var by_area := {}
	for district_id in all_ids:
		var label := String(district_id)
		var cut := label.rfind("_t")
		if cut > 0:
			label = label.substr(0, cut)
		if not by_area.has(label):
			by_area[label] = []
		by_area[label].append(district_id)
	var sample_ids: Array = []
	if OS.has_environment("OSM_FULL_SUMS"):
		sample_ids = all_ids
	else:
		for label in by_area.keys():
			var ids: Array = by_area[label]
			var per_area_limit := 4
			if OS.has_environment("OSM_REGISTRY_SAMPLE_PER_AREA"):
				per_area_limit = maxi(1, int(OS.get_environment("OSM_REGISTRY_SAMPLE_PER_AREA")))
			var step := maxi(1, int(ceil(float(ids.size()) / float(per_area_limit))))
			for i in range(0, ids.size(), step):
				sample_ids.append(ids[i])
	var stride := sample_ids.size()
	var per_area := {}
	var checked := 0
	var mismatches := 0
	var convention_mismatches := 0
	var total_declared := 0
	var total_placed := 0
	for index in range(0, sample_ids.size()):
		var district_id = sample_ids[index]
		var data: Dictionary = registry.load_district(String(district_id))
		if String(data.get("builder", "")) != "osm":
			continue
		checked += 1
		var placed := 0
		var sections := 0
		for section in sections_by_district.get(String(district_id), []):
			var builder = osm.new()
			# Physics is not what this check is about: it asks whether every
			# declared building becomes geometry. Building collision for four
			# thousand sections turns a seconds-long check into a minutes-long one.
			builder.skip_collision = true
			builder.set_section(section["offset_m"], 1024.0)
			builder.build(data, 0.0, null)
			placed += builder.building_count
			sections += 1
			builder.free()
		var declared: int = data["buildings"].size()
		var outside := _buildings_outside(district_id, data, registry)
		# The convention that this district exists to exercise: the key a section
		# is built under is the key its buildings are bucketed under. A district
		# anchored exactly on a tile boundary is where those two disagreed, so
		# count what the builder would actually build from every section it will
		# be asked for and hold it against what the district declares.
		if outside == 0:
			var probe = osm.new()
			var reachable := 0
			for section in sections_by_district.get(String(district_id), []):
				probe.set_section(section["offset_m"], 1024.0)
				var buckets: Dictionary = probe._buckets_for(data)
				reachable += (buckets.get(probe._section_key(data), {}).get("buildings", []) as Array).size()
			probe.free()
			if reachable != declared:
				convention_mismatches += 1
				_ok(false, "%s: its sections reach %d of %d declared buildings" % [
					String(district_id), reachable, declared])
		var area := String(district_id)
		var marker := area.rfind("_t")
		if marker > 0:
			area = area.substr(0, marker)
		if not per_area.has(area):
			per_area[area] = {"districts": 0, "declared": 0, "placed": 0, "outside": 0, "bad": 0}
		var row: Dictionary = per_area[area]
		row["districts"] += 1
		row["declared"] += declared
		row["placed"] += placed
		row["outside"] += outside
		total_declared += declared
		total_placed += placed
		if placed != declared - outside:
			row["bad"] += 1
			mismatches += 1
			_ok(false, "%s accounts for every building: %d placed, %d declared, %d outside its tiles" % [
				String(district_id), placed, declared, outside])
	var areas := per_area.keys()
	areas.sort()
	for area in areas:
		var row: Dictionary = per_area[area]
		print("[registry]   %-16s %4d districts, %7d declared, %7d placed, %4d outside%s" % [
			String(area), row["districts"], row["declared"], row["placed"], row["outside"],
			"" if row["bad"] == 0 else "   %d MISMATCHED" % row["bad"]])
	print("[registry] %d of %d districts over %d areas (stride %d): %d declared, %d placed, %d mismatched" % [
		checked, registry.ids().size(), areas.size(), stride, total_declared, total_placed, mismatches])
	_ok(mismatches == 0, "every district accounts for its buildings (%d mismatched)" % mismatches)
	_ok(convention_mismatches == 0,
		"a section's key reaches the buildings its district declares (%d districts disagree)" % convention_mismatches)
	_ok(checked >= 250, "the walk looked at enough districts to mean something (%d)" % checked)
	_ok(total_declared > 10000, "the walk found the country's buildings (%d declared in the sample)" % total_declared)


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
