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

var yaw_degrees := 0.0
var pitch_degrees := START_PITCH_DEGREES

var _camera: Camera3D
var _dragging := false

func _ready() -> void:
	position = Vector3(0.0, pivot_height, 0.0)
	rotation_degrees = Vector3(pitch_degrees, yaw_degrees, 0.0)

	_camera = Camera3D.new()
	_camera.name = "OrbitCamera"
	_camera.position = Vector3(0.0, 0.0, distance)
	_camera.current = true
	add_child(_camera)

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
