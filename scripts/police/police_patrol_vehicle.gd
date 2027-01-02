class_name PolicePatrolVehicle
extends Node3D

## Original unbranded patrol-sedan visual prototype; render-only, not drivable.
const BODY := Color("#e8edf0")
const NAVY := Color("#183b59")
const GLASS := Color("#294b62")
const RED := Color("#e44747")
const BLUE := Color("#268ee8")


func _ready() -> void:
	var body := _material(BODY, 0.42, 0.05)
	var trim := _material(NAVY, 0.5, 0.12)
	var glass := _material(GLASS, 0.2, 0.1)
	var red := _material(RED, 0.25, 0.0, RED * 0.6)
	var blue := _material(BLUE, 0.25, 0.0, BLUE * 0.7)
	_box("LowerBody", Vector3(0, 0.78, 0), Vector3(4.35, 0.72, 1.88), body)
	_box("BlueSideBand", Vector3(0, 0.91, -0.956), Vector3(4, 0.28, 0.035), trim)
	_box("BlueSideBandFar", Vector3(0, 0.91, 0.956), Vector3(4, 0.28, 0.035), trim)
	_box("FrontBumper", Vector3(-2.18, 0.55, 0), Vector3(0.12, 0.18, 1.9), trim)
	_box("RearBumper", Vector3(2.18, 0.55, 0), Vector3(0.12, 0.18, 1.9), trim)
	_box("Bonnet", Vector3(-1.35, 1.13, 0), Vector3(1.45, 0.12, 1.78), body)
	_box("Boot", Vector3(1.55, 1.1, 0), Vector3(0.9, 0.1, 1.78), body)
	_box("Cabin", Vector3(0.25, 1.42, 0), Vector3(2.05, 0.78, 1.55), glass)
	_box("Roof", Vector3(0.25, 1.84, 0), Vector3(1.92, 0.1, 1.6), body)
	_box("FrontWindshield", Vector3(-0.82, 1.48, 0), Vector3(0.045, 0.56, 1.35), glass)
	_box("RearWindshield", Vector3(1.3, 1.47, 0), Vector3(0.045, 0.52, 1.32), glass)
	for x in [-1.42, 1.42]:
		for z in [-0.98, 0.98]:
			var wheel := MeshInstance3D.new()
			wheel.name = "Wheel"
			var mesh := CylinderMesh.new()
			mesh.top_radius = 0.38
			mesh.bottom_radius = 0.38
			mesh.height = 0.2
			mesh.radial_segments = 16
			wheel.mesh = mesh
			wheel.rotation_degrees.z = 90
			wheel.position = Vector3(x, 0.42, z)
			wheel.material_override = trim
			add_child(wheel)
		_box("LightbarBase", Vector3(0.25, 1.94, 0), Vector3(0.72, 0.08, 0.32), trim)
		_box("RedBeacon", Vector3(0.25, 2.03, -0.17), Vector3(0.32, 0.1, 0.13), red)
		_box("BlueBeacon", Vector3(0.25, 2.03, 0.17), Vector3(0.32, 0.1, 0.13), blue)


func _box(node_name: String, at: Vector3, dimensions: Vector3, material: Material) -> void:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	instance.mesh = mesh
	instance.position = at
	instance.material_override = material
	add_child(instance)


func _material(albedo: Color, roughness: float, metallic: float, emission: Color = Color.BLACK) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = albedo
	material.roughness = roughness
	material.metallic = metallic
	if emission != Color.BLACK:
		material.emission_enabled = true
		material.emission = emission
		material.emission_energy_multiplier = 1.4
	return material
