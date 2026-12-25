class_name GrowthSystem
extends RefCounted

## Population growth: villagers can be trained at the keep for food, and
## settlers arrive on their own while there is free housing and enough food.

var config: ConfigRepository = null
var population_manager: PopulationManager = null
var building_manager: BuildingManager = null
var resource_manager: ResourceManager = null
var grid: GridManager = null
var train_food_cost: int = 50
var immigration_interval_days: int = 3
var rations_per_villager: int = 5
var _days_since_arrival: int = 0
var popularity: PopularitySystem = null
var min_popularity: float = 40.0
## Settlers walking in uninvited eat the food supply; off unless the player opts in.
var auto_immigration: bool = false


func setup(
	game_config: ConfigRepository,
	population: PopulationManager,
	buildings: BuildingManager,
	resources: ResourceManager,
	world_grid: GridManager
) -> void:
	config = game_config
	population_manager = population
	building_manager = buildings
	resource_manager = resources
	grid = world_grid
	train_food_cost = maxi(0, config.get_int("growth.train_food_cost", 50))
	immigration_interval_days = maxi(1, config.get_int("growth.immigration_interval_days", 3))
	rations_per_villager = maxi(0, config.get_int("growth.immigration_rations_per_villager", 5))
	min_popularity = config.get_float("growth.min_popularity", 40.0)
	auto_immigration = config.get_bool("growth.auto_immigration", false)


func reset() -> void:
	_days_since_arrival = 0


func get_free_housing() -> int:
	return building_manager.get_total_housing_capacity() - population_manager.get_population_count()


## Returns {"ok": bool, "reason": String}.
func can_train() -> Dictionary:
	if _find_keep() == null:
		return {"ok": false, "reason": Tx.t("A keep is needed to train villagers.")}
	if get_free_housing() <= 0:
		return {"ok": false, "reason": Tx.t("No free housing. Build more houses.")}
	if resource_manager.get_ration_total() < train_food_cost:
		return {"ok": false, "reason": Tx.t("Training a villager costs %d food.") % train_food_cost}
	return {"ok": true, "reason": ""}


func train_villager() -> Dictionary:
	var check: Dictionary = can_train()
	if not bool(check["ok"]):
		return check
	if not resource_manager.debit_rations(train_food_cost, "train_villager:%d" % Time.get_ticks_usec()):
		return {"ok": false, "reason": Tx.t("Training a villager costs %d food.") % train_food_cost}
	var id: int = _spawn_at_keep()
	return {"ok": id > 0, "reason": "" if id > 0 else "Could not place the villager.", "id": id}


## Settlers arrive every few days while there is a free bed and plenty of food.
func on_day_passed(_day: int, _season_id: String, _year: int) -> void:
	_days_since_arrival += 1
	if not auto_immigration:
		return
	var interval: int = immigration_interval_days
	if popularity != null:
		if popularity.popularity < min_popularity:
			return
		if popularity.popularity >= 75.0:
			interval = maxi(1, int(ceil(float(interval) / 2.0)))
	if _days_since_arrival < interval:
		return
	var population: int = population_manager.get_population_count()
	if get_free_housing() <= 0:
		return
	if resource_manager.get_ration_total() < (population + 1) * rations_per_villager:
		return
	if _spawn_at_keep() > 0:
		_days_since_arrival = 0
		EventBus.notify("A settler arrived at the settlement.", GameEnums.NotificationKind.SUCCESS)


func _spawn_at_keep() -> int:
	var keep: BuildingInstance = _find_keep()
	if keep == null:
		return -1
	var definition: BuildingDefinition = building_manager.get_definition(keep.definition_id)
	var footprint: Vector2i = keep.get_footprint(definition)
	var door_cell := Vector2i(keep.origin.x + footprint.x / 2, keep.origin.y + footprint.y + 1)
	var jitter: Vector2 = Vector2(float(population_manager.get_population_count() % 4) - 1.5, 0.0) * grid.cell_size * 0.6
	var id: int = population_manager.create_villager(keep.id, grid.cell_to_world(door_cell) + jitter)
	if id > 0:
		EventBus.notify("A new villager joined the settlement.", GameEnums.NotificationKind.SUCCESS)
	return id


func _find_keep() -> BuildingInstance:
	for instance: BuildingInstance in building_manager.get_all():
		if instance.definition_id == "keep" and instance.is_complete():
			return instance
	return null
