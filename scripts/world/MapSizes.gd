class_name MapSizes
extends RefCounted
## Map sizes, Tiny to Gigantic. The size is a preference that takes effect the next time the game
## starts: the grid, navigation, fog, minimap and 3D view are all built once from it. Saves record
## their size and a save made at another size is refused with a clear message.

const NAMES: Array[String] = ["Tiny", "Small", "Medium", "Large", "Huge", "Gigantic"]
const CELLS: Array[int] = [64, 96, 128, 160, 192, 256]
const DEFAULT: int = 2
const PREFERENCE_KEY: String = "map_size"
## World features that grow with the area (the rest, like tree density, are per cell already).
const SCALED_COUNTS: Array[String] = ["world.rivers", "world.lakes", "world.mountain_ranges", "world.islands"]

## Tools and tests can force a size for one run (-1 = use the saved preference).
static var forced_index: int = -1


## Looked up by name so tools that read this file before the autoloads exist still compile it.
static func _preferences() -> Object:
	return (Engine.get_main_loop() as SceneTree).root.get_node("GameSettings").get("preferences") as Object


static func saved_index() -> int:
	if forced_index >= 0:
		return clampi(forced_index, 0, CELLS.size() - 1)
	var stored: Variant = _preferences().get_value(PREFERENCE_KEY, DEFAULT)
	if typeof(stored) != TYPE_FLOAT and typeof(stored) != TYPE_INT:
		return DEFAULT
	return clampi(int(stored), 0, CELLS.size() - 1)


static func store(index: int) -> void:
	_preferences().set_value(PREFERENCE_KEY, clampi(index, 0, CELLS.size() - 1))


static func name_of(index: int) -> String:
	return NAMES[clampi(index, 0, NAMES.size() - 1)]


## Config values for a map `cells` wide: its size and a centred keep and spawn.
static func overrides(cells: int) -> Dictionary:
	var keep := Vector2i(cells / 2 - 2, cells / 2 - 2)
	var spawn: Vector2i = keep + Vector2i(-3, 3)
	return {"world.width": cells, "world.height": cells, "world.keep_origin": [keep.x, keep.y], "world.spawn_origin": [spawn.x, spawn.y]}


## Rivers, lakes, ranges and islands scale with the map's area (never below one if there was any).
static func area_scaled(config: ConfigRepository, size: Vector2i) -> Dictionary:
	var ratio: float = float(size.x * size.y) / (128.0 * 128.0)
	var result: Dictionary = {}
	if is_equal_approx(ratio, 1.0):
		return result
	for key: String in SCALED_COUNTS:
		var count: int = config.get_int(key, 0)
		if count > 0:
			result[key] = maxi(1, int(round(float(count) * ratio)))
	return result
