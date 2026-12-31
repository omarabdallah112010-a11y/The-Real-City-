extends Node3D

## The check that catches a district being rebuilt every frame.
##
##   godot --headless --path . res://scenes/district_rebuild_test.tscn
##
## A district section is built at full detail and stays there, but its chunk
## still carries a `lod` field, and the streamer's distance comparison decided a
## far section should be COARSE, queued a rebuild, rebuilt it at DETAIL, and
## decided the same thing again next frame. Every resident district section was
## rebuilt four times a frame: 960 rebuilds in 240 frames while standing still,
## 51 ms of streamer time per frame, and the seam walk went from 6.9 ms to 26 ms
## median without anything erroring.
##
## The assertion is the rebuild count, not the frame time. A frame-time check
## would have gone green if the rebuilds had merely been cheap, and the rebuilds
## were the disease.

const RootScript := preload("res://scripts/world/world_root.gd")

const FRAME_BUDGET_MS := 16.7

var world
var player: Node3D
var frames: Array = []
var ticks: Array = []
var checks := 0
var failures: PackedStringArray = PackedStringArray()


func _ready() -> void:
	world = RootScript.new()
	world.name = "WorldRoot"
	add_child(world)
	player = Node3D.new()
	player.name = "WalkPlayer"
	add_child(player)
	player.global_position = Vector3(-87552.0, 0.0, -491008.0)
	world.attach_player(player)
	for i in range(30):
		await get_tree().process_frame
	print("[diag] settled: %d chunks, %d triangles, %d loads" % [
		world.streamer.chunks.size(), int(world.streamer.get_stats()["triangles"]), world.streamer.loads_total])

	var still: int = await _measure("standing still", 240, Vector3.ZERO)
	_ok(still == 0, "no district section is rebuilt while the player stands still (%d rebuilds in 240 frames)" % still)
	var walking: int = await _measure("walking", 240, Vector3(-0.707, 0.0, 0.707) * 0.5)
	_ok(walking == 0, "and none while walking a seam without crossing a tile (%d rebuilds in 240 frames)" % walking)
	var again: int = await _measure("standing still again", 120, Vector3.ZERO)
	_ok(again == 0, "nor after the walk (%d rebuilds in 120 frames)" % again)
	_ok(_median(frames) <= FRAME_BUDGET_MS, "the settled CPU frame is inside the budget (median %.2f ms)" % _median(frames))
	print("[diag] chunks %d, triangles %d, loads %d, unloads %d" % [
		world.streamer.chunks.size(), int(world.streamer.get_stats()["triangles"]),
		world.streamer.loads_total, world.streamer.unloads_total])
	print("[rebuild] %d checks, %d failures" % [checks, failures.size()])
	for failure in failures:
		print("[rebuild] FAIL %s" % failure)
	print("[rebuild] %s" % ("PASS" if failures.is_empty() else "FAIL"))
	get_tree().quit(0 if failures.is_empty() else 1)


func _ok(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("[rebuild] ok   %s" % label)
	else:
		failures.append(label)
		print("[rebuild] FAIL %s" % label)


func _measure(label: String, count: int, step: Vector3) -> int:
	frames.clear()
	ticks.clear()
	var rebuilds_before: int = world.streamer.lod_rebuilds_total
	var loads_before: int = world.streamer.loads_total
	for i in range(count):
		var start := Time.get_ticks_usec()
		player.global_position += step
		await get_tree().process_frame
		frames.append(float(Time.get_ticks_usec() - start) / 1000.0)
		ticks.append(float(world.streamer.last_tick_usec) / 1000.0)
	print("[diag] %-20s frame median %.2f ms, p99 %.2f ms, worst %.2f ms | tick median %.2f ms, worst %.2f ms | %d LOD rebuilds, %d loads in %d frames" % [
		label, _median(frames), _percentile(frames, 0.99), _max(frames), _median(ticks), _max(ticks),
		world.streamer.lod_rebuilds_total - rebuilds_before, world.streamer.loads_total - loads_before, count])
	return world.streamer.lod_rebuilds_total - rebuilds_before


func _median(values: Array) -> float:
	var sorted := values.duplicate()
	sorted.sort()
	return float(sorted[sorted.size() / 2])


func _percentile(values: Array, p: float) -> float:
	var sorted := values.duplicate()
	sorted.sort()
	return float(sorted[mini(int(float(sorted.size()) * p), sorted.size() - 1)])


func _max(values: Array) -> float:
	var best := 0.0
	for value in values:
		best = maxf(best, float(value))
	return best
