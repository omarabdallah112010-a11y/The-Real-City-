extends Node3D
class_name ShopInterior

## Reusable, fixed-layout Alexandrian neighbourhood grocery interior.
## The host game can connect purchase_completed and persist the economy externally.

signal purchase_completed(product_id: String, price: int, remaining_cash: int)

@export var starting_cash := 250
@export var shop_title := "بقالة الحي"
@export var interaction_distance := 3.0

var cash := 250
var stock := {
	"water": {"name": "مياه معدنية", "price": 8, "quantity": 12},
	"bread": {"name": "خبز", "price": 5, "quantity": 10},
	"juice": {"name": "عصير", "price": 15, "quantity": 8},
	"snack": {"name": "وجبة خفيفة", "price": 12, "quantity": 9},
}
var _nearby_player: Node3D
var _panel: PanelContainer
var _status: Label
var _cash_label: Label
var _rows: VBoxContainer

func _ready() -> void:
	cash = starting_cash
	_build_shop()
	_build_interaction_area()
	_build_hud()
	_refresh_shop()

func _process(_delta: float) -> void:
	if _nearby_player != null and is_instance_valid(_nearby_player):
		var close := global_position.distance_to(_nearby_player.global_position) <= interaction_distance + 4.0
		_panel.visible = close
	else:
		_panel.visible = false

func buy(product_id: String) -> bool:
	if not stock.has(product_id):
		_set_status("المنتج غير متاح.")
		return false
	var item: Dictionary = stock[product_id]
	var price := int(item["price"])
	if int(item["quantity"]) <= 0:
		_set_status("الكمية خلصت حاليًا.")
		return false
	var uses_player_wallet := _has_player_wallet()
	if uses_player_wallet and int(_nearby_player.call("get_wallet_balance")) < price:
		_set_status("الرصيد غير كافٍ.")
		_refresh_shop()
		return false
	if not uses_player_wallet and cash < price:
		_set_status("الرصيد غير كافٍ.")
		return false
	var inventory_added := false
	if _nearby_player != null and is_instance_valid(_nearby_player) \
		and _nearby_player.has_method("add_inventory_item"):
		var inventory_result: Dictionary = _nearby_player.call("add_inventory_item", product_id, 1)
		if not bool(inventory_result.get("ok", false)):
			_set_status("المخزون ممتلئ أو غير متاح.")
			return false
		inventory_added = true
	var remaining_cash := cash - price
	if uses_player_wallet:
		var payment: Dictionary = _nearby_player.call(
			"spend_wallet_funds", price, "شراء: " + String(item["name"])
		)
		if not bool(payment.get("ok", false)):
			if inventory_added and _nearby_player.has_method("remove_inventory_item"):
				_nearby_player.call("remove_inventory_item", product_id, 1)
			_set_status("تعذر إتمام الدفع.")
			_refresh_shop()
			return false
		remaining_cash = int(payment.get("balance", _nearby_player.call("get_wallet_balance")))
	else:
		cash = remaining_cash
	item["quantity"] = int(item["quantity"]) - 1
	stock[product_id] = item
	purchase_completed.emit(product_id, price, remaining_cash)
	_set_status("تم الشراء: " + String(item["name"]))
	_refresh_shop()
	return true


func _has_player_wallet() -> bool:
	return _nearby_player != null and is_instance_valid(_nearby_player) \
		and _nearby_player.has_method("spend_wallet_funds") \
		and _nearby_player.has_method("get_wallet_balance")

