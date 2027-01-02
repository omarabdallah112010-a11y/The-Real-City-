extends SceneTree

const ProgressionScript := preload("res://scripts/skills/activity_progression.gd")


func _initialize() -> void:
	var failures := 0
	var progression = ProgressionScript.new()
	failures += _check(progression.get_skill("swimming") == 0.0, "swimming starts untrained")
	failures += _check(progression.get_skill("running") == 0.0, "running starts untrained")
	var swim = progression.record_session("swimming", 30.0, 0.7, 0.0)
	failures += _check(bool(swim.get("accepted", false)), "swim session accepted")
	failures += _check(progression.get_skill("swimming") > 0.0, "swimming skill improves")
	failures += _check(progression.get_skill("running") == 0.0, "swimming does not change running")
	var run = progression.record_session("running", 25.0, 0.8, 0.1)
	failures += _check(bool(run.get("accepted", false)), "run session accepted")
	failures += _check(progression.get_skill("running") > 0.0, "running skill improves")
	failures += _check(progression.get_session_count("running") == 1, "session count recorded")
	failures += _check(not progression.record_session("cycling", 20.0).get("accepted", true), "unsupported activity rejected")
	failures += _check(not progression.record_session("running", -5.0).get("accepted", true), "invalid duration rejected")
	failures += _check(progression.record_session("running", 999.0).get("minutes_recorded", 0.0) == ProgressionScript.MAX_SESSION_MINUTES, "session duration safely capped")
	var early_gain := float(progression.record_session("swimming", 30.0).get("skill_gain", 0.0))
	var late_gain := float(progression.record_session("swimming", 30.0).get("skill_gain", 0.0))
	failures += _check(late_gain < early_gain, "progression has diminishing returns")
	failures += _check(progression.get_skill("swimming") <= ProgressionScript.MAX_SKILL, "skill has hard ceiling")
	failures += _check(progression.get_speed_multiplier("swimming") <= 1.0 + ProgressionScript.MAX_SWIM_SPEED_BONUS, "swim speed bonus capped")
	failures += _check(progression.get_speed_multiplier("running") <= 1.0 + ProgressionScript.MAX_RUN_SPEED_BONUS, "run speed bonus capped")
	var saved: Dictionary = progression.to_save_data()
	var restored = ProgressionScript.new()
	failures += _check(restored.load_save_data(saved), "save data restores")
	failures += _check(is_equal_approx(restored.get_skill("swimming"), progression.get_skill("swimming")), "swim skill persists")
	failures += _check(is_equal_approx(restored.get_skill("running"), progression.get_skill("running")), "run skill persists")
	failures += _check(not restored.load_save_data({"version": 99}), "unknown save version rejected")
	if failures == 0:
		print("ACTIVITY_PROGRESSION: PASS")
	else:
		push_error("ACTIVITY_PROGRESSION: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)


func _check(condition: bool, label: String) -> int:
	if condition:
		print("  PASS: %s" % label)
		return 0
	push_error("  FAIL: %s" % label)
	return 1
