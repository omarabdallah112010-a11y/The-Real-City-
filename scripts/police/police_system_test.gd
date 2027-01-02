extends SceneTree

const PoliceScript := preload("res://scripts/police/police_system.gd")
const PatrolCarScript := preload("res://scripts/police/police_patrol_vehicle.gd")


func _initialize() -> void:
	var failures := 0
	var police := PoliceScript.new()
	root.add_child.call_deferred(police)
	await process_frame
	failures += _check(police.wanted_level == 0, "starts calm")
	failures += _check(not police._hud_layer.visible, "HUD hidden while calm")
	police.report_incident(1, 1)
	failures += _check(police.wanted_level == 1, "minor incident gives one level")
	failures += _check(police.get_response_unit_count() == 1, "response count starts at one")
	failures += _check(police._hud_layer.visible, "HUD appears after report")
	police.report_incident(1, 3)
	failures += _check(police.wanted_level == 3, "witnesses increase report strength")
	police.set_wanted_level(5)
	failures += _check(police.wanted_level == 5, "wanted level capped at five")
	failures += _check(police.get_response_unit_count() == 5, "response count capped at five")
	police.advance_time(PoliceScript.QUIET_SECONDS_PER_LEVEL)
	failures += _check(police.wanted_level == 4, "quiet time removes one level")
	police.advance_time(PoliceScript.QUIET_SECONDS_PER_LEVEL * 4.0)
	failures += _check(police.wanted_level == 0, "quiet time clears alert")
	failures += _check(not police._hud_layer.visible, "HUD hides when cleared")
	police.report_incident(9, 1)
	failures += _check(police.wanted_level == 5, "incident severity clamped")
	police.set_wanted_level(0)
	var patrol := PatrolCarScript.new()
	root.add_child.call_deferred(patrol)
	await process_frame
	failures += _check(patrol.get_node_or_null("LowerBody") is MeshInstance3D, "patrol car body exists")
	failures += _check(patrol.get_node_or_null("Roof") is MeshInstance3D, "patrol car roof exists")
	failures += _check(patrol.get_node_or_null("RedBeacon") is MeshInstance3D, "red beacon exists")
	failures += _check(patrol.get_node_or_null("BlueBeacon") is MeshInstance3D, "blue beacon exists")
	if failures == 0:
		print("POLICE_SYSTEM: PASS")
	else:
		push_error("POLICE_SYSTEM: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)


func _check(condition: bool, label: String) -> int:
	if condition:
		print("  PASS: %s" % label)
		return 0
	push_error("  FAIL: %s" % label)
	return 1
