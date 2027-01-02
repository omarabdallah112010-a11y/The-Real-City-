class_name WorldClock
extends Node

## Reusable 24-hour simulation clock and solar lighting controller.
## Add this node to a world scene and assign its WorldEnvironment and DirectionalLight3D.
## A 24-minute day is the default: one full in-game day takes 24 real minutes.

signal time_changed(hour: int, minute: int, day_index: int)
signal phase_changed(phase: StringName)

@export_range(1.0, 240.0, 1.0) var day_length_minutes: float = 24.0
@export_range(0.0, 23.99, 0.01) var start_hour: float = 8.0
@export_range(-90.0, 90.0, 0.1) var latitude_degrees: float = 31.2
@export_range(1, 365, 1) var day_of_year: int = 172
@export var time_scale: float = 1.0
@export var run_clock: bool = true
@export var world_environment_path: NodePath
@export var sun_path: NodePath

const MINUTES_PER_DAY := 1440.0
const DEG_TO_RAD := PI / 180.0

var _minute_of_day: float = 480.0
var _day_index: int = 0
var _environment_node: WorldEnvironment
var _sun: DirectionalLight3D
var _sky_material: ProceduralSkyMaterial
var _last_hour := -1
var _last_minute := -1
var _last_phase: StringName = &""

func _ready() -> void:
	_minute_of_day = fposmod(start_hour * 60.0, MINUTES_PER_DAY)
	_environment_node = get_node_or_null(world_environment_path) as WorldEnvironment
	_sun = get_node_or_null(sun_path) as DirectionalLight3D
	if _environment_node != null and _environment_node.environment != null:
		var sky := _environment_node.environment.sky
		if sky != null:
			_sky_material = sky.sky_material as ProceduralSkyMaterial
	_update_environment()
	_emit_clock(true)

func _process(delta: float) -> void:
	if not run_clock or day_length_minutes <= 0.0:
		return
	advance_minutes(delta * MINUTES_PER_DAY / (day_length_minutes * 60.0) * time_scale)

func set_time(hour: int, minute: int = 0) -> void:
	var total := float(hour * 60 + minute)
	var wrapped := fposmod(total, MINUTES_PER_DAY)
	if total >= MINUTES_PER_DAY:
		_day_index += int(floor(total / MINUTES_PER_DAY))
	elif total < 0.0:
		_day_index += int(floor(total / MINUTES_PER_DAY))
	_minute_of_day = wrapped
	_update_environment()
	_emit_clock(true)

func advance_minutes(amount: float) -> void:
	var total := _minute_of_day + amount
	if total >= MINUTES_PER_DAY:
		_day_index += int(floor(total / MINUTES_PER_DAY))
	elif total < 0.0:
		_day_index += int(floor(total / MINUTES_PER_DAY))
	_minute_of_day = fposmod(total, MINUTES_PER_DAY)
	_update_environment()
	_emit_clock(false)

func to_save_data() -> Dictionary:
	return {
		"schema_version": 1,
		"minute_of_day": _minute_of_day,
		"day_index": _day_index,
		"day_of_year": day_of_year,
		"run_clock": run_clock,
		"time_scale": time_scale,
	}


func load_save_data(data: Dictionary) -> bool:
	if int(data.get("schema_version", -1)) != 1:
		return false
	if not data.has("minute_of_day") or not data.has("day_index"):
		return false
	var saved_minute := float(data["minute_of_day"])
	if not is_finite(saved_minute) or saved_minute < 0.0 or saved_minute >= MINUTES_PER_DAY:
		return false
	_minute_of_day = saved_minute
	_day_index = int(data["day_index"])
	day_of_year = clampi(int(data.get("day_of_year", day_of_year)), 1, 365)
	run_clock = bool(data.get("run_clock", run_clock))
	time_scale = maxf(0.0, float(data.get("time_scale", time_scale)))
	_update_environment()
	_emit_clock(true)
	return true


func set_paused(paused: bool) -> void:
	run_clock = not paused

func get_hour() -> int:
	return int(floor(_minute_of_day / 60.0)) % 24

