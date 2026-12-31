extends Node3D

## Regression test for the standalone Alexandria corner mixed-use prototype.
## Run: godot --headless --path . res://scenes/alexandria_corner_mixed_use_collision_test.tscn

const BUILDING := preload("res://scenes/alexandria_corner_mixed_use.tscn")
const FRONT_Z := -8.16
const SIDE_X := 9.16
const FLOOR_H := 3.15

var passed := 0
var failed := 0
var probe := BoxShape3D.new()

func _ready() -> void:
	print("=== Alexandria corner mixed-use collision regression ===")
	probe.size = Vector3(0.30, 1.15, 0.26)
	add_child(BUILDING.instantiate())
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := get_world_3d().direct_space_state

	# Shop entrance is the deliberate gap between the shop glazing bay and pier.
	_expect_clear(space, Vector3(-0.75, 1.45, FRONT_Z), "front shop entrance remains open")
	_expect_blocked(space, Vector3(-9.0, 1.55, FRONT_Z), "front ground-floor masonry blocks")
	_expect_blocked(space, Vector3(4.5, 1.55, FRONT_Z), "front ground-floor right wall blocks")

	# Upper facade windows remain openings; opaque piers must still stop the player.
	for floor_index in range(1, 4):
		var y := float(floor_index) * FLOOR_H + 1.55
		_expect_clear(space, Vector3(-1.0, y, FRONT_Z), "front window left bay floor %d remains open" % floor_index)
		_expect_clear(space, Vector3(5.5, y, FRONT_Z), "front window right bay floor %d remains open" % floor_index)
		_expect_blocked(space, Vector3(2.5, y, FRONT_Z), "front centre pier floor %d blocks" % floor_index)

	# The side shop glazing bay is open in collision; side masonry is solid.
	_expect_clear(space, Vector3(SIDE_X + 0.18, 1.45, 0.0), "side shopfront opening remains clear")
	_expect_blocked(space, Vector3(SIDE_X, 1.55, 5.0), "side ground-floor masonry blocks")
	_expect_blocked(space, Vector3(SIDE_X, 6.6, 8.0), "rear wall blocks")

	print("checks=%d passed=%d failed=%d" % [passed + failed, passed, failed])
	print("RESULT: %s" % ("PASS" if failed == 0 else "FAIL"))
	get_tree().quit(0 if failed == 0 else 1)

func _expect_clear(space: PhysicsDirectSpaceState3D, at: Vector3, label: String) -> void:
	var hits := _query(space, at)
	_record(label, hits.is_empty(), "expected opening, found %d collision(s)" % hits.size())

func _expect_blocked(space: PhysicsDirectSpaceState3D, at: Vector3, label: String) -> void:
	var hits := _query(space, at)
	_record(label, not hits.is_empty(), "expected opaque wall collision, found none")

func _query(space: PhysicsDirectSpaceState3D, at: Vector3) -> Array[Dictionary]:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = probe
	query.transform = Transform3D(Basis.IDENTITY, at)
	query.collision_mask = 0xFFFFFFFF
	query.collide_with_bodies = true
	query.collide_with_areas = false
	query.margin = 0.01
	return space.intersect_shape(query, 8)

func _record(label: String, ok: bool, detail: String) -> void:
	if ok:
		passed += 1
		print("[PASS] %s" % label)
	else:
		failed += 1
		print("[FAIL] %s — %s" % [label, detail])
