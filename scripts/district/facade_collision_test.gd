extends Node3D

## Focused physics regression test for the standalone Alexandria facade prototype.
## Run: godot --headless --path . res://scenes/facade_collision_test.tscn

const FACADE := preload("res://scenes/alexandria_facade_prototype.tscn")
const FRONT_Z := -6.0
const WALL_T := 0.34
const FLOOR_H := 3.15
const FLOORS := 5
const WINDOW_CENTRES := [-7.0, -3.5, 0.0, 3.5, 7.0]
const SHOP_CENTRES := [-6.0, 0.0, 6.0]

var passed := 0
var failed := 0
var probe := BoxShape3D.new()


func _ready() -> void:
	print("=== Alexandria facade collision regression ===")
	probe.size = Vector3(0.38, 1.35, 0.28)
	add_child(FACADE.instantiate())
	# Allow generated StaticBody3D shapes to enter the physics broadphase.
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := get_world_3d().direct_space_state
	var front_wall_z := FRONT_Z - WALL_T * 0.5

	for floor in range(1, FLOORS):
		var floor_bottom := float(floor) * FLOOR_H
		var y := floor_bottom + 1.63
		for bay in range(WINDOW_CENTRES.size()):
			var x: float = WINDOW_CENTRES[bay]
			_expect_clear(space, Vector3(x, y, front_wall_z),
				"floor %d window %d opening" % [floor + 1, bay + 1])
			for side in [-1.0, 1.0]:
				_expect_blocked(space, Vector3(x + side * 1.58, y, front_wall_z),
					"floor %d window %d masonry pier %s" % [floor + 1, bay + 1, str(side)])

	for bay in range(SHOP_CENTRES.size()):
		var x: float = SHOP_CENTRES[bay]
		for side in [-1.0, 1.0]:
			_expect_clear(space, Vector3(x + side * 1.35, 1.45, front_wall_z),
				"shop bay %d passage %s" % [bay + 1, str(side)])
		_expect_blocked(space, Vector3(x, 1.45, front_wall_z),
			"shop bay %d central masonry pier" % [bay + 1])

	_expect_blocked(space, Vector3(0.0, 8.0, 6.0 - WALL_T * 0.5), "rear wall remains solid")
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
