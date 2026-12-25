class_name VillagerTask
extends Resource

## A single villager assignment. Task progress is runtime state and is saved.

const MINING: int = 7001  ## `target_id` of a GATHER task that mines a deposit by hand instead of felling a tree

@export var villager_id: int = -1
@export var type: int = GameEnums.TaskType.NONE
@export var label: String = "Idle"
@export var target_cell: Vector2i = Vector2i(-1, -1)
@export var target_id: int = -1
@export var destination: Vector2 = Vector2.ZERO
@export var work_accumulator: float = 0.0
@export var harvest_cycle: int = 0
@export ## Set when the path finder could not find a way to the destination and the walk was abandoned.
var unreachable: bool = false
var completed: bool = false


static func idle(villager: int = -1) -> VillagerTask:
	var task := VillagerTask.new()
	task.villager_id = villager
	task.type = GameEnums.TaskType.NONE
	task.label = "Idle"
	return task


static func move(villager: int, new_destination: Vector2) -> VillagerTask:
	var task := VillagerTask.new()
	task.villager_id = villager
	task.type = GameEnums.TaskType.MOVE
	task.label = "Moving to destination"
	task.destination = new_destination
	return task


static func deliver(villager: int, storage_id: int, drop_position: Vector2) -> VillagerTask:
	var task := VillagerTask.new()
	task.villager_id = villager
	task.type = GameEnums.TaskType.DELIVER
	task.label = "Carrying goods to storage"
	task.target_id = storage_id
	task.destination = drop_position
	return task


static func gather(villager: int, cell: Vector2i, work_position: Vector2) -> VillagerTask:
	var task := VillagerTask.new()
	task.villager_id = villager
	task.type = GameEnums.TaskType.GATHER
	task.label = "Gathering wood"
	task.target_cell = cell
	task.destination = work_position
	return task


static func mine(villager: int, cell: Vector2i, work_position: Vector2) -> VillagerTask:
	var task := gather(villager, cell, work_position)
	task.label = "Mining"
	task.target_id = MINING
	return task


static func build(
	villager: int, building_id: int, cell: Vector2i, work_position: Vector2
) -> VillagerTask:
	var task := VillagerTask.new()
	task.villager_id = villager
	task.type = GameEnums.TaskType.BUILD
	task.label = "Constructing building"
	task.target_id = building_id
	task.target_cell = cell
	task.destination = work_position
	return task


func serialize() -> Dictionary:
	return {
		"villager_id": villager_id,
		"type": type,
		"label": label,
		"target_cell": [target_cell.x, target_cell.y],
		"target_id": target_id,
		"destination": [destination.x, destination.y],
		"work_accumulator": work_accumulator,
		"harvest_cycle": harvest_cycle,
		"completed": completed,
	}


static func from_dictionary(data: Dictionary) -> VillagerTask:
	var task := VillagerTask.new()
	task.villager_id = int(data.get("villager_id", -1))
	task.type = clampi(int(data.get("type", GameEnums.TaskType.NONE)), 0, 4)
	task.label = String(data.get("label", "Idle"))
	var raw_cell: Variant = data.get("target_cell", [-1, -1])
	if typeof(raw_cell) == TYPE_ARRAY:
		var cell_items: Array = raw_cell
		if cell_items.size() >= 2:
			task.target_cell = Vector2i(int(cell_items[0]), int(cell_items[1]))
	task.target_id = int(data.get("target_id", -1))
	var raw_destination: Variant = data.get("destination", [0, 0])
	if typeof(raw_destination) == TYPE_ARRAY:
		var destination_items: Array = raw_destination
		if destination_items.size() >= 2:
			task.destination = Vector2(float(destination_items[0]), float(destination_items[1]))
	task.work_accumulator = maxf(0.0, float(data.get("work_accumulator", 0.0)))
	task.harvest_cycle = maxi(0, int(data.get("harvest_cycle", 0)))
	task.completed = bool(data.get("completed", false))
	return task
