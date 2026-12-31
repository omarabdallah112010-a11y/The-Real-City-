extends CharacterBody3D

const SPEED := 7.0
const JUMP_VELOCITY := 5.0
const GRAVITY := 18.0

const CameraOrbitScript := preload("res://scripts/camera_orbit.gd")
const MobileControlsScript := preload("res://scripts/mobile_controls.gd")

## The visual capsule sat 12 cm into the road because the body's origin is at the
## capsule's centre, not its base. The collider is deliberately left alone: it is
## what makes the character stand, and moving it would push the whole body down.
const FOOT_OFFSET := 0.12

var _camera_orbit: Node3D

func _ready() -> void:
	_add_input_actions()
	_build_player_visuals()
	_build_camera()
	_build_touch_hud()

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = JUMP_VELOCITY
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	# Movement is relative to where the camera looks, not to the world axes.
	var yaw := deg_to_rad(_camera_orbit.yaw_degrees if _camera_orbit else 0.0)
	var direction := Basis(Vector3.UP, yaw) * Vector3(input_dir.x, 0, input_dir.y)
	if direction.length() > 1.0:
		direction = direction.normalized()
	if direction.length() > 0.05:
		velocity.x = direction.x * SPEED
		velocity.z = direction.z * SPEED
	else:
		velocity.x = move_toward(velocity.x, 0.0, SPEED * 5.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, SPEED * 5.0 * delta)
	move_and_slide()

func _add_input_actions() -> void:
	for action in ["move_left", "move_right", "move_forward", "move_back", "jump"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	_bind_key("move_left", KEY_A)
	_bind_key("move_left", KEY_LEFT)
	_bind_key("move_right", KEY_D)
	_bind_key("move_right", KEY_RIGHT)
	_bind_key("move_forward", KEY_W)
	_bind_key("move_forward", KEY_UP)
	_bind_key("move_back", KEY_S)
	_bind_key("move_back", KEY_DOWN)
	_bind_key("jump", KEY_SPACE)

func _bind_key(action: String, keycode: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	InputMap.action_add_event(action, event)

func _build_player_visuals() -> void:
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.42
	capsule.height = 1.8
	var visual := MeshInstance3D.new()
	visual.name = "PlayerVisual"
	visual.mesh = capsule
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#16b8c8")
	material.roughness = 0.55
	visual.material_override = material
	visual.position.y = 0.9 + FOOT_OFFSET
	add_child(visual)
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.42
	shape.height = 1.8
	collider.shape = shape
	collider.position.y = 0.9
	add_child(collider)

func _build_camera() -> void:
	var orbit := Node3D.new()
	orbit.name = "CameraOrbit"
	orbit.set_script(CameraOrbitScript)
	add_child(orbit)
	_camera_orbit = orbit

func _build_touch_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "MobileControls"
	layer.set_script(MobileControlsScript)
	add_child(layer)
