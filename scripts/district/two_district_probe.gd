extends SceneTree

## Builds both authored districts the way the streamer does and reports what they
## cost together: their numbers, their texture footprint split shared against
## per-district, and the frame from a camera that can see the seam between them.

func _init() -> void:
	var registry = load("res://scripts/district/district_registry.gd").new()
	registry.load_all()
	print("[two] districts in the index: %s" % str(registry.ids()))
	var root := Node3D.new()
	get_root().add_child(root)
	var font = load("res://assets/fonts/NotoSansArabic-Regular.ttf")
	var built := {}
	for coords in registry.by_tile.keys():
		var data: Dictionary = registry.district_for(coords)
		var builder
		if data.has("buildings") and data.has("roads"):
			builder = load("res://scripts/district/osm_district.gd").new()
		else:
			builder = load("res://scripts/district/district_builder.gd").new()
		root.add_child(builder)
		var started := Time.get_ticks_usec()
		builder.build(data, 0.0, font)
		var build_ms := float(Time.get_ticks_usec() - started) / 1000.0
		built[String(data.get("id", "?"))] = builder
		var calls := int(builder.get("draw_calls")) if builder.get("draw_calls") != null else int(builder.get("batch_count"))
		if builder.get("collision_shapes") != null:
			print("[two] %-20s collision bodies=%d shapes=%d triangles=%d" % [
				String(data.get("id", "?")), int(builder.collision_bodies),
				int(builder.collision_shapes), int(builder.collision_triangles)])
		print("[two] %-20s build=%.0f ms buildings=%d triangles=%d draws=%d hulls=%d skipped=%d" % [
			String(data.get("id", "?")), build_ms, builder.building_count, builder.triangle_count, calls,
			int(builder.get("fallback_hulls")) if builder.get("fallback_hulls") != null else -1,
			int(builder.get("skipped_polygons")) if builder.get("skipped_polygons") != null else -1])
	# Texture footprint, split shared against per-district.
	var seen := {}
	for node in _all(root):
		# A material can live on the node (material_override) or on the mesh's
		# surface, and both kinds are in the tree: the corniche uses overrides,
		# the OSM builder sets surface materials.
		var materials: Array = []
		if node is MeshInstance3D:
			var mesh_instance := node as MeshInstance3D
			if mesh_instance.material_override != null:
				materials.append(mesh_instance.material_override)
			if mesh_instance.mesh != null:
				for surface in range(mesh_instance.mesh.get_surface_count()):
					var surface_material := mesh_instance.mesh.surface_get_material(surface)
					if surface_material != null:
						materials.append(surface_material)
		elif node is MultiMeshInstance3D:
			var multimesh_instance := node as MultiMeshInstance3D
			if multimesh_instance.material_override != null:
				materials.append(multimesh_instance.material_override)
		for candidate in materials:
			if not (candidate is StandardMaterial3D):
				continue
			var standard := candidate as StandardMaterial3D
			for texture in [standard.albedo_texture, standard.normal_texture, standard.roughness_texture]:
				if texture is Texture2D:
					var path := (texture as Texture2D).resource_path
					var key := path if path != "" else "generated:%d" % (texture as Texture2D).get_instance_id()
					if not seen.has(key):
						var image: Image = (texture as Texture2D).get_image()
						seen[key] = image.get_data().size() if image != null else 0
	var shared := 0
	var own := 0
	for key in seen.keys():
		if String(key).begins_with("res://assets/textures/"):
			shared += int(seen[key])
		else:
			own += int(seen[key])
	print("[two] textures=%d total=%.2f MB shared=%.2f MB district-specific=%.2f MB" % [
		seen.size(), float(shared + own) / 1048576.0, float(shared) / 1048576.0, float(own) / 1048576.0])
	# Second build of the same district: if this is fast, the cost is one-time
	# texture work rather than geometry, and the fix is preloading, not streaming.
	for round_index in range(2):
		var again = load("res://scripts/district/district_builder.gd").new()
		root.add_child(again)
		var data: Dictionary = registry.district_for(Vector2i(-86, -481))
		var started := Time.get_ticks_usec()
		again.build(data, 0.0, font)
		print("[two] corniche rebuild %d: %.0f ms" % [round_index + 2, float(Time.get_ticks_usec() - started) / 1000.0])
	quit()


func _all(node: Node) -> Array:
	var out: Array = [node]
	for child in node.get_children():
		out.append_array(_all(child))
	return out
