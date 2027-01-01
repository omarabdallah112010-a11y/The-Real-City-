extends Node3D

## Does a district section built in budgeted slices come out the same as the same
## section built in one call?
##
## The streamer never builds a section whole: it hands the builder 6 ms at a time
## and resumes where the last slice stopped. Every probe and test until now built
## whole, which is why the two paths disagreed for a day and nothing said so.
##
##   godot --path . --headless res://scenes/section_step_check.tscn
##
## Checks per tile, and a failure in any of them is the bug:
##   * the same number of buildings, triangles and vertices,
##   * the same number of committed meshes,
##   * wall geometry that reaches the whole section, not the part the first
##     slice happened to cover,
##   * and a build that actually took more than one slice, so a green result
##     cannot come from the stepped path quietly finishing in one call.
##
## CHUNK_TILE=-81,-481 overrides the tile; CHUNK_STEP_USEC the slice budget.
## Every line goes to a file and is flushed, because Godot block-buffers stdout
## when it is redirected.

const RegistryScript := preload("res://scripts/district/district_registry.gd")
const ChunkScript := preload("res://scripts/world/world_chunk.gd")
const OUT := "/downloads/section_step_check.log"
const TILE := 1024.0
const HALF := TILE * 0.5
## Dense Alexandria (2,952 buildings), a 602-building town tile, a 40-building
## village tile that fits in one slice, and two sections of multi-tile corridor
## districts, whose offsets are not zero and whose geometry does not fill the
## tile. Alexandria is the tile the defect was reported on.
const DEFAULT_TILES := ["-81,-481", "30,-248", "-263,-467", "-79,-481", "-117,-458"]

var _log: FileAccess = null
var checks := 0
var failures: PackedStringArray = PackedStringArray()


func _line(text: String) -> void:
	print(text)
	if _log != null:
		_log.store_line(text)
		_log.flush()


