class_name TerrainDefinition
extends Resource

## Static terrain type. Terrain artwork colors are placeholder, original palette.

@export var id: String = ""
@export var enum_value: int = 0
@export var display_name: String = ""
@export var walkable: bool = true
@export var color: Color = Color.WHITE


static func from_dictionary(data: Dictionary) -> TerrainDefinition:
	var definition := TerrainDefinition.new()
	definition.id = String(data.get("id", ""))
	definition.enum_value = int(data.get("enum_value", 0))
	definition.display_name = String(data.get("display_name", definition.id))
	definition.walkable = bool(data.get("walkable", true))
	var color_text: String = String(data.get("color", "#ffffff"))
	definition.color = Color.html(color_text) if Color.html_is_valid(color_text) else Color.WHITE
	return definition


func is_valid() -> bool:
	return not id.is_empty()
