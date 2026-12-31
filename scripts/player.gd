extends CharacterBody3D

const SPEED := 7.0
const JUMP_VELOCITY := 5.0
const GRAVITY := 18.0
const SWIM_SPEED := 4.5
const SWIM_VERTICAL_SPEED := 3.2
const SURFACE_OFFSET := 0.78
const CameraOrbitScript := preload("res://scripts/camera_orbit.gd")
const MobileControlsScript := preload("res://scripts/mobile_controls.gd")
const SmartphoneScript := preload("res://scripts/phone/smartphone_ui.gd")
const FOOT_OFFSET := 0.12

var _camera_orbit: Node3D
var _mobile_controls: CanvasLayer
var _water_volume: Area3D
var _water_sensor: Area3D

func _ready() -> void:
	_add_input_actions()
	_build_player_visuals()
	_build_camera()
	_build_water_sensor()
	_build_touch_hud()
	_build_smartphone()

func _physics_process(delta: float) -> void:
	if _water_volume != null and is_instance_valid(_water_volume):
		_process_swimming(delta)
	else:
		_water_volume = null
		_process_land_movement(delta)

func _process_land_movement(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = JUMP_VELOCITY
	var direction := _camera_relative_direction()
	if direction.length() > 0.05:
		velocity.x = direction.x * SPEED
		velocity.z = direction.z * SPEED
	else:
		velocity.x = move_toward(velocity.x, 0.0, SPEED * 5.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, SPEED * 5.0 * delta)
	move_and_slide()

func _process_swimming(delta: float) -> void:
	var direction := _camera_relative_direction()
	if direction.length() > 0.05:
		velocity.x = direction.x * SWIM_SPEED
		velocity.z = direction.z * SWIM_SPEED
	else:
		velocity.x = move_toward(velocity.x, 0.0, SWIM_SPEED * 2.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, SWIM_SPEED * 2.0 * delta)
	if Input.is_action_pressed("dive"):
		velocity.y = -SWIM_VERTICAL_SPEED
	elif Input.is_action_pressed("swim"):
		velocity.y = SWIM_VERTICAL_SPEED
	else:
		var surface_y := float(_water_volume.get("surface_height")) - SURFACE_OFFSET
		velocity.y = move_toward(velocity.y, clampf((surface_y - global_position.y) * 2.0, -1.5, 1.5), 5.0 * delta)
	move_and_slide()

func _camera_relative_direction() -> Vector3:
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var yaw := deg_to_rad(_camera_orbit.yaw_degrees if _camera_orbit else 0.0)
	var direction := Basis(Vector3.UP, yaw) * Vector3(input_dir.x, 0.0, input_dir.y)
	return direction.normalized() if direction.length() > 1.0 else direction

func _add_input_actions() -> void:
	for action in ["move_left", "move_right", "move_forward", "move_back", "jump", "swim", "dive", "phone_toggle"]:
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
	_bind_key("phone_toggle", KEY_P)
	_bind_key("swim", KEY_SPACE)
	_bind_key("dive", KEY_CTRL)

func _bind_key(action: String, keycode: int) -> void:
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

func _build_water_sensor() -> void:
	_water_sensor = Area3D.new()
	_water_sensor.name = "WaterDetectionSensor"
	_water_sensor.collision_layer = 1
	_water_sensor.collision_mask = 2
	_water_sensor.monitoring = true
	_water_sensor.monitorable = false
	var sensor_shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.52
	capsule.height = 1.9
	sensor_shape.shape = capsule
	sensor_shape.position.y = 0.9
	_water_sensor.add_child(sensor_shape)
	_water_sensor.area_entered.connect(_on_water_area_entered)
	_water_sensor.area_exited.connect(_on_water_area_exited)
	add_child(_water_sensor)

func _on_water_area_entered(area: Area3D) -> void:
	if area.is_in_group("swimmable_water"):
		_water_volume = area
		if _mobile_controls != null:
			_mobile_controls.set_swimming_visible(true)

func _on_water_area_exited(area: Area3D) -> void:
	if area != _water_volume:
		return
	_water_volume = null
	for overlapping in _water_sensor.get_overlapping_areas():
		if overlapping.is_in_group("swimmable_water"):
			_water_volume = overlapping
			break
	if _mobile_controls != null:
		_mobile_controls.set_swimming_visible(_water_volume != null)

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
	_mobile_controls = layer
	_mobile_controls.set_swimming_visible(_water_volume != null)

func _build_smartphone() -> void:
	var phone := CanvasLayer.new()
	phone.name = "Smartphone"
	phone.set_script(SmartphoneScript)
	add_child(phone)
