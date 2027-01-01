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
	# What the build actually left in the scene: a chunk can report thousands of
	# buildings and still draw nothing if the merged mesh came out with no
	# surfaces, so the surfaces and vertices are printed per node.
	var inventory: Array = []
	_collect(chunk, inventory)
	inventory.sort_custom(func(a, b): return a["verts"] > b["verts"])
	for item in inventory.slice(0, 12):
		var mline := "[mesh] %-28s surf %d verts %d idx %d aabb %s" % [
			item["name"], item["surfaces"], item["verts"], item["indices"], str(item["aabb"])]
		print(mline)
		if log != null:
			log.store_line(mline)
			log.flush()
	# Grouped by mesh family: a tile can have hundreds of nodes and still draw no
	# buildings if the wall family is empty or degenerate, and the per-node list
	# only shows the twelve biggest.
	var groups := {}
	for item in inventory:
		var family := String(item["name"]).split("#")[0]
		if not groups.has(family):
			groups[family] = {"n": 0, "verts": 0, "max": 0}
		groups[family]["n"] += 1
		groups[family]["verts"] += item["verts"]
		groups[family]["max"] = maxi(int(groups[family]["max"]), int(item["verts"]))
	# Walls that exist but never rasterise: a wall mesh with real vertices and a
	# flat or empty extent is built, counted and invisible.
	var flat := 0
	for item in inventory:
		if String(item["name"]).begins_with("Osm_wall"):
			var size: Vector3 = item["aabb"]
			if size.y < 0.5 or size.x < 0.5 or size.z < 0.5:
				flat += 1
	var wall_line := "[walls] %d wall meshes, %d with a degenerate extent, first five: %s" % [
		int(groups.get("Osm_wall_b", {}).get("n", 0)) + int(groups.get("Osm_wall_c", {}).get("n", 0)),
		flat,
		str(inventory.filter(func(i): return String(i["name"]).begins_with("Osm_wall")).slice(0, 5).map(
			func(i): return "%s %s verts %d centre_y %s" % [i["name"], str(i["aabb"]), i["verts"], str(i["centre_y"])]))]
	print(wall_line)
	if log != null:
		log.store_line(wall_line)
		log.flush()
	# The union of the wall geometry, in tile-local metres. A district whose walls
	# cover half its tile is a build that stopped, not a draw that failed, and the
	# two are told apart by where the built geometry actually reaches.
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
		var origin_x := float(coords.x) * 1024.0 + 512.0
		var origin_z := float(coords.y) * 1024.0 + 512.0
		var c := wall_box.get_center()
		var wl := "[walls] union local x %.0f..%.0f  z %.0f..%.0f (centre %.0f, %.0f)" % [
			wall_box.position.x - origin_x, wall_box.end.x - origin_x,
			wall_box.position.z - origin_z, wall_box.end.z - origin_z,
			c.x - origin_x, c.z - origin_z]
		print(wl)
		if log != null:
			log.store_line(wl)
			log.flush()
	for family in groups:
		var gline := "[family] %-22s nodes %3d verts %7d largest %6d" % [
			family, groups[family]["n"], groups[family]["verts"], groups[family]["max"]]
		print(gline)
		if log != null:
			log.store_line(gline)
			log.flush()
	var total_verts := 0
	for item in inventory:
		total_verts += item["verts"]
	var sum_line := "[mesh] %d mesh nodes, %d vertices in total" % [inventory.size(), total_verts]
	print(sum_line)
	if log != null:
		log.store_line(sum_line)
		log.flush()
	chunk.free()
	get_tree().quit(0)


func _collect(node: Node, out: Array) -> void:
	for child in node.get_children():
		if child is MeshInstance3D:
			var mi := child as MeshInstance3D
			if mi.mesh != null:
				var surfaces := mi.mesh.get_surface_count()
				var verts := 0
				var indices := 0
				for i in range(surfaces):
					verts += mi.mesh.surface_get_array_len(i)
					indices += mi.mesh.surface_get_array_index_len(i)
				# Where the geometry sits, not just how big it is: a wall mesh whose
				# extent is right and whose centre is below the plate is built and
				# invisible, and a size alone cannot say that.
				var box := mi.mesh.get_aabb()
				var centre := mi.global_position + box.get_center()
				out.append({"name": String(mi.name), "surfaces": surfaces, "verts": verts,
					"indices": indices, "aabb": box.size, "centre_y": snappedf(centre.y, 0.01), "box": box,
					"centre": centre})
		_collect(child, out)
