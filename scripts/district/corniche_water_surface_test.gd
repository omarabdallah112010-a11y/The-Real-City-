extends Node3D

const Water := preload("res://scripts/district/corniche_water_surface.gd")

var checks := 0
var failures: PackedStringArray = PackedStringArray()


func _ready() -> void:
	var water := Water.new()
	add_child(water)
	await get_tree().process_frame

	_ok(water.mesh is PlaneMesh, "water surface creates a PlaneMesh")
	var plane := water.mesh as PlaneMesh
	_ok(plane.size == Vector2(1000.0, 9000.0), "water surface spans the configured tile and offshore area")
	_ok(plane.subdivide_width == 128 and plane.subdivide_depth == 128,
		"water surface has enough vertices for smooth wave displacement")
	_ok(water.material_override is ShaderMaterial, "water surface uses a ShaderMaterial")
	if water.material_override is ShaderMaterial:
		var material := water.material_override as ShaderMaterial
		_ok(material.shader != null, "water shader resource is assigned")
		_ok(is_equal_approx(float(material.get_shader_parameter("wave_amplitude")), 0.16),
			"wave amplitude is passed to the shader")
		_ok(is_equal_approx(float(material.get_shader_parameter("wave_speed")), 0.8),
			"wave speed is passed to the shader")
		_ok(is_equal_approx(float(material.get_shader_parameter("ripple_strength")), 0.018),
			"ripple strength is passed to the shader")
		_ok(is_equal_approx(float(material.get_shader_parameter("fresnel_strength")), 0.28),
			"view-angle reflection strength is passed to the shader")
		_ok(is_equal_approx(float(material.get_shader_parameter("micro_ripple_strength")), 0.012),
			"fine surface ripple strength is passed to the shader")
	_ok(water.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		"water does not add a shadow-casting pass")

	print("[corniche-water] %d checks, %d failures" % [checks, failures.size()])
	for failure in failures:
		print("[corniche-water] FAIL %s" % failure)
	print("[corniche-water] %s" % ("PASS" if failures.is_empty() else "FAIL"))
	get_tree().quit(0 if failures.is_empty() else 1)


func _ok(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("[corniche-water] ok   %s" % label)
	else:
		failures.append(label)
