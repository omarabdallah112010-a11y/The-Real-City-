extends CanvasLayer
## On-screen touch controls, laid out with anchors and containers so the same
## buttons keep their spacing on phones, tablets and wide screens.
##
## The movement pad sits bottom-left as a three-by-three grid with the centre
## column used for forward/back, and the jump button sits bottom-right.

const BUTTON_SIZE := Vector2(64, 64)
const JUMP_SIZE := Vector2(96, 72)
const SCREEN_MARGIN := 24

func _ready() -> void:
	var root := Control.new()
	root.name = "TouchRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_build_move_pad(root)
	_build_jump_button(root)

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

func _touch_button(caption: String, action: String) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = BUTTON_SIZE
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 20)
	button.modulate = Color(1, 1, 1, 0.82)
	button.button_down.connect(func() -> void: Input.action_press(action))
	button.button_up.connect(func() -> void: Input.action_release(action))
	# A finger that slides off the button must not leave the action held down.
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
