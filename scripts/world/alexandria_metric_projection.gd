class_name AlexandriaMetricProjection
extends RefCounted

## City-local WGS84 Transverse Mercator frame for Alexandria.
##
## Projection parameters: WGS84, central meridian 30.0 E, latitude of origin
## 31.2 N, scale 0.9996, zero local origin at (30.0 E, 31.2 N).
## +X is east, -Z is north, and one unit is one projected metre.
##
## This is an isolated migration candidate. GeoProject remains the active
## project-wide transform until every Alexandria data consumer and derived
## district/tile index has been migrated and regenerated together.

const A := 6378137.0
const F := 1.0 / 298.257223563
const E2 := F * (2.0 - F)
const EP2 := E2 / (1.0 - E2)
const K0 := 0.9996
const LON0_DEG := 30.0
const LAT0_DEG := 31.2
const DEG := PI / 180.0
const E1 := (1.0 - sqrt(1.0 - E2)) / (1.0 + sqrt(1.0 - E2))


static func projection_id() -> String:
	return "THE_REAL_CITY_ALEXANDRIA_TM_WGS84_30E_31.2N_K0.9996_V1"


static func _meridional_arc(phi: float) -> float:
	var e4 := E2 * E2
	var e6 := e4 * E2
	return A * (
		(1.0 - E2 / 4.0 - 3.0 * e4 / 64.0 - 5.0 * e6 / 256.0) * phi
		- (3.0 * E2 / 8.0 + 3.0 * e4 / 32.0 + 45.0 * e6 / 1024.0) * sin(2.0 * phi)
		+ (15.0 * e4 / 256.0 + 45.0 * e6 / 1024.0) * sin(4.0 * phi)
		- (35.0 * e6 / 3072.0) * sin(6.0 * phi)
	)


static func _origin_meridional_arc() -> float:
	return _meridional_arc(LAT0_DEG * DEG)


static func lonlat_to_world(lon_deg: float, lat_deg: float) -> Vector2:
	var phi := lat_deg * DEG
	var lambda := lon_deg * DEG
	var lambda0 := LON0_DEG * DEG
	var sin_phi := sin(phi)
	var cos_phi := cos(phi)
	var tan_phi := tan(phi)
	var n := A / sqrt(1.0 - E2 * sin_phi * sin_phi)
	var t := tan_phi * tan_phi
	var c := EP2 * cos_phi * cos_phi
	var aa := cos_phi * (lambda - lambda0)
	var aa2 := aa * aa
	var aa3 := aa2 * aa
	var aa4 := aa2 * aa2
	var aa5 := aa4 * aa
	var aa6 := aa3 * aa3
	var x := K0 * n * (
		aa
		+ (1.0 - t + c) * aa3 / 6.0
		+ (5.0 - 18.0 * t + t * t + 72.0 * c - 58.0 * EP2) * aa5 / 120.0
	)
	var y := K0 * (
		_meridional_arc(phi) - _origin_meridional_arc()
		+ n * tan_phi * (
			aa2 / 2.0
			+ (5.0 - t + 9.0 * c + 4.0 * c * c) * aa4 / 24.0
			+ (61.0 - 58.0 * t + t * t + 600.0 * c - 330.0 * EP2) * aa6 / 720.0
		)
	)
	return Vector2(x, -y)


static func lonlat_to_world3(lon_deg: float, lat_deg: float, height_m: float = 0.0) -> Vector3:
	var flat := lonlat_to_world(lon_deg, lat_deg)
	return Vector3(flat.x, height_m, flat.y)


static func world_to_lonlat(world: Vector3) -> Vector2:
	var x := world.x / K0
	var y := -world.z / K0 + _origin_meridional_arc()
	var m := y
	var mu := m / (A * (1.0 - E2 / 4.0 - 3.0 * E2 * E2 / 64.0 - 5.0 * E2 * E2 * E2 / 256.0))
	var e1 := E1
	var phi1 := (
		mu
		+ (3.0 * e1 / 2.0 - 27.0 * pow(e1, 3.0) / 32.0) * sin(2.0 * mu)
		+ (21.0 * e1 * e1 / 16.0 - 55.0 * pow(e1, 4.0) / 32.0) * sin(4.0 * mu)
		+ (151.0 * pow(e1, 3.0) / 96.0) * sin(6.0 * mu)
		+ (1097.0 * pow(e1, 4.0) / 512.0) * sin(8.0 * mu)
	)
	var sin1 := sin(phi1)
	var cos1 := cos(phi1)
	var tan1 := tan(phi1)
	var n1 := A / sqrt(1.0 - E2 * sin1 * sin1)
	var r1 := A * (1.0 - E2) / pow(1.0 - E2 * sin1 * sin1, 1.5)
	var t1 := tan1 * tan1
	var c1 := EP2 * cos1 * cos1
	var d := x / (n1 * K0)
	var d2 := d * d
	var d3 := d2 * d
	var d4 := d2 * d2
	var d5 := d4 * d
	var d6 := d3 * d3
	var lat := phi1 - (n1 * tan1 / r1) * (
		d2 / 2.0
		- (5.0 + 3.0 * t1 + 10.0 * c1 - 4.0 * c1 * c1 - 9.0 * EP2) * d4 / 24.0
		+ (61.0 + 90.0 * t1 + 298.0 * c1 + 45.0 * t1 * t1 - 252.0 * EP2 - 3.0 * c1 * c1) * d6 / 720.0
	)
	var lon := LON0_DEG * DEG + (
		d - (1.0 + 2.0 * t1 + c1) * d3 / 6.0
		+ (5.0 - 2.0 * c1 + 28.0 * t1 - 3.0 * c1 * c1 + 8.0 * EP2 + 24.0 * t1 * t1) * d5 / 120.0
	) / cos1
	return Vector2(lon / DEG, lat / DEG)
