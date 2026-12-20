class_name VillagerStatus
extends RefCounted

## The single place that decides what a villager is doing right now. Everything that shows or
## reports a villager's task (selection panel, workplace worker lists) reads `describe()`; nothing
## guesses from the task *type* alone, which is how stone miners used to read "Gathering wood".
##
## Separate facts, never merged: profession (assigned job), activity (what the body is doing),
## target, resource and carried load.

const NEUTRAL_PROFESSION: String = "villager"
## Professions that are not tied to whatever the villager is doing at the moment.
const FIXED_PROFESSIONS: Array[String] = ["soldier", "builder", "child", "elder"]
const MINER_OF: Dictionary = {"stone": "stone_miner", "iron": "iron_miner", "gold": "gold_miner"}

## code -> English fallback ({resource} is filled in); translations live under "status.<code>".
const TEXT: Dictionary = {
	"idle": "Idle",
	"walking": "Walking",
	"walking_to_work": "Walking to work: {target}",
	"wood_cutting": "Wood Cutting",
	"mining_stone": "Stone Mining",
	"mining_iron": "Iron Mining",
	"mining_gold": "Gold Mining",
	"hunting": "Hunting",
	"fishing": "Fishing",
	"farming": "Farming",
	"gathering_apples": "Gathering Apples",
	"herding": "Tending Livestock",
	"milling_flour": "Milling Flour",
	"baking_bread": "Baking Bread",
	"crafting_tools": "Crafting Tools",
	"crafting_weapons": "Crafting Weapons",
	"trading": "Trading at the Market",
	"processing": "Processing Resources",
	"working_at_workplace": "Working at Assigned Workplace",
	"constructing": "Constructing Building",
	"repairing": "Repairing Building",
	"transporting": "Transporting {resource}",
	"delivering": "Delivering {resource}",
	"returning_to_storage": "Returning to Storage",
	"garrisoned": "Garrisoned",
	"following_orders": "Following Orders",
	"walking_to_fire": "Walking to the Fire",
	"resting_at_fire": "Resting at the Fire",
	"sitting_at_fire": "Sitting by the Fire",
	"talking_at_fire": "Talking by the Fire",
	"going_to_eat": "Going to Eat",
	"eating": "Eating",
	"going_to_drink": "Going to Drink",
	"drinking": "Drinking",
	"carrying_water": "Carrying Water Home",
	"going_to_bed": "Going Home to Sleep",
	"sleeping": "Sleeping",
	"waking_up": "Waking Up",
}
const LIFE_CODE: Dictionary = {
	"to_fire": "walking_to_fire", "at_fire": "resting_at_fire", "to_eat": "going_to_eat", "eating": "eating",
	"to_drink": "going_to_drink", "drinking": "drinking", "to_store_water": "carrying_water",
	"to_bed": "going_to_bed", "sleeping": "sleeping", "waking": "waking_up",
}

## What a workplace's output is called as an activity.
const OUTPUT_CODE: Dictionary = {
	"wood": "wood_cutting", "stone": "mining_stone", "iron": "mining_iron", "gold": "mining_gold",
	"meat": "herding", "fish": "fishing", "wheat": "farming", "apples": "gathering_apples",
	"flour": "milling_flour", "bread": "baking_bread", "tools": "crafting_tools", "weapons": "crafting_weapons",
}


## Returns {code, text, resource, target, carried_resource, carried_amount, profession_id}.
static func describe(data: VillagerData, population: PopulationManager) -> Dictionary:
	var result: Dictionary = {"code": "idle", "resource": "", "target": "", "carried_resource": "", "carried_amount": 0}
	if data == null:
		return _finish(result, data)
	var hauling: HaulingSystem = population.hauling
	if hauling != null:
		result["carried_resource"] = hauling.get_load_resource(data.id)
		result["carried_amount"] = hauling.get_load_amount(data.id)
	var task: VillagerTask = data.current_task
	var task_type: int = task.type if task != null else GameEnums.TaskType.NONE
	var work: Dictionary = _work_of_task(data, population)
	if data.activity == GameEnums.Activity.GARRISONED:
		result["code"] = "garrisoned"
	elif data.life_state != "" and LIFE_CODE.has(data.life_state):
		var life_code: String = String(LIFE_CODE[data.life_state])
		if data.life_state == "at_fire":
			life_code = {"sit": "sitting_at_fire", "talk": "talking_at_fire"}.get(data.pose, "resting_at_fire")
		result["code"] = life_code
	elif task_type == GameEnums.TaskType.DELIVER:
		result["code"] = "delivering" if str(result["carried_resource"]) != "" else "returning_to_storage"
		result["resource"] = String(result["carried_resource"])
	elif task_type == GameEnums.TaskType.GATHER or task_type == GameEnums.TaskType.BUILD:
		result["code"] = String(work["code"])
		result["resource"] = String(work["resource"])
		result["target"] = String(work["target"])
		if data.activity == GameEnums.Activity.MOVING:
			result["code"] = "walking_to_work"
			result["target"] = String(TEXT.get(String(work["code"]), ""))
	elif task_type == GameEnums.TaskType.MOVE:
		result["code"] = "following_orders" if data.profession_id == "soldier" else "walking"
	elif data.workplace_id >= 0:
		var code: String = _workplace_code(data, population)
		result["code"] = code
	else:
		result["code"] = "idle"
	# A villager carrying goods away from the job is hauling even if the task already moved on.
	if str(result["code"]) == "idle" and int(result["carried_amount"]) > 0 and hauling != null and hauling.is_hauling(data.id):
		result["code"] = "transporting"
		result["resource"] = String(result["carried_resource"])
	return _finish(result, data)


