extends Node3D

## Regression test for coastal villa openings and masonry collision.
## Run: godot --headless --path . res://scenes/coastal_villa_collision_test.tscn

const VILLA := preload("res://scenes/alexandria_coastal_villa.tscn")
const FRONT_Z := -6.16
const FLOOR_H := 3.25

var passed := 0
var failed := 0
var probe := BoxShape3D.new()

func _ready() -> void:
	print("=== Alexandria coastal villa collision regression ===")
	probe.size = Vector3(0.30, 1.10, 0.26)
	add_child(VILLA.instantiate())
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := get_world_3d().direct_space_state
	for x in [-4.6, 0.0, 4.6]:
		_expect_clear(space, Vector3(x, 1.40, FRONT_Z), "ground opening x=%s" % x)
	for x in [-2.0, 2.0]:
		_expect_blocked(space, Vector3(x, 1.50, FRONT_Z), "ground masonry pier x=%s" % x)
	var upper_y := FLOOR_H + 1.72
	for x in [-4.2, 4.2]:
		_expect_clear(space, Vector3(x, upper_y, FRONT_Z), "upper terrace opening x=%s" % x)
	for x in [-1.95, 1.95]:
		_expect_blocked(space, Vector3(x, upper_y, FRONT_Z), "upper masonry pier x=%s" % x)
	_expect_blocked(space, Vector3(0.0, 6.0, 5.84), "rear wall remains solid")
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
