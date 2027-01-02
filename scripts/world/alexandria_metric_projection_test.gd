extends SceneTree

const AlexandriaProjection = preload("res://scripts/world/alexandria_metric_projection.gd")
const WGS84_B := 6356752.314245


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
		var geodesic := _vincenty_distance(a, b)
		var error_ratio := absf(projected - geodesic) / geodesic
		failures += _check(error_ratio <= 0.001,
			"distance error <= 0.1%% for %s to %s (%.5f%%)" % [str(a), str(b), error_ratio * 100.0])
	if failures == 0:
		print("ALEXANDRIA_METRIC_PROJECTION: PASS (round-trip + six geodesic distance pairs)")
	else:
		push_error("ALEXANDRIA_METRIC_PROJECTION: %d failure(s)" % failures)
	quit(1 if failures > 0 else 0)


func _vincenty_distance(a: Vector2, b: Vector2) -> float:
	# Ellipsoidal WGS84 inverse geodesic; the former spherical haversine
	# reference introduced up to ~0.33% disagreement over long test baselines.
	var phi1 := deg_to_rad(a.y)
	var phi2 := deg_to_rad(b.y)
	var l := deg_to_rad(b.x - a.x)
	var u1 := atan((1.0 - 1.0 / 298.257223563) * tan(phi1))
	var u2 := atan((1.0 - 1.0 / 298.257223563) * tan(phi2))
	var sin_u1 := sin(u1)
	var cos_u1 := cos(u1)
	var sin_u2 := sin(u2)
	var cos_u2 := cos(u2)
	var lambda := l
	var sin_sigma := 0.0
	var cos_sigma := 0.0
	var sigma := 0.0
	var sin_alpha := 0.0
	var cos_sq_alpha := 0.0
	var cos_two_sigma_m := 0.0
	var converged := false
	for iteration in range(200):
		var sin_lambda := sin(lambda)
		var cos_lambda := cos(lambda)
		var x := cos_u2 * sin_lambda
		var y := cos_u1 * sin_u2 - sin_u1 * cos_u2 * cos_lambda
		sin_sigma = sqrt(x * x + y * y)
		if sin_sigma < 0.000000000001:
			return 0.0
		cos_sigma = sin_u1 * sin_u2 + cos_u1 * cos_u2 * cos_lambda
		sigma = atan2(sin_sigma, cos_sigma)
		sin_alpha = cos_u1 * cos_u2 * sin_lambda / sin_sigma
		cos_sq_alpha = 1.0 - sin_alpha * sin_alpha
		cos_two_sigma_m = 0.0 if cos_sq_alpha < 0.000000000001 else cos_sigma - 2.0 * sin_u1 * sin_u2 / cos_sq_alpha
		var c := (1.0 / 298.257223563) / 16.0 * cos_sq_alpha * (4.0 + (1.0 / 298.257223563) * (4.0 - 3.0 * cos_sq_alpha))
		var next_lambda := l + (1.0 - c) * (1.0 / 298.257223563) * sin_alpha * (sigma + c * sin_sigma * (cos_two_sigma_m + c * cos_sigma * (-1.0 + 2.0 * cos_two_sigma_m * cos_two_sigma_m)))
		if absf(next_lambda - lambda) < 0.000000000001:
			lambda = next_lambda
			converged = true
			break
		lambda = next_lambda
	if not converged:
		return -1.0
	var u_sq := cos_sq_alpha * (6378137.0 * 6378137.0 - WGS84_B * WGS84_B) / (WGS84_B * WGS84_B)
	var coeff_a := 1.0 + u_sq / 16384.0 * (4096.0 + u_sq * (-768.0 + u_sq * (320.0 - 175.0 * u_sq)))
	var coeff_b := u_sq / 1024.0 * (256.0 + u_sq * (-128.0 + u_sq * (74.0 - 47.0 * u_sq)))
	var delta_sigma := coeff_b * sin_sigma * (cos_two_sigma_m + coeff_b / 4.0 * (cos_sigma * (-1.0 + 2.0 * cos_two_sigma_m * cos_two_sigma_m) - coeff_b / 6.0 * cos_two_sigma_m * (-3.0 + 4.0 * sin_sigma * sin_sigma) * (-3.0 + 4.0 * cos_two_sigma_m * cos_two_sigma_m)))
	return WGS84_B * coeff_a * (sigma - delta_sigma)


func _check(condition: bool, label: String) -> int:
	if condition:
		print("  PASS: %s" % label)
		return 0
	push_error("  FAIL: %s" % label)
	return 1
