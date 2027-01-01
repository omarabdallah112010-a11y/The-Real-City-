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
	if building.get_node_or_null("WalkupCollision") == null:
		push_error("Walk-up collision body is missing")
		quit(1)
		return
	print("[alexandria-walkup] mesh_groups=%d groups=%s collision=present" % [mesh_nodes, str(material_names)])
	print("[alexandria-walkup] RESULT: PASS")
	quit(0)
