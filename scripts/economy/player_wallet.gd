class_name PlayerWallet
extends RefCounted

## Authoritative in-game cash balance. Prices and income sources are supplied
## by gameplay systems; this module never invents transactions or permits debt.
const SAVE_VERSION := 1
const MAX_BALANCE := 2000000000
const MAX_HISTORY := 50
const MAX_REASON_LENGTH := 80

var _balance := 0
var _transactions: Array[Dictionary] = []


func get_balance() -> int:
	return _balance


func get_recent_transactions() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for transaction in _transactions:
		result.append(transaction.duplicate(true))
	return result


func add_funds(amount: int, reason: String = "") -> Dictionary:
	if amount <= 0:
		return {"ok": false, "error": "invalid_amount"}
	if amount > MAX_BALANCE - _balance:
		return {"ok": false, "error": "balance_limit_exceeded"}
	_balance += amount
	_record_transaction("credit", amount, reason)
	return {"ok": true, "balance": _balance}


func spend_funds(amount: int, reason: String = "") -> Dictionary:
	if amount <= 0:
		return {"ok": false, "error": "invalid_amount"}
	if amount > _balance:
		return {"ok": false, "error": "insufficient_funds", "balance": _balance}
	_balance -= amount
	_record_transaction("debit", amount, reason)
	return {"ok": true, "balance": _balance}


func to_save_data() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"balance": _balance,
		"transactions": get_recent_transactions()
	}


func load_save_data(data: Dictionary) -> bool:
	if int(data.get("version", -1)) != SAVE_VERSION:
		return false
	var balance_value: Variant = data.get("balance")
	var transactions_value: Variant = data.get("transactions", [])
	if not (balance_value is int) or not transactions_value is Array:
		return false
	var balance := int(balance_value)
	if balance < 0 or balance > MAX_BALANCE:
		return false
	if transactions_value.size() > MAX_HISTORY:
		return false
	var validated: Array[Dictionary] = []
	for value in transactions_value:
		if not value is Dictionary:
			return false
		var kind := String(value.get("kind", ""))
		var amount_value: Variant = value.get("amount")
		var after_value: Variant = value.get("balance_after")
		var timestamp_value: Variant = value.get("timestamp")
		if not ["credit", "debit"].has(kind):
			return false
		if not amount_value is int or not after_value is int or not timestamp_value is int:
			return false
		var amount := int(amount_value)
		var after := int(after_value)
		if amount <= 0 or amount > MAX_BALANCE or after < 0 or after > MAX_BALANCE:
			return false
		var timestamp := int(timestamp_value)
		if timestamp < 0:
			return false
		if kind == "credit" and after < amount:
			return false
		if kind == "debit" and after > MAX_BALANCE - amount:
			return false
		if not validated.is_empty():
			var previous: Dictionary = validated[-1]
			var previous_balance := int(previous["balance_after"])
			var expected_balance := previous_balance + amount if kind == "credit" else previous_balance - amount
			if expected_balance < 0 or expected_balance > MAX_BALANCE or after != expected_balance:
				return false
			if timestamp < int(previous["timestamp"]):
				return false
		var reason_value: Variant = value.get("reason", "")
		if not reason_value is String or String(reason_value).length() > MAX_REASON_LENGTH:
			return false
		validated.append(value.duplicate(true))
	if not validated.is_empty() and int(validated[-1]["balance_after"]) != balance:
		return false
	_balance = balance
	_transactions = validated
	return true


func _record_transaction(kind: String, amount: int, reason: String) -> void:
	_transactions.append({
		"kind": kind,
		"amount": amount,
		"balance_after": _balance,
		"timestamp": int(Time.get_unix_time_from_system()),
		"reason": reason.strip_edges().substr(0, MAX_REASON_LENGTH)
	})
	while _transactions.size() > MAX_HISTORY:
		_transactions.pop_front()
