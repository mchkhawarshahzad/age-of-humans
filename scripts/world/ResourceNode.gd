class_name ResourceNode
extends RefCounted

## Runtime state of a harvestable world object. Not a Node: hundreds of
## resources are drawn in one batched view and looked up by stable cell key.

var cell: Vector2i = Vector2i.ZERO
var kind: String = "tree"
var resource_id: String = "wood"
var amount: int = 0
var initial_amount: int = 0
var harvest_count: int = 0
## A regrown young tree: it never blocks building and is cleared by it.
var sapling: bool = false
## Seconds a felled tree's stump has stood (runtime only).
var stump_time: float = 0.0


static func create_tree(at_cell: Vector2i, wood_amount: int) -> ResourceNode:
	var node := ResourceNode.new()
	node.cell = at_cell
	node.kind = "tree"
	node.resource_id = "wood"
	node.amount = wood_amount
	node.initial_amount = wood_amount
	return node


static func create_stone(at_cell: Vector2i, stone_amount: int) -> ResourceNode:
	var node := ResourceNode.new()
	node.cell = at_cell
	node.kind = "stone"
	node.resource_id = "stone"
	node.amount = stone_amount
	node.initial_amount = stone_amount
	return node


## A mineable deposit: stone, iron or gold. All share kind "stone" so storage,
## saving and rendering treat them alike; `resource_id` tells them apart.
static func create_deposit(at_cell: Vector2i, deposit_id: String, ore_amount: int) -> ResourceNode:
	var node := ResourceNode.new()
	node.cell = at_cell
	node.kind = "stone"
	node.resource_id = deposit_id
	node.amount = ore_amount
	node.initial_amount = ore_amount
	return node


func is_depleted() -> bool:
	return amount <= 0


func harvest(requested: int) -> int:
	var actual: int = mini(maxi(0, requested), amount)
	if actual <= 0:
		return 0
	amount -= actual
	harvest_count += 1
	return actual


func refund(amount_to_refund: int, previous_harvest_count: int) -> void:
	amount = mini(initial_amount, amount + maxi(0, amount_to_refund))
	harvest_count = maxi(0, previous_harvest_count)


func serialize() -> Dictionary:
	return {
		"cell": [cell.x, cell.y],
		"kind": kind,
		"resource_id": resource_id,
		"amount": amount,
		"initial_amount": initial_amount,
		"harvest_count": harvest_count,
		"sapling": sapling,
	}


static func from_dictionary(data: Dictionary) -> ResourceNode:
	var node := ResourceNode.new()
	var raw_cell: Variant = data.get("cell", [0, 0])
	if typeof(raw_cell) == TYPE_ARRAY:
		var items: Array = raw_cell
		if items.size() >= 2:
			node.cell = Vector2i(int(items[0]), int(items[1]))
	node.kind = String(data.get("kind", "tree"))
	node.resource_id = String(data.get("resource_id", "wood"))
	node.initial_amount = maxi(0, int(data.get("initial_amount", 0)))
	node.amount = clampi(int(data.get("amount", 0)), 0, node.initial_amount)
	node.harvest_count = maxi(0, int(data.get("harvest_count", 0)))
	node.sapling = bool(data.get("sapling", false))
	return node
