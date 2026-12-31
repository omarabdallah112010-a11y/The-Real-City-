extends SceneTree
const RegistryScript := preload("res://scripts/district/district_registry.gd")
func _init() -> void:
	for path in ["res://world/districts/index.json", "/tmp/probe_5000.json"]:
		var times: Array = []
		var count := 0
		for i in range(5):
			var registry: DistrictRegistry = RegistryScript.new()
			var started := Time.get_ticks_usec()
			registry.load_all(path)
			times.append((Time.get_ticks_usec() - started) / 1000.0)
			count = registry.section_count()
		times.sort()
		var bytes := FileAccess.get_file_as_string(path).length()
		print("[scale] %s: %d sections, median %.1f ms, %.1f KB" % [path, count, times[2], bytes / 1024.0])
	quit(0)
