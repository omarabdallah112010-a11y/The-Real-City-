extends RefCounted
class_name GameSessionSaveCoordinator

## Coordinates the save store with the live player and world clock.
## The launch scene must call save_session/load_session at an approved
## integration point; this service deliberately does not mutate main.gd.
const StoreScript := preload("res://scripts/save/game_save_store.gd")
const SAVE_SCHEMA_VERSION := 1

var store: GameSaveStore


func _init(p_store: GameSaveStore = null) -> void:
	store = p_store if p_store != null else StoreScript.new()


func save_session(slot_id: String, player: Node3D, world_clock: Node) -> Dictionary:
	if player == null or not is_instance_valid(player):
		return {"ok": false, "error": "player_unavailable"}
	if world_clock == null or not is_instance_valid(world_clock):
		return {"ok": false, "error": "world_clock_unavailable"}
	if not world_clock.has_method("to_save_data"):
		return {"ok": false, "error": "world_clock_not_serializable"}
	var activity: Dictionary = {}
	if player.has_method("get_activity_progression_save_data"):
		activity = player.get_activity_progression_save_data()
	var wallet: Dictionary = {}
	if player.has_method("get_wallet_save_data"):
		wallet = player.get_wallet_save_data()
	var inventory: Dictionary = {}
	if player.has_method("get_inventory_save_data"):
		inventory = player.get_inventory_save_data()
	var payload := {
		"session_schema_version": SAVE_SCHEMA_VERSION,
		"player": {
			"position": _vector3_to_array(player.global_position),
			"rotation": _vector3_to_array(player.global_rotation),
			"activity_progression": activity.duplicate(true),
			"wallet": wallet.duplicate(true),
			"inventory": inventory.duplicate(true),
		},
		"world_clock": world_clock.to_save_data(),
	}
	return store.save_slot(slot_id, payload)


