class_name CalendarManager
extends Node

## Converts real simulation seconds into deterministic in-game days and years.

signal day_passed(day, season_id, year)

var clock: GameClock = null
var season_manager: SeasonManager = null
var days_per_season: int = 30
var seasons_per_year: int = 4
var start_year: int = 1
var config_for_reset: ConfigRepository = null


func setup(game_clock: GameClock, seasons: SeasonManager, config: ConfigRepository) -> bool:
	clock = game_clock
	season_manager = seasons
	config_for_reset = config
	days_per_season = maxi(1, config.get_int("calendar.days_per_season", 30))
	seasons_per_year = maxi(1, config.get_int("calendar.seasons_per_year", 4))
	start_year = maxi(1, config.get_int("calendar.start_year", 1))
	clock.setup(config.get_float("calendar.seconds_per_day", 24.0))
	clock.advance_days(_initial_total_days(config))
	var state: Dictionary = derive(clock.total_days)
	season_manager.sync_to_calendar(
		clock.total_days, int(state["year"]), int(state["day"]), true, true
	)
	return true


func _initial_total_days(config: ConfigRepository) -> int:
	var start_season: String = config.get_string("calendar.start_season", "spring")
	var season_index: int = 0
	if season_manager != null:
		for i: int in range(season_manager.definitions.size()):
			if season_manager.definitions[i].id == start_season:
				season_index = i
				break
	var start_day: int = clampi(config.get_int("calendar.start_day", 1), 1, days_per_season)
	return season_index * days_per_season + (start_day - 1)


func reset() -> void:
	if clock == null or season_manager == null:
		return
	clock.setup(clock.seconds_per_day)
	clock.advance_days(_initial_total_days(config_for_reset))
	var state: Dictionary = derive(clock.total_days)
	season_manager.sync_to_calendar(
		clock.total_days, int(state["year"]), int(state["day"]), true, true
	)


## Starts the game on a chosen season (empty keeps the configured one), at a chosen time of day
## (0 midnight, 0.25 sunrise, 0.5 noon, 0.75 sunset; negative keeps the start of the day).
func start_at(season_id: String, day_progress: float) -> void:
	if clock == null or season_manager == null:
		return
	var total: int = clock.total_days
	if season_id != "":
		for i: int in range(season_manager.definitions.size()):
			if season_manager.definitions[i].id == season_id:
				total = i * days_per_season
				break
	var progress: float = clock.get_day_progress() if day_progress < 0.0 else clampf(day_progress, 0.0, 0.99)
	clock.restore(total, progress)
	var state: Dictionary = derive(clock.total_days)
	season_manager.sync_to_calendar(clock.total_days, int(state["year"]), int(state["day"]), true, true)


func on_simulation_tick(step: float) -> void:
	if clock == null:
		return
	var elapsed_days: int = clock.advance(step)
	for _i: int in range(elapsed_days):
		_handle_new_day()


## Deterministic helper used by tests; skips fractional day time.
func advance_days(days: int) -> void:
	if clock == null:
		return
	clock.advance_days(days)
	for _i: int in range(maxi(0, days)):
		_handle_new_day()


func _handle_new_day() -> void:
	var state: Dictionary = derive(clock.total_days)
	var year: int = int(state["year"])
	var day: int = int(state["day"])
	season_manager.sync_to_calendar(clock.total_days, year, day)
	day_passed.emit(day, season_manager.get_season_id(), year)
	EventBus.day_passed.emit(day, season_manager.get_season_id(), year)


func derive(total_days: int) -> Dictionary:
	var year_length: int = days_per_season * seasons_per_year
	var year: int = start_year + int(total_days / year_length)
	var day_of_year: int = total_days % year_length
	var season_index: int = int(day_of_year / days_per_season)
	var day: int = (day_of_year % days_per_season) + 1
	var season_id: String = "spring"
	if season_manager != null and season_index < season_manager.definitions.size():
		season_id = season_manager.definitions[season_index].id
	return {"year": year, "season_index": season_index, "season": season_id, "day": day}


func get_snapshot() -> Dictionary:
	var state: Dictionary = derive(clock.total_days)
	state["total_days"] = clock.total_days
	state["day_progress"] = clock.get_day_progress()
	state["season_name"] = season_manager.get_season_name()
	return state


func serialize() -> Dictionary:
	var snapshot: Dictionary = get_snapshot()
	return {
		"total_days": int(snapshot["total_days"]),
		"day_progress": float(snapshot["day_progress"]),
		"year": int(snapshot["year"]),
		"season": String(snapshot["season"]),
		"day": int(snapshot["day"]),
	}


func restore(state: Dictionary) -> bool:
	if clock == null or season_manager == null:
		return false
	var total_days: int = int(state.get("total_days", 0))
	var day_progress: float = float(state.get("day_progress", 0.0))
	if not clock.restore(total_days, day_progress):
		return false
	var derived: Dictionary = derive(clock.total_days)
	season_manager.sync_to_calendar(
		clock.total_days, int(derived["year"]), int(derived["day"]), true, true
	)
	return true
