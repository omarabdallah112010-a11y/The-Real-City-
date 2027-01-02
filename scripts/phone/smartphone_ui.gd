extends CanvasLayer
## In-world smartphone UI. Uses existing world clock and player position.
## Economy, routing, NPC messaging and save services are intentionally detected
## rather than fabricated; unavailable services are labelled as not connected.

const PANEL_SIZE := Vector2(430.0, 610.0)
const PANEL_MARGIN := 16.0
const ACCENT := Color("#21c4d2")
const DARK := Color("#102338")
const MUTED := Color("#7890a5")

var _player: Node3D
var _clock: Node
var _panel: PanelContainer
var _content: VBoxContainer
var _title: Label
var _clock_label: Label
var _home_button: Button
var _current_page := "home"

func _ready() -> void:
	_player = get_parent() as Node3D
	_clock = get_node_or_null("../../WorldClock")
	_build_ui()
	if _clock != null and _clock.has_signal("time_changed"):
		_clock.time_changed.connect(_on_time_changed)
	_update_clock()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("phone_toggle"):
		_toggle_phone()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel") and _panel.visible:
		_panel.visible = false
		get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if _panel.visible and _current_page == "map":
		_refresh_map_position()

func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var open_button := Button.new()
	open_button.name = "PhoneButton"
	open_button.text = "هاتف"
	open_button.tooltip_text = "فتح الهاتف (P)"
	open_button.custom_minimum_size = Vector2(88, 58)
	open_button.add_theme_font_size_override("font_size", 19)
	open_button.add_theme_color_override("font_color", Color.WHITE)
	open_button.add_theme_color_override("font_hover_color", Color.WHITE)
	open_button.add_theme_stylebox_override("normal", _style(ACCENT, 16))
	open_button.add_theme_stylebox_override("hover", _style(Color("#159eae"), 16))
	open_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 22)
	open_button.pressed.connect(_toggle_phone)
	root.add_child(open_button)

	_panel = PanelContainer.new()
	_panel.name = "SmartphonePanel"
	_panel.visible = false
	var viewport_size := get_viewport().get_visible_rect().size
	var panel_size := Vector2(
		minf(PANEL_SIZE.x, maxf(280.0, viewport_size.x - PANEL_MARGIN * 2.0)),
		minf(PANEL_SIZE.y, maxf(360.0, viewport_size.y - PANEL_MARGIN * 2.0))
	)
	_panel.custom_minimum_size = panel_size
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.size = panel_size
	_panel.position = -panel_size * 0.5
	_panel.add_theme_stylebox_override("panel", _style(DARK, 28, Color("#31516b"), 2))
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_panel)

	var shell := VBoxContainer.new()
	shell.add_theme_constant_override("separation", 12)
	shell.add_theme_constant_override("margin_left", 16)
	shell.add_theme_constant_override("margin_right", 16)
	_panel.add_child(shell)

	var header := HBoxContainer.new()
	shell.add_child(header)
	var brand := Label.new()
	brand.text = "◈  REAL PHONE"
	brand.add_theme_color_override("font_color", Color("#e8f7ff"))
	brand.add_theme_font_size_override("font_size", 17)
	header.add_child(brand)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	_clock_label = Label.new()
	_clock_label.add_theme_color_override("font_color", ACCENT)
	_clock_label.add_theme_font_size_override("font_size", 17)
	header.add_child(_clock_label)
	var close := Button.new()
	close.text = "×"
	close.custom_minimum_size = Vector2(38, 38)
	close.pressed.connect(func() -> void: _panel.visible = false)
	header.add_child(close)

	var separator := HSeparator.new()
	shell.add_child(separator)
	_title = Label.new()
	_title.text = "الشاشة الرئيسية"
	_title.add_theme_font_size_override("font_size", 22)
	_title.add_theme_color_override("font_color", Color.WHITE)
	shell.add_child(_title)

	_content = VBoxContainer.new()
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 10)
	shell.add_child(_content)

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	shell.add_child(footer)
	_home_button = Button.new()
	_home_button.text = "⌂  الرئيسية"
	_home_button.custom_minimum_size = Vector2(150, 42)
	_home_button.pressed.connect(_show_home)
	footer.add_child(_home_button)
	var hint := Label.new()
	hint.text = "P للفتح والإغلاق"
	hint.add_theme_color_override("font_color", MUTED)
	footer.add_child(hint)
	_show_home()

