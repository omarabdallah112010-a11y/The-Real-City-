extends CharacterBody3D
class_name CityNPC

## Lightweight local behaviour brain for one pedestrian.
## Movement is deliberately independent of the main scene and world streamer.

enum BrainState { PAUSED, WALKING }

@export var walk_speed: float = 1.55
@export var roam_radius: float = 14.0
@export var gravity: float = 18.0
@export var min_pause_seconds: float = 1.2
@export var max_pause_seconds: float = 4.0
@export var obstacle_replan_seconds: float = 0.55

var npc_role: StringName = &"resident"
var _state: BrainState = BrainState.PAUSED
var _rng := RandomNumberGenerator.new()
var _home_position := Vector3.ZERO
var _destination := Vector3.ZERO
var _state_timer: float = 0.0
var _blocked_timer: float = 0.0


func _ready() -> void:
	_rng.randomize()
	_home_position = global_position
	_begin_pause()


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0

	match _state:
		BrainState.PAUSED:
			velocity.x = move_toward(velocity.x, 0.0, walk_speed * 5.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, walk_speed * 5.0 * delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_choose_destination()
		BrainState.WALKING:
			_walk_toward_destination()

	move_and_slide()

	if _state == BrainState.WALKING and _has_horizontal_obstacle():
		_blocked_timer += delta
		if _blocked_timer >= obstacle_replan_seconds:
			_choose_destination()
	else:
		_blocked_timer = 0.0


func configure(role: StringName, seed_value: int) -> void:
	npc_role = role
	_rng.seed = maxi(seed_value, 1)
	match npc_role:
		&"worker":
			walk_speed = 1.35
		&"visitor":
			walk_speed = 1.7
		_:
			walk_speed = 1.55
	_apply_role_appearance()


func set_home_position(position: Vector3) -> void:
	_home_position = position


func react_to_player(player_position: Vector3) -> void:
	if _state != BrainState.PAUSED:
		return
	var direction := player_position - global_position
	direction.y = 0.0
	if direction.length_squared() <= 64.0 and direction.length_squared() > 0.01:
		look_at(global_position + direction, Vector3.UP)


func _walk_toward_destination() -> void:
	var offset := _destination - global_position
	offset.y = 0.0
	if offset.length_squared() <= 0.36:
		_begin_pause()
		return

	var direction := offset.normalized()
	velocity.x = direction.x * walk_speed
	velocity.z = direction.z * walk_speed
	if direction.length_squared() > 0.01:
		look_at(global_position + direction, Vector3.UP)


func _choose_destination() -> void:
	var angle := _rng.randf_range(-PI, PI)
	var distance := _rng.randf_range(3.0, maxf(roam_radius, 3.0))
	var offset := Vector3(cos(angle) * distance, 0.0, sin(angle) * distance)
	_destination = _home_position + offset
	_state = BrainState.WALKING
	_blocked_timer = 0.0


func _begin_pause() -> void:
	_state = BrainState.PAUSED
	_state_timer = _rng.randf_range(min_pause_seconds, maxf(max_pause_seconds, min_pause_seconds))
	velocity.x = 0.0
	velocity.z = 0.0


func _has_horizontal_obstacle() -> bool:
	for index in range(get_slide_collision_count()):
		var collision := get_slide_collision(index)
		if absf(collision.get_normal().y) < 0.65:
			return true
	return false


func _apply_role_appearance() -> void:
	var body_visual := get_node_or_null("BodyVisual") as MeshInstance3D
	if body_visual == null:
		return
	var material := StandardMaterial3D.new()
	material.roughness = 0.82
	match npc_role:
		&"worker":
			material.albedo_color = Color("#b87935")
		&"visitor":
			material.albedo_color = Color("#536fa8")
		_:
			material.albedo_color = Color("#168f9b")
	body_visual.material_override = material
