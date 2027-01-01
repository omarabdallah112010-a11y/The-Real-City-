class_name AlexandriaTrafficSignal
extends Node3D

## Original Egyptian urban traffic signal prop with a deterministic three-phase controller.
## Signal face points toward local -Z. Place/rotate per verified intersection direction.

signal phase_changed(phase: int)

enum Phase { RED, AMBER, GREEN }

@export var auto_cycle := true
@export_range(0.5, 120.0, 0.5) var phase_duration_seconds := 8.0
@export var start_phase: int = Phase.RED

var current_phase: int = Phase.RED
var _phase_elapsed := 0.0
var _box := BoxMesh.new()
var _tools: Dictionary = {}
var _materials: Dictionary = {}
var _colliders: Array[Dictionary] = []
var _lens_materials: Dictionary = {}
var _built := false
var triangle_count := 0
var collision_count := 0

func _ready() -> void:
	build()
	set_phase(start_phase)

func _process(delta: float) -> void:
	if not auto_cycle:
		return
	_phase_elapsed += delta
	if _phase_elapsed >= phase_duration_seconds:
		advance_phase()

func build() -> void:
	if _built:
		return
	_built = true
	_box.size = Vector3.ONE
	_setup_materials()

	# Reinforced base, galvanized pole and a compact three-aspect signal head.
	_add_box("base", Vector3(0.0, 0.12, 0.0), Vector3(0.62, 0.24, 0.62), true)
	_add_box("pole", Vector3(0.0, 2.45, 0.0), Vector3(0.16, 4.65, 0.16), true)
	_add_box("housing", Vector3(0.0, 4.45, -0.02), Vector3(0.72, 1.82, 0.48), true)
	_add_box("housing_edge", Vector3(0.0, 5.34, -0.02), Vector3(0.82, 0.10, 0.56), false)
	_add_box("housing_edge", Vector3(0.0, 3.56, -0.02), Vector3(0.82, 0.10, 0.56), false)
	_add_box("visor", Vector3(0.0, 5.08, -0.30), Vector3(0.62, 0.13, 0.16), false)
	_add_box("visor", Vector3(0.0, 4.45, -0.30), Vector3(0.62, 0.13, 0.16), false)
	_add_box("visor", Vector3(0.0, 3.82, -0.30), Vector3(0.62, 0.13, 0.16), false)
	_commit()

	_add_lens("RedLens", Vector3(0.0, 4.96, -0.275), Color("#ff3030"))
	_add_lens("AmberLens", Vector3(0.0, 4.45, -0.275), Color("#ffb52e"))
	_add_lens("GreenLens", Vector3(0.0, 3.94, -0.275), Color("#37d477"))
	_add_signs()

func _setup_materials() -> void:
	_materials["base"] = _mat(Color("#777d7c"), 0.88, 0.12)
	_materials["pole"] = _mat(Color("#aeb8b8"), 0.46, 0.72)
	_materials["housing"] = _mat(Color("#20282d"), 0.62, 0.18)
	_materials["housing_edge"] = _mat(Color("#3a454a"), 0.5, 0.42)
	_materials["visor"] = _mat(Color("#11191e"), 0.72)

func _mat(color: Color, roughness: float, metallic: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material

func _add_box(material_name: String, centre: Vector3, size: Vector3, collidable: bool) -> void:
	if not _tools.has(material_name):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[material_name] = tool
	var tool: SurfaceTool = _tools[material_name]
	tool.append_from(_box, 0, Transform3D(Basis().scaled(size), centre))
	triangle_count += 12
	if collidable:
		_colliders.append({"centre": centre, "size": size})

func _commit() -> void:
	for material_name in _tools.keys():
		var tool: SurfaceTool = _tools[material_name]
		var mesh := tool.commit()
		if mesh == null or mesh.get_surface_count() == 0:
			continue
		mesh.surface_set_material(0, _materials[material_name])
		var instance := MeshInstance3D.new()
		instance.name = "SignalMesh_%s" % material_name
		instance.mesh = mesh
		add_child(instance)
	var body := StaticBody3D.new()
	body.name = "TrafficSignalCollision"
	for spec in _colliders:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = spec["size"]
		shape.shape = box
		shape.position = spec["centre"]
		body.add_child(shape)
		collision_count += 1
	add_child(body)

func _add_lens(lens_name: String, centre: Vector3, colour: Color) -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 0.155
	sphere.height = 0.31
	sphere.radial_segments = 16
	sphere.rings = 8
	var material := StandardMaterial3D.new()
	material.albedo_color = colour.darkened(0.72)
	material.emission_enabled = true
	material.emission = colour.darkened(0.9)
	material.emission_energy_multiplier = 0.0
	material.roughness = 0.24
	var lens := MeshInstance3D.new()
	lens.name = lens_name
	lens.mesh = sphere
	lens.material_override = material
	lens.position = centre
	add_child(lens)
	_lens_materials[lens_name] = material

func _add_signs() -> void:
	var font: Font = load("res://assets/fonts/NotoSansArabic-Regular.ttf") if ResourceLoader.exists("res://assets/fonts/NotoSansArabic-Regular.ttf") else null
	var arabic := Label3D.new()
	arabic.name = "TrafficSignalArabic"
	arabic.text = "إشارة مرور"
	arabic.position = Vector3(0.0, 5.55, -0.12)
	arabic.font_size = 24
	arabic.pixel_size = 0.004
	arabic.modulate = Color("#f5f0df")
	arabic.outline_size = 3
	arabic.outline_modulate = Color("#172126")
	if font != null:
		arabic.font = font
	add_child(arabic)

func set_phase(next_phase: int) -> void:
	if next_phase < Phase.RED or next_phase > Phase.GREEN:
		return
	current_phase = next_phase
	_phase_elapsed = 0.0
	_refresh_lenses()
	phase_changed.emit(current_phase)

func advance_phase() -> void:
	match current_phase:
		Phase.RED:
			set_phase(Phase.GREEN)
		Phase.GREEN:
			set_phase(Phase.AMBER)
		Phase.AMBER:
			set_phase(Phase.RED)

func get_phase_name() -> String:
	match current_phase:
		Phase.RED:
			return "red"
		Phase.AMBER:
			return "amber"
		Phase.GREEN:
			return "green"
	return "unknown"

func _refresh_lenses() -> void:
	if _lens_materials.is_empty():
		return
	_set_lens("RedLens", current_phase == Phase.RED, Color("#ff3030"))
	_set_lens("AmberLens", current_phase == Phase.AMBER, Color("#ffb52e"))
	_set_lens("GreenLens", current_phase == Phase.GREEN, Color("#37d477"))

func _set_lens(lens_name: String, active: bool, colour: Color) -> void:
	var material: StandardMaterial3D = _lens_materials[lens_name]
	material.albedo_color = colour if active else colour.darkened(0.78)
	material.emission = colour if active else colour.darkened(0.9)
	material.emission_energy_multiplier = 1.8 if active else 0.0
