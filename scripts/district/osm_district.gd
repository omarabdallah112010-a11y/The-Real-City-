extends Node3D

## Builds a district straight from OpenStreetMap footprints and road centrelines.
##
## This is the data-driven path the district format needed: no section constants,
## no block layout invented in code, no facades. Buildings are extruded from the
## footprints the extract carries, roads are ribbons along the centrelines with a
## width per road class, and everything lands in merged geometry so a district of
## 1,319 buildings costs a handful of draw calls.
##
## Attribution: the data is © OpenStreetMap contributors, ODbL 1.0. The district
## file records the source, the extract timestamp and the query.
##
## SOLVED — the frame stalled because of anisotropic texture filtering on large
## surfaces, not because of the geometry. Found by bisecting on the ground plate
## alone (scenes/ground_test.tscn): a 1.5 km plate at a 60x uv scale with
## anisotropic filtering never produced a frame; the same plate with plain
## trilinear mipmapping rendered immediately, and so did the same material at a
## 1x uv scale. Turning anisotropy off for this district's ground, road and wall
## materials was the whole fix. Five other causes were ruled out first and are
## worth not retrying: content size (ten buildings behaved like 1,319), the road
## ribbons, bad vertices (zero NaN in 121,177), mesh extents, and the viewport
## readback.

const Content := preload("res://scripts/district/street_content.gd")
const GROUND_MAX_M := 1500.0
const DISTRICT_PATH := "res://world/districts/alexandria_central.json"

## Carriageway width per OSM highway class, in metres. A stated assumption, not a
## measurement, and the place to change it when a real cross-section arrives.
const ROAD_WIDTH := {
	"motorway": 14.0, "motorway_link": 8.0, "trunk": 14.0, "trunk_link": 8.0,
	"primary": 12.0, "primary_link": 8.0, "secondary": 10.0, "secondary_link": 7.0,
	"tertiary": 9.0, "tertiary_link": 7.0, "residential": 7.0, "unclassified": 6.0,
	"service": 5.0, "pedestrian": 6.0, "footway": 2.5, "path": 2.0, "steps": 2.0,
}

var triangle_count: int = 0
var building_count: int = 0
var road_count: int = 0
var draw_calls: int = 0
## The streamer reads these off a district builder, so this builder offers the
## same interface as the corniche builder even though it has no signs, no
## landmarks and no batched instances of its own.
var sign_count: int = 0
var batch_count: int = 0
var landmark_count: int = 0
var ground_y: float = 0.0
var fallback_hulls: int = 0
var skipped_polygons: int = 0
## Collision, counted so a tile's cost can be asserted rather than admired. A
## footprint becomes a box when it is a rectangle and convex pieces when it is
## not, because a box round an L-shaped block puts a wall across the notch and a
## single hull fills the notch with air nobody can walk through.
var collision_shapes: int = 0
var collision_triangles: int = 0
var collision_bodies: int = 0
const MAX_COLLISION_PIECES := 6

var _tools: Dictionary = {}
var _tool_material: Dictionary = {}
var _chunk_slot: Dictionary = {}
var _built_per_material: Dictionary = {}
## One merged surface per material can carry 60,000 vertices; splitting it into
## chunks keeps each submitted mesh small. This is also the test for the render
## hang recorded at the top of the file.
const MAX_CHUNK_VERTS := 4000
## How much goes into one submitted mesh. These are the knobs for the chunking
## experiment recorded at the top of the file.
var BUILDINGS_PER_CHUNK := 60
var ROADS_PER_CHUNK := 300
var _materials: Dictionary = {}
var _data: Dictionary = {}
## Section support. A district may cover several tiles; the streamer then asks
## this builder for one tile's section at a time. The section is expressed in the
## district's own metres, and the chunk offsets this node so the section lands in
## the tile it belongs to. A section draws the ground for its own tile and the
## buildings and road segments whose own centre falls inside it, so nothing is
## drawn twice and nothing is missing: a building that straddles a seam belongs
## to the tile its centroid is in, and stays on screen from the neighbouring
## section's load radius while the player is near the seam.
var section_enabled := false
var section_offset := Vector2.ZERO
var section_size := 0.0


