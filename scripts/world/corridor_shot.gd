extends Node3D

## Dev tool: one frame of the streamed world from a given point, at a fixed
## camera height, so two places can be compared without the camera being the
## difference between them.
##
##   SHOT_X=67072 SHOT_Z=2560 SHOT_NAME=corridor_road xvfb-run -a \
##     -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
##     res://scenes/corridor_shot.tscn

const RootScript := preload("res://scripts/world/world_root.gd")
const OUT_DIR := "/downloads"
const EYE_HEIGHT := 8.0
const LOOK_AHEAD := 1400.0

## Which node does a visible box belong to? Prints every mesh near the camera
## with its path, its size and whether its material carries an albedo texture, so
## "white building" can be traced to a district or to something that is not one.
func _inspect(world, near: Vector3) -> void:
	var found: Array = []
	# From the scene root, not from the world node: a streamer that parents its
	# chunks somewhere else would otherwise read as "0 meshes", which is exactly
	# how this check lied the first time.
	_walk(get_tree().root, near, found)
	found.sort_custom(func(a, b): return a["dist"] < b["dist"])
	# Written as it happens, not printed: a killed run has to leave its evidence
	# behind. Every line is flushed, so a timeout costs nothing.
	var log := FileAccess.open("/downloads/inspect.log", FileAccess.WRITE)
	# The three numbers that make "0 within 1200 m" mean something: where the
	# camera is, how many meshes exist at all, and how far the nearest one is.
	# A check that can report zero without saying what it looked at is not a
	# check, it is a coincidence.
	var total := found.size()
	# What the walk actually looked at, printed before any count. A zero total has
	# to read as the walk being broken, not as a finding, and that is only possible
	# if the tree it walked is on the record beside the number.
	var scene_path := "null"
	if get_tree().current_scene != null:
		scene_path = str(get_tree().current_scene.get_path())
	print("[inspect] root %s, %d children, current_scene %s" % [
		str(get_tree().root.get_path()), get_tree().root.get_child_count(), scene_path])
	if log != null:
		log.store_line("[inspect] root %s, %d children, current_scene %s" % [
			str(get_tree().root.get_path()), get_tree().root.get_child_count(), scene_path])
		log.flush()
	# The number the proxy question is answered with: how many procedural building
	# boxes are actually drawn, and how far the nearest one is. A count with no
	# distance cannot say whether a cull is needed; a distance with no count cannot
	# say whether the walk found the boxes at all.
	var proxies := 0
	var nearest_proxy := 1e9
	for item in found:
		var path := String(item["path"])
		if path.contains("/Chunk_") and path.contains("Buildings"):
			proxies += 1
			nearest_proxy = minf(nearest_proxy, float(item["dist"]))
	print("[inspect] %d procedural building proxies drawn, nearest %s" % [
		proxies, "none" if proxies == 0 else "%.0f m" % nearest_proxy])
	if log != null:
		log.store_line("[inspect] %d procedural building proxies drawn, nearest %s" % [
			proxies, "none" if proxies == 0 else "%.0f m" % nearest_proxy])
		log.flush()
	print("[inspect] camera point %s, %d mesh nodes in the tree, %d within 1200 m" % [
		str(near), total, _near_count(found, 1200.0)])
	if log != null:
		log.store_line("[inspect] camera point %s" % str(near))
		log.store_line("[inspect] %d mesh nodes in the tree, %d within 1200 m" % [total, _near_count(found, 1200.0)])
		for i in range(mini(5, total)):
			log.store_line("[inspect] nearest %d: %6.0f m  %s  at %s" % [i + 1, found[i]["dist"],
				found[i]["path"], str(found[i]["at"])])
		log.flush()
	if total == 0:
		print("[inspect] BROKEN: the walk found no mesh nodes at all, so this check cannot say where the boxes come from")
		if log != null:
			log.store_line("[inspect] BROKEN: the walk found no mesh nodes at all")
			log.flush()
	for i in range(mini(14, found.size())):
		var item: Dictionary = found[i]
		var line := "%6.0f m  %-52s size %5.1f x %5.1f x %5.1f  tex %s  mat %s" % [
			item["dist"], item["path"], item["size"].x, item["size"].y, item["size"].z,
			str(item["texture"]), item["material"]]
		print("[inspect] " + line)
		if log != null:
			log.store_line(line)
			log.flush()