func get_minute() -> int:
	return int(floor(_minute_of_day)) % 60

func get_day_index() -> int:
	return _day_index

func get_time_string() -> String:
	return "%02d:%02d" % [get_hour(), get_minute()]

func get_sun_elevation_degrees() -> float:
	var latitude := latitude_degrees * DEG_TO_RAD
	var declination := _solar_declination()
	var hour_angle := (_minute_of_day / 60.0 - 12.0) * 15.0 * DEG_TO_RAD
	var sin_elevation := sin(latitude) * sin(declination) + cos(latitude) * cos(declination) * cos(hour_angle)
	return asin(clampf(sin_elevation, -1.0, 1.0)) / DEG_TO_RAD

func _solar_declination() -> float:
	# Advance the seasonal sun through the year as the simulation day advances.
	# Cooper approximation; sufficient for a stylised game sun, not navigation.
	var current_day := int(fposmod(float(day_of_year - 1 + _day_index), 365.0)) + 1
	return 23.44 * DEG_TO_RAD * sin((360.0 / 365.0) * (float(current_day) - 81.0) * DEG_TO_RAD)

func _update_environment() -> void:
	var latitude := latitude_degrees * DEG_TO_RAD
	var declination := _solar_declination()
	var hour_angle := (_minute_of_day / 60.0 - 12.0) * 15.0 * DEG_TO_RAD
	var east := -cos(declination) * sin(hour_angle)
	var north := cos(latitude) * sin(declination) - sin(latitude) * cos(declination) * cos(hour_angle)
	var up := sin(latitude) * sin(declination) + cos(latitude) * cos(declination) * cos(hour_angle)
	var sun_direction := Vector3(east, up, -north).normalized()
	var elevation := asin(clampf(up, -1.0, 1.0)) / DEG_TO_RAD
	var daylight := _smoothstep(-5.0, 9.0, elevation)
	var twilight := 1.0 - _smoothstep(5.0, 18.0, absf(elevation))

	if _sun != null:
		if sun_direction.length_squared() > 0.99 and is_inside_tree():
			_sun.look_at(_sun.global_position - sun_direction, Vector3.UP)
		_sun.visible = elevation > -8.0
		_sun.light_energy = lerpf(0.0, 1.35, daylight)
		_sun.light_color = Color("#ffb477").lerp(Color("#fff2d6"), _smoothstep(-2.0, 28.0, elevation))
		_sun.shadow_enabled = elevation > 2.0

	if _environment_node != null and _environment_node.environment != null:
		var env := _environment_node.environment
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color("#17243d").lerp(Color("#b8c9dc"), daylight)
		env.ambient_light_energy = lerpf(0.22, 0.72, daylight)
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		if _sky_material != null:
			_sky_material.sky_top_color = Color("#071329").lerp(Color("#2877b8"), daylight)
			_sky_material.sky_horizon_color = Color("#27314d").lerp(Color("#b9d8ed"), daylight)
			_sky_material.ground_bottom_color = Color("#101722").lerp(Color("#343b42"), daylight)
			_sky_material.ground_horizon_color = Color("#3d4658").lerp(Color("#a5a39a"), daylight)
			_sky_material.sun_angle_max = lerpf(0.0, 18.0, daylight)
			_sky_material.sun_curve = lerpf(0.0, 0.15, twilight)

func _smoothstep(edge_a: float, edge_b: float, value: float) -> float:
	var t := clampf((value - edge_a) / (edge_b - edge_a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

func _phase_for_elevation(elevation: float) -> StringName:
	if elevation < -6.0:
		return &"night"
	if elevation < 4.0:
		return &"dawn" if get_hour() < 12 else &"dusk"
	return &"day"

func _emit_clock(force: bool) -> void:
	var hour := get_hour()
	var minute := get_minute()
	if force or hour != _last_hour or minute != _last_minute:
		_last_hour = hour
		_last_minute = minute
		time_changed.emit(hour, minute, _day_index)
	var phase := _phase_for_elevation(get_sun_elevation_degrees())
	if force or phase != _last_phase:
		_last_phase = phase
		phase_changed.emit(phase)