func supports_sections() -> bool:
	return true


func set_section(offset: Vector2, size: float) -> void:
	section_enabled = size > 0.0
	section_offset = offset
	section_size = size


## Liang-Barsky clip of a road segment against the section square. Returns
## [start, end] inside the section, or an empty array when the segment misses it.
func _clip_to_section(a: Vector2, b: Vector2) -> Array:
	var half := section_size * 0.5
	var min_x := section_offset.x - half
	var max_x := section_offset.x + half
	var min_y := section_offset.y - half
	var max_y := section_offset.y + half
	var delta := b - a
	var t0 := 0.0
	var t1 := 1.0
	for edge in [[-delta.x, a.x - min_x], [delta.x, max_x - a.x],
			[-delta.y, a.y - min_y], [delta.y, max_y - a.y]]:
		var p := float(edge[0])
		var q := float(edge[1])
		if absf(p) < 0.000001:
			if q < 0.0:
				return []
			continue
		var t := q / p
		if p < 0.0:
			t0 = maxf(t0, t)
		else:
			t1 = minf(t1, t)
		if t0 > t1:
			return []
	return [a + delta * t0, a + delta * t1]


func _in_section(point: Vector2) -> bool:
	if not section_enabled:
		return true
	var half := section_size * 0.5
	return point.x >= section_offset.x - half and point.x < section_offset.x + half \
		and point.y >= section_offset.y - half and point.y < section_offset.y + half


func build(district: Dictionary, p_ground_y: float = 0.0, _font: Font = null) -> void:
	_data = district
	ground_y = p_ground_y
	position.y = ground_y
	_setup_materials()
	_build_ground()
	_build_roads(district.get("roads", []))
	_build_buildings(district.get("buildings", []))
	_commit()


func _setup_materials() -> void:
	_materials["ground"] = Content.surface_material("pavement", Vector2(60.0, 60.0), 0.6, false)
	_materials["road"] = Content.surface_material("asphalt", Vector2(40.0, 40.0), 0.9, false)
	# Wall tones are placeholders: the design owns facades, this only needs the
	# massing to be visible and distinct.
	_materials["wall_a"] = Content.wall_material(Color("#dcc9a8"), 6.0, false)
	_materials["wall_b"] = Content.wall_material(Color("#c8b79b"), 6.0, false)
	_materials["wall_c"] = Content.wall_material(Color("#e3d6bd"), 6.0, false)


func _tool(material_name: String) -> SurfaceTool:
	var slot := int(_chunk_slot.get(material_name, 0))
	var key := "%s#%d" % [material_name, slot]
	if not _tools.has(key):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[key] = tool
		_tool_material[key] = material_name
	return _tools[key]


## Start a new chunk for this material: the next geometry goes into a fresh mesh.
func _advance(material_name: String) -> void:
	_chunk_slot[material_name] = int(_chunk_slot.get(material_name, 0)) + 1


func _build_ground() -> void:
	var size_x := 0.0
	var size_z := 0.0
	if section_enabled:
		# One tile's worth of ground, centred on the section, so a district that
		# covers twenty-five tiles does not draw twenty-five overlapping plates.
		size_x = section_size
		size_z = section_size
	else:
		var extent: Dictionary = _data.get("extent_m", {})
		size_x = float(extent.get("x", 2000.0)) + 200.0
		size_z = float(extent.get("z", 2000.0)) + 200.0
	var plane := PlaneMesh.new()
	plane.size = Vector2(size_x, size_z)
	var node := MeshInstance3D.new()
	node.name = "Ground"
	node.mesh = plane
	node.material_override = _materials["ground"]
	if section_enabled:
		node.position = Vector3(section_offset.x, 0.0, section_offset.y)
	add_child(node)
	draw_calls += 1
	triangle_count += 2


