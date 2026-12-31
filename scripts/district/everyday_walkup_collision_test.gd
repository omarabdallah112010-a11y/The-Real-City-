extends Node3D

## Regression test for everyday walk-up shop, entry and upper window openings.
## Run: godot --headless --path . res://scenes/everyday_walkup_collision_test.tscn

const BUILDING := preload("res://scenes/alexandria_everyday_walkup.tscn")
const FRONT_Z := -5.5 - 0.16
const FLOOR_H := 3.10

var passed := 0
var failed := 0
var probe := BoxShape3D.new()

func _ready() -> void:
	print("=== Alexandria everyday walk-up collision regression ===")
	probe.size = Vector3(0.30, 1.10, 0.26)
	add_child(BUILDING.instantiate())
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := get_world_3d().direct_space_state
	_expect_clear(space, Vector3(-3.4, 1.40, FRONT_Z), "shopfront remains open")
	_expect_clear(space, Vector3(3.0, 1.38, FRONT_Z), "residential entry remains open")
	for x in [-6.35, 0.4, 5.55]:
		_expect_blocked(space, Vector3(x, 1.42, FRONT_Z), "ground pier x=%s" % x)
	for floor_index in range(1, 4):
		var y := float(floor_index) * FLOOR_H + 1.58
		for x in [-3.3, 3.3]:
			_expect_clear(space, Vector3(x, y, FRONT_Z), "floor %d window x=%s" % [floor_index + 1, x])
		_expect_blocked(space, Vector3(0.0, y, FRONT_Z), "floor %d central pier" % (floor_index + 1))
	_expect_blocked(space, Vector3(0.0, 7.0, 5.34), "rear wall remains solid")
	print("checks=%d passed=%d failed=%d" % [passed + failed, passed, failed])
	print("RESULT: %s" % ("PASS" if failed == 0 else "FAIL"))
	get_tree().quit(0 if failed == 0 else 1)

func _expect_clear(space: PhysicsDirectSpaceState3D, at: Vector3, label: String) -> void:
	var hits := _query(space, at)
	_record(label, hits.is_empty(), "expected opening, found %d collision(s)" % hits.size())

func _expect_blocked(space: PhysicsDirectSpaceState3D, at: Vector3, label: String) -> void:
	var hits := _query(space, at)
	_record(label, not hits.is_empty(), "expected masonry collision, found none")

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
