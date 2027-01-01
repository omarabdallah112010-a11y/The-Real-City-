class_name AlexandriaBusStop
extends Node3D

## Original, reusable Alexandrian urban bus-stop prop.
## Front/open passenger side faces local -Z; keep the approach strip clear.
## Static geometry is merged by material; only structural parts receive collision.

const FONT_PATH := "res://assets/fonts/NotoSansArabic-Regular.ttf"

var _box := BoxMesh.new()
var _materials: Dictionary = {}
var _tools: Dictionary = {}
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

	_add_box("concrete", Vector3(0.0, 0.12, 0.0), Vector3(6.2, 0.24, 2.8), true)
	_add_box("concrete_light", Vector3(0.0, 0.255, -1.18), Vector3(5.8, 0.05, 0.42), false)

	for x in [-2.72, 2.72]:
		for z in [-1.12, 1.12]:
			_add_box("metal", Vector3(x, 1.62, z), Vector3(0.11, 3.0, 0.11), true)
	_add_box("metal", Vector3(0.0, 3.12, 0.0), Vector3(5.75, 0.16, 2.55), false)
	_add_box("metal_light", Vector3(0.0, 3.22, -1.16), Vector3(5.65, 0.09, 0.12), false)
	_add_box("metal_light", Vector3(0.0, 3.22, 1.16), Vector3(5.65, 0.09, 0.12), false)
	_add_box("roof", Vector3(0.0, 3.24, 0.0), Vector3(5.9, 0.12, 2.7), false)

	_add_box("glass", Vector3(0.0, 1.72, 1.12), Vector3(5.25, 2.72, 0.045), true)
	_add_box("glass", Vector3(-2.70, 1.72, 0.0), Vector3(0.045, 2.72, 2.18), false)
	_add_box("glass", Vector3(2.70, 1.72, 0.0), Vector3(0.045, 2.72, 2.18), false)
	_add_box("metal_light", Vector3(0.0, 0.34, 1.085), Vector3(5.35, 0.08, 0.12), false)

	_add_box("timber", Vector3(0.0, 0.72, 0.53), Vector3(2.35, 0.13, 0.48), true)
	_add_box("timber", Vector3(0.0, 1.22, 0.91), Vector3(2.35, 0.62, 0.12), true)
	for x in [-1.02, 1.02]:
		_add_box("metal", Vector3(x, 0.39, 0.53), Vector3(0.09, 0.66, 0.12), true)

	_add_box("sign", Vector3(-2.28, 2.12, -1.10), Vector3(0.68, 0.94, 0.10), true)
	_add_box("sign_accent", Vector3(-2.28, 2.62, -1.045), Vector3(0.56, 0.055, 0.012), false)
	_add_box("metal", Vector3(2.28, 1.72, -1.10), Vector3(0.09, 2.65, 0.09), true)
	_add_box("sign", Vector3(2.28, 3.03, -1.10), Vector3(0.72, 0.42, 0.12), false)

	_commit()
	_add_sign_text()


func _setup_materials() -> void:
	_materials["concrete"] = _material(Color("#aaa69b"), 0.96)
	_materials["concrete_light"] = _material(Color("#d1c9b8"), 0.9)
	_materials["metal"] = _material(Color("#343d43"), 0.48, 0.72)
	_materials["metal_light"] = _material(Color("#65747a"), 0.52, 0.58)
	_materials["roof"] = _material(Color("#d5d0c4"), 0.82, 0.08)
	_materials["timber"] = _material(Color("#8b6344"), 0.84)
	_materials["sign"] = _material(Color("#173c50"), 0.66, 0.18)
	_materials["sign_accent"] = _material(Color("#e1b45c"), 0.58, 0.12)
	var glass := _material(Color(0.53, 0.69, 0.73, 0.28), 0.18, 0.12)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_materials["glass"] = glass


func _material(color: Color, roughness: float, metallic: float = 0.0) -> StandardMaterial3D:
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
		instance.name = "ShelterMesh_%s" % material_name
		instance.mesh = mesh
		if material_name == "glass":
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(instance)

	var body := StaticBody3D.new()
	body.name = "BusStopCollision"
	for spec in _colliders:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = spec["size"]
		shape.shape = box
		shape.position = spec["centre"]
		body.add_child(shape)
		collision_count += 1
	add_child(body)


func _add_sign_text() -> void:
	var font: Font = load(FONT_PATH) if ResourceLoader.exists(FONT_PATH) else null
	var arabic := Label3D.new()
	arabic.name = "StopSignArabic"
	arabic.text = "موقف أتوبيس"
	arabic.position = Vector3(-2.28, 2.16, -1.035)
	arabic.rotation.y = PI
	arabic.font_size = 34
	arabic.pixel_size = 0.006
	arabic.modulate = Color("#fff4d8")
	arabic.outline_size = 4
	arabic.outline_modulate = Color("#102b3b")
	if font != null:
		arabic.font = font
	add_child(arabic)

	var english := Label3D.new()
	english.name = "StopSignEnglish"
	english.text = "BUS STOP"
	english.position = Vector3(2.28, 3.02, -1.03)
	english.rotation.y = PI
	english.font_size = 26
	english.pixel_size = 0.006
	english.modulate = Color("#fff4d8")
	english.outline_size = 3
	english.outline_modulate = Color("#102b3b")
	add_child(english)