## A ribbon of quads along each centreline, width from the road class. Segments
## are joined square rather than mitred: at this scale it reads, and a proper
## join belongs with the real road builder.
func _build_roads(roads: Array) -> void:
	var tool := _tool("road")
	for road in roads:
		var points: Array = road.get("centreline", [])
		if points.size() < 2:
			continue
		var width := float(ROAD_WIDTH.get(String(road.get("class", "residential")), 6.0))
		var half := width * 0.5
		for i in range(points.size() - 1):
			var a := Vector2(float(points[i][0]), float(points[i][1]))
			var b := Vector2(float(points[i + 1][0]), float(points[i + 1][1]))
			# Each segment is clipped to the section rather than drawn whole by
			# whichever section its midpoint fell in: a way that runs a kilometre
			# would otherwise put a kilometre of ribbon in one section's draw
			# call and leave its neighbours with a road that ends at their edge.
			if section_enabled:
				var clipped := _clip_to_section(a, b)
				if clipped.is_empty():
					continue
				a = clipped[0]
				b = clipped[1]
			var direction := (b - a)
			if direction.length() < 0.01:
				continue
			var normal := Vector2(-direction.y, direction.x).normalized() * half
			var p0 := Vector3(a.x + normal.x, 0.02, a.y + normal.y)
			var p1 := Vector3(b.x + normal.x, 0.02, b.y + normal.y)
			var p2 := Vector3(b.x - normal.x, 0.02, b.y - normal.y)
			var p3 := Vector3(a.x - normal.x, 0.02, a.y - normal.y)
			# Counter-clockwise seen from above, or the quads are culled away.
			for vertex in [p0, p2, p1, p0, p3, p2]:
				tool.set_normal(Vector3.UP)
				tool.set_uv(Vector2(vertex.x * 0.05, vertex.z * 0.05))
				tool.add_vertex(vertex)
		road_count += 1
		triangle_count += 2 * (points.size() - 1)
		if road_count % ROADS_PER_CHUNK == 0:
			_advance("road")


## One extruded prism per footprint: floor from the polygon, walls as quads, roof
## as the same polygon at height.
func _build_buildings(buildings: Array) -> void:
	var keys := ["wall_a", "wall_b", "wall_c"]
	for building in buildings:
		var outline: Array = building.get("outline", [])
		if outline.size() < 3:
			continue
		var height := float(building.get("height_m", 12.0))
		var kind := String(building.get("kind", "yes"))
		var material_name: String = keys[absi(kind.hash()) % keys.size()]
		var seen_here := int(_built_per_material.get(material_name, 0))
		if seen_here > 0 and seen_here % BUILDINGS_PER_CHUNK == 0:
			_advance(material_name)
		_built_per_material[material_name] = seen_here + 1
		var tool := _tool(material_name)
		var polygon := PackedVector2Array()
		for point in outline:
			polygon.append(Vector2(float(point[0]), float(point[1])))
		if section_enabled:
			var centroid := Vector2.ZERO
			for point in polygon:
				centroid += point
			centroid /= float(polygon.size())
			if not _in_section(centroid):
				continue
		if Geometry2D.is_polygon_clockwise(polygon):
			polygon.reverse()
		var indices := Geometry2D.triangulate_polygon(polygon)
		if indices.is_empty():
			# Real footprints self-intersect and repeat points, and a ring like
			# that cannot be triangulated. Fall back to the convex hull rather
			# than dropping the building: a slightly fatter massing beats a hole
			# in the block.
			polygon = Geometry2D.convex_hull(polygon)
			# convex_hull() returns a closed ring, and a duplicated closing point
			# makes triangulate_polygon fail, which is how 99 buildings went
			# missing in the first place.
			if polygon.size() > 1 and polygon[0].is_equal_approx(polygon[polygon.size() - 1]):
				polygon.remove_at(polygon.size() - 1)
			fallback_hulls += 1
			indices = Geometry2D.triangulate_polygon(polygon)
			if indices.is_empty():
				if skipped_polygons < 3:
					print("[osm] skipped ring n=%d pts=%s" % [polygon.size(), str(polygon)])
				skipped_polygons += 1
				continue
		_build_collision(polygon, height)
		# Roof.
		for index in indices:
			var point := polygon[index]
			tool.set_normal(Vector3.UP)
			tool.set_uv(Vector2(point.x * 0.1, point.y * 0.1))
			tool.add_vertex(Vector3(point.x, height, point.y))
		# Walls.
		for i in range(polygon.size()):
			var a := polygon[i]
			var b := polygon[(i + 1) % polygon.size()]
			var edge := b - a
			if edge.length() < 0.05:
				continue
			var normal := Vector3(-edge.y, 0.0, edge.x).normalized()
			var a0 := Vector3(a.x, 0.0, a.y)
			var b0 := Vector3(b.x, 0.0, b.y)
			var a1 := Vector3(a.x, height, a.y)
			var b1 := Vector3(b.x, height, b.y)
			for vertex in [a0, b0, b1, a0, b1, a1]:
				tool.set_normal(normal)
				tool.set_uv(Vector2(vertex.x * 0.15, vertex.y * 0.15))
				tool.add_vertex(vertex)
			triangle_count += 2
		triangle_count += indices.size() / 3
		building_count += 1


