extends SceneTree
## Measures the city: index load cost against district count, and the per-section
## build cost, triangles and collision shapes of every district section.
##
## Run: godot --headless --path . -s res://scripts/world/city_measure.gd
## The index load probe uses /tmp/probe_<n>.json files written by the caller, so
## the shape of the curve is measured on real index files, not a fixture.

const OsmDistrictScript := preload("res://scripts/district/osm_district.gd")
const RegistryScript := preload("res://scripts/district/district_registry.gd")
const TILE := 1024.0
const GROUND_OFFSET := 0.0
const FOOT_STAND_OFFSET := 0.0


func _init() -> void:
	var probes := [3, 10, 25, 50, 0]
	print("[city] index load against district count")
	for n in probes:
		var path := "/tmp/probe_%d.json" % n
		if n == 0:
			path = "res://world/districts/index.json"
		if not FileAccess.file_exists(path):
			print("[city]   missing %s" % path)
			continue
		var sizes: Array = []
		var count := 0
		var errors := 0
		for i in range(5):
			var registry: DistrictRegistry = RegistryScript.new()
			var started := Time.get_ticks_usec()
			var ok: bool = registry.load_all(path)
			sizes.append((Time.get_ticks_usec() - started) / 1000.0)
			if not ok:
				print("[city]   load failed for %s" % path)
			count = registry.section_count()
			errors = registry.load_errors.size()
		sizes.sort()
		print("[city]   %d districts, %d sections: median %.2f ms, worst %.2f ms, %d load errors" % [
			_file_count(path), count, sizes[2], sizes[4], errors])

	var registry: DistrictRegistry = RegistryScript.new()
	registry.load_all()
	print("[city] index: %d districts, %d sections" % [registry.ids().size(), registry.section_count()])
	var rows: Array = []
	var total_tris := 0
	var total_shapes := 0
	var total_collision_tris := 0
	var total_buildings := 0
	var started_all := Time.get_ticks_usec()
	for tile in registry.covered_tiles():
		var section: Dictionary = registry.section_for(tile)
		if section.is_empty():
			continue
		var data: Dictionary = registry.load_district(String(section.get("id", "")))
		if data.is_empty():
			print("[city]   could not load %s" % str(section.get("id", "?")))
			continue
		var builder = OsmDistrictScript.new()
		var offset: Vector2 = section.get("offset_m", Vector2.ZERO)
		builder.set_section(offset, TILE)
		builder.position = Vector3(-offset.x, 0.0, -offset.y)
		var started := Time.get_ticks_usec()
		builder.build(data, GROUND_OFFSET + FOOT_STAND_OFFSET, null)
		var usec := Time.get_ticks_usec() - started
		root.add_child(builder)
		rows.append({
			"tile": tile, "id": String(section.get("id", "?")), "ms": usec / 1000.0,
			"tris": builder.triangle_count, "shapes": builder.collision_shapes,
			"ctris": builder.collision_triangles, "buildings": builder.building_count,
		})
		total_tris += builder.triangle_count
		total_shapes += builder.collision_shapes
		total_collision_tris += builder.collision_triangles
		total_buildings += builder.building_count
	var wall := (Time.get_ticks_usec() - started_all) / 1000.0
	print("[city] built %d sections in %.1f ms wall" % [rows.size(), wall])
	print("[city] city totals: %d triangles, %d collision shapes, %d collision triangles, %d buildings" % [
		total_tris, total_shapes, total_collision_tris, total_buildings])
	if rows.is_empty():
		print("[city] FAIL nothing built")
		quit(1)
		return
	var by_tris := rows.duplicate()
	by_tris.sort_custom(func(a, b): return a["tris"] > b["tris"])
	print("[city] densest sections by triangles:")
	for i in range(min(5, by_tris.size())):
		var r: Dictionary = by_tris[i]
		print("[city]   %s tile %s: %d triangles, %d shapes, %d collision triangles, %d buildings, %.1f ms" % [
			r["id"], str(r["tile"]), r["tris"], r["shapes"], r["ctris"], r["buildings"], r["ms"]])
	var by_shapes := rows.duplicate()
	by_shapes.sort_custom(func(a, b): return a["shapes"] > b["shapes"])
	print("[city] densest sections by collision shapes:")
	for i in range(min(3, by_shapes.size())):
		var r: Dictionary = by_shapes[i]
		print("[city]   %s: %d shapes, %d triangles" % [r["id"], r["shapes"], r["tris"]])
	var times: Array = rows.map(func(r): return r["ms"])
	times.sort()
	var tri_list: Array = rows.map(func(r): return r["tris"])
	tri_list.sort()
	print("[city] build ms: median %.2f, p99 %.2f, worst %.2f" % [
		times[times.size() / 2], times[min(times.size() - 1, int(times.size() * 0.99))], times[-1]])
	print("[city] triangles per section: median %d, p99 %d, worst %d" % [
		tri_list[tri_list.size() / 2], tri_list[min(tri_list.size() - 1, int(tri_list.size() * 0.99))], tri_list[-1]])
	quit(0)


func _file_count(path: String) -> int:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		return -1
	return (parsed.get("districts", []) as Array).size()
