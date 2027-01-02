class_name CornicheWaterSurface
extends MeshInstance3D

## Reusable animated Mediterranean water surface for authored Corniche tiles.
## This is a standalone component; district integration must preserve the
## existing sea-edge and tile-streaming ownership.

@export var water_size := Vector2(1000.0, 9000.0)
@export_range(8, 256, 1) var subdivisions := 128
@export_range(0.0, 0.5, 0.01) var wave_amplitude := 0.16
@export_range(0.002, 0.12, 0.001) var wave_frequency := 0.028
@export_range(0.0, 3.0, 0.05) var wave_speed := 0.8
@export_range(0.0, 0.08, 0.001) var ripple_strength := 0.018
@export_range(0.0, 1.0, 0.01) var fresnel_strength := 0.28
@export_range(0.0, 0.08, 0.001) var micro_ripple_strength := 0.012


func _ready() -> void:
	build_surface()


func build_surface() -> void:
	var plane := PlaneMesh.new()
	plane.size = water_size
	plane.subdivide_width = subdivisions
	plane.subdivide_depth = subdivisions
	mesh = plane

	var shader := load("res://shaders/corniche_water.gdshader") as Shader
	if shader == null:
		push_error("CornicheWaterSurface: water shader could not be loaded")
		return

	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("wave_amplitude", wave_amplitude)
	material.set_shader_parameter("wave_frequency", wave_frequency)
	material.set_shader_parameter("wave_speed", wave_speed)
	material.set_shader_parameter("ripple_strength", ripple_strength)
	material.set_shader_parameter("fresnel_strength", fresnel_strength)
	material.set_shader_parameter("micro_ripple_strength", micro_ripple_strength)
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
