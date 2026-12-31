extends Node3D

## Collision for the corniche massing, tested where a player meets it.
##
##   xvfb-run -a -s "-screen 0 640x360x24" godot --path . \
##       --rendering-driver opengl3 --resolution 320x180 \
##       res://scenes/corniche_collision_test.tscn
##
## The corniche is the only district a player can walk into today, and until now
## its 346 buildings had no collision at all: the street was a picture you walked
## through. This checks the two halves of that: the drawn box stops you, and
## nothing in front of it does. The second half is the one that goes wrong when
## collision is generated from something other than the geometry - an awning, a
## balcony slab or a shopfront frame turned into an invisible wall a metre out
## from the facade.
##
## The probes are placed from `building_boxes`, which the builder records as it
## draws each building, so this compares collision against the geometry rather
## than against itself.

const Builder := preload("res://scripts/district/district_builder.gd")
const DISTRICT := "res://world/districts/alexandria_corniche.json"
const SAMPLE := 25

## Raised for props: 346 building shapes, 13 landmark shapes and 256 street
## furniture shapes come to 615 and 11,592 triangles on the real street.
const MAX_SHAPES := 800
const MAX_TRIANGLES := 15000

var checks := 0
var failures: PackedStringArray = PackedStringArray()
var probe := BoxShape3D.new()
var builder: Node3D


func _ready() -> void:
	probe.size = Vector3(0.4, 1.4, 0.4)
	builder = Builder.new()
	add_child(builder)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DISTRICT))
	var started := Time.get_ticks_usec()
	builder.build(data, 0.0, load("res://assets/fonts/NotoSansArabic-Regular.ttf"))
	var build_ms := float(Time.get_ticks_usec() - started) / 1000.0
	await get_tree().physics_frame
	await get_tree().physics_frame
	print("[corniche] built in %.0f ms: %d buildings, %d shapes, %d triangles, %d bodies" % [
		build_ms, builder.building_count, builder.collision_shapes, builder.collision_triangles, builder.collision_bodies])

	var space := get_world_3d().direct_space_state
	_check_counts()
	_check_boxes(space)
	_check_street(space)
	_check_landmarks(space, data)
	_check_props(space)
	print("[corniche] %d checks, %d failures" % [checks, failures.size()])
	for failure in failures:
		print("[corniche] FAIL %s" % failure)
	print("[corniche] %s" % ("PASS" if failures.is_empty() else "FAIL"))
	get_tree().quit(0 if failures.is_empty() else 1)


func _check_counts() -> void:
	_ok(builder.collision_bodies == 1, "one collision body for the district, not one per building (%d)" % builder.collision_bodies)
	_ok(builder.collision_shapes == builder.building_count + builder.collision_landmark_shapes + builder.collision_prop_shapes,
		"every building, landmark part and prop has a shape (%d = %d + %d + %d)" % [
			builder.collision_shapes, builder.building_count, builder.collision_landmark_shapes,
			builder.collision_prop_shapes])
	_ok(builder.collision_landmark_shapes > 0, "the landmarks contribute collision (%d shapes)" % builder.collision_landmark_shapes)
	_ok(builder.building_boxes.size() == builder.building_count, "every building recorded the box it was drawn as")
	_ok(builder.collision_prop_shapes > 0, "the street furniture contributes collision (%d shapes)" % builder.collision_prop_shapes)
	_ok(builder.collision_prop_shapes == builder.prop_boxes.size(), "every prop shape is recorded for probing (%d)" % builder.prop_boxes.size())
	_ok(builder.collision_shapes <= MAX_SHAPES, "shapes inside the budget (%d of %d)" % [builder.collision_shapes, MAX_SHAPES])
	_ok(builder.collision_triangles <= MAX_TRIANGLES, "triangles inside the budget (%d of %d)" % [
		builder.collision_triangles, MAX_TRIANGLES])


