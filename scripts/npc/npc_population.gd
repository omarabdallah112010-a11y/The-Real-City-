extends Node3D
class_name NPCPopulation

## Distance-based pedestrian director. Add this scene below the city root;
## it discovers Player after the main scene has spawned it.

const NPC_SCENE: PackedScene = preload("res://scenes/npc/city_npc.tscn")

@export var player_path: NodePath = NodePath("../Player")
@export_range(0, 32, 1) var max_active_npcs: int = 8
@export var update_interval: float = 1.25
@export var spawn_radius_min: float = 8.0
@export var spawn_radius_max: float = 22.0
@export var despawn_radius: float = 38.0
@export var spawn_ground_offset: float = -1.2
@export var spawn_attempts_per_update: int = 12
@export var pedestrian_roles: PackedStringArray = PackedStringArray(["resident", "worker", "visitor"])

var player: Node3D
var _rng := RandomNumberGenerator.new()
var _update_timer: float = 0.0
var _spawned_total: int = 0
var _despawned_total: int = 0


func _ready() -> void:
	_rng.randomize()
	_resolve_player()


func _process(delta: float) -> void:
	if not is_instance_valid(player):
		_resolve_player()
		if not is_instance_valid(player):
			return

	_update_timer -= delta
	if _update_timer > 0.0:
		return
	_update_timer = maxf(update_interval, 0.2)
	_update_population()


func set_player(target: Node3D) -> void:
	player = target


func get_population_stats() -> Dictionary:
	var active := 0
	for child in get_children():
		if child is CityNPC and not child.is_queued_for_deletion():
			active += 1
	return {
		"active": active,
		"maximum": max_active_npcs,
		"spawned_total": _spawned_total,
		"despawned_total": _despawned_total
	}


func _resolve_player() -> void:
	if not player_path.is_empty():
		player = get_node_or_null(player_path) as Node3D
	if not is_instance_valid(player):
		player = get_tree().get_first_node_in_group("player") as Node3D


func _update_population() -> void:
	var active_npcs: Array[CityNPC] = []
	for child in get_children():
		var npc := child as CityNPC
		if npc == null or npc.is_queued_for_deletion():
			continue
		var distance := npc.global_position.distance_to(player.global_position)
		if distance > despawn_radius:
			npc.queue_free()
			_despawned_total += 1
		else:
			active_npcs.append(npc)
			if distance <= 8.0:
				npc.react_to_player(player.global_position)

	var missing := maxi(max_active_npcs - active_npcs.size(), 0)
	var attempts := mini(spawn_attempts_per_update, missing * 3)
	while missing > 0 and attempts > 0:
		attempts -= 1
		if _spawn_one_pedestrian():
			missing -= 1


func _spawn_one_pedestrian() -> bool:
	var angle := _rng.randf_range(-PI, PI)
	var distance := _rng.randf_range(spawn_radius_min, maxf(spawn_radius_max, spawn_radius_min))
	var spawn_position := player.global_position + Vector3(cos(angle) * distance, spawn_ground_offset, sin(angle) * distance)
	if not _is_spawn_position_clear(spawn_position):
		return false

	var npc := NPC_SCENE.instantiate() as CityNPC
	if npc == null:
		return false

	add_child(npc)
	npc.global_position = spawn_position
	npc.set_home_position(spawn_position)
	var role := StringName("resident")
	if not pedestrian_roles.is_empty():
		role = StringName(pedestrian_roles[_rng.randi_range(0, pedestrian_roles.size() - 1)])
	npc.configure(role, _rng.randi())
	_spawned_total += 1
	return true


func _is_spawn_position_clear(spawn_position: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.31
	capsule.height = 1.8
	query.shape = capsule
	query.transform = Transform3D(Basis.IDENTITY, spawn_position + Vector3.UP * 0.9)
	query.collision_mask = 1
	query.collide_with_bodies = true
	var hits := get_world_3d().direct_space_state.intersect_shape(query, 1)
	return hits.is_empty()
