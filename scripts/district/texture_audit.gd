extends SceneTree

## What a district costs in texture memory, split into what is shared across every
## district and what belongs to this one.

func _init() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://world/districts/alexandria_corniche.json"))
	var builder = load("res://scripts/district/district_builder.gd").new()
	var holder := Node3D.new()
	holder.add_child(builder)
	get_root().add_child(holder)
	builder.build(data, 0.0, load("res://assets/fonts/NotoSansArabic-Regular.ttf"))
	await process_frame
	var seen := {}
	for node in _all(holder):
		var material: Material = null
		if node is MeshInstance3D:
			material = (node as MeshInstance3D).material_override
		elif node is MultiMeshInstance3D:
			material = (node as MultiMeshInstance3D).material_override
		if not (material is StandardMaterial3D):
			continue
		var standard := material as StandardMaterial3D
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
		var bytes: int = seen[key]
		if String(key).begins_with("res://assets/textures/"):
			shared += bytes
			print("[tex] SHARED   %-70s %5.2f MB" % [key, float(bytes) / 1048576.0])
		else:
			own += bytes
			print("[tex] DISTRICT %-70s %5.2f MB" % [key, float(bytes) / 1048576.0])
	print("[tex] shared across all districts: %d textures, %.2f MB" % [seen.size(), 0.0])
	print("[tex] TOTAL %d textures, %.2f MB — shared %.2f MB, this district only %.2f MB" % [
		seen.size(), float(shared + own) / 1048576.0, float(shared) / 1048576.0, float(own) / 1048576.0])
	quit()


func _all(node: Node) -> Array:
	var out: Array = [node]
	for child in node.get_children():
		out.append_array(_all(child))
	return out