## For a spread of buildings: the wall stops you, the air in front of it does
## not, and the shopfront approach is walkable right up to the glass.
func _check_boxes(space: PhysicsDirectSpaceState3D) -> void:
	var boxes: Array = builder.building_boxes
	var step := maxi(1, boxes.size() / SAMPLE)
	var blocked := 0
	var air := 0
	var air_tested := 0
	var approach := 0
	var approach_tested := 0
	var sampled := 0
	for i in range(0, boxes.size(), step):
		var box: Dictionary = boxes[i]
		var centre: Vector3 = box["centre"]
		var size: Vector3 = box["size"]
		var yaw: float = float(box["yaw"])
		# The facade faces the way the building was yawed, and its depth is the
		# third component of the size it was drawn with.
		var normal := Vector3(sin(yaw), 0.0, cos(yaw))
		var half_depth: float = size.z * 0.5
		var ground := Vector3(centre.x, 1.2, centre.z)
		sampled += 1
		if not _query(space, ground).is_empty():
			blocked += 1
		# A metre out from the facade is the pavement under the awning, and half a
		# metre out is close enough to touch the shop glass. Where a neighbouring
		# building's box already covers that point - corners, and buildings that
		# abut - there is nothing to test: the wall there is a real wall.
		var far := ground + normal * (half_depth + 1.0)
		if _clearance(far, boxes) >= 0.3:
			air_tested += 1
			var hits := _query(space, far)
			if hits.is_empty():
				air += 1
			elif air_tested - air <= 3:
				print("[corniche] blocked at %s, 1 m in front of a building at %s" % [str(far), str(centre)])
		var near := ground + normal * (half_depth + 0.5)
		if _clearance(near, boxes) >= 0.3:
			approach_tested += 1
			if _query(space, near).is_empty():
				approach += 1
	_ok(blocked == sampled, "the wall stops the player at all %d sampled buildings (%d blocked)" % [sampled, blocked])
	_ok(air == air_tested, "the air a metre in front of the facade is clear (%d of %d, %d skipped at corners)" % [
		air, air_tested, sampled - air_tested])
	_ok(approach == approach_tested, "the shopfront approach stays walkable (%d of %d, %d skipped at corners)" % [
		approach, approach_tested, sampled - approach_tested])


func _check_street(space: PhysicsDirectSpaceState3D) -> void:
	# The corniche road runs along the sea front; the middle of it must be clear.
	var clear := 0
	var points := 0
	for x in [-400.0, -200.0, 0.0, 200.0, 400.0]:
		for z in [-60.0, 60.0]:
			points += 1
			if _query(space, Vector3(x, 1.2, z)).is_empty():
				clear += 1
	_ok(clear == points, "the street between the blocks is walkable (%d of %d clear)" % [clear, points])


## True when a point is inside any of the drawn building boxes, in the frame the
## building was yawed into. Used to skip probes that are not testing air at all.
## How far a point sits outside every drawn building box, in metres. A probe with
## almost no clearance is at a block corner where two buildings meet, and a wall
## there is a real wall rather than an invisible one, so it is skipped instead of
## counted as a failure.
func _clearance(point: Vector3, boxes: Array) -> float:
	var best := INF
	for entry in boxes:
		var box: Dictionary = entry
		var centre: Vector3 = box["centre"]
		var size: Vector3 = box["size"]
		var yaw: float = float(box["yaw"])
		var local: Vector3 = Basis(Vector3.UP, -yaw) * (point - centre)
		var outside := Vector2(
			maxf(absf(local.x) - size.x * 0.5, 0.0),
			maxf(absf(local.z) - size.z * 0.5, 0.0))
		best = minf(best, outside.length())
	return best


func _inside_any_box(point: Vector3, boxes: Array) -> bool:
	for entry in boxes:
		var box: Dictionary = entry
		var centre: Vector3 = box["centre"]
		var size: Vector3 = box["size"]
		var yaw: float = float(box["yaw"])
		var local: Vector3 = Basis(Vector3.UP, -yaw) * (point - centre)
		if absf(local.x) <= size.x * 0.5 and absf(local.z) <= size.z * 0.5:
			return true
	return false


## Landmarks are composite, so each is probed where its parts are: the mosque's
## hall and its minaret, the fort's wall and the courtyard inside it, the
## library's plinth and disc. A single box round a courtyard fort would wall off
## the courtyard, and this is the check that would catch it.
func _check_landmarks(space: PhysicsDirectSpaceState3D, data: Dictionary) -> void:
	var landmarks: Dictionary = data.get("landmarks", {})
	if landmarks.has("mosque"):
		var mosque: Dictionary = landmarks["mosque"]
		var at := Vector3(float(mosque.get("x", 0.0)), 0.0, float(mosque.get("z", 0.0)))
		_expect_blocked(space, at + Vector3(0.0, 1.2, 0.0), "mosque: the hall is solid")
		_expect_blocked(space, at + Vector3(12.0, 1.2, 6.0), "mosque: the minaret is solid")
	if landmarks.has("fort"):
		var fort: Dictionary = landmarks["fort"]
		var at := Vector3(float(fort.get("x", 0.0)), 0.0, float(fort.get("z", 0.0)))
		_expect_blocked(space, at + Vector3(0.0, 1.2, -32.0), "fort: the north wall stops you")
		_expect_clear(space, at + Vector3(-20.0, 1.2, -20.0), "fort: the courtyard stays walkable")
		_expect_blocked(space, at + Vector3(0.0, 1.2, 6.0), "fort: the keep is solid")
	if landmarks.has("library"):
		var library: Dictionary = landmarks["library"]
		var at := Vector3(float(library.get("x", 0.0)), 0.0, float(library.get("z", 0.0)))
		_expect_blocked(space, at + Vector3(0.0, 1.2, 0.0), "library: the plinth and disc are solid")
		_expect_clear(space, at + Vector3(60.0, 1.2, 0.0), "library: the plaza beside it stays walkable")


