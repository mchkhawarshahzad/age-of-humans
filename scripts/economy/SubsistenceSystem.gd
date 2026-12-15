class_name SubsistenceSystem
extends Node

## Consumes food once per in-game day using the centralized seasonal modifier.
## A food shortage reduces villager health through PopulationManager.

var resource_manager: ResourceManager = null
var population_manager: Node = null
var season_manager: SeasonManager = null
var calendar_manager: CalendarManager = null
var config: ConfigRepository = null
var _food_per_villager: int = 1
var _shortage_health_loss: float = 2.0


func setup(
	resources: ResourceManager,
	population: Node,
	seasons: SeasonManager,
	calendar: CalendarManager,
	game_config: ConfigRepository
) -> void:
	resource_manager = resources
	population_manager = population
	season_manager = seasons
	calendar_manager = calendar
	config = game_config
	_food_per_villager = maxi(0, config.get_int("economy.food_per_villager_per_day", 1))
	_shortage_health_loss = maxf(0.0, config.get_float("economy.food_shortage_health_loss", 2.0))


func on_day_passed(day: int, season_id: String, year: int) -> void:
	if resource_manager == null or population_manager == null or season_manager == null:
		return
	var population_count: int = int(population_manager.call("get_population_count"))
	var modifier: float = season_manager.get_modifier("food_consumption", 1.0)
	var needed: int = int(ceil(float(population_count * _food_per_villager) * modifier))
	if needed <= 0:
		return
	var total_days: int = calendar_manager.clock.total_days if calendar_manager != null else 0
	var source_id: String = "food:day:%d" % total_days
	if resource_manager.has_applied_source(source_id):
		return
	var available: int = resource_manager.get_quantity("food")
	var consumed: int = mini(needed, available)
	if consumed > 0:
		resource_manager.debit("food", consumed, source_id, "Daily food consumption")
	var shortage: int = needed - consumed
	if shortage > 0:
		population_manager.call("apply_food_shortage", shortage, _shortage_health_loss)
		EventBus.notify(
			"Food shortage: %d ration(s) missing." % shortage, GameEnums.NotificationKind.WARNING
		)