func _toggle_phone() -> void:
	_panel.visible = not _panel.visible
	if _panel.visible:
		_show_home()

func _show_home() -> void:
	_current_page = "home"
	_title.text = "الشاشة الرئيسية"
	_clear_content()
	var greeting := Label.new()
	greeting.text = "أهلاً بك في يومك داخل الإسكندرية"
	greeting.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	greeting.add_theme_color_override("font_color", Color("#c7e6f4"))
	_content.add_child(greeting)
	var grid := GridContainer.new()
	grid.columns = 1 if _panel.size.x < 390.0 else 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_content.add_child(grid)
	_add_app(grid, "الرسائل", "✉", _show_messages)
	_add_app(grid, "جهات الاتصال", "◎", _show_contacts)
	_add_app(grid, "الخريطة", "⌖", _show_map)
	_add_app(grid, "المحفظة", "▣", _show_wallet)
	_add_app(grid, "التقويم", "▦", _show_calendar)
	_add_app(grid, "الإعدادات", "⚙", _show_settings)
	_add_app(grid, "المهارات", "↗", _show_skills)
	var status := Label.new()
	status.text = "الهاتف يعمل داخل عالم اللعبة"
	status.add_theme_color_override("font_color", MUTED)
	_content.add_child(status)

func _show_messages() -> void:
	_current_page = "messages"
	_title.text = "الرسائل"
	_clear_content()
	_add_info("صندوق الرسائل")
	_add_info("لا توجد خدمة رسائل NPC متصلة حاليًا.")
	_add_info("ستظهر هنا المحادثات والإشعارات عند ربط نظام السكان.")

func _show_contacts() -> void:
	_current_page = "contacts"
	_title.text = "جهات الاتصال"
	_clear_content()
	for entry in ["جهات اتصال المدينة", "خدمات الطوارئ", "مركز المواصلات", "جهات العمل"]:
		_add_info(entry + "  ·  غير متصل بعد")
	_add_info("ستُضاف جهات NPC الفعلية تلقائيًا عند ربط نظام السكان.")

func _show_map() -> void:
	_current_page = "map"
	_title.text = "موقعي"
	_clear_content()
	_add_info("موقع اللاعب الحالي داخل العالم")
	_refresh_map_position()
	_add_info("خريطة الطرق والبحث عن الوجهات ستتصل بنظام خرائط المدينة عند اكتماله.")

func _refresh_map_position() -> void:
	if _content == null:
		return
	var label := _content.get_node_or_null("WorldPosition") as Label
	if label == null:
		label = Label.new()
		label.name = "WorldPosition"
		label.add_theme_color_override("font_color", ACCENT)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_content.add_child(label)
	if _player != null:
		var p := _player.global_position
		label.text = "X: %.1f m\nY: %.1f m\nZ: %.1f m" % [p.x, p.y, p.z]
	else:
		label.text = "الموقع غير متاح"

func _show_wallet() -> void:
	_current_page = "wallet"
	_title.text = "المحفظة"
	_clear_content()
	_add_info("رصيد المحفظة")
	if _player != null and _player.has_method("get_wallet_balance"):
		_add_info("%s جنيه مصري" % _format_money(int(_player.call("get_wallet_balance"))))
		_add_info("سجل آخر المعاملات")
		if _player.has_method("get_recent_wallet_transactions"):
			var transactions: Array = _player.call("get_recent_wallet_transactions")
			if transactions.is_empty():
				_add_info("لا توجد معاملات مسجلة حتى الآن.")
			else:
				for transaction in transactions.slice(maxi(0, transactions.size() - 5)):
					var label := "إضافة" if String(transaction.get("kind", "")) == "credit" else "خصم"
					_add_info("%s: %s جنيه — %s" % [
						label,
						_format_money(int(transaction.get("amount", 0))),
						String(transaction.get("reason", "معاملة"))
					])
	else:
		_add_info("بيانات المحفظة غير متاحة.")
	_add_info("مصادر الدخل والمتاجر لم تُربط بعد؛ لا توجد معاملات شراء فعلية حاليًا.")


