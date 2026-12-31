class_name GeoProject
extends RefCounted

## Converts between lon/lat and the game's flat metric world.
##
## The world is a local equirectangular projection centred on Egypt. One world
## unit is one metre; +X is east, -Z is north, +Y is up. The projection error
## across Egypt is well under 1% of true distance, which is fine for a country
## scale prototype and documented in docs/world-plan.md.

const EARTH_RADIUS_M := 6378137.0
const ORIGIN_LON_DEG := 30.8
const ORIGIN_LAT_DEG := 26.8
const DEG_TO_RAD := 0.017453292519943295


## Metres per degree of longitude at the projection's centre latitude.
static func metres_per_deg_lon() -> float:
	return EARTH_RADIUS_M * DEG_TO_RAD * cos(deg_to_rad(ORIGIN_LAT_DEG))


## Metres per degree of latitude.
static func metres_per_deg_lat() -> float:
	return EARTH_RADIUS_M * DEG_TO_RAD


static func lonlat_to_world(lon: float, lat: float) -> Vector2:
	var x := (lon - ORIGIN_LON_DEG) * metres_per_deg_lon()
	var z := -(lat - ORIGIN_LAT_DEG) * metres_per_deg_lat()
	return Vector2(x, z)


static func lonlat_to_world3(lon: float, lat: float, y: float = 0.0) -> Vector3:
	var flat := lonlat_to_world(lon, lat)
	return Vector3(flat.x, y, flat.y)


static func world_to_lonlat(pos: Vector3) -> Vector2:
	var lon := ORIGIN_LON_DEG + pos.x / metres_per_deg_lon()
	var lat := ORIGIN_LAT_DEG - pos.z / metres_per_deg_lat()
	return Vector2(lon, lat)
