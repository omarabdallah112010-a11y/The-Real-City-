extends SceneTree

const PREVIEW := preload("res://scenes/alexandria_detailed_walkup.tscn")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var building := PREVIEW.instantiate()
	root.add_child(building)
	await process_frame
	var mesh_nodes := 0
	var material_names: Array[String] = []
	for child in building.get_children():
		if child is MeshInstance3D:
			mesh_nodes += 1
			if child.mesh == null or child.mesh.get_surface_count() == 0:
				push_error("Empty facade mesh: " + child.name)
				quit(1)
				return
			material_names.append(child.name)
	if mesh_nodes < 8:
		push_error("Detailed facade did not create its expected material groups")
		quit(1)
		return
	var plaster_node := building.get_node_or_null("Walkup_plaster") as MeshInstance3D
	if plaster_node == null:
		push_error("Textured plaster mesh is missing")
		quit(1)
		return
	var plaster_material := plaster_node.get_active_material(0) as StandardMaterial3D
	if plaster_material == null or plaster_material.albedo_texture == null or not plaster_material.normal_enabled or plaster_material.normal_texture == null or plaster_material.roughness_texture == null:
		push_error("Facade plaster is missing its PBR albedo, normal or roughness map")
		quit(1)
		return
	if building.get_node_or_null("WalkupCollision") == null:
		push_error("Walk-up collision body is missing")
		quit(1)
		return
	print("[alexandria-walkup] mesh_groups=%d groups=%s collision=present" % [mesh_nodes, str(material_names)])
	print("[alexandria-walkup] RESULT: PASS")
	quit(0)