func _all_meshes(node: Node) -> Array:
	var out: Array = []
	for child in node.get_children():
		if child is MeshInstance3D:
			out.append(child)
		out.append_array(_all_meshes(child))
	return out


func _near_count(found: Array, limit: float) -> int:
	var count := 0
	for item in found:
		if float(item["dist"]) <= limit:
			count += 1
	return count


func _walk(node: Node, near: Vector3, found: Array) -> void:
	for child in node.get_children():
		if child is MultiMeshInstance3D:
			var multi := child as MultiMeshInstance3D
			var mdist := multi.global_position.distance_to(near)
			if multi.is_visible_in_tree():
				var count := 0
				if multi.multimesh != null:
					count = multi.multimesh.instance_count
				found.append({"dist": mdist, "path": str(multi.get_path()) + " [MultiMesh x%d]" % count,
					"size": Vector3.ZERO, "texture": "multimesh", "material": "n/a", "at": multi.global_position})
		if child is MeshInstance3D:
			var instance := child as MeshInstance3D
			if instance.mesh != null and instance.is_visible_in_tree():
				# The node's position is not where its geometry is: a far-land mesh
				# or a baked city proxy sits at the world origin and draws a box two
				# hundred metres from the camera. Measure the transformed bounds.
				var bounds: AABB = instance.global_transform * instance.mesh.get_aabb()
				var dist := 0.0 if bounds.has_point(near) else bounds.get_center().distance_to(near)
				# get_surface_material() does not exist on MeshInstance3D in Godot 4:
				# the call threw on the first mesh in the tree, which aborted the whole
				# walk and reported "0 meshes" for a frame full of geometry. It took
				# three inspector variants and a control run to find, and the fix is to
				# ask the mesh, then fall back to the override.
				var material: Material = instance.material_override
				if material == null and instance.mesh.get_surface_count() > 0:
					material = instance.mesh.surface_get_material(0)
				var texture := "none"
				var material_name := "null"
				if material is StandardMaterial3D:
					var standard := material as StandardMaterial3D
					texture = "yes" if standard.albedo_texture != null else "NO"
					material_name = "#%s" % standard.albedo_color.to_html(false)
				found.append({"dist": dist, "path": str(instance.get_path()), "size": instance.mesh.get_aabb().size,
					"texture": texture, "material": material_name, "at": instance.global_position})
		_walk(child, near, found)


