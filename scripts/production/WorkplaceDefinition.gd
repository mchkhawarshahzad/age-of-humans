class_name WorkplaceDefinition
extends Resource

## Static blueprint for one building-linked production chain. Loaded from
## data/production/workplaces.json. Runtime progress lives in WorkplaceSystem.

@export var id: String = ""
@export var display_name: String = ""
@export var building_id: String = ""
@export var profession_id: String = ""
@export var source_kind: String = ""
@export var inputs: Dictionary = {}
@export var output_id: String = ""
@export var yield_amount: int = 1
@export var cycle_seconds: float = 10.0
@export var work_rate: float = 1.0
@export var max_workers: int = 1
@export var enabled: bool = false


static func from_dictionary(data: Dictionary) -> WorkplaceDefinition:
	var definition := WorkplaceDefinition.new()
	definition.id = String(data.get("id", ""))
	definition.display_name = String(data.get("display_name", definition.id))
	definition.building_id = String(data.get("building_id", ""))
	definition.profession_id = String(data.get("profession_id", ""))
	definition.source_kind = String(data.get("source_kind", ""))
	definition.output_id = String(data.get("output_id", ""))
	definition.yield_amount = maxi(1, int(data.get("yield_amount", 1)))
	definition.cycle_seconds = maxf(0.1, float(data.get("cycle_seconds", 10.0)))
	definition.work_rate = maxf(0.0, float(data.get("work_rate", 1.0)))
	definition.max_workers = maxi(1, int(data.get("max_workers", 1)))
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
		and (source_kind.is_empty() or source_kind == "stone")
		and not output_id.is_empty()
		and yield_amount > 0
		and cycle_seconds > 0.0
	)


func get_inputs() -> Dictionary:
	return inputs.duplicate(true)


func has_inventory_inputs() -> bool:
	return not inputs.is_empty()
