class_name BuildingDefinition
extends Resource

## Static building blueprint. Runtime progress/health live in BuildingInstance.

@export var id: String = ""
@export var display_name: String = ""
@export var category: String = "civic"
## Construction-panel category (see BuildCategories); empty falls back to a mapping of `category`.
@export var panel_category: String = ""
@export var footprint: Vector2i = Vector2i.ONE
@export var costs: Dictionary = {}
@export var construction_time: float = 0.0
@export var required_workers: int = 0
@export var allowed_terrain: Array[String] = []
@export var requires_shore: bool = false
## Stands on water (a bridge): every cell must be water, and it must reach out from land or another bridge.
@export var spans_water: bool = false
## "stone", "iron" or "gold": the building must stand beside that deposit.
@export var requires_deposit: String = ""
@export var visual_scene: String = ""
@export var housing_capacity: int = 0
@export var buildable: bool = false
# Extra storage this building adds when complete, by storage group
# ("materials", "food", "goods"); see ResourceManager.STORAGE_GROUPS.
@export var storage_capacity: Dictionary = {}
@export var description: String = ""
## Combat: structure points, tower fire, and whether friendly villagers can walk through.
@export var max_health: float = 100.0
## Villagers that can take shelter inside (keep, towers, barracks).
@export var garrison_capacity: int = 0
@export var attack_range: float = 0.0
@export var attack_damage: float = 0.0
@export var attack_cooldown: float = 1.2
@export var passable: bool = false
## Civilization age (see AgeSystem) needed before this can be built; 0 = from the start.
@export var min_age: int = 0
## Technology that must be researched before this can be built (empty: none).
@export var requires_tech: String = ""


static func from_dictionary(data: Dictionary) -> BuildingDefinition:
	var definition := BuildingDefinition.new()
	definition.id = String(data.get("id", ""))
	definition.display_name = String(data.get("display_name", definition.id))
	definition.category = String(data.get("category", "civic"))
	definition.panel_category = String(data.get("panel_category", ""))
	definition.footprint = _vector2i(data.get("footprint", [1, 1]))
	definition.construction_time = maxf(0.0, float(data.get("construction_time", 0.0)))
	definition.required_workers = maxi(0, int(data.get("required_workers", 0)))
	definition.visual_scene = String(data.get("visual_scene", ""))
	definition.housing_capacity = maxi(0, int(data.get("housing_capacity", 0)))
	definition.buildable = bool(data.get("buildable", false))
	definition.description = String(data.get("description", ""))
	definition.max_health = maxf(1.0, float(data.get("max_health", 100.0)))
	definition.garrison_capacity = maxi(0, int(data.get("garrison_capacity", 0)))
	definition.attack_range = maxf(0.0, float(data.get("attack_range", 0.0)))
	definition.attack_damage = maxf(0.0, float(data.get("attack_damage", 0.0)))
	definition.attack_cooldown = maxf(0.1, float(data.get("attack_cooldown", 1.2)))
	definition.passable = bool(data.get("passable", false))
	definition.min_age = maxi(0, int(data.get("min_age", 0)))
	definition.requires_tech = String(data.get("requires_tech", ""))
	definition.requires_shore = bool(data.get("requires_shore", false))
	definition.spans_water = bool(data.get("spans_water", false))
	definition.requires_deposit = String(data.get("requires_deposit", ""))
	var raw_storage: Variant = data.get("storage", {})
	if typeof(raw_storage) == TYPE_DICTIONARY:
		var storage_data: Dictionary = raw_storage
		for group: Variant in storage_data.keys():
			var capacity: int = maxi(0, int(storage_data[group]))
			if capacity > 0:
				definition.storage_capacity[String(group)] = capacity
	var raw_costs: Variant = data.get("costs", {})
	if typeof(raw_costs) == TYPE_DICTIONARY:
		var costs_dictionary: Dictionary = raw_costs
		for resource_id: Variant in costs_dictionary.keys():
			var amount: int = maxi(0, int(costs_dictionary[resource_id]))
			if amount > 0:
				definition.costs[String(resource_id)] = amount
	var raw_terrain: Variant = data.get("allowed_terrain", [])
	if typeof(raw_terrain) == TYPE_ARRAY:
		for terrain_id: Variant in raw_terrain:
			definition.allowed_terrain.append(String(terrain_id))
	return definition


static func _vector2i(value: Variant) -> Vector2i:
	if typeof(value) == TYPE_ARRAY:
		var items: Array = value
		if items.size() >= 2:
			return Vector2i(maxi(1, int(items[0])), maxi(1, int(items[1])))
	return Vector2i.ONE


func is_valid() -> bool:
	return not id.is_empty() and footprint.x > 0 and footprint.y > 0


func get_rotated_footprint(rotation: int) -> Vector2i:
	if rotation % 2 == 0:
		return footprint
	return Vector2i(footprint.y, footprint.x)


func terrain_allows(terrain_id: String) -> bool:
	return allowed_terrain.is_empty() or allowed_terrain.has(terrain_id)
