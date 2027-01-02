class_name PoliceSystem
extends Node

signal wanted_level_changed(level: int)
signal dispatch_requested(level: int, response_units: int)
signal wanted_level_cleared

const MAX_WANTED_LEVEL := 5
const QUIET_SECONDS_PER_LEVEL := 18.0
const MAX_RESPONSE_UNITS := 5

var wanted_level := 0
var quiet_seconds := 0.0
var total_reported_incidents := 0
var dispatch_count := 0
var _hud_layer: CanvasLayer
var _wanted_label: Label
var _status_label: Label


func _ready() -> void:
	_build_hud()
	_refresh_hud()


func _process(delta: float) -> void:
	advance_time(delta)


## severity is an abstract game-design rating, not a real-world offence mapping.
func report_incident(severity: int = 1, witnesses: int = 1) -> void:
	if severity <= 0:
		return
	total_reported_incidents += 1
	var strength := clampi(severity, 1, MAX_WANTED_LEVEL)
	if witnesses >= 3:
		strength = mini(strength + 1, MAX_WANTED_LEVEL)
	var previous := wanted_level
	wanted_level = clampi(wanted_level + strength, 0, MAX_WANTED_LEVEL)
	quiet_seconds = 0.0
	if wanted_level != previous:
		wanted_level_changed.emit(wanted_level)
		_request_dispatch()
	_refresh_hud()


func set_wanted_level(level: int) -> void:
	var next_level := clampi(level, 0, MAX_WANTED_LEVEL)
	if next_level == wanted_level:
		return
	wanted_level = next_level
	quiet_seconds = 0.0
	wanted_level_changed.emit(wanted_level)
	if wanted_level > 0:
		_request_dispatch()
	else:
		wanted_level_cleared.emit()
	_refresh_hud()


func advance_time(delta: float) -> void:
	if delta <= 0.0 or wanted_level <= 0:
		return
	quiet_seconds += delta
	while wanted_level > 0 and quiet_seconds >= QUIET_SECONDS_PER_LEVEL:
		quiet_seconds -= QUIET_SECONDS_PER_LEVEL
		wanted_level -= 1
		wanted_level_changed.emit(wanted_level)
		if wanted_level == 0:
			quiet_seconds = 0.0
			wanted_level_cleared.emit()
	_refresh_hud()


func get_response_unit_count() -> int:
	return mini(wanted_level, MAX_RESPONSE_UNITS) if wanted_level > 0 else 0


func get_status_text() -> String:
	match wanted_level:
		0: return "لا يوجد بلاغ نشط"
		1: return "بلاغ قيد المراجعة"
		2: return "استجابة شرطية"
		3: return "مطاردة نشطة"
		4: return "استجابة مكثفة"
		_: return "حالة طوارئ داخل اللعبة"


func _request_dispatch() -> void:
	if wanted_level <= 0:
		return
	dispatch_count += 1
	dispatch_requested.emit(wanted_level, get_response_unit_count())


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "PoliceWantedHUD"
	_hud_layer.layer = 20
	add_child(_hud_layer)
	var panel := PanelContainer.new()
	panel.name = "WantedPanel"
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.offset_left = -232.0
	panel.offset_top = 18.0
	panel.offset_right = -18.0
	panel.offset_bottom = 98.0
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.055, 0.085, 0.88)
	style.border_color = Color(0.12, 0.62, 0.86, 0.9)
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	panel.add_theme_stylebox_override("panel", style)
	_hud_layer.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	panel.add_child(column)
	_wanted_label = Label.new()
	_wanted_label.name = "WantedStars"
	_wanted_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_wanted_label.add_theme_font_size_override("font_size", 25)
	_wanted_label.add_theme_color_override("font_color", Color("#ffd45b"))
	column.add_child(_wanted_label)
	_status_label = Label.new()
	_status_label.name = "PoliceStatus"
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status_label.add_theme_font_size_override("font_size", 12)
	_status_label.add_theme_color_override("font_color", Color("#e5edf5"))
	column.add_child(_status_label)


func _refresh_hud() -> void:
	if _wanted_label == null or _status_label == null:
		return
	var stars := ""
	for index in range(MAX_WANTED_LEVEL):
		stars += "★ " if index < wanted_level else "☆ "
	_wanted_label.text = stars.strip_edges()
	_status_label.text = get_status_text()
	_hud_layer.visible = wanted_level > 0
