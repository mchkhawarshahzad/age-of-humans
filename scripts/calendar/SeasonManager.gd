class_name SeasonManager
extends Node

## Owns the active season and publishes season_changed.
## Every modifier consumed by gameplay comes from SeasonalEffects here.

signal season_changed(season_id, year, day)

var definitions: Array[SeasonDefinition] = []
var effects: SeasonalEffects = null
var current_index: int = 0
var days_per_season: int = 30
var seasons_per_year: int = 4
var _has_synced: bool = false
var _config: ConfigRepository = null


func setup(season_definitions: Array[SeasonDefinition], config: ConfigRepository) -> bool:
	definitions = season_definitions
	_config = config
	days_per_season = maxi(1, config.get_int("calendar.days_per_season", 30))
	seasons_per_year = maxi(
		1, min(config.get_int("calendar.seasons_per_year", 4), definitions.size())
	)
	effects = SeasonalEffects.new()
	_has_synced = false
	if definitions.is_empty():
		push_error("SeasonManager: no season definitions loaded.")
		return false
	effects.setup(definitions[0], _config)
	return true


func sync_to_calendar(
	total_days: int, year: int, day: int, emit_events: bool = true, force: bool = false
) -> void:
	if definitions.is_empty() or effects == null:
		return
	var year_length: int = days_per_season * seasons_per_year
	var day_of_year: int = total_days % year_length
	var index: int = clampi(day_of_year / days_per_season, 0, seasons_per_year - 1)
	var changed: bool = index != current_index
	current_index = index
	if changed or force or not _has_synced:
		effects.setup(definitions[index], _config)
		_has_synced = true
		if emit_events:
			season_changed.emit(definitions[index].id, year, day)
			EventBus.season_changed.emit(definitions[index].id, year)


func get_season_id() -> String:
	if effects == null:
		return "spring"
	return effects.season_id


func get_season_name() -> String:
	if effects == null:
		return "Spring"
	return effects.season_name


func get_tint() -> Color:
	if effects == null:
		return Color.WHITE
	return effects.tint


func get_modifier(key: String, default_value: float = 1.0) -> float:
	if effects == null:
		return default_value
	return effects.get_modifier(key, default_value)


func get_effects() -> SeasonalEffects:
	return effects


func serialize() -> Dictionary:
	return {"season_id": get_season_id(), "current_index": current_index}
