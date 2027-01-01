extends Node3D

const Walkup := preload("res://scripts/district/alexandria_detailed_walkup.gd")

func _ready() -> void:
	var building := Walkup.new()
	add_child(building)
	building.build()
	var mesh_nodes := 0
	var material_names: Array[String] = []
	for child in building.get_children():
		if child is MeshInstance3D:
			mesh_nodes += 1
			if child.mesh == null or child.mesh.get_surface_count() == 0:
				push_error("Empty facade mesh: " + child.name)
				get_tree().quit(1)
				return
			material_names.append(child.name)
	if mesh_nodes < 8:
		push_error("Detailed facade did not create its expected material groups")
		get_tree().quit(1)
		return
	if building.get_node_or_null("WalkupCollision") == null:
		push_error("Walk-up collision body is missing")
		get_tree().quit(1)
		return
	print("[alexandria-walkup] mesh_groups=%d groups=%s collision=present" % [mesh_nodes, str(material_names)])
	print("[alexandria-walkup] RESULT: PASS")
	get_tree().quit(0)
