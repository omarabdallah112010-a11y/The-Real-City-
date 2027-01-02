extends SceneTree

const AlexandriaProjection = preload("res://scripts/world/alexandria_metric_projection.gd")
const EARTH_RADIUS_M := 6371008.8


func _initialize() -> void:
	var failures := 0
	var samples := [
		Vector2(29.35, 31.20), # western Alexandria edge
		Vector2(29.95, 31.20), # central waterfront
		Vector2(30.35, 31.20), # eastern Alexandria
		Vector2(30.05, 31.42), # northern / coastal
		Vector2(30.05, 30.85), # southern urban edge
		Vector2(29.70, 31.05),
	]
	failures += _check(AlexandriaProjection.projection_id() == "THE_REAL_CITY_ALEXANDRIA_TM_WGS84_30E_31.2N_K0.9996_V1",
		"projection identifier is stable")
	var origin := AlexandriaProjection.lonlat_to_world(30.0, 31.2)
	failures += _check(origin.length() < 0.001, "city origin maps to local zero")
	for point in samples:
		var world := AlexandriaProjection.lonlat_to_world(point.x, point.y)
		var restored := AlexandriaProjection.world_to_lonlat(Vector3(world.x, 0.0, world.y))
		failures += _check(absf(restored.x - point.x) < 0.0000001 and absf(restored.y - point.y) < 0.0000001,
			"forward/inverse round trip %s -> %s" % [str(point), str(restored)])
	var pairs := [
		[0, 1], [1, 2], [0, 4], [3, 4], [0, 2], [5, 2]
	]
	for pair in pairs:
		var a: Vector2 = samples[pair[0]]
		var b: Vector2 = samples[pair[1]]
		var projected := AlexandriaProjection.lonlat_to_world(a.x, a.y).distance_to(
			AlexandriaProjection.lonlat_to_world(b.x, b.y))
		var geodesic := _haversine(a, b)
		var error_ratio := absf(projected - geodesic) / geodesic
		failures += _check(error_ratio <= 0.001,
			"distance error <= 0.1%% for %s to %s (%.5f%%)" % [str(a), str(b), error_ratio * 100.0])
	if failures == 0:
		print("ALEXANDRIA_METRIC_PROJECTION: PASS (round-trip + six geodesic distance pairs)")
	else:
		push_error("ALEXANDRIA_METRIC_PROJECTION: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)


func _haversine(a: Vector2, b: Vector2) -> float:
	var lat1 := deg_to_rad(a.y)
	var lat2 := deg_to_rad(b.y)
	var dlat := lat2 - lat1
	var dlon := deg_to_rad(b.x - a.x)
	var h := pow(sin(dlat * 0.5), 2.0) + cos(lat1) * cos(lat2) * pow(sin(dlon * 0.5), 2.0)
	return 2.0 * EARTH_RADIUS_M * asin(sqrt(clampf(h, 0.0, 1.0)))


func _check(condition: bool, label: String) -> int:
	if condition:
		print("  PASS: %s" % label)
		return 0
	push_error("  FAIL: %s" % label)
	return 1