func load_session(slot_id: String, player: Node3D, world_clock: Node) -> Dictionary:
	if player == null or not is_instance_valid(player):
		return {"ok": false, "error": "player_unavailable"}
	if world_clock == null or not is_instance_valid(world_clock):
		return {"ok": false, "error": "world_clock_unavailable"}
	if not world_clock.has_method("load_save_data"):
		return {"ok": false, "error": "world_clock_not_restorable"}
	var result: Dictionary = store.load_slot(slot_id)
	if not bool(result.get("ok", false)):
		return result
	var payload: Variant = result.get("payload", {})
	if not payload is Dictionary or int(payload.get("session_schema_version", -1)) != SAVE_SCHEMA_VERSION:
		return {"ok": false, "error": "unsupported_session_schema"}
	var player_data: Variant = payload.get("player")
	var clock_data: Variant = payload.get("world_clock")
	if not player_data is Dictionary or not clock_data is Dictionary:
		return {"ok": false, "error": "invalid_session_payload"}
	var position_value: Variant = player_data.get("position")
	var rotation_value: Variant = player_data.get("rotation")
	if not _valid_vector3_array(position_value) or not _valid_vector3_array(rotation_value):
		return {"ok": false, "error": "invalid_player_transform"}
	if not _valid_clock_payload(clock_data):
		return {"ok": false, "error": "invalid_world_clock"}
	var activity_value: Variant = player_data.get("activity_progression", {})
	var has_saved_wallet: bool = player_data.has("wallet")
	var wallet_value: Variant = player_data.get("wallet", {})
	var has_saved_inventory: bool = player_data.has("inventory")
	var inventory_value: Variant = player_data.get("inventory", {})
	if not activity_value is Dictionary:
		return {"ok": false, "error": "invalid_activity_progression"}
	if has_saved_wallet and player.has_method("load_wallet_save_data") and not wallet_value is Dictionary:
		return {"ok": false, "error": "invalid_wallet"}
	if has_saved_inventory and player.has_method("load_inventory_save_data") and not inventory_value is Dictionary:
		return {"ok": false, "error": "invalid_inventory"}
	# Snapshot every live component before applying a save. If any component
	# rejects its data, restore the snapshots so a failed load is never partial.
	var old_clock: Dictionary = world_clock.to_save_data() if world_clock.has_method("to_save_data") else {}
	var old_position := player.global_position
	var old_rotation := player.global_rotation
	var old_activity: Dictionary = {}
	var old_wallet: Dictionary = {}
	var old_inventory: Dictionary = {}
	var has_activity_loader := player.has_method("load_activity_progression_save_data")
	var has_wallet_loader: bool = player.has_method("load_wallet_save_data") and has_saved_wallet
	var has_inventory_loader: bool = player.has_method("load_inventory_save_data") and has_saved_inventory
	if player.has_method("get_activity_progression_save_data"):
		old_activity = player.get_activity_progression_save_data().duplicate(true)
	if player.has_method("get_wallet_save_data"):
		old_wallet = player.get_wallet_save_data().duplicate(true)
	if player.has_method("get_inventory_save_data"):
		old_inventory = player.get_inventory_save_data().duplicate(true)
	if not world_clock.load_save_data(clock_data):
		return {"ok": false, "error": "world_clock_restore_failed"}
	if has_activity_loader and not player.load_activity_progression_save_data(activity_value):
		_rollback_live_state(player, world_clock, old_clock, old_position, old_rotation,
			has_activity_loader, old_activity, has_wallet_loader, old_wallet,
		has_inventory_loader, old_inventory)
		return {"ok": false, "error": "activity_progression_restore_failed"}
	if has_wallet_loader and not player.load_wallet_save_data(wallet_value):
		_rollback_live_state(player, world_clock, old_clock, old_position, old_rotation,
			has_activity_loader, old_activity, has_wallet_loader, old_wallet,
			has_inventory_loader, old_inventory)
		return {"ok": false, "error": "wallet_restore_failed"}
	if has_inventory_loader and not player.load_inventory_save_data(inventory_value):
		_rollback_live_state(player, world_clock, old_clock, old_position, old_rotation,
			has_activity_loader, old_activity, has_wallet_loader, old_wallet,
			has_inventory_loader, old_inventory)
		return {"ok": false, "error": "inventory_restore_failed"}
	player.global_position = _array_to_vector3(position_value)
	player.global_rotation = _array_to_vector3(rotation_value)
	return {"ok": true, "slot_id": slot_id, "saved_at_unix": int(result.get("saved_at_unix", 0))}


func _valid_clock_payload(data: Dictionary) -> bool:
	if int(data.get("schema_version", -1)) != 1:
		return false
	if not data.has("minute_of_day") or not data.has("day_index"):
		return false
	var minute := float(data["minute_of_day"])
	return is_finite(minute) and minute >= 0.0 and minute < 1440.0


func _valid_vector3_array(value: Variant) -> bool:
	if not value is Array or value.size() != 3:
		return false
	for component in value:
		if not (component is int or component is float) or not is_finite(float(component)):
			return false
	return true


func _vector3_to_array(value: Vector3) -> Array:
	return [value.x, value.y, value.z]


func _array_to_vector3(value: Array) -> Vector3:
	return Vector3(float(value[0]), float(value[1]), float(value[2]))



func _rollback_live_state(
	player: Node3D,
	world_clock: Node,
	old_clock: Dictionary,
	old_position: Vector3,
	old_rotation: Vector3,
	has_activity_loader: bool,
	old_activity: Dictionary,
	has_wallet_loader: bool,
	old_wallet: Dictionary,
	has_inventory_loader: bool,
	old_inventory: Dictionary
) -> void:
	world_clock.load_save_data(old_clock)
	if has_activity_loader:
		player.load_activity_progression_save_data(old_activity)
	if has_wallet_loader:
		player.load_wallet_save_data(old_wallet)
	if has_inventory_loader:
		player.load_inventory_save_data(old_inventory)
	player.global_position = old_position
	player.global_rotation = old_rotation