## One static body per section, holding one shape per footprint or per convex
## piece of one. A body per building would be 194 bodies in a real tile and
## about 1,700 across a loaded ring, and the physics broadphase pays for every
## one of them; the shapes are the part that actually does the work.
##
## The body is a child of this builder, which is a child of the chunk, so
## collision is built when the section is built and freed when the section is
## freed: a body that outlived its geometry would be an invisible wall where a
## building used to be.
func _collision_body() -> StaticBody3D:
	var existing := get_node_or_null("DistrictCollision") as StaticBody3D
	if existing != null:
		return existing
	var body := StaticBody3D.new()
	body.name = "DistrictCollision"
	body.collision_layer = 1
	body.collision_mask = 1
	add_child(body)
	collision_bodies += 1
	return body


func _build_collision(polygon: PackedVector2Array, height: float) -> void:
	if polygon.size() < 3:
		return
	var pieces: Array = Geometry2D.decompose_polygon_in_convex(polygon)
	if pieces.is_empty() or pieces.size() > MAX_COLLISION_PIECES:
		# A convex hull is the fallback rather than nothing: a slightly wrong
		# wall beats a building you can walk through.
		pieces = [Geometry2D.convex_hull(polygon)]
	var body := _collision_body()
	for piece in pieces:
		var ring: PackedVector2Array = piece
		if ring.size() > 1 and ring[0].is_equal_approx(ring[ring.size() - 1]):
			ring.remove_at(ring.size() - 1)
		if ring.size() < 3:
			continue
		var points := PackedVector3Array()
		for point in ring:
			points.append(Vector3(point.x, 0.0, point.y))
			points.append(Vector3(point.x, height, point.y))
		var shape := ConvexPolygonShape3D.new()
		shape.points = points
		var node := CollisionShape3D.new()
		node.shape = shape
		body.add_child(node)
		collision_shapes += 1
		# A prism of an n-gon costs about four triangles a side pair, which is
		# what the convex decomposition charges the physics server.
		collision_triangles += 4 * ring.size()


func _commit() -> void:
	for key in _tools.keys():
		var tool: SurfaceTool = _tools[key]
		var mesh: ArrayMesh = tool.commit()
		if mesh.get_surface_count() == 0:
			continue
		mesh.surface_set_material(0, _materials[String(_tool_material[key])])
		var node := MeshInstance3D.new()
		node.name = "Osm_%s" % key
		node.mesh = mesh
		add_child(node)
		draw_calls += 1
