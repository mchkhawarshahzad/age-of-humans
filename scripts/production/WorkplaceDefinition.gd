class_name WorkplaceDefinition
extends Resource

## Static blueprint for one building-linked production chain. Loaded from
## data/production/workplaces.json. Runtime progress lives in WorkplaceSystem.

@export var id: String = ""
@export var display_name: String = ""
@export var building_id: String = ""
@export var profession_id: String = ""
@export var source_kind: String = ""
# SeasonManager modifier that scales this workplace (farms use "agriculture").
@export var season_modifier: String = "production_speed"
@export var inputs: Dictionary = {}
@export var output_id: String = ""
@export var yield_amount: int = 1
@export var cycle_seconds: float = 10.0
@export var work_rate: float = 1.0
@export var max_workers: int = 1
# Hours in [0, 24]; start is inclusive and end exclusive. Missing fields in
# legacy definitions default to a full-day shift.
@export var shift_start_hour: float = 0.0
@export var shift_end_hour: float = 24.0
@export var enabled: bool = false


static func from_dictionary(data: Dictionary) -> WorkplaceDefinition:
	var definition := WorkplaceDefinition.new()
	definition.id = String(data.get("id", ""))
	definition.display_name = String(data.get("display_name", definition.id))
	definition.building_id = String(data.get("building_id", ""))
	definition.profession_id = String(data.get("profession_id", ""))
	definition.source_kind = String(data.get("source_kind", ""))
	definition.season_modifier = String(data.get("season_modifier", "production_speed"))
	definition.output_id = String(data.get("output_id", ""))
	definition.yield_amount = maxi(1, int(data.get("yield_amount", 1)))
	definition.cycle_seconds = maxf(0.1, float(data.get("cycle_seconds", 10.0)))
	definition.work_rate = maxf(0.0, float(data.get("work_rate", 1.0)))
	definition.max_workers = maxi(1, int(data.get("max_workers", 1)))
	definition.shift_start_hour = _read_hour(data.get("shift_start_hour", 0.0))
	definition.shift_end_hour = _read_hour(data.get("shift_end_hour", 24.0))
	definition.enabled = bool(data.get("enabled", false))
	var raw_inputs: Variant = data.get("inputs", {})
	if typeof(raw_inputs) == TYPE_DICTIONARY:
		var parsed_inputs: Dictionary = raw_inputs
		for resource_id: Variant in parsed_inputs.keys():
			var amount: int = maxi(0, int(parsed_inputs[resource_id]))
			if amount > 0:
				definition.inputs[String(resource_id)] = amount
	return definition


func is_valid() -> bool:
	return (
		enabled
		and not id.is_empty()
		and not building_id.is_empty()
		and not profession_id.is_empty()
		and (source_kind.is_empty() or source_kind == "stone" or source_kind == "trees" or source_kind == "game")
		and not output_id.is_empty()
		and not season_modifier.is_empty()
		and yield_amount > 0
		and cycle_seconds > 0.0
		and is_finite(shift_start_hour)
		and is_finite(shift_end_hour)
		and shift_start_hour >= 0.0
		and shift_start_hour < 24.0
		and shift_end_hour >= 0.0
		and shift_end_hour <= 24.0
		and shift_start_hour != shift_end_hour
	)


static func _read_hour(value: Variant) -> float:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return -1.0
	return float(value)


func is_on_shift(day_progress: float) -> bool:
	if not is_valid() or not is_finite(day_progress):
		return false
	var hour: float = fposmod(day_progress, 1.0) * 24.0
	if shift_start_hour < shift_end_hour:
		return hour >= shift_start_hour and hour < shift_end_hour
	return hour >= shift_start_hour or hour < shift_end_hour


func work_seconds(start_day_progress: float, elapsed: float, seconds_per_day: float) -> float:
	if (
		not is_valid()
		or not is_finite(start_day_progress)
		or not is_finite(elapsed)
		or not is_finite(seconds_per_day)
		or elapsed <= 0.0
		or seconds_per_day <= 0.0
	):
		return 0.0
	var start: float = fposmod(start_day_progress, 1.0)
	var finish: float = start + elapsed / seconds_per_day
	return maxf(0.0, (_work_days_until(finish) - _work_days_until(start)) * seconds_per_day)


func _work_days_until(day_time: float) -> float:
	var start: float = shift_start_hour / 24.0
	var finish: float = shift_end_hour / 24.0
	var whole_days: float = floor(day_time)
	var remainder: float = day_time - whole_days
	if start < finish:
		return whole_days * (finish - start) + clampf(remainder - start, 0.0, finish - start)
	# An overnight shift spans [start, 1) and [0, finish).
	return (
		whole_days * (1.0 - start + finish) + minf(remainder, finish) + maxf(0.0, remainder - start)
	)


func get_inputs() -> Dictionary:
	return inputs.duplicate(true)


func has_inventory_inputs() -> bool:
	return not inputs.is_empty()