func _format_money(amount: int) -> String:
	var raw := str(maxi(0, amount))
	var formatted := ""
	while raw.length() > 3:
		formatted = "," + raw.substr(raw.length() - 3) + formatted
		raw = raw.substr(0, raw.length() - 3)
	return raw + formatted

func _show_calendar() -> void:
	_current_page = "calendar"
	_title.text = "التقويم"
	_clear_content()
	_add_info("الوقت داخل اللعبة: " + _get_time_text())
	_add_info("مواعيد الوظائف والمهام ستظهر هنا بعد ربط أنظمتها.")
	_add_info("التذكيرات والإشعارات مرتبطة بتقدم الوقت داخل العالم.")

func _show_skills() -> void:
	_current_page = "skills"
	_title.text = "مهارات الشخصية"
	_clear_content()
	_add_info("تتطور المهارة مع الحركة الفعلية، وليس بمجرد الوقوف.")
	if _player != null and _player.has_method("get_activity_progress"):
		var swim: Dictionary = _player.call("get_activity_progress", "swimming")
		var run: Dictionary = _player.call("get_activity_progress", "running")
		_add_skill_info("السباحة", swim)
		_add_skill_info("الجري", run)
	else:
		_add_info("بيانات المهارات غير متاحة.")


func _add_skill_info(caption: String, data: Dictionary) -> void:
	var level := int(data.get("level", 1))
	var skill := float(data.get("skill", 0.0))
	var minutes := float(data.get("total_minutes", 0.0))
	var sessions := int(data.get("session_count", 0))
	_add_info("%s — المستوى %d / 10" % [caption, level])
	_add_info("التقدم: %.1f%%   |   وقت التدريب: %.0f دقيقة   |   جلسات: %d" % [skill, minutes, sessions])


func _show_settings() -> void:
	_current_page = "settings"
	_title.text = "الإعدادات"
	_clear_content()
	_add_info("إعدادات الهاتف")
	_add_info("واجهة الهاتف عربية ومهيأة للشاشة اللمسية.")
	_add_info("اختصارات: P لفتح الهاتف، Esc للإغلاق.")
	_add_info("تخصيص النغمات والخلفية وإعدادات الشبكة: لاحقًا.")

func _add_app(parent: GridContainer, caption: String, symbol: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = symbol + "\n" + caption
	button.custom_minimum_size = Vector2(140 if parent.columns == 1 else 175, 72)
	button.add_theme_font_size_override("font_size", 18)
	button.add_theme_color_override("font_color", Color("#eaf8ff"))
	button.add_theme_stylebox_override("normal", _style(Color("#1b3a54"), 18, Color("#35617c"), 1))
	button.add_theme_stylebox_override("hover", _style(Color("#24516c"), 18, ACCENT, 1))
	button.pressed.connect(callback)
	parent.add_child(button)

func _add_info(value: String) -> void:
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", Color("#d5e8f2"))
	label.add_theme_font_size_override("font_size", 17)
	label.custom_minimum_size.y = 34
	_content.add_child(label)

func _clear_content() -> void:
	for child in _content.get_children():
		child.queue_free()

func _on_time_changed(_hour: int, _minute: int, _day_index: int) -> void:
	_update_clock()
	if _current_page == "calendar":
		_show_calendar()

func _update_clock() -> void:
	if _clock_label != null:
		_clock_label.text = _get_time_text()

func _get_time_text() -> String:
	if _clock != null and _clock.has_method("get_time_string"):
		return str(_clock.call("get_time_string"))
	return "--:--"

func _style(color: Color, radius: int, border_color: Color = Color.TRANSPARENT, border_width: int = 0) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.corner_radius_top_left = radius
	box.corner_radius_top_right = radius
	box.corner_radius_bottom_left = radius
	box.corner_radius_bottom_right = radius
	box.border_color = border_color
	box.set_border_width_all(border_width)
	box.content_margin_left = 12
	box.content_margin_right = 12
	box.content_margin_top = 8
	box.content_margin_bottom = 8
	return box
