class_name SubsistenceSystem
extends Node

## Consumes food once per in-game day using the centralized seasonal modifier.
## A food shortage reduces villager health through PopulationManager.

var resource_manager: ResourceManager = null
var population_manager: Node = null
var season_manager: SeasonManager = null
var calendar_manager: CalendarManager = null
var config: ConfigRepository = null
var _food_per_villager: float = 1.0
var _hunger_carry: float = 0.0
var ration_factor: float = 1.0
## Set by DailyLifeSystem: how many of `needed` rations were already eaten at visible meals today.
var prepaid_hook: Callable = Callable()
var shortage_today: bool = false
## Foods the player has stopped villagers from eating (resource id -> true).
var stopped_foods: Dictionary = {}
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
	_food_per_villager = maxf(0.0, config.get_float("economy.food_per_villager_per_day", 1.0))
	_shortage_health_loss = maxf(0.0, config.get_float("economy.food_shortage_health_loss", 2.0))


func is_eating(resource_id: String) -> bool:
	return not stopped_foods.has(resource_id)


func set_eating(resource_id: String, eating: bool) -> void:
	if eating:
		stopped_foods.erase(resource_id)
	else:
		stopped_foods[resource_id] = true


func set_food_rate(rations_per_villager_per_day: float) -> float:
	var previous: float = _food_per_villager
	_food_per_villager = maxf(0.0, rations_per_villager_per_day)
	_hunger_carry = 0.0
	return previous


## Rations the settlement eats per day at the current population and season.
func daily_demand() -> float:
	if population_manager == null or season_manager == null:
		return 0.0
	var count: int = int(population_manager.call("get_population_count"))
	return float(count) * _food_per_villager * season_manager.get_modifier("food_consumption", 1.0) * ration_factor


func on_day_passed(day: int, season_id: String, year: int) -> void:
	if resource_manager == null or population_manager == null or season_manager == null:
		return
	var population_count: int = int(population_manager.call("get_population_count"))
	var modifier: float = season_manager.get_modifier("food_consumption", 1.0)
	# Fractional appetite accumulates until a whole ration is due.
	_hunger_carry += float(population_count) * _food_per_villager * modifier * ration_factor
	var needed: int = int(floor(_hunger_carry + 0.0001))
	_hunger_carry -= float(needed)
	if prepaid_hook.is_valid() and needed > 0:
		needed = maxi(0, needed - int(prepaid_hook.call(needed)))
	shortage_today = false
	if needed <= 0:
		return
	var total_days: int = calendar_manager.clock.total_days if calendar_manager != null else 0
	var source_id: String = "food:day:%d" % total_days
	if (
		resource_manager.has_applied_source(source_id)
		or resource_manager.has_applied_source(source_id + ":bread")
		or resource_manager.has_applied_source(source_id + ":meat")
		or resource_manager.has_applied_source(source_id + ":apples")
		or resource_manager.has_applied_source(source_id + ":fish")
	):
		return
	# Eat bread first, then raw food; each resource is debited atomically.
	var remaining: int = needed
	for resource_id: String in ResourceManager.RATION_ORDER:
		if remaining <= 0:
			break
		if stopped_foods.has(resource_id):
			continue
		var value: int = maxi(1, int(ResourceManager.RATION_VALUES.get(resource_id, 1)))
		var units: int = mini(
			resource_manager.get_quantity(resource_id), int(ceil(float(remaining) / float(value)))
		)
		if units <= 0:
			continue
		var unit_source: String = source_id if resource_id == "food" else source_id + ":" + resource_id
		if resource_manager.debit(resource_id, units, unit_source, "Daily food consumption"):
			remaining -= units * value
	var shortage: int = maxi(0, remaining)
	shortage_today = shortage > 0
	if shortage > 0:
		population_manager.call("apply_food_shortage", shortage, _shortage_health_loss)
		EventBus.notify(
			Tx.t("Food shortage: %d ration(s) missing.") % shortage, GameEnums.NotificationKind.WARNING
		)
