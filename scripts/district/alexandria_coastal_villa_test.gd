extends SceneTree

const PREVIEW := preload("res://scenes/alexandria_coastal_villa.tscn")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var villa := PREVIEW.instantiate()
	root.add_child(villa)
	await process_frame
	var mesh_groups := 0
	var surface_count := 0
	for child in villa.get_children():
		if child is MeshInstance3D:
			mesh_groups += 1
			if child.mesh == null or child.mesh.get_surface_count() == 0:
				push_error("Empty coastal villa mesh: " + child.name)
				quit(1)
				return
			surface_count += child.mesh.get_surface_count()
	if mesh_groups < 6:
		push_error("Coastal villa did not build its expected material groups")
		quit(1)
		return
	var collision := villa.get_node_or_null("CoastalVillaCollision") as StaticBody3D
	if collision == null or collision.get_child_count() < 4:
		push_error("Coastal villa collision shell is missing or incomplete")
		quit(1)
		return
	print("[alexandria-coastal-villa] mesh_groups=%d surfaces=%d collision_shapes=%d" % [mesh_groups, surface_count, collision.get_child_count()])
	print("[alexandria-coastal-villa] RESULT: PASS")
	quit(0)
