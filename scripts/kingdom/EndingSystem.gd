class_name EndingSystem
extends RefCounted

## Win and lose conditions, checked once per day.
## Victory: enough villagers and enough raid waves repelled, with no raiders left.
## Defeat: the settlement has no villagers left.

var raid_system: RaidSystem = null
var population_manager: PopulationManager = null
var military_system: MilitarySystem = null
var victory_population: int = 40
var victory_waves: int = 3
## True while a rival lord exists: victory comes from destroying its fortress.
var rival_mode: bool = false
var ended: bool = false
var victory: bool = false
var dismissed: bool = false
var days: int = 0
## Optional callable returning extra end-screen statistics.
var extra_provider: Callable = Callable()


func setup(config: ConfigRepository, raids: RaidSystem, population: PopulationManager, military: MilitarySystem) -> void:
	raid_system = raids
	population_manager = population
	military_system = military
	victory_population = maxi(1, config.get_int("ending.victory_population", 40))
	victory_waves = maxi(0, config.get_int("ending.victory_waves", 3))
	reset()


func reset() -> void:
	ended = false
	victory = false
	dismissed = false
	days = 0


func progress() -> Dictionary:
	var extra: Dictionary = extra_provider.call() if extra_provider.is_valid() else {}
	var base: Dictionary = {
		"population": population_manager.get_population_count() if population_manager != null else 0,
		"population_goal": victory_population,
		"waves": raid_system.wave if raid_system != null else 0,
		"waves_goal": victory_waves,
		"days": days,
	}
	base.merge(extra, true)
	return base


func on_day_passed(_day: int, _season_id: String, _year: int) -> void:
	days += 1
	if ended or dismissed or population_manager == null:
		return
	var people: int = population_manager.get_population_count()
	if people <= 0 and days > 1:
		_finish(false)
		return
	var waves: int = raid_system.wave if raid_system != null else 0
	var raiders: int = military_system.get_enemy_count() if military_system != null else 0
	if not rival_mode and people >= victory_population and waves >= victory_waves and raiders == 0:
		_finish(true)


func declare_defeat() -> void:
	if not ended:
		_finish(false)


func declare_victory() -> void:
	if not ended:
		_finish(true)


func _finish(won: bool) -> void:
	ended = true
	victory = won
	EventBus.game_ended.emit(won, progress())
