extends Node3D

## Verifies that the authored Corniche actually uses the animated water component,
## not merely that the component works when tested in isolation.

const Builder := preload("res://scripts/district/district_builder.gd")
const Water := preload("res://scripts/district/corniche_water_surface.gd")

var checks := 0
var failures: PackedStringArray = PackedStringArray()


func _ready() -> void:
	print("=== The Real City :: Corniche water integration regression ===")
	var district := Builder.new()
	district.name = "DistrictFixture"
	district.base_y = 4.0
	district.sea_edge = -455.0
	add_child(district)
	district._build_sea()
	await get_tree().process_frame

	var sea := district.get_node_or_null("Sea")
	_expect(sea is Water, "DistrictBuilder creates the animated CornicheWaterSurface")
	if sea is Water:
		_expect(sea.name == "Sea", "water keeps the district sea node identity")
		_expect(sea.water_size == Vector2(9000.0, 9000.0),
			"offshore water retains the 9 km extent")
		_expect(sea.subdivisions == 128, "water retains the 128 subdivision setting")
		_expect(sea.position.is_equal_approx(Vector3(0.0, 1.8, -4755.0)),
			"water remains aligned to the configured sea edge and ground height")
		_expect(sea.mesh is PlaneMesh, "integrated water builds its plane mesh")
		_expect(sea.material_override is ShaderMaterial, "integrated water receives its shader material")
	else:
		_expect(false, "integrated water node is missing; remaining water checks skipped")

	var shallows := district.get_node_or_null("Shallows") as MeshInstance3D
	_expect(shallows != null and shallows.mesh is PlaneMesh,
		"the shallow-water transition remains beside the quay")
	if shallows != null and shallows.material_override is StandardMaterial3D:
		var shallow_material := shallows.material_override as StandardMaterial3D
		_expect(is_equal_approx(shallow_material.metallic, 0.0),
			"shallow water is non-metallic")
		_expect(is_equal_approx(shallow_material.roughness, 0.32),
			"shallow water has a restrained rough surface response")
		_expect(is_equal_approx(shallow_material.albedo_color.a, 0.58),
			"shallow water keeps the tuned transparency")
	else:
		_expect(false, "shallow water has its expected surface material")
	_expect(district.triangle_count == 32772,
		"district triangle accounting includes the water plane and shallow band (%d)" % district.triangle_count)

	# Exercise the authored promenade builder as well as the water integration.
	district._static_box = BoxMesh.new()
	district._static_box.size = Vector3.ONE
	district._rng.seed = 424242
	district._build_promenade()
	_expect(district._batches.has("SeaRailBalusters"),
		"the sea railing has closely spaced vertical iron balusters")
	if district._batches.has("SeaRailBalusters"):
		_expect(district._batches["SeaRailBalusters"]["xforms"].size() >= 1200,
			"balusters fill the full kilometre sea railing")
	_expect(district._batches.has("PromenadeCrossJoints"),
		"promenade stone joints are generated")
	if district._batches.has("PromenadeCrossJoints"):
		_expect(district._batches["PromenadeCrossJoints"]["xforms"].size() >= 250,
			"stone joints cover the full kilometre promenade")
	_expect(district._batches.has("BenchSeatSlats") and district._batches.has("BenchBackSlats"),
		"sea-facing benches use separate timber slats")
	_expect(district._batches.has("BenchArmrests") and district._batches.has("BenchArmSupports"),
		"benches include armrests and structural supports")
	_expect(district._batches.has("BollardReflectiveBands") and district._batches.has("BollardCaps"),
		"roadside bollards include reflective bands and metal caps")
	if district._batches.has("BollardReflectiveBands"):
		_expect(district._batches["BollardReflectiveBands"]["xforms"].size() >= 120,
			"reflective bollard bands repeat along the Corniche road edge")
	_expect(district._batches.has("LampHeads") and district._batches.has("LampHeadDiffusers"),
		"promenade lamps have separate metal housings and glowing diffusers")
	if district._batches.has("LampHeadDiffusers"):
		_expect(is_equal_approx(district._batches["LampHeadDiffusers"]["emissive"], 3.8),
			"lamp diffusers retain the authored night-time emissive intensity")
	_expect(district._batches.has("PlanterShrubs"),
		"planters contain separate low-poly shrub crowns")
	if district._batches.has("PlanterShrubs"):
		_expect(district._batches["PlanterShrubs"]["xforms"].size() >= 60,
			"shrub clusters repeat along the Corniche promenade")

	print("[corniche-integration] %d checks, %d failures" % [checks, failures.size()])
	for failure in failures:
		print("[corniche-integration] FAIL %s" % failure)
	print("[corniche-integration] %s" % ("PASS" if failures.is_empty() else "FAIL"))
	get_tree().quit(0 if failures.is_empty() else 1)


func _expect(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("[corniche-integration] PASS %s" % label)
	else:
		failures.append(label)
