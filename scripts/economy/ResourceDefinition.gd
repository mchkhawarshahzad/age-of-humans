class_name ResourceDefinition
extends Resource

## Static definition of a stable resource ID. Runtime quantities live in ResourceManager.

@export var id: String = ""
@export var display_name: String = ""
@export var category: String = "raw"
@export var stack_limit: int = 99999
@export var prototype_enabled: bool = false


static func from_dictionary(data: Dictionary) -> ResourceDefinition:
	var definition := ResourceDefinition.new()
	definition.id = String(data.get("id", ""))
	definition.display_name = String(data.get("display_name", definition.id))
	definition.category = String(data.get("category", "raw"))
	definition.stack_limit = maxi(1, int(data.get("stack_limit", 99999)))
	definition.prototype_enabled = bool(data.get("prototype_enabled", false))
	return definition


func is_valid() -> bool:
	return not id.is_empty() and stack_limit > 0
