class_name SmartCommand
extends RefCounted

## Decides what a right-click on the map means for the selected villagers,
## like a classic RTS: build a site, work a workplace, chop a tree, else move.

const MOVE: String = "move"
const BUILD: String = "build"
const WORK: String = "work"
const GATHER: String = "gather"
const TRAIN: String = "train"
const ATTACK: String = "attack"
const GARRISON: String = "garrison"


## Returns {"action": String, "building_id": int}. Pure lookup: it never
## changes game state, so it can be tested without issuing orders.
static func classify(
	cell: Vector2i,
	building_manager: BuildingManager,
	world_manager: WorldManager,
	workplace_system: WorkplaceSystem
) -> Dictionary:
	var instance: BuildingInstance = building_manager.get_at_cell(cell)
	if instance != null:
		if instance.state == GameEnums.BuildingState.UNDER_CONSTRUCTION:
			return {"action": BUILD, "building_id": instance.id}
		if instance.is_complete() and instance.definition_id == "barracks":
			return {"action": TRAIN, "building_id": instance.id}
		var definition: BuildingDefinition = building_manager.get_definition(instance.definition_id)
		if instance.is_complete() and definition != null and definition.garrison_capacity > 0 and instance.definition_id != "barracks":
			return {"action": GARRISON, "building_id": instance.id}
		if (
			instance.is_complete()
			and workplace_system != null
			and not workplace_system.get_workplace(instance.id).is_empty()
		):
			return {"action": WORK, "building_id": instance.id}
		return {"action": MOVE, "building_id": instance.id}
	if world_manager.has_tree(cell):
		return {"action": GATHER, "building_id": -1}
	return {"action": MOVE, "building_id": -1}
