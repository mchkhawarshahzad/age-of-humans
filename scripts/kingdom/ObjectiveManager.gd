class_name ObjectiveManager
extends RefCounted

## Tracks settlement objectives. Progress is always derived from the current
## resource inventory and completed buildings, so nothing here is saved and
## loading a settlement simply recomputes the list.

enum Kind { BUILDING_COUNT, RESOURCE_AMOUNT }

var resource_manager: ResourceManager = null
var building_manager: BuildingManager = null
var objectives: Array[Dictionary] = []
var _completed_ids: Dictionary = {}


func setup(resources: ResourceManager, buildings: BuildingManager) -> void:
	resource_manager = resources
	building_manager = buildings
	objectives = default_objectives()
	_completed_ids.clear()


static func default_objectives() -> Array[Dictionary]:
	return [
		{
			"id": "build_keep",
			"kind": Kind.BUILDING_COUNT,
			"target_id": "keep",
			"target": 1,
			"title": "Build a Keep",
			"title_key": "objective.build_keep",
		},
		{
			"id": "gather_food",
			"kind": Kind.RESOURCE_AMOUNT,
			"target_id": "rations",
			"target": 500,
			"title": "Gather {target} Food",
			"title_key": "objective.gather_food",
		},
		{
			"id": "build_farm",
			"kind": Kind.BUILDING_COUNT,
			"target_id": "farm",
			"target": 1,
			"title": "Build a Wheat Farm",
			"title_key": "objective.build_farm",
		},
		{
			"id": "build_mill",
			"kind": Kind.BUILDING_COUNT,
			"target_id": "mill",
			"target": 1,
			"title": "Build a Flour Mill",
			"title_key": "objective.build_mill",
		},
		{
			"id": "build_houses",
			"kind": Kind.BUILDING_COUNT,
			"target_id": "house",
			"target": 3,
			"title": "Build {target} Houses",
			"title_key": "objective.build_houses",
		},
		{
			"id": "stockpile_wood",
			"kind": Kind.RESOURCE_AMOUNT,
			"target_id": "wood",
			"target": 300,
			"title": "Stockpile {target} Wood",
			"title_key": "objective.stockpile_wood",
		},
		{
			"id": "build_woodcutter",
			"kind": Kind.BUILDING_COUNT,
			"target_id": "woodcutter",
			"target": 1,
			"title": "Build a Woodcutter Camp",
			"title_key": "objective.build_woodcutter",
		},
		{
			"id": "build_storage",
			"kind": Kind.BUILDING_COUNT,
			"target_id": "storage",
			"target": 1,
			"title": "Build a Storehouse",
			"title_key": "objective.build_storage",
		},
		{
			"id": "build_granary",
			"kind": Kind.BUILDING_COUNT,
			"target_id": "granary",
			"target": 1,
			"title": "Build a Granary",
			"title_key": "objective.build_granary",
		},
		{
			"id": "build_bakery",
			"kind": Kind.BUILDING_COUNT,
			"target_id": "bakery",
			"target": 1,
			"title": "Build a Bakery",
			"title_key": "objective.build_bakery",
		},
		{
			"id": "build_barracks",
			"kind": Kind.BUILDING_COUNT,
			"target_id": "barracks",
			"target": 1,
			"title": "Build a Barracks",
			"title_key": "objective.build_barracks",
		},
		{
			"id": "build_tower",
			"kind": Kind.BUILDING_COUNT,
			"target_id": "tower",
			"target": 1,
			"title": "Build a Watch Tower",
			"title_key": "objective.build_tower",
		},
		{
			"id": "build_market",
			"kind": Kind.BUILDING_COUNT,
			"target_id": "market",
			"target": 1,
			"title": "Open a Market",
			"title_key": "objective.build_market",
		},
		{
			"id": "build_dock",
			"kind": Kind.BUILDING_COUNT,
			"target_id": "dock",
			"target": 1,
			"title": "Build a Dock",
			"title_key": "objective.build_dock",
		},
		{
			"id": "build_tavern",
			"kind": Kind.BUILDING_COUNT,
			"target_id": "tavern",
			"target": 1,
			"title": "Build a Tavern",
			"title_key": "objective.build_tavern",
		},
	]


func get_progress(objective: Dictionary) -> int:
	var target_id: String = String(objective.get("target_id", ""))
	match int(objective.get("kind", Kind.BUILDING_COUNT)):
		Kind.BUILDING_COUNT:
			if building_manager == null:
				return 0
			var count: int = 0
			for instance: BuildingInstance in building_manager.get_all():
				if instance.definition_id == target_id and instance.is_complete():
					count += 1
			return count
		Kind.RESOURCE_AMOUNT:
			if resource_manager == null:
				return 0
			# "rations" counts raw food plus bread at its ration value.
			if target_id == "rations":
				return resource_manager.get_ration_total()
			return resource_manager.get_quantity(target_id)
	return 0


func is_complete(objective: Dictionary) -> bool:
	return get_progress(objective) >= int(objective.get("target", 1))


## Returns one entry per objective: id, title_key, title, target, progress,
## complete and whether the counter should be displayed (target > 1).
func get_snapshot() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for objective: Dictionary in objectives:
		var target: int = int(objective.get("target", 1))
		var progress: int = mini(get_progress(objective), target)
		result.append(
			{
				"id": String(objective["id"]),
				"title_key": String(objective.get("title_key", "")),
				"title": String(objective.get("title", "")),
				"target": target,
				"progress": progress,
				"complete": progress >= target,
				"show_counter": target > 1,
			}
		)
	return result


func get_completed_count() -> int:
	var count: int = 0
	for entry: Dictionary in get_snapshot():
		if bool(entry["complete"]):
			count += 1
	return count


## Returns ids that became complete since the previous call, so the HUD can
## announce each one exactly once.
func collect_newly_completed() -> Array[String]:
	var fresh: Array[String] = []
	for entry: Dictionary in get_snapshot():
		var id: String = String(entry["id"])
		if bool(entry["complete"]) and not _completed_ids.has(id):
			_completed_ids[id] = true
			fresh.append(id)
	return fresh


## Marks already-complete objectives as announced without reporting them.
func mark_current_as_announced() -> void:
	collect_newly_completed()


func find_title(objective_id: String) -> String:
	for objective: Dictionary in objectives:
		if String(objective["id"]) == objective_id:
			return String(objective.get("title", objective_id))
	return objective_id
