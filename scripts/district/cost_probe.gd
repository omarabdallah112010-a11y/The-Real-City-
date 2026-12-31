extends Node3D

## Where a district's build time goes, and whether it grows with the content or
## faster than it. Prints one line per district: element counts, the setup
## (materials, plate, buckets), and the whole build. Written to a file with a
## flush as it goes, so a killed run still leaves its numbers.

const OUT := "/downloads/cost.log"

func _ready() -> void:
	var log := FileAccess.open(OUT, FileAccess.WRITE)
	var ids: PackedStringArray = OS.get_environment("PROBE_DISTRICTS").split(",")
	var script = load("res://scripts/district/osm_district.gd")
	script.warm_materials()
	for id in ids:
		var path := "res://world/districts/%s.json" % id
		if not FileAccess.file_exists(path):
			_line(log, "%s MISSING" % id)
			continue
		var text := FileAccess.get_file_as_string(path)
		var t0 := Time.get_ticks_usec()
		var data: Dictionary = JSON.parse_string(text)
		var parse_ms := float(Time.get_ticks_usec() - t0) / 1000.0
		var roads := 0
		for road in data.get("roads", []):
			roads += maxi(0, road.get("centreline", []).size() - 1)
		var counts := "buildings %d roads %d (segments %d) land %d canals %d" % [
			data.get("buildings", []).size(), data.get("roads", []).size(), roads,
			data.get("ground", []).size(), data.get("canals", []).size()]
		var builder = script.new()
		add_child(builder)
		var t1 := Time.get_ticks_usec()
		builder.begin_build(data)
		var setup_ms := float(Time.get_ticks_usec() - t1) / 1000.0
		var t2 := Time.get_ticks_usec()
		while not builder.step_build(0):
			pass
		var geometry_ms := float(Time.get_ticks_usec() - t2) / 1000.0
		_line(log, "%-18s %s | parse %.1f setup %.1f geometry %.1f total %.1f ms" % [
			id, counts, parse_ms, setup_ms, geometry_ms, setup_ms + geometry_ms])
		builder.free()
		await get_tree().process_frame
	_line(log, "done")
	get_tree().quit(0)


func _line(log: FileAccess, text: String) -> void:
	print("[cost] " + text)
	if log != null:
		log.store_line(text)
		log.flush()
