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
const HumanVisualScript := preload("res://scripts/characters/player_human_visual.gd")
const ActivityProgressionScript := preload("res://scripts/skills/activity_progression.gd")
const WalletScript := preload("res://scripts/economy/player_wallet.gd")
const InventoryScript := preload("res://scripts/economy/player_inventory.gd")
const FOOT_OFFSET := 0.26

var _camera_orbit: Node3D
var _mobile_controls: CanvasLayer
var _water_volume: Area3D
var _water_sensor: Area3D
var _activity_progression = ActivityProgressionScript.new()
var _wallet = WalletScript.new()
var _inventory = InventoryScript.new()
var _activity_seconds := 0.0
var _activity_distance := 0.0
var _activity_kind := ""
const ACTIVITY_AWARD_SECONDS := 60.0
const RUN_MIN_DISTANCE := 35.0
const SWIM_MIN_DISTANCE := 18.0

func _ready() -> void:
	_add_input_actions()
	_build_player_visuals()
	_build_camera()
	_build_water_sensor()
	_build_touch_hud()
	_build_smartphone()

func _physics_process(delta: float) -> void:
	var was_swimming := _water_volume != null and is_instance_valid(_water_volume)
	var previous_position := global_position
	if was_swimming:
		_process_swimming(delta)
	else:
		_water_volume = null
		_process_land_movement(delta)
	_record_activity_progress(delta, previous_position, was_swimming)

func _process_land_movement(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif Input.is_action_just_pressed("jump"):
		velocity.y = JUMP_VELOCITY
	var direction := _camera_relative_direction()
	var sprinting := Input.is_action_pressed("sprint")
	var run_multiplier := _activity_progression.get_speed_multiplier("running") if sprinting else 1.0
	var land_speed := SPEED * (1.55 * run_multiplier if sprinting else 1.0)
	if direction.length() > 0.05:
		velocity.x = direction.x * land_speed
		velocity.z = direction.z * land_speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, SPEED * 5.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, SPEED * 5.0 * delta)
	move_and_slide()

func _process_swimming(delta: float) -> void:
	var direction := _camera_relative_direction()
	var swim_speed := SWIM_SPEED * _activity_progression.get_speed_multiplier("swimming")
	if direction.length() > 0.05:
		velocity.x = direction.x * swim_speed
		velocity.z = direction.z * swim_speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, swim_speed * 2.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, swim_speed * 2.0 * delta)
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
	for action in ["move_left", "move_right", "move_forward", "move_back", "jump", "swim", "dive", "phone_toggle", "sprint"]:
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
	_bind_key("sprint", KEY_SHIFT)
	_bind_key("phone_toggle", KEY_P)
	_bind_key("swim", KEY_SPACE)
	_bind_key("dive", KEY_CTRL)

func _bind_key(action: String, keycode: int) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	InputMap.action_add_event(action, event)

func _build_player_visuals() -> void:
	var visual := Node3D.new()
	visual.name = "PlayerVisual"
	visual.set_script(HumanVisualScript)
	visual.position.y = FOOT_OFFSET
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

 
## Awards progress only while the player is actually travelling in the matching mode.
## One-minute chunks require a minimum horizontal distance, preventing idle XP.
func _record_activity_progress(delta: float, previous_position: Vector3, was_swimming: bool) -> void:
	var horizontal_distance := Vector2(global_position.x - previous_position.x, global_position.z - previous_position.z).length()
	var moving := horizontal_distance > 0.015
	var activity := "swimming" if was_swimming else "running"
	var qualifies := was_swimming or Input.is_action_pressed("sprint")
	if not moving or not qualifies:
		if _activity_kind != activity:
			_reset_activity_chunk(activity)
		return
	if _activity_kind != activity:
		_reset_activity_chunk(activity)
	_activity_seconds += delta
	_activity_distance += horizontal_distance
	if _activity_seconds >= ACTIVITY_AWARD_SECONDS:
		var required_distance := SWIM_MIN_DISTANCE if activity == "swimming" else RUN_MIN_DISTANCE
		if _activity_distance >= required_distance:
			_activity_progression.record_session(activity, 1.0, 0.65, 0.0)
		_activity_seconds = 0.0
		_activity_distance = 0.0


func _reset_activity_chunk(activity: String) -> void:
	_activity_kind = activity
	_activity_seconds = 0.0
	_activity_distance = 0.0


func get_activity_progress(activity: String) -> Dictionary:
	return {
		"skill": _activity_progression.get_skill(activity),
		"level": _activity_progression.get_level(activity),
		"total_minutes": _activity_progression.get_total_minutes(activity),
		"session_count": _activity_progression.get_session_count(activity),
		"speed_multiplier": _activity_progression.get_speed_multiplier(activity)
	}


func get_activity_progression_save_data() -> Dictionary:
	return _activity_progression.to_save_data()


func load_activity_progression_save_data(data: Dictionary) -> bool:
	return _activity_progression.load_save_data(data)



func get_wallet_balance() -> int:
	return _wallet.get_balance()


func get_recent_wallet_transactions() -> Array[Dictionary]:
	return _wallet.get_recent_transactions()


func add_wallet_funds(amount: int, reason: String = "") -> Dictionary:
	return _wallet.add_funds(amount, reason)


func spend_wallet_funds(amount: int, reason: String = "") -> Dictionary:
	return _wallet.spend_funds(amount, reason)


func get_wallet_save_data() -> Dictionary:
	return _wallet.to_save_data()


func load_wallet_save_data(data: Dictionary) -> bool:
	return _wallet.load_save_data(data)



func get_inventory_quantity(item_id: String) -> int:
	return _inventory.get_quantity(item_id)


func get_inventory_items() -> Dictionary:
	return _inventory.get_items()


func add_inventory_item(item_id: String, quantity: int = 1) -> Dictionary:
	return _inventory.add_item(item_id, quantity)


func remove_inventory_item(item_id: String, quantity: int = 1) -> Dictionary:
	return _inventory.remove_item(item_id, quantity)


func get_inventory_save_data() -> Dictionary:
	return _inventory.to_save_data()


func load_inventory_save_data(data: Dictionary) -> bool:
	return _inventory.load_save_data(data)
