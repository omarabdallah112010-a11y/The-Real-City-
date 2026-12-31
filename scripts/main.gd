extends Node3D

## Default launch scene: start the streamed world rather than the old primitive
## 180 m blockout. WorldRoot owns the geographic data, sea, sky, sun and streamer.
const WORLD_ROOT_SCRIPT := preload("res://scripts/world/world_root.gd")
const PLAYER_SCRIPT := preload("res://scripts/player.gd")
const WORLD_CLOCK_SCRIPT := preload("res://scripts/world/world_clock.gd")

var world_root: Node3D
var player: CharacterBody3D
var world_clock: Node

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

	for line in world_root.load_report:
		print("[TheRealCity] " + line)
	print("[TheRealCity] Streamed world launched at Alexandria spawn: ", player.position)
