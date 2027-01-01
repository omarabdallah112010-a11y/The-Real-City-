extends Node3D

const SignalScript := preload("res://scripts/district/alexandria_traffic_signal.gd")
const EXPECTED_CHECKS := 12

var checks := 0
var failures: PackedStringArray = PackedStringArray()

func _ready() -> void:
	print("=== The Real City :: Alexandria traffic signal regression ===")
	var signal_prop = SignalScript.new()
	signal_prop.name = "TrafficSignalFixture"
	signal_prop.auto_cycle = false
	add_child(signal_prop)
	await get_tree().process_frame

	_expect(signal_prop._built, "signal builds once on scene entry")
	var mesh_count := 0
	for child in signal_prop.get_children():
		if child is MeshInstance3D and child.mesh != null:
			mesh_count += 1
	_expect(mesh_count >= 5, "pole and housing are batched by material (%d meshes including lenses)" % mesh_count)
	_expect(signal_prop.get_node_or_null("TrafficSignalCollision") is StaticBody3D, "pole and housing have static collision")
	_expect(signal_prop.get_node_or_null("RedLens") is MeshInstance3D, "red lens exists")
	_expect(signal_prop.get_node_or_null("AmberLens") is MeshInstance3D, "amber lens exists")
	_expect(signal_prop.get_node_or_null("GreenLens") is MeshInstance3D, "green lens exists")
	_expect(signal_prop.get_node_or_null("TrafficSignalArabic") is Label3D, "Arabic traffic signal label exists")
	_expect(signal_prop.current_phase == SignalScript.Phase.RED and signal_prop.get_phase_name() == "red", "red is the initial phase")
	signal_prop.advance_phase()
	_expect(signal_prop.current_phase == SignalScript.Phase.GREEN and signal_prop.get_phase_name() == "green", "phase advances from red to green")
	signal_prop.advance_phase()
	_expect(signal_prop.current_phase == SignalScript.Phase.AMBER and signal_prop.get_phase_name() == "amber", "phase advances from green to amber")
	signal_prop.advance_phase()
	_expect(signal_prop.current_phase == SignalScript.Phase.RED, "phase sequence wraps from amber to red")

	var body := signal_prop.get_node_or_null("TrafficSignalCollision") as StaticBody3D
	var shape_count := 0
	if body != null:
		for child in body.get_children():
			if child is CollisionShape3D and child.shape != null:
				shape_count += 1
	_expect(signal_prop.triangle_count >= 96 and signal_prop.collision_count == shape_count and shape_count >= 3,
		"geometry and collision accounting are consistent (%d triangles, %d colliders)" % [signal_prop.triangle_count, shape_count])

	print("[traffic-signal] checks=%d of %d failures=%d" % [checks, EXPECTED_CHECKS, failures.size()])
	for failure in failures:
		print("[traffic-signal] FAIL %s" % failure)
	print("RESULT: %s" % ("PASS" if failures.is_empty() and checks == EXPECTED_CHECKS else "FAIL"))
	get_tree().quit(0 if failures.is_empty() and checks == EXPECTED_CHECKS else 1)

func _expect(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("[traffic-signal] PASS %s" % label)
	else:
		print("[traffic-signal] FAIL %s" % label)
		failures.append(label)
