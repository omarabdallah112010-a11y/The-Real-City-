extends SceneTree

const Wallet = preload("res://scripts/economy/player_wallet.gd")
var checks := 0
var failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var wallet = Wallet.new()
	_check(wallet.get_balance() == 0, "wallet starts with an explicit zero balance")
	_check(not bool(wallet.add_funds(0).get("ok", true)), "zero-value credit is rejected")
	_check(not bool(wallet.spend_funds(-5).get("ok", true)), "negative debit is rejected")
	_check(not bool(wallet.spend_funds(1).get("ok", true)), "wallet cannot go into debt")
	_check(bool(wallet.add_funds(2500, "starter grant").get("ok", false)), "valid credit succeeds")
	_check(bool(wallet.spend_funds(725, "bus fare").get("ok", false)), "affordable debit succeeds")
	_check(wallet.get_balance() == 1775, "credits and debits update the balance exactly")
	var transactions := wallet.get_recent_transactions()
	_check(transactions.size() == 2 and transactions[0]["kind"] == "credit"
		and transactions[1]["kind"] == "debit", "recent transaction history records both directions")
	transactions[0]["amount"] = 1
	_check(int(wallet.get_recent_transactions()[0]["amount"]) == 2500,
		"transaction history is returned as a defensive copy")
	var saved: Dictionary = wallet.to_save_data()
	var restored = Wallet.new()
	_check(restored.load_save_data(saved), "wallet save data restores")
	_check(restored.get_balance() == 1775 and restored.get_recent_transactions().size() == 2,
		"wallet balance and ledger round-trip")
	var invalid := saved.duplicate(true)
	invalid["balance"] = -1
	_check(not restored.load_save_data(invalid) and restored.get_balance() == 1775,
		"negative balance is rejected without changing live state")
	invalid = saved.duplicate(true)
	invalid["transactions"][1]["balance_after"] = 99
	_check(not restored.load_save_data(invalid) and restored.get_balance() == 1775,
		"ledger mismatch is rejected without changing live state")
	invalid = saved.duplicate(true)
	invalid["transactions"][1]["timestamp"] = int(invalid["transactions"][0]["timestamp"]) - 1
	_check(not restored.load_save_data(invalid) and restored.get_balance() == 1775,
		"out-of-order transaction timestamps are rejected")
	invalid = saved.duplicate(true)
	invalid["transactions"][1]["amount"] = 800
	_check(not restored.load_save_data(invalid) and restored.get_balance() == 1775,
		"transaction sequence must reconcile exactly with prior balance")
	invalid = saved.duplicate(true)
	invalid["transactions"][0]["reason"] = "x".repeat(Wallet.MAX_REASON_LENGTH + 1)
	_check(not restored.load_save_data(invalid) and restored.get_balance() == 1775,
		"overlong transaction reasons are rejected")
	var capped = Wallet.new()
	_check(not bool(capped.add_funds(Wallet.MAX_BALANCE + 1).get("ok", true)),
		"balance overflow is rejected")
	for index in range(Wallet.MAX_HISTORY + 5):
		capped.add_funds(1, "history cap")
	_check(capped.get_recent_transactions().size() == Wallet.MAX_HISTORY,
		"transaction history is capped to the latest fifty entries")
	print("[wallet] %d checks, %d failures" % [checks, failures.size()])
	for failure in failures:
		push_error("[wallet] " + failure)
	quit(0 if failures.is_empty() else 1)


func _check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("[wallet] ok   " + label)
	else:
		failures.append(label)
		print("[wallet] FAIL " + label)