func _ready() -> void:
	var x := float(OS.get_environment("SHOT_X"))
	var z := float(OS.get_environment("SHOT_Z"))
	var name := OS.get_environment("SHOT_NAME")
	var world = RootScript.new()
	world.name = "WorldRoot"
	add_child(world)
	var player := Node3D.new()
	player.name = "ShotPlayer"
	add_child(player)
	player.global_position = Vector3(x, 0.0, z)
	world.attach_player(player)
	var camera := Camera3D.new()
	camera.fov = 65.0
	camera.near = 0.5
	camera.far = 20000.0
	camera.current = true
	add_child(camera)
	for i in range(int(OS.get_environment("SHOT_SETTLE")) if OS.has_environment("SHOT_SETTLE") else 90):
		await get_tree().process_frame
	if OS.has_environment("SHOT_INSPECT"):
		_inspect(world, Vector3(x, EYE_HEIGHT, z))
	# SHOT_HIDE=Ground,Osm_land hides every mesh whose node name contains one of
	# the given strings. A frame that is empty because something is drawn over the
	# geometry and a frame that is empty because the geometry is not there look
	# identical, and hiding one layer at a time is how they are told apart.
	# SHOT_BOUNDS=1 prints where each nearby mesh actually is in world space,
	# beside the camera's own position. Bounds computed in one space and tested
	# against a camera in another look exactly like geometry that is not drawn, so
	# the space is the first thing to check and the cheapest to print.
	if OS.has_environment("SHOT_BOUNDS"):
		var cam := Vector3(x - 260.0, EYE_HEIGHT, z)
		var items: Array = []
		for node in _all_meshes(get_tree().root):
			var mi := node as MeshInstance3D
			if mi.mesh == null:
				continue
			var box: AABB = mi.global_transform * mi.mesh.get_aabb()
			items.append({"d": box.get_center().distance_to(cam), "name": String(mi.get_path()),
				"centre": box.get_center(), "size": box.size,
				"verts": (mi.mesh as ArrayMesh).surface_get_array_len(0) if mi.mesh is ArrayMesh and mi.mesh.get_surface_count() > 0 else -1})
		items.sort_custom(func(a, b): return a["d"] < b["d"])
		print("[bounds] camera %s" % str(cam))
		# Is the player's chunk still building? A frame taken mid-build is a frame
		# of half a district, and that is a different finding from a district that
		# finished and drew nothing.
		var ptile: Vector2i = world.streamer.world_to_tile(Vector3(x, 0.0, z))
		if world.streamer.chunks.has(ptile):
			var pc = world.streamer.chunks[ptile]
			var pverts := 0
			var pnodes := 0
			for node in _all_meshes(pc):
				pnodes += 1
				if (node as MeshInstance3D).mesh is ArrayMesh and (node as MeshInstance3D).mesh.get_surface_count() > 0:
					pverts += (node as MeshInstance3D).mesh.surface_get_array_len(0)
			print("[bounds] player chunk %s: pending_district=%s build_part=%s meshes=%d verts=%d district=%s" % [
				str(ptile), str(pc.pending_district), String(pc.build_part), pnodes, pverts, String(pc.district_id)])
			# Every mesh of the player's chunk, written to a file: the question is
			# whether the geometry near the camera exists once, twice or not at all,
			# and that is read off the list rather than guessed from a frame.
			if OS.has_environment("SHOT_CHUNK_LIST"):
				var out := FileAccess.open("/downloads/chunk_meshes.log", FileAccess.WRITE)
				if out != null:
					for node in _all_meshes(pc):
						var mi2 := node as MeshInstance3D
						if mi2.mesh == null:
							continue
						var b2: AABB = mi2.global_transform * mi2.mesh.get_aabb()
						var v2 := (mi2.mesh as ArrayMesh).surface_get_array_len(0) if mi2.mesh is ArrayMesh and mi2.mesh.get_surface_count() > 0 else -1
						out.store_line("%s verts %d centre %.1f %.1f %.1f size %.1f %.1f %.1f" % [
							String(mi2.name), v2, b2.get_center().x, b2.get_center().y, b2.get_center().z,
							b2.size.x, b2.size.y, b2.size.z])
					out.close()
					print("[bounds] wrote chunk_meshes.log")
		else:
			print("[bounds] player chunk %s is not in the streamer" % str(ptile))
		for item in items.slice(0, 12):
			print("[bounds] %7.1f m  %-58s centre %s size %s verts %d" % [
				item["d"], item["name"], str(item["centre"]), str(item["size"]), item["verts"]])
	if OS.has_environment("SHOT_HIDE"):
		var patterns := OS.get_environment("SHOT_HIDE").split(",")
		var hidden := 0
		for node in _all_meshes(get_tree().root):
			for pattern in patterns:
				if String(node.name).contains(pattern):
					node.visible = false
					hidden += 1
					break
		print("[shot] hid %d mesh nodes matching %s" % [hidden, OS.get_environment("SHOT_HIDE")])
	# A street-level frame is the default; SHOT_EYE raises the eye and SHOT_TOP
	# looks straight down, because "the buildings are missing" and "the buildings
	# are somewhere else" look identical from eight metres up.
	var eye := float(OS.get_environment("SHOT_EYE")) if OS.has_environment("SHOT_EYE") else EYE_HEIGHT
	camera.global_position = Vector3(x - 260.0, eye, z)
	if OS.has_environment("SHOT_TOP"):
		# Straight down with the camera's own axes instead of look_at, whose up
		# vector is degenerate when the target is directly below: this way screen
		# right is +x and screen up is -z, so a top-down frame can be laid against
		# a plot of the same coordinates without guessing a rotation.
		camera.global_position = Vector3(x - 260.0, eye, z)
		camera.rotation = Vector3(-PI / 2.0, 0.0, 0.0)
	else:
		camera.look_at(Vector3(x - 260.0 + LOOK_AHEAD, 2.0, z), Vector3.UP)
	for i in range(4):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var path := "%s/%s.png" % [OUT_DIR, name]
	image.save_png(path)
	print("[shot] %s at %.0f, %.0f saved %s %dx%d, chunks=%d" % [name, x, z, path,
		image.get_width(), image.get_height(), world.streamer.chunks.size()])
	get_tree().quit(0)
