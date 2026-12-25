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
var hauling: HaulingSystem = null
var research: ResearchSystem = null
var limits: ResourceLimits = null  ## the player's stock limits: gatherers stop when wood is at its limit
const SEARCH_RADIUS: int = 24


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
		if task.completed or task.target_id == VillagerTask.MINING:
			continue
		var cell: Vector2i = task.target_cell
		if not world_manager.has_tree(cell) or world_manager.get_tree_remaining(cell) <= 0:
			_continue_or_finish(task, cell)
			continue
		var data: VillagerData = population_manager.get_villager_data(task.villager_id)
		if data == null or data.activity != GameEnums.Activity.GATHERING:
			continue
		if limits != null and not limits.wants_more("wood"):
			_stop_for_limit(task.villager_id)
			continue
		task.work_accumulator += step * work_rate * (1.0 + (research.bonus("work_speed", "wood") if research != null else 0.0))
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
		_continue_or_finish(task, cell)
		return false
	var base_yield: int = maxi(1, config.get_int("world.tree_yield", 5))
	var seasonal_yield: int = maxi(
		1, int(round(float(base_yield) * season_manager.get_modifier("wood_yield", 1.0) * (1.0 + (research.bonus("yield", "wood") if research != null else 0.0))))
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
	if hauling != null and not hauling.instant:
		# The load is carried to storage; stock only grows on delivery.
		hauling.pick_up(task.villager_id, "wood", harvested)
		var sent: bool = false
		if hauling.get_load_amount(task.villager_id) >= HaulingSystem.CARRY_CAPACITY:
			sent = hauling.dispatch(
				task.villager_id, {"kind": "tree", "cell": [cell.x, cell.y]}
			)
		if not sent and world_manager.get_tree_remaining(cell) <= 0:
			_continue_or_finish(task, cell)
			return false
		return not sent
	if not resource_manager.credit("wood", harvested, source_id, "Woodcutting"):
		world_manager.refund_tree(cell, harvested, previous_harvest_count)
		EventBus.notify(
			Tx.t("Wood delivery rejected by inventory validation."), GameEnums.NotificationKind.ERROR
		)
		return false
	EventBus.resource_gained.emit("wood", harvested, "Woodcutting")
	if world_manager.get_tree_remaining(cell) <= 0:
		_continue_or_finish(task, cell)
		return false
	return true


## Wood is at its limit: hand over what is carried (if anything) and stand down.
func _stop_for_limit(villager_id: int) -> void:
	if (
		hauling != null
		and not hauling.instant
		and hauling.get_load_amount(villager_id) > 0
		and hauling.dispatch(villager_id, {"kind": "none"})
	):
		return
	population_manager.complete_task(villager_id)


## A finished tree sends the woodcutter to the nearest standing tree, one after
## another, until the player stops them or no tree is left in range.
func _continue_or_finish(task: VillagerTask, from_cell: Vector2i) -> void:
	var villager_id: int = task.villager_id
	var next_cell: Vector2i = find_nearest_tree(from_cell, SEARCH_RADIUS)
	if next_cell.x < 0 or population_manager.command_gather([villager_id], next_cell, true) <= 0:
		# No tree left in range: hand over whatever is being carried, then rest.
		if (
			hauling != null
			and not hauling.instant
			and hauling.get_load_amount(villager_id) > 0
			and hauling.dispatch(villager_id, {"kind": "none"})
		):
			return
		population_manager.complete_task(villager_id)


func find_nearest_tree(origin: Vector2i, max_radius: int) -> Vector2i:
	for radius: int in range(0, max_radius + 1):
		var best := Vector2i(-1, -1)
		var best_distance: float = INF
		for y: int in range(origin.y - radius, origin.y + radius + 1):
			for x: int in range(origin.x - radius, origin.x + radius + 1):
				if maxi(absi(x - origin.x), absi(y - origin.y)) != radius:
					continue
				var cell := Vector2i(x, y)
				if world_manager.has_tree(cell) and world_manager.get_tree_remaining(cell) > 0:
					var distance: float = Vector2(cell - origin).length()
					if distance < best_distance:
						best_distance = distance
						best = cell
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)
