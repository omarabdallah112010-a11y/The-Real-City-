class_name ActivityProgression
extends RefCounted

const ACTIVITIES := ["swimming", "running"]
const MAX_SKILL := 100.0
const MAX_SESSION_MINUTES := 180.0
const XP_SCALE := 1200.0
const MAX_SWIM_SPEED_BONUS := 0.30
const MAX_RUN_SPEED_BONUS := 0.22

var _activity_xp: Dictionary = {"swimming": 0.0, "running": 0.0}
var _total_minutes: Dictionary = {"swimming": 0.0, "running": 0.0}
var _session_count: Dictionary = {"swimming": 0, "running": 0}


func record_session(activity: String, duration_minutes: float, effort: float = 0.65, fatigue: float = 0.0) -> Dictionary:
	if not ACTIVITIES.has(activity):
		return {"accepted": false, "reason": "unknown_activity"}
	if not is_finite(duration_minutes) or duration_minutes <= 0.0:
		return {"accepted": false, "reason": "invalid_duration"}
	if not is_finite(effort) or not is_finite(fatigue):
		return {"accepted": false, "reason": "invalid_condition"}
	var minutes := minf(duration_minutes, MAX_SESSION_MINUTES)
	var safe_effort := clampf(effort, 0.0, 1.0)
	var safe_fatigue := clampf(fatigue, 0.0, 1.0)
	var before := get_skill(activity)
	var gained_xp := minutes * (0.45 + safe_effort * 0.55) * (1.0 - safe_fatigue * 0.55)
	_activity_xp[activity] = float(_activity_xp[activity]) + gained_xp
	_total_minutes[activity] = float(_total_minutes[activity]) + minutes
	_session_count[activity] = int(_session_count[activity]) + 1
	var after := get_skill(activity)
	return {
		"accepted": true,
		"activity": activity,
		"minutes_recorded": minutes,
		"xp_gained": gained_xp,
		"skill_before": before,
		"skill_after": after,
		"skill_gain": after - before,
		"level": get_level(activity)
	}


func get_skill(activity: String) -> float:
	if not ACTIVITIES.has(activity):
		return 0.0
	var xp := maxf(0.0, float(_activity_xp.get(activity, 0.0)))
	return minf(MAX_SKILL, MAX_SKILL * (1.0 - exp(-xp / XP_SCALE)))


func get_level(activity: String) -> int:
	if not ACTIVITIES.has(activity):
		return 0
	return clampi(1 + int(floor(get_skill(activity) / 10.0)), 1, 10)


func get_speed_multiplier(activity: String) -> float:
	if not ACTIVITIES.has(activity):
		return 1.0
	var bonus := MAX_SWIM_SPEED_BONUS if activity == "swimming" else MAX_RUN_SPEED_BONUS
	return 1.0 + (get_skill(activity) / MAX_SKILL) * bonus


func get_total_minutes(activity: String) -> float:
	return maxf(0.0, float(_total_minutes.get(activity, 0.0)))


func get_session_count(activity: String) -> int:
	return maxi(0, int(_session_count.get(activity, 0)))


func to_save_data() -> Dictionary:
	return {
		"version": 1,
		"activity_xp": _activity_xp.duplicate(true),
		"total_minutes": _total_minutes.duplicate(true),
		"session_count": _session_count.duplicate(true)
	}


func load_save_data(data: Dictionary) -> bool:
	if int(data.get("version", 0)) != 1:
		return false
	var xp: Variant = data.get("activity_xp", {})
	var minutes: Variant = data.get("total_minutes", {})
	var sessions: Variant = data.get("session_count", {})
	if not xp is Dictionary or not minutes is Dictionary or not sessions is Dictionary:
		return false
	for activity in ACTIVITIES:
		var x := float(xp.get(activity, 0.0))
		var m := float(minutes.get(activity, 0.0))
		var c := int(sessions.get(activity, 0))
		if not is_finite(x) or not is_finite(m) or x < 0.0 or m < 0.0 or c < 0:
			return false
	_activity_xp = {"swimming": float(xp.get("swimming", 0.0)), "running": float(xp.get("running", 0.0))}
	_total_minutes = {"swimming": float(minutes.get("swimming", 0.0)), "running": float(minutes.get("running", 0.0))}
	_session_count = {"swimming": int(sessions.get("swimming", 0)), "running": int(sessions.get("running", 0))}
	return true
