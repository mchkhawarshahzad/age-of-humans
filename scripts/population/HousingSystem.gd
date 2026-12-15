class_name HousingSystem
extends RefCounted

## Derives housing capacity from completed buildings and applies a small,
## data-driven morale effect on day boundaries. It owns no population state.

var config: ConfigRepository = null
var population_manager: PopulationManager = null
var building_manager: BuildingManager = null
var enabled: bool = true
var morale_bonus: float = 0.5
var penalty_per_missing_bed: float = 1.5


func setup(
	game_config: ConfigRepository, population: PopulationManager, buildings: BuildingManager
) -> void:
	config = game_config
	population_manager = population
	building_manager = buildings
	enabled = config.get_bool("population.housing_morale_enabled", true)
	morale_bonus = config.get_float("population.housing_morale_bonus_per_day", 0.5)
	penalty_per_missing_bed = config.get_float(
		"population.overcrowding_morale_penalty_per_missing_bed", 1.5
	)


func get_capacity() -> int:
	return building_manager.get_total_housing_capacity() if building_manager != null else 0


func get_snapshot() -> Dictionary:
	var capacity: int = get_capacity()
	var population_count: int = (
		population_manager.get_population_count() if population_manager != null else 0
	)
	return {
		"capacity": capacity,
		"population": population_count,
		"surplus": capacity - population_count,
		"overcrowded": population_count > capacity,
	}


func calculate_morale_delta_for(capacity: int, population_count: int) -> float:
	var missing_beds: int = maxi(0, population_count - capacity)
	if missing_beds > 0:
		return -penalty_per_missing_bed * float(missing_beds)
	return morale_bonus


func calculate_morale_delta() -> float:
	var snapshot: Dictionary = get_snapshot()
	return calculate_morale_delta_for(int(snapshot["capacity"]), int(snapshot["population"]))


func on_day_passed(_day: int, _season_id: String, _year: int) -> void:
	apply_morale()


func apply_morale() -> void:
	if not enabled or population_manager == null:
		return
	population_manager.apply_housing_morale(calculate_morale_delta())
