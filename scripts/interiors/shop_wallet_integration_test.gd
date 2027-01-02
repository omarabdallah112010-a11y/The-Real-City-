extends SceneTree

const PlayerScript = preload("res://scripts/player.gd")
const ShopScript = preload("res://scripts/interiors/shop_interior.gd")

var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var root := Node3D.new()
	get_root().add_child(root)
	var player := CharacterBody3D.new()
	player.set_script(PlayerScript)
	root.add_child(player)
	var shop := Node3D.new()
	shop.set_script(ShopScript)
	root.add_child(shop)
	await process_frame
	await process_frame

	var credit: Dictionary = player.call("add_wallet_funds", 13, "اختبار رصيد")
	_check(bool(credit.get("ok", false)), "test player receives a real wallet balance")
	shop.call("_on_body_entered", player)
	_check(String(shop.get("_cash_label").text) == "الرصيد: 13 جنيه",
		"shop HUD displays the player's wallet balance")
	var purchase_events: Array[Dictionary] = []
	shop.connect("purchase_completed", func(product_id: String, price: int, remaining: int) -> void:
		purchase_events.append({"id": product_id, "price": price, "remaining": remaining})
	)

	_check(bool(shop.call("buy", "water")), "affordable shop purchase succeeds")
	_check(int(player.call("get_wallet_balance")) == 5, "shop debit is applied to the player wallet")
	_check(String(shop.get("_cash_label").text) == "الرصيد: 5 جنيه",
		"shop HUD refreshes after a successful wallet debit")
	var ledger: Array = player.call("get_recent_wallet_transactions")
	_check(ledger.size() == 2 and String(ledger[-1]["kind"]) == "debit"
		and int(ledger[-1]["amount"]) == 8,
		"shop purchase is recorded in the player's transaction ledger")
	var stock: Dictionary = shop.get("stock")
	_check(int(stock["water"]["quantity"]) == 11, "successful purchase decrements stock once")
	_check(int(player.call("get_inventory_quantity", "water")) == 1,
		"successful purchase adds the item to the player's inventory")
	_check(purchase_events.size() == 1 and int(purchase_events[0]["remaining"]) == 5,
		"purchase signal reports authoritative remaining cash")
	_check(not bool(shop.call("buy", "water")), "purchase is rejected when player funds are insufficient")
	_check(int(player.call("get_wallet_balance")) == 5
		and int(shop.get("stock")["water"]["quantity"]) == 11
		and int(player.call("get_inventory_quantity", "water")) == 1,
		"failed payment changes neither balance, stock, nor inventory")
	_check(not bool(shop.call("buy", "unknown_item")), "unknown products are rejected")
	_check(int(player.call("get_wallet_balance")) == 5, "unknown product cannot debit the wallet")
	_check(bool(shop.call("buy", "bread")), "purchase at the exact remaining balance succeeds")
	_check(int(player.call("get_wallet_balance")) == 0, "exact-balance purchase leaves zero without overdraft")
	_check(int(player.call("get_inventory_quantity", "bread")) == 1,
		"exact-balance purchase adds the item to inventory")
	stock = shop.get("stock")
	stock["juice"]["quantity"] = 0
	shop.set("stock", stock)
	_check(not bool(shop.call("buy", "juice")), "out-of-stock product cannot be purchased")
	_check(int(player.call("get_wallet_balance")) == 0
		and int(player.call("get_inventory_quantity", "juice")) == 0,
		"out-of-stock attempt cannot debit the wallet or add inventory")
	player.call("add_wallet_funds", 20, "inventory-cap test")
	player.call("add_inventory_item", "snack", 999)
	var snack_stock_before := int(shop.get("stock")["snack"]["quantity"])
	_check(not bool(shop.call("buy", "snack")), "purchase is rejected when inventory stack is full")
	_check(int(player.call("get_wallet_balance")) == 20
		and int(player.call("get_inventory_quantity", "snack")) == 999
		and int(shop.get("stock")["snack"]["quantity"]) == snack_stock_before,
		"inventory-cap rejection changes neither wallet nor stock")

	print("[shop-wallet] %d checks, %d failures" % [checks, failures.size()])
	for failure in failures:
		push_error("[shop-wallet] " + failure)
	root.queue_free()
	quit(0 if failures.is_empty() else 1)


func _check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("[shop-wallet] ok   " + label)
	else:
		failures.append(label)
		print("[shop-wallet] FAIL " + label)
