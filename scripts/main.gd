extends Node3D

## Default launch scene: start the streamed world rather than the old primitive
## 180 m blockout. WorldRoot owns the geographic data, sea, sky, sun and streamer.
const WORLD_ROOT_SCRIPT := preload("res://scripts/world/world_root.gd")
const PLAYER_SCRIPT := preload("res://scripts/player.gd")
const WORLD_CLOCK_SCRIPT := preload("res://scripts/world/world_clock.gd")
const SAVE_COORDINATOR_SCRIPT := preload("res://scripts/save/game_session_save_coordinator.gd")
const AUTOSAVE_SLOT := "autosave"
const AUTOSAVE_INTERVAL_SECONDS := 60.0

var world_root: Node3D
var player: CharacterBody3D
var world_clock: Node
var save_coordinator: GameSessionSaveCoordinator
var autosave_timer: Timer

func _ready() -> void:
	_start_world()

func _start_world() -> void:
	world_root = WORLD_ROOT_SCRIPT.new()
	world_root.name = "WorldRoot"
	add_child(world_root)

	# WorldRoot loads its geographic data and calculates the Alexandria spawn
	# in _ready(), which runs synchronously when it is added to the tree.
	player = CharacterBody3D.new()
	player.name = "Player"
	player.set_script(PLAYER_SCRIPT)
	player.position = world_root.spawn_point + Vector3(0.0, 1.2, 0.0)
	add_child(player)
	world_root.attach_player(player)

	world_clock = WORLD_CLOCK_SCRIPT.new()
	world_clock.name = "WorldClock"
	world_clock.world_environment_path = NodePath("../WorldRoot/WorldEnvironment")
	world_clock.sun_path = NodePath("../WorldRoot/Sun")
	world_clock.latitude_degrees = 31.2
	world_clock.start_hour = 8.0
	world_clock.day_length_minutes = 24.0
	add_child(world_clock)

	# Restore only after the player, streamer attachment, and clock are ready.
	save_coordinator = SAVE_COORDINATOR_SCRIPT.new()
	_restore_session()
	_start_autosave_timer()

	for line in world_root.load_report:
		print("[TheRealCity] " + line)
	print("[TheRealCity] Streamed world launched at Alexandria spawn: ", player.position)


func _start_autosave_timer() -> void:
	if autosave_timer != null:
		return
	autosave_timer = Timer.new()
	autosave_timer.name = "SessionAutosaveTimer"
	autosave_timer.wait_time = AUTOSAVE_INTERVAL_SECONDS
	autosave_timer.one_shot = false
	autosave_timer.timeout.connect(_save_session)
	add_child(autosave_timer)
	autosave_timer.start()


func _restore_session() -> void:
	if save_coordinator == null or player == null or world_clock == null:
		return
	var result: Dictionary = save_coordinator.load_session(AUTOSAVE_SLOT, player, world_clock)
	if bool(result.get("ok", false)):
		print("[TheRealCity] Restored saved session from slot: ", AUTOSAVE_SLOT)
	else:
		var error_code := String(result.get("error", "no_saved_session"))
		if error_code != "slot_not_found":
			push_warning("[TheRealCity] Save restore skipped: " + error_code)


func _save_session() -> void:
	if save_coordinator == null or player == null or world_clock == null:
		return
	var result: Dictionary = save_coordinator.save_session(AUTOSAVE_SLOT, player, world_clock)
	if not bool(result.get("ok", false)):
		push_warning("[TheRealCity] Autosave failed: " + String(result.get("error", "unknown_error")))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_WM_GO_BACK_REQUEST \
		or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_session()
