extends CharacterBody3D

const SPEED := 7.0
const JUMP_VELOCITY := 5.0
const GRAVITY := 18.0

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
	var direction := Vector3(input_dir.x, 0, input_dir.y)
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
	visual.position.y = 0.9
	add_child(visual)
	var collider := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.42
	shape.height = 1.8
	collider.shape = shape
	collider.position.y = 0.9
	add_child(collider)

func _build_camera() -> void:
	var pivot := Node3D.new()
	pivot.position = Vector3(0, 2.8, 0)
	add_child(pivot)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 3.2, 7.5)
	camera.rotation_degrees = Vector3(-20, 0, 0)
	camera.current = true
	pivot.add_child(camera)

func _build_touch_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "MobileControls"
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)
	_add_touch_button(root, "◀", Vector2(28, -112), Vector2(64, 64), "move_left")
	_add_touch_button(root, "▶", Vector2(164, -112), Vector2(64, 64), "move_right")
	_add_touch_button(root, "▲", Vector2(96, -180), Vector2(64, 64), "move_forward")
	_add_touch_button(root, "▼", Vector2(96, -44), Vector2(64, 64), "move_back")
	_add_touch_button(root, "JUMP", Vector2(-112, -92), Vector2(88, 72), "jump")

func _add_touch_button(parent: Control, caption: String, offset: Vector2, button_size: Vector2, action: String) -> void:
	var button := Button.new()
	button.text = caption
	button.size = button_size
	button.add_theme_font_size_override("font_size", 20)
	button.modulate = Color(1, 1, 1, 0.82)
	if offset.x < 0:
		button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	else:
		button.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	button.position = offset
	button.button_down.connect(func(): Input.action_press(action))
	button.button_up.connect(func(): Input.action_release(action))
	parent.add_child(button)
