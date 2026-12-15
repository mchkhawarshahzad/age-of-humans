class_name SeasonalEffects
extends RefCounted

## The single mechanism through which gameplay systems read season modifiers.
## Systems must not implement their own season-specific calculations.

var season_id: String = "spring"
var season_name: String = "Spring"
var tint: Color = Color.WHITE
var _modifiers: Dictionary = {}


func setup(definition: SeasonDefinition, config: ConfigRepository) -> void:
	season_id = definition.id
	season_name = definition.display_name
	tint = definition.tint
	_modifiers = definition.modifiers.duplicate(true)
	# Winter cold pressure is configurable; other seasons use their data value.
	if definition.id == "winter":
		_modifiers["warmth_loss"] = config.get_float("population.warmth_winter_loss_per_day", 3.0)


func get_modifier(key: String, default_value: float = 1.0) -> float:
	var value: Variant = _modifiers.get(key, default_value)
	if typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT:
		return float(value)
	return default_value


func has_modifier(key: String) -> bool:
	return _modifiers.has(key)


func snapshot() -> Dictionary:
	return {
		"season_id": season_id,
		"season_name": season_name,
		"tint": tint.to_html(),
		"modifiers": _modifiers.duplicate(true),
	}