## Street furniture: you walk round a lamp post and you cannot walk through a
## planter. A sample of the recorded props is probed at its own centre, and the
## pavement between two lamps has to stay clear, because props that block each
## other's gaps turn a promenade into a wall.
func _check_props(space: PhysicsDirectSpaceState3D) -> void:
	var props: Array = builder.prop_boxes
	var step := maxi(1, props.size() / 20)
	var blocked := 0
	var sampled := 0
	for i in range(0, props.size(), step):
		var entry: Dictionary = props[i]
		var centre: Vector3 = entry["centre"]
		sampled += 1
		if not _query(space, Vector3(centre.x, 1.0, centre.z)).is_empty():
			blocked += 1
	_ok(blocked == sampled, "every sampled prop stops the player at it (%d of %d)" % [blocked, sampled])
	# Between two lamps on the promenade: the gap has to be walkable.
	# The lamp posts are the cylinders sharing a z; palms are cylinders too, but
	# they sit on another line, so group by z and take the biggest group.
	var rows: Dictionary = {}
	for entry in props:
		if entry["kind"] != "cylinder":
			continue
		var centre: Vector3 = entry["centre"]
		var key := "%.1f" % centre.z
		if not rows.has(key):
			rows[key] = []
		rows[key].append(centre)
	var lamps: Array = []
	for key in rows.keys():
		if rows[key].size() > lamps.size():
			lamps = rows[key]
	_ok(lamps.size() >= 2, "the promenade's lamp posts were found to test between (%d)" % lamps.size())
	# The fort sits across part of the promenade, so pick the first gap that is
	# not inside a landmark: a wall there is a wall, and the point of this check
	# is the gap between two props.
	var landmarks: Array = _landmark_origins()
	var tested := false
	for i in range(lamps.size() - 1):
		var a: Vector3 = lamps[i]
		var b: Vector3 = lamps[i + 1]
		var mid: Vector3 = (a + b) * 0.5
		var clear_of_landmarks := true
		for origin in landmarks:
			if Vector2(mid.x - origin.x, mid.z - origin.z).length() < 45.0:
				clear_of_landmarks = false
		if not clear_of_landmarks:
			continue
		_expect_clear(space, Vector3(mid.x, 1.0, mid.z), "the pavement between two lamp posts is walkable")
		tested = true
		break
	_ok(tested, "a lamp gap clear of the landmarks was found to test")


func _landmark_origins() -> Array:
	var out: Array = []
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DISTRICT))
	for key in ["mosque", "fort", "library"]:
		var spec: Dictionary = data.get("landmarks", {}).get(key, {})
		if not spec.is_empty():
			out.append(Vector3(float(spec.get("x", 0.0)), 0.0, float(spec.get("z", 0.0))))
	return out


func _expect_clear(space: PhysicsDirectSpaceState3D, at: Vector3, label: String) -> void:
	var hits := _query(space, at)
	_ok(hits.is_empty(), "%s (found %d)" % [label, hits.size()])


func _expect_blocked(space: PhysicsDirectSpaceState3D, at: Vector3, label: String) -> void:
	var hits := _query(space, at)
	_ok(not hits.is_empty(), label)


func _query(space: PhysicsDirectSpaceState3D, at: Vector3) -> Array:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = probe
	query.transform = Transform3D(Basis.IDENTITY, at)
	query.collision_mask = 0xFFFFFFFF
	query.collide_with_bodies = true
	query.collide_with_areas = false
	query.margin = 0.01
	return space.intersect_shape(query)


func _ok(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("[corniche] ok   %s" % label)
	else:
		failures.append(label)
		print("[corniche] FAIL %s" % label)
