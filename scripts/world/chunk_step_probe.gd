extends Node3D

## Build one chunk's district section the way the streamer does: with a slice
## budget, one step_district() call at a time, and report what came out.
##
## chunk_probe.tscn builds the same tile in one call (budget 0), so the two runs
## differ in exactly one thing and any difference in the result is the budget.
##
##   CHUNK_TILE=-81,-481 CHUNK_STEP_USEC=6000 godot --path . --headless \
##       res://scenes/chunk_step_probe.tscn
##
## Every line is written to a file and flushed, because Godot block-buffers
## stdout and the last lines of a redirected run are the ones that go missing.

const RegistryScript := preload("res://scripts/district/district_registry.gd")
const ChunkScript := preload("res://scripts/world/world_chunk.gd")
const OUT := "/downloads/chunk_step.log"

var _log: FileAccess = null


func _line(text: String) -> void:
	print(text)
	if _log != null:
		_log.store_line(text)
		_log.flush()


func _ready() -> void:
	_log = FileAccess.open(OUT, FileAccess.WRITE)
	var spec: String = OS.get_environment("CHUNK_TILE")
	if spec == "":
		spec = "-81,-481"
	var bits := spec.split(",")
	var coords := Vector2i(int(bits[0]), int(bits[1]))
	var step_usec := int(OS.get_environment("CHUNK_STEP_USEC"))
	if step_usec <= 0:
		step_usec = 6000
	var registry = RegistryScript.new()
	var loaded: bool = registry.load_all()
	var chunk = ChunkScript.new()
	chunk.name = "Chunk_probe"
	add_child(chunk)
	chunk.districts = registry
	chunk.district_step_usec = step_usec
	var region := {"id": "alexandria", "biome": "urban", "color": "#c9b98f",
		"terrain_amplitude_m": 2.0, "building_density": 0.9}
	_line("[step] tile %s districts %s step_usec %d" % [
		spec, "loaded" if loaded else "none", step_usec])
	var t0 := Time.get_ticks_usec()
	chunk.build(coords, 20261231, region, 0)
	var first_usec := Time.get_ticks_usec() - t0
	var steps := 0
	var worst := 0
	while chunk.pending_district and steps < 100000:
		var s0 := Time.get_ticks_usec()
		chunk.step_district(step_usec)
		worst = maxi(worst, Time.get_ticks_usec() - s0)
		steps += 1
	var total := float(Time.get_ticks_usec() - t0) / 1000.0
	_line("[step] first call %.1f ms, then %d steps (worst %.1f ms), total %.1f ms, pending %s" % [
		float(first_usec) / 1000.0, steps, float(worst) / 1000.0, total,
		str(chunk.pending_district)])
	_line("[step] chunk buildings %d triangles %d" % [
		chunk.building_count, chunk.triangle_count])
	var inventory: Array = []
	_collect(chunk, inventory)
	var groups := {}
	for item in inventory:
		var family := String(item["name"]).split("#")[0]
		if not groups.has(family):
			groups[family] = {"n": 0, "verts": 0}
		groups[family]["n"] += 1
		groups[family]["verts"] += item["verts"]
	for family in groups:
		_line("[family] %-22s nodes %3d verts %7d" % [
			family, groups[family]["n"], groups[family]["verts"]])
	var total_verts := 0
	for item in inventory:
		total_verts += item["verts"]
	_line("[mesh] %d mesh nodes, %d vertices in total" % [inventory.size(), total_verts])
	# Where the wall geometry reaches, in tile-local metres: -512..512 on both axes
	# is the whole tile. Measured from the mesh AABB in the chunk's own space, so a
	# section that stopped halfway is a number, not an impression.
	var wall_box := AABB()
	var have_wall := false
	for item in inventory:
		if String(item["name"]).begins_with("Osm_wall"):
			var b: AABB = item["box"]
			if have_wall:
				wall_box = wall_box.merge(b)
			else:
				wall_box = b
				have_wall = true
	if have_wall:
		var half := 512.0
		_line("[walls] local x %.0f..%.0f  z %.0f..%.0f  (span %.0f x %.0f)" % [
			wall_box.position.x + half, wall_box.end.x - half,
			wall_box.position.z + half, wall_box.end.z - half,
			wall_box.size.x, wall_box.size.z])
	chunk.free()
	get_tree().quit(0)


func _collect(node: Node, out: Array) -> void:
	for child in node.get_children():
		if child is MeshInstance3D:
			var mi := child as MeshInstance3D
			if mi.mesh != null:
				var verts := 0
				for i in range(mi.mesh.get_surface_count()):
					verts += mi.mesh.surface_get_array_len(i)
				out.append({"name": String(mi.name), "verts": verts, "box": mi.mesh.get_aabb()})
		_collect(child, out)