func _ok(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		_line("[step] ok   %s" % label)
	else:
		failures.append(label)
		_line("[step] FAIL %s" % label)


func _ready() -> void:
	_log = FileAccess.open(OUT, FileAccess.WRITE)
	var spec: String = OS.get_environment("CHUNK_TILE")
	var tiles: Array = DEFAULT_TILES if spec == "" else [spec]
	var step_usec := int(OS.get_environment("CHUNK_STEP_USEC"))
	if step_usec <= 0:
		step_usec = 6000
	var registry = RegistryScript.new()
	var loaded: bool = registry.load_all()
	_line("[step] districts %s, slice budget %d us" % [
		"loaded" if loaded else "MISSING", step_usec])
	for tile_spec in tiles:
		var bits := String(tile_spec).split(",")
		var coords := Vector2i(int(bits[0]), int(bits[1]))
		_check_tile(registry, coords, step_usec)
	_line("[step] %d checks, %d failures" % [checks, failures.size()])
	for failure in failures:
		_line("[step] FAILED %s" % failure)
	_line("[step] %s" % ("PASS" if failures.is_empty() else "FAIL"))
	get_tree().quit(0 if failures.is_empty() else 1)


func _check_tile(registry, coords: Vector2i, step_usec: int) -> void:
	var region := {"id": "check", "biome": "urban", "color": "#c9b98f",
		"terrain_amplitude_m": 2.0, "building_density": 0.9}
	var whole := _build(registry, coords, region, 0)
	var sliced := _build(registry, coords, region, step_usec)
	var name := "tile %s" % str(coords)
	_line("[step] %s: whole %s" % [name, str(whole)])
	_line("[step] %s: sliced %s" % [name, str(sliced)])
	if whole.get("buildings", 0) == 0:
		_ok(false, "%s has a district to build (0 buildings, so nothing was tested)" % name)
		return
	# A section that fits in one slice never resumes, so the resume path only has
	# to have run on the sections big enough to need it.
	if int(whole["buildings"]) > 100:
		_ok(int(sliced["steps"]) > 0,
			"%s took more than one slice (%d steps), so the resume path ran" % [
				name, int(sliced["steps"])])
	_ok(int(sliced["buildings"]) == int(whole["buildings"]),
		"%s builds the same buildings sliced as whole (%d vs %d)" % [
			name, int(sliced["buildings"]), int(whole["buildings"])])
	_ok(int(sliced["triangles"]) == int(whole["triangles"]),
		"%s builds the same triangles (%d vs %d)" % [
			name, int(sliced["triangles"]), int(whole["triangles"])])
	# The counter every probe prints has to agree with the triangles the meshes
	# actually hold, or it is a number nobody tests: the road strip in the
	# procedural path was counted at twice its real size and nothing noticed. Both
	# builds are compared against their own meshes, so a counter that drifts is a
	# failure here rather than a wrong figure in a report.
	_ok(int(whole["triangles"]) == int(whole["mesh_triangles"])
		and int(sliced["triangles"]) == int(sliced["mesh_triangles"]),
		"%s counts the triangles its meshes hold (whole %d vs %d, sliced %d vs %d)" % [
			name, int(whole["triangles"]), int(whole["mesh_triangles"]),
			int(sliced["triangles"]), int(sliced["mesh_triangles"])])
	_ok(int(sliced["vertices"]) == int(whole["vertices"]),
		"%s commits the same vertices (%d vs %d)" % [
			name, int(sliced["vertices"]), int(whole["vertices"])])
	_ok(int(sliced["nodes"]) == int(whole["nodes"]),
		"%s commits the same meshes (%d vs %d)" % [
			name, int(sliced["nodes"]), int(whole["nodes"])])
	# Where the geometry reaches is the property the player sees. Counts can match
	# while the sliced build puts its buildings in the wrong place, and this is the
	# measurement the defect was reported as: buildings stopping on a straight line
	# partway up the tile. The sliced build must reach the same extent as the whole
	# build, on all four edges.
	var tolerance := 1.0
	_ok(absf(float(sliced["wall_min_x"]) - float(whole["wall_min_x"])) <= tolerance
		and absf(float(sliced["wall_max_x"]) - float(whole["wall_max_x"])) <= tolerance
		and absf(float(sliced["wall_min_z"]) - float(whole["wall_min_z"])) <= tolerance
		and absf(float(sliced["wall_max_z"]) - float(whole["wall_max_z"])) <= tolerance,
		"%s wall geometry reaches as far sliced as whole (x %.0f..%.0f z %.0f..%.0f vs x %.0f..%.0f z %.0f..%.0f)" % [
			name, float(sliced["wall_min_x"]), float(sliced["wall_max_x"]),
			float(sliced["wall_min_z"]), float(sliced["wall_max_z"]),
			float(whole["wall_min_x"]), float(whole["wall_max_x"]),
			float(whole["wall_min_z"]), float(whole["wall_max_z"])])


## Every mesh in the chunk, including the ones the builder hangs under itself:
## the district's geometry is a child of the builder, not of the chunk.
func _collect(node: Node, out: Array) -> void:
	for child in node.get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).mesh != null:
			out.append(child)
		_collect(child, out)


## Build one chunk's section, either in one call (budget 0) or the way the
## streamer does it, and report what came out.
func _build(registry, coords: Vector2i, region: Dictionary, step_usec: int) -> Dictionary:
	var chunk = ChunkScript.new()
	chunk.name = "Chunk_%s_%d" % [str(coords), step_usec]
	add_child(chunk)
	chunk.districts = registry
	chunk.district_step_usec = step_usec
	chunk.build(coords, 20261231, region, 0)
	var steps := 0
	while chunk.pending_district and steps < 100000:
		chunk.step_district(step_usec)
		steps += 1
	var out := {"steps": steps, "pending": chunk.pending_district,
		"buildings": chunk.building_count, "triangles": chunk.triangle_count}
	var meshes: Array = []
	_collect(chunk, meshes)
	var nodes := meshes.size()
	var vertices := 0
	var mesh_triangles := 0
	var box := AABB()
	var have_box := false
	for mi in meshes:
		for surface in range(mi.mesh.get_surface_count()):
			vertices += mi.mesh.surface_get_array_len(surface)
		mesh_triangles += int(mi.mesh.get_faces().size() / 3)
		if String(mi.name).begins_with("Osm_wall"):
			var mesh_box: AABB = mi.mesh.get_aabb()
			box = mesh_box if not have_box else box.merge(mesh_box)
			have_box = true
	out["nodes"] = nodes
	out["vertices"] = vertices
	out["mesh_triangles"] = mesh_triangles
	out["wall_min_x"] = box.position.x if have_box else 0.0
	out["wall_max_x"] = box.end.x if have_box else 0.0
	out["wall_min_z"] = box.position.z if have_box else 0.0
	out["wall_max_z"] = box.end.z if have_box else 0.0
	chunk.free()
	return out
