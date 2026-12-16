class_name TerrainDefinition
extends Resource

## Static terrain type. Terrain artwork colors are placeholder, original palette.

@export var id: String = ""
@export var enum_value: int = 0
@export var display_name: String = ""
@export var walkable: bool = true
@export var color: Color = Color.WHITE
@export var build_as: String = ""
@export var move_factor: float = 1.0
@export var farm_yield: float = 1.0
@export var mine_yield: float = 1.0


static func from_dictionary(data: Dictionary) -> TerrainDefinition:
	var definition := TerrainDefinition.new()
	definition.id = String(data.get("id", ""))
	definition.enum_value = int(data.get("enum_value", 0))
	definition.display_name = String(data.get("display_name", definition.id))
	definition.walkable = bool(data.get("walkable", true))
	definition.build_as = String(data.get("build_as", definition.id))
	definition.move_factor = clampf(float(data.get("move_factor", 1.0)), 0.1, 3.0)
	definition.farm_yield = maxf(0.0, float(data.get("farm_yield", 1.0)))
	definition.mine_yield = maxf(0.0, float(data.get("mine_yield", 1.0)))
	var color_text: String = String(data.get("color", "#ffffff"))
	definition.color = Color.html(color_text) if Color.html_is_valid(color_text) else Color.WHITE
	return definition


func is_valid() -> bool:
	return not id.is_empty()
