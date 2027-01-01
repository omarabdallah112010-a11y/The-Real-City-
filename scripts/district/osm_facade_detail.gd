class_name OSMFacadeDetail
extends RefCounted

## Batched, deterministic facade details for real OSM building footprints.
## Geometry is appended to one section-level SurfaceTool; no per-window or
## per-building scene nodes are created. Footprints, roofs and collision remain
## owned by osm_district.gd and are not changed by this helper.

const MAX_DETAILED_FLOORS := 4
const MAX_BAYS_PER_EDGE := 2
const DETAIL_SKIP_MODULO := 3

const GLASS_DARK := Color("#263b43")
const GLASS_LIGHT := Color("#78939a")
const FRAME := Color("#d9d0c0")
const REVEAL := Color("#625d55")
const BALCONY_STONE := Color("#bdb4a6")
const METAL := Color("#4b5558")
const AC_BODY := Color("#c9cbc6")


static func make_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.78
	material.metallic = 0.04
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


## Append one building's facade detail and return the exact vertex count.
## The converter record contains id, kind, levels, height_m and outline.
## Missing OSM tags are not invented by this helper.
static func should_detail(building: Dictionary, height_m: float,
		polygon: PackedVector2Array) -> bool:
	if height_m < 5.2 or polygon.size() < 3:
		return false
	var longest_edge := 0.0
	for i in range(polygon.size()):
		longest_edge = maxf(longest_edge, polygon[i].distance_to(polygon[(i + 1) % polygon.size()]))
	if longest_edge < 5.0:
		return false
	var building_id := String(building.get("id", ""))
	return absi(building_id.hash()) % DETAIL_SKIP_MODULO != 0


static func append_building(tool: SurfaceTool, polygon: PackedVector2Array,
		height_m: float, building: Dictionary) -> int:
	if tool == null or not should_detail(building, height_m, polygon):
		return 0

	var building_id := String(building.get("id", ""))
	var kind := String(building.get("kind", "yes")).to_lower()
	var seed_value := absi(building_id.hash())

	var industrial := kind in ["industrial", "warehouse", "factory", "hangar", "garages", "shed"]
	var commercial := kind in ["commercial", "retail", "shop", "office", "hotel", "supermarket"]
	var levels := int(building.get("levels", roundi(height_m / 3.15)))
	var floor_count := clampi(levels, 2, MAX_DETAILED_FLOORS)
	var floor_height := clampf(height_m / maxf(float(levels), 1.0), 2.75, 4.1)
	var edges: Array[Dictionary] = []
	var signed_area := 0.0
	for i in range(polygon.size()):
		var p := polygon[i]
		var q := polygon[(i + 1) % polygon.size()]
		signed_area += p.x * q.y - q.x * p.y
	var ccw := signed_area > 0.0
	for i in range(polygon.size()):
		var a := polygon[i]
		var b := polygon[(i + 1) % polygon.size()]
		var delta := b - a
		var length := delta.length()
		if length >= 5.0:
			var outward_2d := Vector2(delta.y, -delta.x).normalized() if ccw else Vector2(-delta.y, delta.x).normalized()
			edges.append({
				"a": a,
				"length": length,
				"tangent": delta / length,
				"normal": Vector3(outward_2d.x, 0.0, outward_2d.y),
			})
	if edges.is_empty():
		return 0
	edges.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["length"]) > float(b["length"])
	)

	var emitted := 0
	# The two longest elevations are the best available proxy for street-facing
	# fronts when the extract has no frontage relation. The building footprint
	# remains exact; no geometry is shifted to force a facade onto a road.
	var elevation_count := mini(2, edges.size())
	for edge_index in range(elevation_count):
		var edge: Dictionary = edges[edge_index]
		var origin_2d: Vector2 = edge["a"]
		var tangent_2d: Vector2 = edge["tangent"]
		var normal: Vector3 = edge["normal"]
		var origin := Vector3(origin_2d.x, 0.0, origin_2d.y)
		var tangent := Vector3(tangent_2d.x, 0.0, tangent_2d.y)
		var length := float(edge["length"])
		var bays := clampi(floori(length / 7.0), 1, MAX_BAYS_PER_EDGE)
		var bay_width := length / float(bays)
		var window_width := minf(1.35, bay_width * 0.46)
		for floor_index in range(floor_count):
			var floor_base := float(floor_index) * floor_height
			var sill := floor_base + (0.72 if floor_index == 0 else 0.82)
			var head := minf(floor_base + floor_height - 0.48, height_m - 0.34)
			if head - sill < 0.78:
				continue
			for bay in range(bays):
				var centre := (float(bay) + 0.5) * bay_width
				var left := centre - window_width * 0.5
				var right := centre + window_width * 0.5
				var p0 := origin + tangent * left + Vector3.UP * sill + normal * 0.055
				var p1 := origin + tangent * right + Vector3.UP * sill + normal * 0.055
				var p2 := origin + tangent * right + Vector3.UP * head + normal * 0.055
				var p3 := origin + tangent * left + Vector3.UP * head + normal * 0.055
				emitted += _quad(tool, p0, p1, p2, p3, normal, REVEAL)
				var inset := minf(0.10, window_width * 0.10)
				var g0 := p0 + tangent * inset + Vector3.UP * 0.10 + normal * 0.012
				var g1 := p1 - tangent * inset + Vector3.UP * 0.10 + normal * 0.012
				var g2 := p2 - tangent * inset - Vector3.UP * 0.10 + normal * 0.012
				var g3 := p3 + tangent * inset - Vector3.UP * 0.10 + normal * 0.012
				var glass := GLASS_LIGHT if (seed_value + bay + floor_index) % 4 == 0 else GLASS_DARK
				emitted += _quad(tool, g0, g1, g2, g3, normal, glass)
				# Full raised perimeter, central mullion and stone sill add depth
				# without creating a separate node for each window.
				var trim_width := 0.055 if seed_value % 3 == 0 else 0.075
				var trim_colour := FRAME if seed_value % 2 == 0 else Color("#b8aa96")
				emitted += _strip(tool, g0, g1, trim_width, normal, trim_colour)
				emitted += _strip(tool, g1, g2, trim_width, normal, trim_colour)
				emitted += _strip(tool, g2, g3, trim_width, normal, trim_colour)
				emitted += _strip(tool, g3, g0, trim_width, normal, trim_colour)
				emitted += _strip(tool, (g0 + g1) * 0.5, (g3 + g2) * 0.5,
					0.045, normal, FRAME)
				emitted += _strip(tool, p0 - Vector3.UP * 0.07,
					p1 - Vector3.UP * 0.07, 0.11, normal, BALCONY_STONE)

				if not industrial and floor_index > 0 and bay_width >= 5.5 and (seed_value + edge_index + floor_index + bay) % 4 == 0:
					emitted += _add_balcony(tool, origin, tangent, normal,
						centre, window_width, floor_base + 0.48)
				if not industrial and (seed_value + floor_index * 3 + bay) % 11 == 0:
					emitted += _add_ac_unit(tool, origin, tangent, normal,
						centre + window_width * 0.72, floor_base + 0.58)

		# Commercial/retail ground floors get one broad display panel. It is
		# surface detail only; no entrance or collision opening is fabricated.
		if commercial and edge_index == 0 and length >= 7.0:
			var panel_width := minf(length * 0.72, 5.2)
			var centre := length * 0.5
			var bottom := origin + tangent * (centre - panel_width * 0.5) + Vector3.UP * 0.20 + normal * 0.065
			var bottom_r := bottom + tangent * panel_width
			var top_r := bottom_r + Vector3.UP * minf(2.35, floor_height - 0.35)
			var top_l := bottom + Vector3.UP * minf(2.35, floor_height - 0.35)
			emitted += _quad(tool, bottom, bottom_r, top_r, top_l, normal, GLASS_DARK)
			emitted += _strip(tool, bottom, top_l, 0.075, normal, FRAME)
			emitted += _strip(tool, bottom_r, top_r, 0.075, normal, FRAME)

	return emitted


