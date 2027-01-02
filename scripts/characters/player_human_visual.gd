extends Node3D
class_name PlayerHumanVisual

## Lightweight original human silhouette built from reusable primitives.
## Designed as an interim rigged visual while authored character assets are prepared.

@export var skin_color := Color("#b98261")
@export var shirt_color := Color("#176f86")
@export var trousers_color := Color("#303b50")
@export var shoe_color := Color("#252b32")

var _left_arm: Node3D
var _right_arm: Node3D
var _left_leg: Node3D
var _right_leg: Node3D
var _phase := 0.0
var _body: CharacterBody3D

func _ready() -> void:
	_body = get_parent() as CharacterBody3D
	_build_model()

func _process(delta: float) -> void:
	if _body == null:
		return
	var horizontal_speed := Vector2(_body.velocity.x, _body.velocity.z).length()
	var moving := _body.is_on_floor() and horizontal_speed > 0.35
	if moving:
		_phase += delta * clampf(horizontal_speed * 2.2, 2.0, 12.0)
	var swing := sin(_phase) * (0.62 if moving else 0.035)
	_left_arm.rotation.x = swing
	_right_arm.rotation.x = -swing
	_left_leg.rotation.x = -swing * 0.82
	_right_leg.rotation.x = swing * 0.82

func _build_model() -> void:
	var skin := _material(skin_color, 0.78)
	var shirt := _material(shirt_color, 0.72)
	var trousers := _material(trousers_color, 0.82)
	var shoes := _material(shoe_color, 0.88)
	var hair := _material(Color("#24201e"), 0.9)
	var eye := _material(Color("#211b19"), 0.45)
	var cloth_detail := _material(Color("#0d5268"), 0.84)
	var stitch := _material(Color("#9bb7b9"), 0.92)
	var shoe_accent := _material(Color("#e2e8e8"), 0.72)

	_add_capsule(self, "Torso", 0.205, 0.62, Vector3(0, 1.16, 0), shirt)
	_add_capsule(self, "Neck", 0.075, 0.13, Vector3(0, 1.54, 0), skin)
	_add_sphere(self, "Head", 0.145, Vector3(0, 1.69, 0), skin)
	_add_sphere(self, "Hair", 0.148, Vector3(0, 1.765, -0.012), hair, Vector3(1, 0.48, 1))
	var eye_white := _material(Color("#eee9df"), 0.34)
	var iris := _material(Color("#68452f"), 0.38)
	_add_sphere(self, "EyeWhiteLeft", 0.023, Vector3(-0.052, 1.70, 0.128), eye_white, Vector3(1.0, 0.72, 0.55))
	_add_sphere(self, "EyeWhiteRight", 0.023, Vector3(0.052, 1.70, 0.128), eye_white, Vector3(1.0, 0.72, 0.55))
	_add_sphere(self, "EyeLeft", 0.011, Vector3(-0.052, 1.70, 0.148), iris, Vector3(1.0, 1.0, 0.55))
	_add_sphere(self, "EyeRight", 0.011, Vector3(0.052, 1.70, 0.148), iris, Vector3(1.0, 1.0, 0.55))
	_add_sphere(self, "PupilLeft", 0.005, Vector3(-0.052, 1.70, 0.154), eye, Vector3(1.0, 1.0, 0.55))
	_add_sphere(self, "PupilRight", 0.005, Vector3(0.052, 1.70, 0.154), eye, Vector3(1.0, 1.0, 0.55))
	_add_sphere(self, "EyeGlintLeft", 0.0035, Vector3(-0.055, 1.705, 0.158), eye_white)
	_add_sphere(self, "EyeGlintRight", 0.0035, Vector3(0.049, 1.705, 0.158), eye_white)
	_add_sphere(self, "EarLeft", 0.038, Vector3(-0.145, 1.68, 0.0), skin, Vector3(0.72, 1.0, 0.72))
	_add_sphere(self, "EarRight", 0.038, Vector3(0.145, 1.68, 0.0), skin, Vector3(0.72, 1.0, 0.72))
	_add_box(self, "BrowLeft", Vector3(0.052, 0.012, 0.018), Vector3(-0.052, 1.733, 0.132), hair)
	_add_box(self, "BrowRight", Vector3(0.052, 0.012, 0.018), Vector3(0.052, 1.733, 0.132), hair)
	_add_capsule(self, "Nose", 0.018, 0.055, Vector3(0, 1.665, 0.145), skin)
	_add_box(self, "Mouth", Vector3(0.045, 0.008, 0.012), Vector3(0, 1.625, 0.137), _material(Color("#75483d"), 0.8))
	_add_sphere(self, "HairSideLeft", 0.055, Vector3(-0.125, 1.70, -0.015), hair, Vector3(0.65, 1.0, 0.85))
	_add_sphere(self, "HairSideRight", 0.055, Vector3(0.125, 1.70, -0.015), hair, Vector3(0.65, 1.0, 0.85))
	# Layered casual hoodie details: keep the silhouette readable without expensive cloth simulation.
	_add_sphere(self, "HoodBack", 0.19, Vector3(0, 1.47, -0.145), cloth_detail, Vector3(1.0, 0.92, 0.58))
	_add_box(self, "HoodTopSeam", Vector3(0.20, 0.012, 0.018), Vector3(0, 1.60, -0.10), stitch)
	_add_box(self, "HoodiePocket", Vector3(0.25, 0.105, 0.025), Vector3(0, 1.02, 0.204), cloth_detail)
	_add_box(self, "HoodiePocketSeam", Vector3(0.22, 0.008, 0.012), Vector3(0, 1.075, 0.222), stitch)
	_add_box(self, "HoodieDrawstringLeft", Vector3(0.009, 0.13, 0.009), Vector3(-0.045, 1.405, 0.145), stitch)
	_add_box(self, "HoodieDrawstringRight", Vector3(0.009, 0.13, 0.009), Vector3(0.045, 1.405, 0.145), stitch)
	_add_box(self, "ShoulderSeamLeft", Vector3(0.12, 0.012, 0.014), Vector3(-0.205, 1.405, 0.04), stitch)
	_add_box(self, "ShoulderSeamRight", Vector3(0.12, 0.012, 0.014), Vector3(0.205, 1.405, 0.04), stitch)
	_add_box(self, "ShirtCollar", Vector3(0.19, 0.045, 0.12), Vector3(0, 1.475, 0.015), shirt)
	_add_box(self, "ShirtPocket", Vector3(0.085, 0.105, 0.018), Vector3(-0.115, 1.28, 0.194), shirt)
	_add_box(self, "ShirtSeam", Vector3(0.008, 0.39, 0.012), Vector3(0, 1.17, 0.207), _material(Color("#d2d7d4"), 0.85))
	for button_index in range(3):
		_add_sphere(self, "ShirtButton%d" % button_index, 0.009, Vector3(0, 1.34 - button_index * 0.09, 0.218), _material(Color("#d7d0bd"), 0.45))

	_left_arm = _limb_pivot("LeftArm", Vector3(-0.255, 1.39, 0))
	_right_arm = _limb_pivot("RightArm", Vector3(0.255, 1.39, 0))
	add_child(_left_arm)
	add_child(_right_arm)
	for pivot in [_left_arm, _right_arm]:
		_add_capsule(pivot, "UpperArm", 0.085, 0.43, Vector3(0, -0.22, 0), shirt)
		_add_capsule(pivot, "Forearm", 0.072, 0.39, Vector3(0, -0.62, 0), skin)
		_add_sphere(pivot, "Elbow", 0.067, Vector3(0, -0.43, 0), skin)
		_add_sphere(pivot, "Hand", 0.075, Vector3(0, -0.84, 0.015), skin)
		_add_box(pivot, "SleeveCuff", Vector3(0.145, 0.045, 0.145), Vector3(0, -0.43, 0), shirt)

	_left_leg = _limb_pivot("LeftLeg", Vector3(-0.115, 0.86, 0))
	_right_leg = _limb_pivot("RightLeg", Vector3(0.115, 0.86, 0))
	add_child(_left_leg)
	add_child(_right_leg)
	for pivot in [_left_leg, _right_leg]:
		_add_capsule(pivot, "Thigh", 0.115, 0.43, Vector3(0, -0.22, 0), trousers)
		_add_capsule(pivot, "Shin", 0.085, 0.42, Vector3(0, -0.64, 0), trousers)
		_add_box(pivot, "KneeSeam", Vector3(0.105, 0.012, 0.012), Vector3(0, -0.43, 0.078), _material(Color("#596171"), 0.9))
		_add_box(pivot, "TrouserHem", Vector3(0.16, 0.045, 0.16), Vector3(0, -0.79, 0), trousers)
		_add_box(pivot, "Shoe", Vector3(0.17, 0.105, 0.29), Vector3(0, -0.91, 0.055), shoes)
		_add_box(pivot, "ShoeSole", Vector3(0.176, 0.018, 0.295), Vector3(0, -0.966, 0.055), _material(Color("#17191d"), 0.95))
		for lace_index in range(3):
			_add_box(pivot, "ShoeLace%d" % lace_index, Vector3(0.09, 0.006, 0.009), Vector3(0, -0.87 + lace_index * 0.014, 0.19), _material(Color("#d8d5cc"), 0.8))
	_add_box(self, "Belt", Vector3(0.36, 0.045, 0.24), Vector3(0, 0.89, 0), _material(Color("#262321"), 0.8))
	_add_box(self, "BeltBuckle", Vector3(0.045, 0.05, 0.018), Vector3(0, 0.89, 0.13), _material(Color("#b5a16b"), 0.35))
	_add_box(self, "JeansPocketLeft", Vector3(0.09, 0.10, 0.012), Vector3(-0.115, 0.79, 0.126), trousers)
	_add_box(self, "JeansPocketRight", Vector3(0.09, 0.10, 0.012), Vector3(0.115, 0.79, 0.126), trousers)
	_add_box(self, "JeansStitchLeft", Vector3(0.095, 0.008, 0.009), Vector3(-0.115, 0.735, 0.136), stitch)
	_add_box(self, "JeansStitchRight", Vector3(0.095, 0.008, 0.009), Vector3(0.115, 0.735, 0.136), stitch)
	_add_box(self, "HairFront", Vector3(0.20, 0.055, 0.075), Vector3(0, 1.785, 0.085), hair)
	_add_sphere(self, "HairCurlLeft", 0.052, Vector3(-0.075, 1.79, 0.045), hair, Vector3(1.0, 0.72, 0.9))
	_add_sphere(self, "HairCurlRight", 0.052, Vector3(0.075, 1.79, 0.045), hair, Vector3(1.0, 0.72, 0.9))

func _limb_pivot(part_name: String, part_position: Vector3) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = part_name
	pivot.position = part_position
	return pivot

func _material(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material

func _add_capsule(parent: Node3D, part_name: String, radius: float, height: float,
		part_position: Vector3, material: Material) -> MeshInstance3D:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	var node := MeshInstance3D.new()
	node.name = part_name
	node.mesh = mesh
	node.material_override = material
	node.position = part_position
	parent.add_child(node)
	return node

func _add_sphere(parent: Node3D, part_name: String, radius: float,
		part_position: Vector3, material: Material, scale := Vector3.ONE) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	var node := MeshInstance3D.new()
	node.name = part_name
	node.mesh = mesh
	node.material_override = material
	node.position = part_position
	node.scale = scale
	parent.add_child(node)
	return node

func _add_box(parent: Node3D, part_name: String, size: Vector3,
		part_position: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.name = part_name
	node.mesh = mesh
	node.material_override = material
	node.position = part_position
	parent.add_child(node)
	return node
