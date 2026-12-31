extends SceneTree

## Builds the OSM district headless and looks for what wedges a frame: NaN or
## infinite vertices, and degenerate triangles in the merged surfaces.

func _init() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://world/districts/alexandria_central.json"))
	var limit := int(OS.get_environment("OSM_BUILDINGS")) if OS.has_environment("OSM_BUILDINGS") else 0
	if limit > 0:
		data["buildings"] = data["buildings"].slice(0, limit)
	var builder = load("res://scripts/district/osm_district.gd").new()
	var holder := Node3D.new()
	holder.add_child(builder)
	get_root().add_child(holder)
	builder.build(data)
	await process_frame
	var bad := 0
	var degenerate := 0
	var total := 0
	for child in builder.get_children():
		if not (child is MeshInstance3D):
			continue
		var mesh: Mesh = (child as MeshInstance3D).mesh
		for surface in range(mesh.get_surface_count()):
			var arrays := mesh.surface_get_arrays(surface)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for v in verts:
				total += 1
				if is_nan(v.x) or is_nan(v.y) or is_nan(v.z) or is_inf(v.x) or is_inf(v.y) or is_inf(v.z):
					bad += 1
	for child in builder.get_children():
		if child is MeshInstance3D:
			var box: AABB = (child as MeshInstance3D).mesh.get_aabb()
			print("[check] %s aabb position=%s size=%s" % [child.name, box.position, box.size])
	# The part that is left after everything else was ruled out: the primitive and
	# index data itself.
	for child in builder.get_children():
		if not (child is MeshInstance3D):
			continue
		var mesh: Mesh = (child as MeshInstance3D).mesh
		for surface in range(mesh.get_surface_count()):
			var arrays := mesh.surface_get_arrays(surface)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices = arrays[Mesh.ARRAY_INDEX]
			var prim := -1
			if mesh is ArrayMesh:
				prim = (mesh as ArrayMesh).surface_get_primitive_type(surface)
			if indices == null:
				print("[check] %s surface %d primitive=%d NO INDEX ARRAY verts=%d" % [
					child.name, surface, prim, verts.size()])
				continue
			var max_index := -1
			var zero_area := 0
			for i in range(indices.size()):
				max_index = maxi(max_index, indices[i])
			for t in range(0, indices.size() - 2, 3):
				var a := verts[indices[t]]
				var b := verts[indices[t + 1]]
				var c := verts[indices[t + 2]]
				if (b - a).cross(c - a).length_squared() < 1e-9:
					zero_area += 1
			print("[check] %s surface %d primitive=%d indices=%d verts=%d max_index=%d zero_area_tris=%d" % [
				child.name, surface, prim, indices.size(), verts.size(), max_index, zero_area])
	print("[check] buildings=%d roads=%d triangles=%d vertices=%d bad=%d" % [
		builder.building_count, builder.road_count, builder.triangle_count, total, bad])
	quit()