static func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3,
		d: Vector3, normal: Vector3, colour: Color) -> int:
	for point in [a, b, c, a, c, d]:
		tool.set_normal(normal)
		tool.set_color(colour)
		tool.add_vertex(point)
	return 6


static func _strip(tool: SurfaceTool, a: Vector3, b: Vector3, width: float,
		normal: Vector3, colour: Color) -> int:
	var direction := b - a
	var side := Vector3.UP.cross(direction)
	# Vertical mullions, balcony posts and AC vents need a horizontal width
	# axis; UP x vertical is zero, so derive it from the facade normal instead.
	if side.length_squared() < 0.000001:
		side = normal.cross(direction)
	side = side.normalized() * width * 0.5
	return _quad(tool, a - side, a + side, b + side, b - side, normal, colour)


static func _add_balcony(tool: SurfaceTool, origin: Vector3, tangent: Vector3,
		normal: Vector3, centre: float, window_width: float, y: float) -> int:
	var half_width := window_width * 0.72
	var depth := 0.62
	var left := origin + tangent * (centre - half_width)
	var right := origin + tangent * (centre + half_width)
	var back_left := left + Vector3.UP * y
	var back_right := right + Vector3.UP * y
	var front_left := back_left + normal * depth
	var front_right := back_right + normal * depth
	var emitted := _quad(tool, back_left, back_right, front_right, front_left,
		Vector3.UP, BALCONY_STONE)
	var rail_bottom_left := front_left + Vector3.UP * 0.10
	var rail_bottom_right := front_right + Vector3.UP * 0.10
	var rail_top_left := front_left + Vector3.UP * 0.98
	var rail_top_right := front_right + Vector3.UP * 0.98
	emitted += _strip(tool, rail_bottom_left, rail_bottom_right, 0.055, normal, METAL)
	emitted += _strip(tool, rail_top_left, rail_top_right, 0.075, normal, METAL)
	# Slim individual balusters replace the solid rail panel.
	for post in range(7):
		var along := float(post) / 6.0
		var bottom := rail_bottom_left.lerp(rail_bottom_right, along)
		var top := rail_top_left.lerp(rail_top_right, along)
		emitted += _strip(tool, bottom, top, 0.045, normal, METAL)
	return emitted


static func _add_ac_unit(tool: SurfaceTool, origin: Vector3, tangent: Vector3,
		normal: Vector3, along: float, y: float) -> int:
	var centre := origin + tangent * along + Vector3.UP * y + normal * 0.16
	var half_width := 0.31
	var half_height := 0.19
	var p0 := centre - tangent * half_width - Vector3.UP * half_height
	var p1 := centre + tangent * half_width - Vector3.UP * half_height
	var p2 := centre + tangent * half_width + Vector3.UP * half_height
	var p3 := centre - tangent * half_width + Vector3.UP * half_height
	var emitted := _quad(tool, p0, p1, p2, p3, normal, AC_BODY)
	emitted += _strip(tool, p0 + Vector3.UP * 0.035, p1 + Vector3.UP * 0.035,
		0.035, normal, METAL)
	for vent in range(3):
		var offset := -0.07 + float(vent) * 0.07
		emitted += _strip(tool,
			centre + tangent * (offset - 0.012) - Vector3.UP * 0.11,
			centre + tangent * (offset - 0.012) + Vector3.UP * 0.11,
			0.018, normal, Color("#657174"))
	return emitted
