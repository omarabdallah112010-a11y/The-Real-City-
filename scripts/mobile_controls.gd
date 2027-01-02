extends CanvasLayer
## Swim and dive controls stay hidden until the player overlaps a water volume.

const BUTTON_SIZE := Vector2(64, 64)
const JUMP_SIZE := Vector2(96, 72)
const SCREEN_MARGIN := 24
var _swim_controls: VBoxContainer
var _sprint_button: Button

func _ready() -> void:
	var root := Control.new()
	root.name = "TouchRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_build_move_pad(root)
	_build_jump_button(root)
	_build_sprint_button(root)
	_build_swim_controls(root)

func set_swimming_visible(visible: bool) -> void:
	if _swim_controls != null:
		_swim_controls.visible = visible

func _build_move_pad(parent: Control) -> void:
	var pad := GridContainer.new()
	pad.name = "MovePad"
	pad.columns = 3
	pad.add_theme_constant_override("h_separation", 10)
	pad.add_theme_constant_override("v_separation", 10)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, SCREEN_MARGIN)
	pad.grow_vertical = Control.GROW_DIRECTION_BEGIN
	parent.add_child(pad)
	pad.add_child(_spacer())
	pad.add_child(_touch_button("▲", "move_forward"))
	pad.add_child(_spacer())
	pad.add_child(_touch_button("◀", "move_left"))
	pad.add_child(_touch_button("▼", "move_back"))
	pad.add_child(_touch_button("▶", "move_right"))

func _build_jump_button(parent: Control) -> void:
	var jump := _touch_button("JUMP", "jump")
	jump.custom_minimum_size = JUMP_SIZE
	jump.name = "JumpButton"
	jump.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, SCREEN_MARGIN)
	jump.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	jump.grow_vertical = Control.GROW_DIRECTION_BEGIN
	parent.add_child(jump)

func _build_sprint_button(parent: Control) -> void:
	_sprint_button = _touch_button("جري سريع", "sprint")
	_sprint_button.custom_minimum_size = Vector2(112, 64)
	_sprint_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 24)
	_sprint_button.position.y -= 86.0
	_sprint_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_sprint_button.grow_vertical = Control.GROW_DIRECTION_BEGIN
	parent.add_child(_sprint_button)

func _build_swim_controls(parent: Control) -> void:
	_swim_controls = VBoxContainer.new()
	_swim_controls.name = "SwimControls"
	_swim_controls.add_theme_constant_override("separation", 8)
	_swim_controls.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 24)
	_swim_controls.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_swim_controls.visible = false
	parent.add_child(_swim_controls)
	var swim := _touch_button("سباحة ▲", "swim")
	swim.custom_minimum_size = Vector2(112, 64)
	_swim_controls.add_child(swim)
	var dive := _touch_button("غوص ▼", "dive")
	dive.custom_minimum_size = Vector2(112, 64)
	_swim_controls.add_child(dive)

func _touch_button(caption: String, action: String) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = BUTTON_SIZE
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 20)
	button.modulate = Color(1, 1, 1, 0.88)
	button.button_down.connect(func() -> void: Input.action_press(action))
	button.button_up.connect(func() -> void: Input.action_release(action))
	button.mouse_exited.connect(func() -> void:
		if Input.is_action_pressed(action):
			Input.action_release(action)
	)
	return button

func _spacer() -> Control:
	var spacer := Control.new()
	spacer.custom_minimum_size = BUTTON_SIZE
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return spacer
