extends Node3D

## Time one procedural chunk's build, part by part.
##
## CHUNK_TILE=x,y picks the tile; the rest matches what the streamer does, so the
## numbers are the numbers a spawn pays. Written because the spawn freeze was a
## single part of _build_detail and the tier total alone did not say which.

const RegistryScript := preload("res://scripts/district/district_registry.gd")
const ChunkScript := preload("res://scripts/world/world_chunk.gd")
const OUT := "/downloads/chunk_probe.log"

func _ready() -> void:
	var log := FileAccess.open(OUT, FileAccess.WRITE)
	var spec: String = OS.get_environment("CHUNK_TILE")
	if spec == "":
		spec = "23,-445"
	var bits := spec.split(",")
	var coords := Vector2i(int(bits[0]), int(bits[1]))
	var registry = RegistryScript.new()
	var loaded: bool = registry.load_all()
	var chunk = ChunkScript.new()
	add_child(chunk)
	chunk.districts = registry
	var region := {"id": "delta", "biome": "farmland", "color": "#c9b98f",
		"terrain_amplitude_m": 6.0, "building_density": 0.5}
	var t0 := Time.get_ticks_usec()
	chunk.build(coords, 20261231, region, 0)
	var total := float(Time.get_ticks_usec() - t0) / 1000.0
	var parts := " ".join(chunk.part_ms.keys().map(func(k): return "%s %.1f" % [k, chunk.part_ms[k]]))
	var line := "tile %s districts %s | %s | total %.1f ms, buildings %d, triangles %d" % [
		spec, "loaded" if loaded else "none", parts, total, chunk.building_count, chunk.triangle_count]
	print("[chunk] " + line)
	if log != null:
		log.store_line(line)
		log.flush()
	# The proxy rule, proved both ways on the chunk just built: a procedural box is
	# hidden inside the near radius whatever is loaded, shown further out, and
	# hidden outright once the tile's district is streamed.
	chunk.set_proxy_visible(200.0, false)
	var near_hidden: bool = not chunk.proxy_visible()
	chunk.set_proxy_visible(800.0, false)
	var far_shown: bool = chunk.proxy_visible()
	chunk.set_proxy_visible(800.0, true)
	var streamed_hidden: bool = not chunk.proxy_visible()
	var proxy_line := "[proxy] near 200 m hidden=%s | far 800 m shown=%s | district streamed hidden=%s | buildings %d" % [
		str(near_hidden), str(far_shown), str(streamed_hidden), chunk.building_count]
	print(proxy_line)
	if log != null:
		log.store_line(proxy_line)
		log.flush()
	chunk.free()
	get_tree().quit(0)
