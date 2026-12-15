class_name ResourceTransaction
extends RefCounted

## A single atomic inventory operation. A transaction is validated in full
## before ResourceManager mutates any quantity.

var debits: Dictionary = {}
var credits: Dictionary = {}
var source_id: String = ""
var reason: String = ""


static func create(new_source_id: String, new_reason: String = "") -> ResourceTransaction:
	var transaction := ResourceTransaction.new()
	transaction.source_id = new_source_id
	transaction.reason = new_reason
	return transaction


func add_debit(resource_id: String, amount: int) -> bool:
	if resource_id.is_empty() or amount <= 0:
		return false
	debits[resource_id] = int(debits.get(resource_id, 0)) + amount
	return true


func add_credit(resource_id: String, amount: int) -> bool:
	if resource_id.is_empty() or amount <= 0:
		return false
	credits[resource_id] = int(credits.get(resource_id, 0)) + amount
	return true


func is_empty() -> bool:
	return debits.is_empty() and credits.is_empty()


func validate() -> Dictionary:
	if debits.is_empty() and credits.is_empty():
		return {"ok": false, "error": "Empty transaction."}
	for resource_id: Variant in debits.keys():
		if int(debits[resource_id]) <= 0:
			return {"ok": false, "error": "Invalid debit amount."}
	for resource_id: Variant in credits.keys():
		if int(credits[resource_id]) <= 0:
			return {"ok": false, "error": "Invalid credit amount."}
	return {"ok": true, "error": ""}


func snapshot() -> Dictionary:
	return {
		"debits": debits.duplicate(true),
		"credits": credits.duplicate(true),
		"source_id": source_id,
		"reason": reason,
	}
