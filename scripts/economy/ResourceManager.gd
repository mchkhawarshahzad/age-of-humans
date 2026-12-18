class_name ResourceManager
extends Node

## The only owner of resource quantities. All changes go through atomic
## ResourceTransaction validation; arbitrary scripts cannot mutate inventory.

signal inventory_changed(snapshot)

const MAX_TRACKED_SOURCES: int = 1024
## Edible resources and how many daily rations each unit feeds. Bread is more
## filling than raw food, so a bakery chain can sustain a larger population.
## Listed in the order villagers eat them.
const RATION_ORDER: Array[String] = ["bread", "meat", "fish", "apples", "food"]
const RATION_VALUES: Dictionary = {"bread": 3, "meat": 2, "fish": 2, "apples": 1, "food": 1}

## Which storage group holds each resource. Gold is uncapped until a treasury
## exists. Groups get their capacity from completed buildings.
const STORAGE_GROUPS: Dictionary = {
	"wood": "materials",
	"stone": "materials",
	"iron": "materials",
	"leather": "materials",
	"food": "food",
	"bread": "food",
	"wheat": "food",
	"flour": "food",
	"meat": "food",
	"milk": "food",
	"cheese": "food",
	"apples": "food",
	"fish": "food",
	"tools": "goods",
}
const UNLIMITED: int = 1073741824

## Called as capacity_provider.call(group) -> int. Unset means unlimited.
var capacity_provider: Callable = Callable()
var definitions: Dictionary = {}
var _inventory: Dictionary = {}
var _applied_sources: Dictionary = {}
var _applied_order: Array[String] = []


func setup(resource_definitions: Array[ResourceDefinition], starting_inventory: Dictionary) -> bool:
	definitions.clear()
	_inventory.clear()
	_applied_sources.clear()
	_applied_order.clear()
	for definition: ResourceDefinition in resource_definitions:
		if definition == null or not definition.is_valid():
			continue
		definitions[definition.id] = definition
		_inventory[definition.id] = 0
	for resource_id: Variant in starting_inventory.keys():
		var amount: int = maxi(0, int(starting_inventory[resource_id]))
		if definitions.has(String(resource_id)):
			_inventory[String(resource_id)] = amount
	inventory_changed.emit(get_snapshot())
	EventBus.resource_inventory_changed.emit(get_snapshot())
	return not definitions.is_empty()


func has_resource(resource_id: String) -> bool:
	return definitions.has(resource_id)


func get_quantity(resource_id: String) -> int:
	return int(_inventory.get(resource_id, 0))


## Storage group of a resource, or "" when it is not capacity limited.
static func storage_group_of(resource_id: String) -> String:
	return String(STORAGE_GROUPS.get(resource_id, ""))


## Capacity of a group, or -1 when unlimited.
func get_group_capacity(group: String) -> int:
	if group.is_empty() or not capacity_provider.is_valid():
		return -1
	return maxi(0, int(capacity_provider.call(group)))


func get_group_total(group: String) -> int:
	return _group_total_of(_inventory, group)


## Units of this resource that can still be stored right now.
func get_space(resource_id: String) -> int:
	var group: String = storage_group_of(resource_id)
	var capacity: int = get_group_capacity(group)
	if capacity < 0:
		return UNLIMITED
	return maxi(0, capacity - get_group_total(group))


func _group_total_of(inventory: Dictionary, group: String) -> int:
	var total: int = 0
	for resource_id: Variant in inventory.keys():
		if storage_group_of(String(resource_id)) == group:
			total += int(inventory[resource_id])
	return total


## Total daily rations currently stored across every edible resource.
func get_ration_total() -> int:
	var total: int = 0
	for resource_id: String in RATION_ORDER:
		total += get_quantity(resource_id) * int(RATION_VALUES.get(resource_id, 1))
	return total


## Spends `rations` worth of food, cheapest foods first (so bread is kept).
## Returns false, spending nothing, when the stores hold fewer rations.
func debit_rations(rations: int, source_id: String) -> bool:
	if rations <= 0:
		return true
	if get_ration_total() < rations:
		return false
	var remaining: int = rations
	var order: Array[String] = ["food", "apples", "fish", "meat", "bread"]
	for resource_id: String in order:
		if remaining <= 0:
			break
		var value: int = int(RATION_VALUES.get(resource_id, 1))
		var units: int = mini(get_quantity(resource_id), int(ceil(float(remaining) / float(value))))
		if units <= 0:
			continue
		if not debit(resource_id, units, "%s:%s" % [source_id, resource_id]):
			return false
		remaining -= units * value
	return true


func get_definition(resource_id: String) -> ResourceDefinition:
	var definition: Variant = definitions.get(resource_id, null)
	return definition as ResourceDefinition


func get_snapshot() -> Dictionary:
	var result: Dictionary = {}
	for resource_id: Variant in definitions.keys():
		result[String(resource_id)] = get_quantity(String(resource_id))
	return result


func get_display_name(resource_id: String) -> String:
	var definition: ResourceDefinition = get_definition(resource_id)
	return definition.display_name if definition != null else resource_id


## "Not enough resources. Cost: 40 stone, 20 wood. Missing: 28 stone." for a failed purchase.
func shortfall_text(costs: Dictionary, prefix: String = "Not enough resources") -> String:
	var cost_parts: PackedStringArray = PackedStringArray()
	var missing_parts: PackedStringArray = PackedStringArray()
	for resource_id: Variant in costs.keys():
		var id: String = String(resource_id)
		var need: int = maxi(0, int(costs[resource_id]))
		cost_parts.append("%d %s" % [need, id])
		var short: int = need - get_quantity(id)
		if short > 0:
			missing_parts.append("%d %s" % [short, id])
	return "%s. Cost: %s. Missing: %s." % [prefix, ", ".join(cost_parts), ", ".join(missing_parts)]


