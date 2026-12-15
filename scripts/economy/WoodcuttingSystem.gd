class_name WoodcuttingSystem
extends Node

## Central woodcutting production loop. It never mutates the inventory directly:
## each completed harvest goes through an atomic ResourceManager credit.

var world_manager: WorldManager = null
var population_manager: PopulationManager = null
var resource_manager: ResourceManager = null
var season_manager: SeasonManager = null
var config: ConfigRepository = null
var gather_interval: float = 2.5
var work_rate: float = 1.0


func setup(
	world: WorldManager,
	population: PopulationManager,
	resources: ResourceManager,
	seasons: SeasonManager,
	game_config: ConfigRepository,
	woodcutter: ProfessionDefinition
) -> void:
	world_manager = world
	population_manager = population
	resource_manager = resources
	season_manager = seasons
	config = game_config
	gather_interval = maxf(0.1, config.get_float("world.gather_interval_seconds", 2.5))
	work_rate = woodcutter.work_rate if woodcutter != null else 1.0


func on_simulation_tick(step: float) -> void:
	if world_manager == null or population_manager == null or resource_manager == null:
		return
	var tasks: Array[VillagerTask] = population_manager.get_active_tasks(GameEnums.TaskType.GATHER)
	for task: VillagerTask in tasks:
		if task.completed:
			continue
		var cell: Vector2i = task.target_cell
		if not world_manager.has_tree(cell) or world_manager.get_tree_remaining(cell) <= 0:
			population_manager.complete_task(task.villager_id)
			continue
		var data: VillagerData = population_manager.get_villager_data(task.villager_id)
		if data == null or data.activity != GameEnums.Activity.GATHERING:
			continue
		task.work_accumulator += step * work_rate
		var cycles: int = 0
		while task.work_accumulator >= gather_interval and cycles < 4:
			task.work_accumulator -= gather_interval
			cycles += 1
			task.harvest_cycle += 1
			if not _deliver_one_load(cell, task):
				break


func _deliver_one_load(cell: Vector2i, task: VillagerTask) -> bool:
	var remaining: int = world_manager.get_tree_remaining(cell)
	if remaining <= 0:
		population_manager.complete_task(task.villager_id)
		return false
	var base_yield: int = maxi(1, config.get_int("world.tree_yield", 5))
	var seasonal_yield: int = maxi(
		1, int(round(float(base_yield) * season_manager.get_modifier("wood_yield", 1.0)))
	)
	var space: int = resource_manager.get_space("wood")
	if space <= 0:
		# Storage is full: keep the tree intact and tell the player once.
		EventBus.storage_full.emit(ResourceManager.storage_group_of("wood"))
		return false
	var amount: int = mini(mini(seasonal_yield, remaining), space)
	var next_harvest: int = world_manager.get_tree_harvest_count(cell) + 1
	var source_id: String = "gather:%d,%d:%d" % [cell.x, cell.y, next_harvest]
	if resource_manager.has_applied_source(source_id):
		# A restored save may already contain this delivery. Never credit it twice.
		return true
	var previous_harvest_count: int = world_manager.get_tree_harvest_count(cell)
	var harvested: int = world_manager.harvest_tree(cell, amount)
	if harvested <= 0:
		return false
	if not resource_manager.credit("wood", harvested, source_id, "Woodcutting"):
		world_manager.refund_tree(cell, harvested, previous_harvest_count)
		EventBus.notify(
			"Wood delivery rejected by inventory validation.", GameEnums.NotificationKind.ERROR
		)
		return false
	EventBus.resource_gained.emit("wood", harvested, "Woodcutting")
	if world_manager.get_tree_remaining(cell) <= 0:
		population_manager.complete_task(task.villager_id)
		return false
	return true
