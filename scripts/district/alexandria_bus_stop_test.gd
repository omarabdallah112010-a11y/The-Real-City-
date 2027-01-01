extends Node3D

## Structural and collision regression for the reusable Alexandrian bus-stop prop.

const StopScript := preload("res://scripts/district/alexandria_bus_stop.gd")
const EXPECTED_CHECKS := 7

var checks := 0
var failures: PackedStringArray = PackedStringArray()


func _ready() -> void:
	print("=== The Real City :: Alexandria bus stop regression ===")
	var stop = StopScript.new()
	stop.name = "BusStopFixture"
	add_child(stop)
	await get_tree().process_frame

	_expect(stop._built, "the bus stop builds once when added to the scene")
	var mesh_count := 0
	for child in stop.get_children():
		if child is MeshInstance3D and child.mesh != null:
			mesh_count += 1
	_expect(mesh_count >= 6, "geometry is merged into material surfaces (%d mesh surfaces)" % mesh_count)
	_expect(stop.get_node_or_null("StopSignArabic") is Label3D, "Arabic bus-stop sign is present")
	_expect(stop.get_node_or_null("StopSignEnglish") is Label3D, "English bus-stop sign is present")
	var body := stop.get_node_or_null("BusStopCollision") as StaticBody3D
	_expect(body != null, "the shelter has a static collision body")
	var shape_count := 0
	if body != null:
		for child in body.get_children():
			if child is CollisionShape3D and child.shape != null:
				shape_count += 1
	_expect(shape_count >= 8, "platform, frame, bench and sign have structural collision (%d shapes)" % shape_count)
	_expect(stop.triangle_count >= 180 and stop.collision_count == shape_count,
		"mesh and collision accounting are consistent (%d triangles, %d colliders)" % [
			stop.triangle_count, stop.collision_count])

	print("[bus-stop] checks=%d of %d failures=%d" % [checks, EXPECTED_CHECKS, failures.size()])
	for failure in failures:
		print("[bus-stop] FAIL %s" % failure)
	print("RESULT: %s" % ("PASS" if failures.is_empty() and checks == EXPECTED_CHECKS else "FAIL"))
	get_tree().quit(0 if failures.is_empty() and checks == EXPECTED_CHECKS else 1)


func _expect(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("[bus-stop] PASS %s" % label)
	else:
		print("[bus-stop] FAIL %s" % label)
		failures.append(label)
