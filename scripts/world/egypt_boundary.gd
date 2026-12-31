class_name EgyptBoundary
extends RefCounted

## Egypt's real landmass outline, used as the world's playable boundary.
##
## The data lives in world/data/egypt_outline.json as closed lon/lat rings taken
## from geoBoundaries gbOpen EGY ADM0 (public domain, upstream U.S. State
## Department LSIB v11.4), simplified to ~460 points. The mainland and Sinai are
## separate rings, exactly as the source has them (the Suez Canal splits them),
## plus a number of small offshore islands the build script drops.
##
## Nothing here is a rectangle: chunk culling, the visible border wall and the
## land/sea test all use this polygon.

const Geo := preload("res://scripts/world/geo_project.gd")

const DEFAULT_PATH := "res://world/data/egypt_outline.json"

var rings: Array = []          ## Array[PackedVector2Array] in world metres (x east, y = world z south)
var ring_names: PackedStringArray = PackedStringArray()
var metadata: Dictionary = {}
var loaded := false
var point_count: int = 0
var min_x: float = 0.0
var max_x: float = 0.0
var min_z: float = 0.0
var max_z: float = 0.0


func load_from(path: String = DEFAULT_PATH) -> bool:
	if not FileAccess.file_exists(path):
		push_error("EgyptBoundary: file not found: %s" % path)
		return false
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_error("EgyptBoundary: file is empty: %s" % path)
		return false
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("EgyptBoundary: could not parse JSON in %s" % path)
		return false
	var doc: Dictionary = parsed
	var polygons: Array = doc.get("polygons", [])
	if polygons.is_empty():
		push_error("EgyptBoundary: no polygons in %s" % path)
		return false

	rings.clear()
	ring_names.clear()
	point_count = 0
	min_x = INF
	max_x = -INF
	min_z = INF
	max_z = -INF
	for polygon in polygons:
		var ring: Array = polygon.get("ring", [])
		if ring.size() < 3:
			continue
		var flat := PackedVector2Array()
		flat.resize(ring.size())
		for i in range(ring.size()):
			var pair: Array = ring[i]
			var world := Geo.lonlat_to_world(float(pair[0]), float(pair[1]))
			flat[i] = world
			min_x = minf(min_x, world.x)
			max_x = maxf(max_x, world.x)
			min_z = minf(min_z, world.y)
			max_z = maxf(max_z, world.y)
		rings.append(flat)
		ring_names.append(String(polygon.get("name", "ring_%d" % ring_names.size())))
		point_count += flat.size()

	metadata = doc
	loaded = not rings.is_empty()
	return loaded


## Even-odd test across every ring. The rings do not overlap each other, so
## testing them together is the same as testing each polygon and OR-ing.
func contains_world(pos: Vector3) -> bool:
	return contains_point(Vector2(pos.x, pos.z))


func contains_lonlat(lon: float, lat: float) -> bool:
	return contains_point(Geo.lonlat_to_world(lon, lat))


func contains_point(p: Vector2) -> bool:
	if not loaded:
		return false
	if p.x < min_x or p.x > max_x or p.y < min_z or p.y > max_z:
		return false
	for ring in rings:
		if Geometry2D.is_point_in_polygon(p, ring):
			return true
	return false


## Same test written in GDScript, kept so the test scene can prove the fast
## native call and the readable one agree point for point.
func contains_point_manual(p: Vector2) -> bool:
	if not loaded:
		return false
	if p.x < min_x or p.x > max_x or p.y < min_z or p.y > max_z:
		return false
	var inside := false
	for ring in rings:
		var n: int = ring.size()
		var j: int = n - 1
		for i in range(n):
			var a: Vector2 = ring[i]
			var b: Vector2 = ring[j]
			if (a.y > p.y) != (b.y > p.y):
				var t: float = (p.y - a.y) / (b.y - a.y)
				if p.x < a.x + t * (b.x - a.x):
					inside = not inside
			j = i
	return inside


## Vertical ribbon along every ring, so the country's shape is visible from
## above and from the ground. Returns the mesh and writes its triangle count
## into `out_triangles` (an Array of one int, used as an out-parameter).
func build_wall_mesh(height: float, out_triangles: Array, skip_rects: Array = []) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var tris := 0
	if loaded:
		for ring in rings:
			var n: int = ring.size()
			for i in range(n):
				var a: Vector2 = ring[i]
				var b: Vector2 = ring[(i + 1) % n]
				var segment := b - a
				if segment.length() < 1.0:
					continue
				var midpoint := (a + b) * 0.5
				var skipped := false
				for rect in skip_rects:
					if (rect as Rect2).has_point(midpoint):
						skipped = true
						break
				if skipped:
					continue
				var outward := Vector3(segment.y, 0.0, -segment.x).normalized()
				var base := vertices.size()
				vertices.append(Vector3(a.x, -90.0, a.y))
				vertices.append(Vector3(b.x, -4.0, b.y))
				vertices.append(Vector3(b.x, height, b.y))
				vertices.append(Vector3(a.x, height, a.y))
				for _k in range(4):
					normals.append(outward)
				indices.append(base + 0)
				indices.append(base + 1)
				indices.append(base + 2)
				indices.append(base + 0)
				indices.append(base + 2)
				indices.append(base + 3)
				tris += 2
	var mesh := ArrayMesh.new()
	if vertices.size() > 0:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_INDEX] = indices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if out_triangles.size() > 0:
		out_triangles[0] = tris
	return mesh


func size_km() -> Vector2:
	return Vector2((max_x - min_x) / 1000.0, (max_z - min_z) / 1000.0)


func summary() -> String:
	return "rings=%d points=%d size=%.0fkm x %.0fkm area=%s km2 source=%s" % [
		rings.size(),
		point_count,
		size_km().x,
		size_km().y,
		str(metadata.get("total_area_km2", "?")),
		str(metadata.get("source", {}).get("name", "?")),
	]
