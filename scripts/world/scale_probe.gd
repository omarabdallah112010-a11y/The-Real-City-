extends SceneTree
## Measures what the index costs at the size it is now, three ways: the whole
## country merged (what the tests and tools need), the manifest alone, and one
## area loaded on demand (what walking a city needs).
##
##   godot --headless --path . -s res://scripts/world/scale_probe.gd

const RegistryScript := preload("res://scripts/district/district_registry.gd")


func _init() -> void:
	var path := "res://world/districts/index.json"
	var merged := _time(func(registry): registry.load_all(path))
	print("[scale] all areas merged: %d sections, median %.1f ms, %.1f KB manifest" % [
		merged["sections"], merged["ms"], merged["kb"]])

	var manifest := _time(func(registry): registry.load_manifest(path))
	print("[scale] manifest alone: %d areas, median %.2f ms, %.1f KB" % [
		manifest["sections"], manifest["ms"], manifest["kb"]])

	# One area, on demand, the way the streamer meets it: ask for a tile in the
	# densest city and let the registry load only what that tile needs.
	var city_tile := Vector2i(40, -350)
	var one := _time(func(registry):
		registry.load_manifest(path)
		registry.section_for(city_tile))
	print("[scale] one area on demand (Cairo at %s): %d sections, median %.2f ms" % [
		str(city_tile), one["sections"], one["ms"]])

	var other := Vector2i(-87, -479)
	var second := _time(func(registry):
		registry.load_manifest(path)
		registry.section_for(other))
	print("[scale] one area on demand (Alexandria at %s): %d sections, median %.2f ms" % [
		str(other), second["sections"], second["ms"]])
	quit(0)


func _time(loader: Callable) -> Dictionary:
	var times: Array = []
	var sections := 0
	var kb := 0.0
	for i in range(5):
		var registry: DistrictRegistry = RegistryScript.new()
		var started := Time.get_ticks_usec()
		loader.call(registry)
		times.append((Time.get_ticks_usec() - started) / 1000.0)
		sections = registry.section_count()
		kb = FileAccess.get_file_as_string("res://world/districts/index.json").length() / 1024.0
	times.sort()
	return {"ms": times[times.size() / 2], "sections": sections, "kb": kb}
