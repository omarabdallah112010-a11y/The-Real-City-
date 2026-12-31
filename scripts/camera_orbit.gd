extends Node3D
## Touch/mouse orbit camera that sits on the player.
##
## Horizontal drag rotates the rig around the player (yaw), vertical drag
## changes the pitch inside a sane range. Movement reads `yaw_degrees` so that
## "forward" always means "where the camera is looking".

const DRAG_SENSITIVITY := 0.18
const MIN_PITCH_DEGREES := -70.0
const MAX_PITCH_DEGREES := -5.0
const START_PITCH_DEGREES := -18.0

@export var distance := 7.5
@export var pivot_height := 2.8
## The camera never goes closer than this to the pivot, so it stays in front
## of a wall even in a tight corner instead of clipping through it.
const MIN_DISTANCE := 0.15

var yaw_degrees := 0.0
var pitch_degrees := START_PITCH_DEGREES

var _camera: Camera3D
var _dragging := false
var _current_distance := distance

func _ready() -> void:
	position = Vector3(0.0, pivot_height, 0.0)
	rotation_degrees = Vector3(pitch_degrees, yaw_degrees, 0.0)

	_camera = Camera3D.new()
	_camera.name = "OrbitCamera"
	_camera.position = Vector3(0.0, 0.0, distance)
	_camera.current = true
	add_child(_camera)

func _physics_process(_delta: float) -> void:
	_pull_camera_in_front_of_walls()

## Keeps the camera out of buildings: cast a ray from the pivot backwards and
## shorten the arm to whatever the ray hits first.
func _pull_camera_in_front_of_walls() -> void:
	if _camera == null or not is_inside_tree():
		return
	var from := global_position
	var back := global_transform.basis.z.normalized()
	var to := from + back * distance
	var exclude: Array[RID] = []
	if get_parent() is CollisionObject3D:
		exclude.append((get_parent() as CollisionObject3D).get_rid())
	var query := PhysicsRayQueryParameters3D.create(from, to, 1, exclude)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var wanted := distance
	if not hit.is_empty():
		wanted = clampf(from.distance_to(hit["position"]) - 0.25, MIN_DISTANCE, distance)
	_current_distance = wanted
	_camera.position = Vector3(0.0, 0.0, _current_distance)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenDrag:
		_apply_drag(event.relative)
		return
	if event is InputEventScreenTouch:
		_dragging = event.pressed
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		return
	if event is InputEventMouseMotion and _dragging:
		_apply_drag(event.relative)

func _apply_drag(relative: Vector2) -> void:
	if relative == Vector2.ZERO:
		return
	yaw_degrees = wrapf(yaw_degrees - relative.x * DRAG_SENSITIVITY, -180.0, 180.0)
	pitch_degrees = clampf(
		pitch_degrees - relative.y * DRAG_SENSITIVITY,
		MIN_PITCH_DEGREES,
		MAX_PITCH_DEGREES
	)
	rotation_degrees = Vector3(pitch_degrees, yaw_degrees, 0.0)