func can_afford(costs: Dictionary) -> bool:
	for resource_id: Variant in costs.keys():
		var id: String = String(resource_id)
		if not definitions.has(id):
			return false
		if get_quantity(id) < maxi(0, int(costs[resource_id])):
			return false
	return true


func has_applied_source(source_id: String) -> bool:
	return not source_id.is_empty() and _applied_sources.has(source_id)


func try_apply(transaction: ResourceTransaction) -> Dictionary:
	if transaction == null:
		return _reject("Null transaction.", transaction)
	var validation: Dictionary = transaction.validate()
	if not bool(validation.get("ok", false)):
		return _reject(String(validation.get("error", "Invalid transaction.")), transaction)
	if has_applied_source(transaction.source_id):
		return _reject("Duplicate transaction source: " + transaction.source_id, transaction)

	var proposed: Dictionary = _inventory.duplicate()
	for resource_id: Variant in transaction.debits.keys():
		var id: String = String(resource_id)
		var amount: int = int(transaction.debits[resource_id])
		if not definitions.has(id):
			return _reject("Unknown debit resource: " + id, transaction)
		var new_amount: int = int(proposed.get(id, 0)) - amount
		if new_amount < 0:
			return _reject("Insufficient " + id, transaction)
		proposed[id] = new_amount

	for resource_id: Variant in transaction.credits.keys():
		var id: String = String(resource_id)
		var amount: int = int(transaction.credits[resource_id])
		var definition: ResourceDefinition = get_definition(id)
		if definition == null:
			return _reject("Unknown credit resource: " + id, transaction)
		var new_amount: int = int(proposed.get(id, 0)) + amount
		if new_amount > definition.stack_limit:
			return _reject("Stack limit exceeded for " + id, transaction)
		proposed[id] = new_amount

	# Capacity: a transaction may not grow a full storage group. Conversions that
	# keep the group the same size or smaller (milling, baking) always pass.
	var touched: Dictionary = {}
	for resource_id: Variant in transaction.credits.keys():
		var group: String = storage_group_of(String(resource_id))
		if not group.is_empty():
			touched[group] = true
	for group: Variant in touched.keys():
		var capacity: int = get_group_capacity(String(group))
		if capacity < 0:
			continue
		var proposed_total: int = _group_total_of(proposed, String(group))
		if proposed_total > capacity and proposed_total > get_group_total(String(group)):
			EventBus.storage_full.emit(String(group))
			return _reject("Storage full: " + String(group), transaction)

	# Commit point: all validation has passed, so no partial mutation is possible.
	_inventory = proposed
	_mark_source_applied(transaction.source_id)
	var snapshot: Dictionary = get_snapshot()
	inventory_changed.emit(snapshot)
	EventBus.resource_inventory_changed.emit(snapshot)
	return {"ok": true, "error": "", "snapshot": snapshot}


func debit(resource_id: String, amount: int, source_id: String, reason: String = "") -> bool:
	var transaction := ResourceTransaction.create(source_id, reason)
	if not transaction.add_debit(resource_id, amount):
		return false
	return bool(try_apply(transaction).get("ok", false))


func credit(resource_id: String, amount: int, source_id: String, reason: String = "") -> bool:
	var transaction := ResourceTransaction.create(source_id, reason)
	if not transaction.add_credit(resource_id, amount):
		return false
	return bool(try_apply(transaction).get("ok", false))


func _mark_source_applied(source_id: String) -> void:
	if source_id.is_empty():
		return
	_applied_sources[source_id] = true
	_applied_order.append(source_id)
	while _applied_order.size() > MAX_TRACKED_SOURCES:
		var oldest: String = _applied_order.pop_front()
		_applied_sources.erase(oldest)


func _reject(reason: String, transaction: ResourceTransaction) -> Dictionary:
	var source_id: String = transaction.source_id if transaction != null else ""
	EventBus.resource_transaction_rejected.emit(reason, source_id)
	return {"ok": false, "error": reason}


func serialize() -> Dictionary:
	var sources: Array = []
	for source_id: String in _applied_order:
		sources.append(source_id)
	return {"inventory": get_snapshot(), "applied_sources": sources}


func restore(state: Dictionary) -> bool:
	if typeof(state) != TYPE_DICTIONARY:
		return false
	var inventory: Variant = state.get("inventory", null)
	if typeof(inventory) != TYPE_DICTIONARY:
		return false
	var proposed: Dictionary = {}
	for resource_id: Variant in definitions.keys():
		proposed[String(resource_id)] = 0
	var saved_inventory: Dictionary = inventory
	for resource_id: Variant in saved_inventory.keys():
		var id: String = String(resource_id)
		var amount: int = int(saved_inventory[resource_id])
		if not definitions.has(id) or amount < 0:
			return false
		proposed[id] = amount
	_inventory = proposed
	_applied_sources.clear()
	_applied_order.clear()
	var sources: Array = state.get("applied_sources", [])
	for source: Variant in sources:
		var source_id: String = String(source)
		if not source_id.is_empty() and not _applied_sources.has(source_id):
			_applied_sources[source_id] = true
			_applied_order.append(source_id)
	var snapshot: Dictionary = get_snapshot()
	inventory_changed.emit(snapshot)
	EventBus.resource_inventory_changed.emit(snapshot)
	return true