## The job a villager's current task is: wood cutting, mining a given ore, constructing, repairing.
static func _work_of_task(data: VillagerData, population: PopulationManager) -> Dictionary:
	var task: VillagerTask = data.current_task
	var none: Dictionary = {"code": "idle", "resource": "", "target": ""}
	if task == null:
		return none
	if task.type == GameEnums.TaskType.BUILD:
		var building: BuildingInstance = population.building_manager.get_instance(task.target_id) if population.building_manager != null else null
		var code: String = "repairing" if building != null and building.is_complete() else "constructing"
		return {"code": code, "resource": "", "target": building.definition_id if building != null else ""}
	if task.type != GameEnums.TaskType.GATHER:
		return none
	if task.target_id == VillagerTask.MINING:
		var node: ResourceNode = population.world_manager.get_stone_node(task.target_cell) if population.world_manager != null else null
		var ore: String = node.resource_id if node != null else _ore_of_profession(data.profession_id)
		return {"code": "mining_" + ore if TEXT.has("mining_" + ore) else "mining_stone", "resource": ore, "target": ore + " deposit"}
	return {"code": "wood_cutting", "resource": "wood", "target": "tree"}


static func _ore_of_profession(profession_id: String) -> String:
	for ore: String in MINER_OF:
		if MINER_OF[ore] == profession_id:
			return ore
	return "stone"


## A villager standing at an assigned workplace: named after what the workplace makes.
static func _workplace_code(data: VillagerData, population: PopulationManager) -> String:
	if population.workplace_system == null:
		return "working_at_workplace"
	var workplace: Dictionary = population.workplace_system.get_workplace(data.workplace_id)
	if workplace.is_empty():
		return "working_at_workplace"
	var definition: WorkplaceDefinition = population.workplace_system.get_definition(String(workplace.get("definition_id", "")))
	if definition == null:
		return "working_at_workplace"
	if definition.id == "market_trade":
		return "trading"
	if definition.id == "hunt_game":
		return "hunting"
	if definition.source_kind == "fishing":
		return "fishing"
	return String(OUTPUT_CODE.get(definition.output_id, "processing" if not definition.inputs.is_empty() else "working_at_workplace"))


## The profession to show: the real job, or - for a free villager - what they are doing right now.
static func display_profession(data: VillagerData, population: PopulationManager) -> String:
	if data == null:
		return NEUTRAL_PROFESSION
	if data.life_stage == GameEnums.LifeStage.CHILD:
		return "child"
	if data.life_stage == GameEnums.LifeStage.ELDER:
		return "elder"
	if data.workplace_id >= 0 or FIXED_PROFESSIONS.has(data.profession_id):
		return data.profession_id
	var task: VillagerTask = data.current_task
	if task != null and task.type == GameEnums.TaskType.GATHER:
		if task.target_id == VillagerTask.MINING:
			return String(MINER_OF.get(String(_work_of_task(data, population)["resource"]), "stone_miner"))
		return "woodcutter"
	if task != null and task.type == GameEnums.TaskType.BUILD:
		return "builder"
	return NEUTRAL_PROFESSION


static func _finish(result: Dictionary, data: VillagerData) -> Dictionary:
	var code: String = String(result["code"])
	var text: String = String(TEXT.get(code, "Idle"))
	var resource: String = String(result["resource"])
	text = text.replace("{resource}", resource.capitalize() if resource != "" else "Goods").replace("{target}", String(result["target"]))
	result["text"] = text
	return result
