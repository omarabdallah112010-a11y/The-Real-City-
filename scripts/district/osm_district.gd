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
## KNOWN OPEN PROBLEM — the frame never completes with this district's geometry.
## The build finishes in about 250 ms and then no rendered frame arrives. Five
## causes have been ruled out by running them, so do not spend a run on these:
##   1. Not the content size. Ten buildings hang exactly like 1,319.
##   2. Not the road ribbons. Buildings with the roads removed hang too.
##   3. Not bad vertices. osm_check.gd walks all 121,177 merged vertices and finds
##      zero NaN or infinite values.
##   4. Not the mesh extents. The merged wall meshes sit inside 2.5 km and 37 to
##      46 m tall, which is sane.
##   5. Not the ground plate and not the readback. Capping the plate at 1.5 km
##      changes nothing, and waiting for RenderingServer.frame_post_draw before
##      reading the viewport changes nothing.
## What is left is structural in the merged mesh itself: look at the primitive
## and index data per surface, winding, and index count against vertex count,
## rather than at the scene around it.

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

var _tools: Dictionary = {}
var _materials: Dictionary = {}
var _data: Dictionary = {}


func build(district: Dictionary) -> void:
	_data = district
	_setup_materials()
	_build_ground()
	_build_roads(district.get("roads", []))
	_build_buildings(district.get("buildings", []))
	_commit()


func _setup_materials() -> void:
	_materials["ground"] = Content.surface_material("pavement", Vector2(60.0, 60.0), 0.6)
	_materials["road"] = Content.surface_material("asphalt", Vector2(40.0, 40.0), 0.9)
	# Wall tones are placeholders: the design owns facades, this only needs the
	# massing to be visible and distinct.
	_materials["wall_a"] = Content.wall_material(Color("#dcc9a8"), 6.0)
	_materials["wall_b"] = Content.wall_material(Color("#c8b79b"), 6.0)
	_materials["wall_c"] = Content.wall_material(Color("#e3d6bd"), 6.0)


func _tool(material_name: String) -> SurfaceTool:
	if not _tools.has(material_name):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[material_name] = tool
	return _tools[material_name]


func _build_ground() -> void:
	var extent: Dictionary = _data.get("extent_m", {})
	# A plate this large is a software-rasteriser killer with anisotropic
	# filtering across it, so it is capped and the district sits on it.
	var size_x := minf(float(extent.get("x", 2000.0)) + 200.0, GROUND_MAX_M)
	var size_z := minf(float(extent.get("z", 2000.0)) + 200.0, GROUND_MAX_M)
	var plane := PlaneMesh.new()
	plane.size = Vector2(size_x, size_z)
	var node := MeshInstance3D.new()
	node.name = "Ground"
	node.mesh = plane
	node.material_override = _materials["ground"]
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
			var direction := (b - a)
			if direction.length() < 0.01:
				continue
			var normal := Vector2(-direction.y, direction.x).normalized() * half
			var p0 := Vector3(a.x + normal.x, 0.02, a.y + normal.y)
			var p1 := Vector3(b.x + normal.x, 0.02, b.y + normal.y)
			var p2 := Vector3(b.x - normal.x, 0.02, b.y - normal.y)
			var p3 := Vector3(a.x - normal.x, 0.02, a.y - normal.y)
			for vertex in [p0, p1, p2, p0, p2, p3]:
				tool.set_normal(Vector3.UP)
				tool.set_uv(Vector2(vertex.x * 0.05, vertex.z * 0.05))
				tool.add_vertex(vertex)
		road_count += 1
		triangle_count += 2 * (points.size() - 1)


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
		var tool := _tool(material_name)
		var polygon := PackedVector2Array()
		for point in outline:
			polygon.append(Vector2(float(point[0]), float(point[1])))
		if Geometry2D.is_polygon_clockwise(polygon):
			polygon.reverse()
		var indices := Geometry2D.triangulate_polygon(polygon)
		if indices.is_empty():
			continue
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


func _commit() -> void:
	for material_name in _tools.keys():
		var tool: SurfaceTool = _tools[material_name]
		var mesh: ArrayMesh = tool.commit()
		if mesh.get_surface_count() == 0:
			continue
		mesh.surface_set_material(0, _materials[material_name])
		var node := MeshInstance3D.new()
		node.name = "Osm_%s" % material_name
		node.mesh = mesh
		add_child(node)
		draw_calls += 1