func _build_shop() -> void:
	_box("Floor", Vector3(0, -0.12, 0), Vector3(10, 0.24, 9), Color("#b7a58a"))
	_box("BackWall", Vector3(0, 1.65, -4.4), Vector3(10, 3.3, 0.2), Color("#e6dfd0"))
	_box("LeftWall", Vector3(-4.9, 1.65, 0), Vector3(0.2, 3.3, 9), Color("#d9d0c0"))
	_box("RightWall", Vector3(4.9, 1.65, 0), Vector3(0.2, 3.3, 9), Color("#d9d0c0"))
	_box("Ceiling", Vector3(0, 3.35, 0), Vector3(10, 0.15, 9), Color("#f0eee7"))
	# Three fixed metal-and-wood shelf units, leaving a clear aisle.
	for x in [-2.7, 0.0, 2.7]:
		_box("ShelfFrame", Vector3(x, 1.15, -1.7), Vector3(1.65, 2.3, 0.12), Color("#34434a"))
		for y in [0.45, 1.1, 1.75]:
			_box("ShelfBoard", Vector3(x, y, -1.35), Vector3(1.65, 0.09, 0.75), Color("#98714e"))
			for col in range(4):
				var product_colour: Color = [Color("#d35a43"), Color("#e3bd58"), Color("#4c9a83"), Color("#477fae")][posmod(col + absi(int(x * 2.0)) + int(y * 10.0), 4)]
				_box("PackagedGoods", Vector3(x - 0.58 + col * 0.38, y + 0.2, -1.35), Vector3(0.25, 0.34, 0.3), product_colour)
	# Checkout counter and register.
	_box("CheckoutCounter", Vector3(0.0, 0.55, 2.75), Vector3(3.2, 1.1, 0.9), Color("#8b6348"))
	_box("CounterTop", Vector3(0.0, 1.13, 2.75), Vector3(3.3, 0.08, 1.0), Color("#343d40"))
	_box("CashRegister", Vector3(-0.9, 1.35, 2.65), Vector3(0.48, 0.38, 0.42), Color("#263b43"))
	_box("ShopSign", Vector3(0, 2.85, -4.26), Vector3(4.6, 0.55, 0.08), Color("#176b72"))
	var light := OmniLight3D.new()
	light.position = Vector3(0, 2.9, 0)
	light.light_energy = 1.1
	light.omni_range = 9.0
	add_child(light)

func _box(node_name: String, at: Vector3, size: Vector3, tint: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.position = at
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = 0.82
	instance.material_override = material
	add_child(instance)
	if node_name in ["Floor", "BackWall", "LeftWall", "RightWall", "CheckoutCounter", "ShelfFrame", "ShelfBoard"]:
		var body := StaticBody3D.new()
		body.name = node_name + "Collision"
		body.position = at
		var collider := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = size
		collider.shape = box_shape
		body.add_child(collider)
		add_child(body)

func _build_interaction_area() -> void:
	var area := Area3D.new()
	area.name = "CheckoutInteraction"
	area.position = Vector3(0, 1, 3.9)
	area.collision_layer = 0
	area.collision_mask = 1
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(4.2, 2.2, 2.0)
	shape_node.shape = shape
	area.add_child(shape_node)
	area.body_entered.connect(_on_body_entered)
	area.body_exited.connect(_on_body_exited)
	add_child(area)

func _on_body_entered(body: Node3D) -> void:
	if body is CharacterBody3D:
		_nearby_player = body
		if _has_player_wallet():
			cash = int(_nearby_player.call("get_wallet_balance"))
		_set_status("اقترب من الكاشير واختر منتجًا.")
		_refresh_shop()

func _on_body_exited(body: Node3D) -> void:
	if body == _nearby_player:
		_nearby_player = null
		_panel.visible = false

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "ShopHUD"
	add_child(layer)
	_panel = PanelContainer.new()
	_panel.position = Vector2(18, 110)
	_panel.custom_minimum_size = Vector2(300, 0)
	_panel.visible = false
	layer.add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_panel.add_child(column)
	var heading := Label.new()
	heading.text = shop_title + " — اختر المنتج واضغط شراء"
	heading.add_theme_font_size_override("font_size", 19)
	column.add_child(heading)
	_cash_label = Label.new()
	column.add_child(_cash_label)
	_rows = VBoxContainer.new()
	column.add_child(_rows)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_status)

func _refresh_shop() -> void:
	if _cash_label == null:
		return
	var displayed_cash := int(_nearby_player.call("get_wallet_balance")) if _has_player_wallet() else cash
	_cash_label.text = "الرصيد: " + str(displayed_cash) + " جنيه"
	for child in _rows.get_children():
		child.queue_free()
	for product_id in stock:
		var item: Dictionary = stock[product_id]
		var row := HBoxContainer.new()
		var label := Label.new()
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.text = "%s — %d ج — المتبقي %d" % [item["name"], item["price"], item["quantity"]]
		row.add_child(label)
		var button := Button.new()
		button.text = "شراء"
		button.pressed.connect(func(): buy(String(product_id)))
		row.add_child(button)
		_rows.add_child(row)

func _set_status(message: String) -> void:
	if _status != null:
		_status.text = message
