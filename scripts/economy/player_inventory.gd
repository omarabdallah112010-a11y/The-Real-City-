class_name PlayerInventory
extends RefCounted

## Small, versioned item inventory for player-owned shop purchases.
const SAVE_VERSION := 1
const MAX_STACK := 999
const MAX_ITEM_ID_LENGTH := 48

var _items: Dictionary = {}


func get_quantity(item_id: String) -> int:
	if not _valid_item_id(item_id):
		return 0
	return maxi(0, int(_items.get(item_id, 0)))


func get_items() -> Dictionary:
	return _items.duplicate(true)


func add_item(item_id: String, quantity: int = 1) -> Dictionary:
	if not _valid_item_id(item_id):
		return {"ok": false, "error": "invalid_item_id"}
	if quantity <= 0:
		return {"ok": false, "error": "invalid_quantity"}
	var current := get_quantity(item_id)
	if quantity > MAX_STACK - current:
		return {"ok": false, "error": "stack_limit_exceeded"}
	_items[item_id] = current + quantity
	return {"ok": true, "item_id": item_id, "quantity": _items[item_id]}


func remove_item(item_id: String, quantity: int = 1) -> Dictionary:
	if not _valid_item_id(item_id):
		return {"ok": false, "error": "invalid_item_id"}
	if quantity <= 0:
		return {"ok": false, "error": "invalid_quantity"}
	var current := get_quantity(item_id)
	if quantity > current:
		return {"ok": false, "error": "insufficient_quantity"}
	var remaining := current - quantity
	if remaining == 0:
		_items.erase(item_id)
	else:
		_items[item_id] = remaining
	return {"ok": true, "item_id": item_id, "quantity": remaining}


func to_save_data() -> Dictionary:
	return {"version": SAVE_VERSION, "items": get_items()}


func load_save_data(data: Dictionary) -> bool:
	if int(data.get("version", -1)) != SAVE_VERSION:
		return false
	var items_value: Variant = data.get("items")
	if not items_value is Dictionary:
		return false
	var validated: Dictionary = {}
	for raw_id in items_value.keys():
		var item_id := String(raw_id)
		var quantity_value: Variant = items_value[raw_id]
		if not _valid_item_id(item_id) or not quantity_value is int:
			return false
		var quantity := int(quantity_value)
		if quantity <= 0 or quantity > MAX_STACK:
			return false
		validated[item_id] = quantity
	_items = validated
	return true


func _valid_item_id(item_id: String) -> bool:
	if item_id.is_empty() or item_id.length() > MAX_ITEM_ID_LENGTH:
		return false
	for index in range(item_id.length()):
		var code := item_id.unicode_at(index)
		var allowed := (code >= 48 and code <= 57) or (code >= 65 and code <= 90) \
			or (code >= 97 and code <= 122) or code == 45 or code == 95
		if not allowed:
			return false
	return true
