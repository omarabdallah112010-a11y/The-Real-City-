class_name AlexandriaStreetKiosk
extends Node3D

## Original compact Alexandrian street kiosk. Service side faces local -Z.
## Geometry is merged by material; the service opening stays clear.

var _box := BoxMesh.new()
var _tools: Dictionary = {}
var _materials: Dictionary = {}
var _colliders: Array[Dictionary] = []
var _built := false
var triangle_count := 0
var collision_count := 0

func _ready() -> void:
	build()

func build() -> void:
	if _built:
		return
	_built = true
	_box.size = Vector3.ONE
	_setup_materials()

	# Raised concrete plinth and compact masonry shell.
	_add_box("concrete", Vector3(0, 0.12, 0), Vector3(3.2, 0.24, 2.45), true)
	_add_box("plaster", Vector3(0, 1.65, 1.05), Vector3(3.0, 3.05, 0.24), true)
	for x in [-1.38, 1.38]:
		_add_box("plaster", Vector3(x, 1.65, -0.98), Vector3(0.24, 3.05, 0.30), true)
		_add_box("plaster", Vector3(x, 1.65, 0.0), Vector3(0.24, 3.05, 1.95), true)
	_add_box("plaster", Vector3(0, 3.08, -0.98), Vector3(2.55, 0.20, 0.30), true)
	_add_box("plaster", Vector3(0, 0.42, -0.98), Vector3(2.55, 0.30, 0.30), true)

	# Deep service counter, shutter hood and side display shelves.
	_add_box("metal", Vector3(0, 1.12, -1.02), Vector3(2.48, 0.13, 0.38), true)
	_add_box("metal_light", Vector3(0, 2.68, -1.02), Vector3(2.5, 0.12, 0.36), true)
	_add_box("metal", Vector3(0, 2.30, -0.99), Vector3(2.36, 0.62, 0.055), false)
	for x in [-0.88, 0.0, 0.88]:
		_add_box("paper", Vector3(x, 1.83, -0.79), Vector3(0.72, 0.48, 0.10), false)
		_add_box("paper", Vector3(x, 2.28, -0.79), Vector3(0.72, 0.34, 0.10), false)

	# Flat projecting canopy with slim supports and fascia.
	_add_box("canopy", Vector3(0, 3.25, -1.34), Vector3(3.55, 0.16, 1.15), false)
	_add_box("canopy_edge", Vector3(0, 3.18, -1.89), Vector3(3.55, 0.22, 0.09), false)
	for x in [-1.48, 1.48]:
		_add_box("metal", Vector3(x, 2.12, -1.72), Vector3(0.07, 2.05, 0.07), true)

	# Side service hatch, vent slats, and rooftop water tank.
	_add_box("metal", Vector3(1.515, 1.78, 0.36), Vector3(0.07, 1.22, 0.92), false)
	for i in range(5):
		_add_box("metal_light", Vector3(1.56, 1.36 + float(i) * 0.19, 0.36), Vector3(0.04, 0.045, 0.82), false)
	_add_box("tank", Vector3(0.92, 3.48, 0.70), Vector3(0.78, 0.52, 0.78), false)
	_add_box("metal", Vector3(0.92, 3.76, 0.70), Vector3(0.82, 0.06, 0.82), false)

	_commit()
	_add_signs()

func _setup_materials() -> void:
	_materials["concrete"] = _mat(Color("#aaa69b"), 0.96)
	_materials["plaster"] = _mat(Color("#d8cbb2"), 0.94)
	_materials["metal"] = _mat(Color("#35434a"), 0.52, 0.55)
	_materials["metal_light"] = _mat(Color("#78858a"), 0.48, 0.48)
	_materials["canopy"] = _mat(Color("#17617a"), 0.76)
	_materials["canopy_edge"] = _mat(Color("#e1b45c"), 0.62)
	_materials["paper"] = _mat(Color("#e6d9bd"), 0.9)
	_materials["tank"] = _mat(Color("#aab5b4"), 0.72, 0.1)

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
	(_tools[material_name] as SurfaceTool).append_from(
		_box, 0, Transform3D(Basis().scaled(size), centre)
	)
	triangle_count += 12
	if collidable:
		_colliders.append({"centre": centre, "size": size})

func _commit() -> void:
	for material_name in _tools.keys():
		var mesh := (_tools[material_name] as SurfaceTool).commit()
		if mesh == null or mesh.get_surface_count() == 0:
			continue
		mesh.surface_set_material(0, _materials[material_name])
		var instance := MeshInstance3D.new()
		instance.name = "KioskMesh_%s" % material_name
		instance.mesh = mesh
		add_child(instance)
	var body := StaticBody3D.new()
	body.name = "KioskCollision"
	for spec in _colliders:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = spec["size"]
		shape.shape = box
		shape.position = spec["centre"]
		body.add_child(shape)
		collision_count += 1
	add_child(body)

func _add_signs() -> void:
	var arabic := Label3D.new()
	arabic.name = "KioskSignArabic"
	arabic.text = "كشك"
	arabic.position = Vector3(0, 2.91, -1.19)
	arabic.rotation.y = PI
	arabic.font_size = 48
	arabic.pixel_size = 0.008
	arabic.modulate = Color("#fff3d5")
	arabic.outline_size = 5
	arabic.outline_modulate = Color("#153448")
	add_child(arabic)
	var english := Label3D.new()
	english.name = "KioskSignEnglish"
	english.text = "KIOSK"
	english.position = Vector3(0, 3.27, -1.94)
	english.rotation.y = PI
	english.font_size = 22
	english.pixel_size = 0.006
	english.modulate = Color("#fff3d5")
	english.outline_size = 3
	english.outline_modulate = Color("#153448")
	add_child(english)
