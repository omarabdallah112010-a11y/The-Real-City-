extends Node3D

## Time a spawn: how long until the view is complete, and the worst frame on the
## way there. SPAWN_TILE=x,y picks the tile (default the Delta tile that froze).
##
## Headless, so this is main-thread cost only: what a phone pays to generate the
## view, not what it pays to draw it.

const RootScript := preload("res://scripts/world/world_root.gd")
const OUT := "/downloads/spawn_probe.log"

func _ready() -> void:
	var log := FileAccess.open(OUT, FileAccess.WRITE)
	var spec: String = OS.get_environment("SPAWN_TILE")
	if spec == "":
		spec = "23,-445"
	var bits := spec.split(",")
	var coords := Vector2i(int(bits[0]), int(bits[1]))
	var world = RootScript.new()
	world.name = "WorldRoot"
	add_child(world)
	await get_tree().process_frame
	var streamer = world.streamer
	if streamer == null:
		_line(log, "no streamer")
		get_tree().quit(1)
		return
	var player := Node3D.new()
	add_child(player)
	world.attach_player(player)
	player.global_position = streamer.tile_center(coords)
	await get_tree().process_frame

	var wanted: int = (streamer.load_radius_tiles * 2 + 1) * (streamer.load_radius_tiles * 2 + 1)
	var frames := 0
	var worst := 0.0
	var over50 := 0
	var over33 := 0
	var times: Array[float] = []
	var started := Time.get_ticks_usec()
	var complete_at := -1.0
	var last := Time.get_ticks_usec()
	while frames < 900:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var ms := float(now - last) / 1000.0
		last = now
		frames += 1
		times.append(ms)
		worst = maxf(worst, ms)
		if ms > 50.0:
			over50 += 1
		if ms > 33.3:
			over33 += 1
		if complete_at < 0.0 and streamer.loads_total >= wanted and streamer._incomplete.is_empty():
			complete_at = float(Time.get_ticks_usec() - started) / 1000.0
			# Keep going a few frames so the frame that finished the last chunk is
			# measured too, then stop.
			if frames > 0:
				break
	var total := float(Time.get_ticks_usec() - started) / 1000.0
	times.sort()
	var p99: float = times[int(maxi(0, times.size() - 1 - int(times.size() * 0.01)))] if not times.is_empty() else 0.0
	var stats: Dictionary = streamer.get_stats()
	_line(log, "tile %s | chunks %d of %d (detail %d coarse %d standin %d) | complete in %.1f ms over %d frames | worst %.1f ms | p99 %.1f ms | >50 ms %d | >33.3 ms %d | wall %.1f ms | max chunk build %.1f ms (%s at %s)"
		% [spec, streamer.loads_total, wanted, stats["lod_detail"], stats["lod_coarse"], stats["lod_standin"],
		   complete_at, frames, worst, p99, over50, over33, total,
		   float(streamer.max_chunk_build_usec) / 1000.0, streamer.max_chunk_build_part, str(streamer.max_chunk_build_coords)])
	get_tree().quit(0 if over50 == 0 else 2)

func _line(log: FileAccess, text: String) -> void:
	print("[spawn] " + text)
	if log != null:
		log.store_line(text)
		log.flush()
