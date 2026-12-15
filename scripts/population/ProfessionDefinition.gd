class_name ProfessionDefinition
extends Resource

## Static profession definition. Only prototype_enabled professions have active tasks.

@export var id: String = ""
@export var display_name: String = ""
@export var work_rate: float = 1.0
@export var prototype_enabled: bool = false
@export var description: String = ""


static func from_dictionary(data: Dictionary) -> ProfessionDefinition:
	var definition := ProfessionDefinition.new()
	definition.id = String(data.get("id", ""))
	definition.display_name = String(data.get("display_name", definition.id))
	definition.work_rate = maxf(0.01, float(data.get("work_rate", 1.0)))
	definition.prototype_enabled = bool(data.get("prototype_enabled", false))
	definition.description = String(data.get("description", ""))
	return definition


func is_valid() -> bool:
	return not id.is_empty() and work_rate > 0.0
