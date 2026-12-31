extends Node3D

## Landmark collision regression for the corniche, per
## docs/corniche-landmark-collision-design.md.
##
##   xvfb-run -a -s "-screen 0 640x360x24" godot --path . \
##       --rendering-driver opengl3 --resolution 320x180 \
##       res://scenes/corniche_landmark_collision_test.tscn
##
## The contract asks for four things and this checks each of them against the
## real district: sampled solid points on every landmark mass are blocked, the
## fort's courtyard is clear inside its own walls, the approaches around all
## three landmarks stay walkable, and no proxy blocks anything outside the
## landmark it stands for. It also checks that the district carries one shared
## collision body and that freeing the district frees its collision.
##
## The landmark meshes are authored blockout, not verified scans: this asserts
## collision behaviour and says nothing about whether the shapes are the real
## buildings.

const Builder := preload("res://scripts/district/district_builder.gd")
const DISTRICT := "res://world/districts/alexandria_corniche.json"

var checks := 0
var failures: PackedStringArray = PackedStringArray()
var probe := BoxShape3D.new()
var builder: Node3D


func _ready() -> void:
	probe.size = Vector3(0.4, 1.4, 0.4)
	builder = Builder.new()
	add_child(builder)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DISTRICT))
	builder.build(data, 0.0, load("res://assets/fonts/NotoSansArabic-Regular.ttf"))
	await get_tree().physics_frame
	await get_tree().physics_frame

	var landmarks: Dictionary = data.get("landmarks", {})
	var mosque := _origin(landmarks, "mosque")
	var fort := _origin(landmarks, "fort")
	var library := _origin(landmarks, "library")
	var space := get_world_3d().direct_space_state

	# Mosque: the hall and the minaret are solid, the street beside them is not.
	_expect_blocked(space, mosque + Vector3(0.0, 1.2, 0.0), "mosque mass")
	_expect_blocked(space, mosque + Vector3(12.0, 1.2, 6.0), "mosque minaret shaft")
	_expect_clear(space, mosque + Vector3(0.0, 1.2, 20.0), "mosque approach")
	_expect_clear(space, mosque + Vector3(-18.0, 1.2, 0.0), "mosque west approach")

	# Fort: four walls, four towers, the keep; the courtyard between them is clear.
	var side := 64.0
	for wall in [Vector3(0.0, 0.0, -side * 0.5), Vector3(0.0, 0.0, side * 0.5),
			Vector3(side * 0.5, 0.0, 0.0), Vector3(-side * 0.5, 0.0, 0.0)]:
		_expect_blocked(space, fort + wall + Vector3(0.0, 1.2, 0.0), "fort wall at %s" % str(wall))
	for corner in [Vector3(side * 0.5, 0.0, side * 0.5), Vector3(-side * 0.5, 0.0, -side * 0.5)]:
		_expect_blocked(space, fort + corner + Vector3(0.0, 1.2, 0.0), "fort tower at %s" % str(corner))
	_expect_blocked(space, fort + Vector3(0.0, 1.2, 6.0), "fort keep")
	_expect_clear(space, fort + Vector3(-20.0, 1.2, -20.0), "fort courtyard")
	_expect_clear(space, fort + Vector3(20.0, 1.2, -20.0), "fort courtyard, other side")

	# Library: plinth, pool and the tilted disc are solid; the plaza is not.
	_expect_blocked(space, library + Vector3(0.0, 1.2, 0.0), "library plinth and disc")
	_expect_blocked(space, library + Vector3(0.0, 1.2, -52.0), "library reflecting pool")
	_expect_clear(space, library + Vector3(60.0, 1.2, 0.0), "library plaza east")
	_expect_clear(space, library + Vector3(0.0, 1.2, 60.0), "library plaza south")

	# Nothing blocks outside the footprint each landmark stands on.
	for entry in [[mosque, 20.0], [fort, 40.0], [library, 55.0]]:
		var origin: Vector3 = entry[0]
		var reach: float = entry[1]
		_expect_clear(space, origin + Vector3(reach, 1.2, reach), "clear outside the landmark at %s" % str(origin))

	# One shared body, and freeing the district takes its collision with it.
	var body: Node = builder.get_node_or_null("DistrictCollision")
	_ok(body != null, "the district carries a collision body")
	_ok(builder.collision_bodies == 1, "one collision body for the whole district (%d)" % builder.collision_bodies)
	print("[landmark] shapes: %d total, %d buildings, %d landmark parts, %d props" % [
		builder.collision_shapes, builder.building_count, builder.collision_landmark_shapes,
		builder.collision_prop_shapes])
	builder.free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	space = get_world_3d().direct_space_state
	_expect_clear(space, mosque + Vector3(0.0, 1.2, 0.0), "freeing the district frees its collision")

	print("[landmark] %d checks, %d failures" % [checks, failures.size()])
	for failure in failures:
		print("[landmark] FAIL %s" % failure)
	print("[landmark] %s" % ("PASS" if failures.is_empty() else "FAIL"))
	print("[landmark] exit %d" % (0 if failures.is_empty() else 1))
	get_tree().quit(0 if failures.is_empty() else 1)


func _origin(landmarks: Dictionary, key: String) -> Vector3:
	var spec: Dictionary = landmarks.get(key, {})
	return Vector3(float(spec.get("x", 0.0)), 0.0, float(spec.get("z", 0.0)))


func _expect_clear(space: PhysicsDirectSpaceState3D, at: Vector3, label: String) -> void:
	var hits := _query(space, at)
	_ok(hits.is_empty(), "%s (found %d)" % [label, hits.size()])


func _expect_blocked(space: PhysicsDirectSpaceState3D, at: Vector3, label: String) -> void:
	var hits := _query(space, at)
	_ok(not hits.is_empty(), label)


func _query(space: PhysicsDirectSpaceState3D, at: Vector3) -> Array:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = probe
	query.transform = Transform3D(Basis.IDENTITY, at)
	query.collision_mask = 0xFFFFFFFF
	query.collide_with_bodies = true
	query.collide_with_areas = false
	query.margin = 0.01
	return space.intersect_shape(query)


func _ok(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("[landmark] ok   %s" % label)
	else:
		failures.append(label)
		print("[landmark] FAIL %s" % label)
