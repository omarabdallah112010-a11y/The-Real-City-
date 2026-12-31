extends Node3D

## Regression test for the narrow-frontage heritage facade collision.
## Run: godot --headless --path . res://scenes/heritage_facade_collision_test.tscn

const FACADE := preload("res://scenes/alexandria_heritage_facade.tscn")
const FRONT_Z := -4.5 - 0.16
const FLOOR_H := 3.35
const FLOORS := 3

var passed := 0
var failed := 0
var probe := BoxShape3D.new()

func _ready() -> void:
	print("=== Alexandria heritage facade collision regression ===")
	probe.size = Vector3(0.30, 1.15, 0.26)
	add_child(FACADE.instantiate())
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := get_world_3d().direct_space_state

	_expect_clear(space, Vector3(0.0, 1.40, FRONT_Z), "shop entrance remains open")
	for x in [-5.0, 5.0]:
		_expect_clear(space, Vector3(x, 1.62, FRONT_Z), "ground shutter window x=%s remains open" % x)
	for x in [-3.5625, 3.5625]:
		_expect_blocked(space, Vector3(x, 1.42, FRONT_Z), "ground masonry pier x=%s" % x)

	for floor_index in range(1, FLOORS):
		var y := float(floor_index) * FLOOR_H + 1.78
		for x in [-4.0, 0.0, 4.0]:
			_expect_clear(space, Vector3(x, y, FRONT_Z), "floor %d window x=%s remains open" % [floor_index + 1, x])
		for x in [-2.0, 2.0]:
			_expect_blocked(space, Vector3(x, y, FRONT_Z), "floor %d central pier x=%s" % [floor_index + 1, x])

	_expect_blocked(space, Vector3(0.0, 7.0, 4.5 - 0.16), "rear wall remains solid")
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
