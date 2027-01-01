extends Node3D

const KioskScript := preload("res://scripts/district/alexandria_street_kiosk.gd")
const EXPECTED_CHECKS := 7
var checks := 0
var failures: PackedStringArray = PackedStringArray()

func _ready() -> void:
	print("=== The Real City :: Alexandria street kiosk regression ===")
	var kiosk = KioskScript.new()
	kiosk.name = "KioskFixture"
	add_child(kiosk)
	await get_tree().process_frame
	_expect(kiosk._built, "kiosk builds on scene entry")
	var mesh_count := 0
	for child in kiosk.get_children():
		if child is MeshInstance3D and child.mesh != null:
			mesh_count += 1
	_expect(mesh_count >= 6, "geometry is merged into material meshes (%d)" % mesh_count)
	_expect(kiosk.get_node_or_null("KioskSignArabic") is Label3D, "Arabic kiosk sign exists")
	_expect(kiosk.get_node_or_null("KioskSignEnglish") is Label3D, "English kiosk sign exists")
	var body := kiosk.get_node_or_null("KioskCollision") as StaticBody3D
	_expect(body != null, "kiosk has a static collision body")
	var shape_count := 0
	if body != null:
		for child in body.get_children():
			if child is CollisionShape3D and child.shape != null:
				shape_count += 1
	_expect(shape_count >= 8, "shell, counter and supports have collision (%d)" % shape_count)
	_expect(kiosk.triangle_count >= 180 and kiosk.collision_count == shape_count,
		"mesh and collision accounting match (%d triangles, %d colliders)" % [kiosk.triangle_count, kiosk.collision_count])
	print("[kiosk] checks=%d of %d failures=%d" % [checks, EXPECTED_CHECKS, failures.size()])
	for failure in failures:
		print("[kiosk] FAIL %s" % failure)
	print("RESULT: %s" % ("PASS" if failures.is_empty() and checks == EXPECTED_CHECKS else "FAIL"))
	get_tree().quit(0 if failures.is_empty() and checks == EXPECTED_CHECKS else 1)

func _expect(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("[kiosk] PASS %s" % label)
	else:
		print("[kiosk] FAIL %s" % label)
		failures.append(label)
