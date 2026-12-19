class_name BannerSystem
extends Node
## Player banners and flags: free-standing poles or sockets on a building. Each has a design
## (shape, pattern, emblem, colours, pole, size). A banner on a building is destroyed with it and
## stays through age upgrades (it follows the building id, not its model).

signal changed

const SHAPES: Array[String] = ["flag", "banner", "pennant"]
const PATTERNS: Array[String] = ["plain", "stripes", "halves", "cross", "chevron"]
const EMBLEMS: Array[String] = ["none", "cross", "diamond", "crown", "sword"]
const POLES: Array[String] = ["wood", "iron", "gold"]
const SIZES: Array[String] = ["small", "medium", "large"]
const SIZE_SCALE: Array[float] = [0.7, 1.0, 1.5]
const PALETTE: Array[String] = ["#b5413a", "#3f6fb5", "#4f8a46", "#d2b13a", "#8a6238", "#f0ece0", "#2b2b30", "#7a3fa0"]
const SOCKET_REACH_CELLS: float = 2.5  ## a click this close to a building attaches the banner to it

var building_manager: BuildingManager = null
var grid: GridManager = null
var banners: Array[Dictionary] = []
var version: int = 0
var _next_id: int = 1


static func default_design() -> Dictionary:
	return {"shape": "flag", "pattern": "plain", "emblem": "none", "primary": -1, "secondary": 5, "emblem_colour": 3, "pole": "wood", "size": "medium"}


func setup(buildings: BuildingManager, world_grid: GridManager) -> void:
	building_manager = buildings
	grid = world_grid
	if not building_manager.building_removed.is_connected(_on_building_removed):
		building_manager.building_removed.connect(_on_building_removed)


func reset() -> void:
	banners.clear()
	_next_id = 1
	_touch()


func _touch() -> void:
	version += 1
	changed.emit()


## Cleans a design dictionary: unknown values fall back to the defaults.
static func sanitize(design: Dictionary) -> Dictionary:
	var clean: Dictionary = default_design()
	if SHAPES.has(String(design.get("shape", ""))):
		clean["shape"] = String(design["shape"])
	if PATTERNS.has(String(design.get("pattern", ""))):
		clean["pattern"] = String(design["pattern"])
	if EMBLEMS.has(String(design.get("emblem", ""))):
		clean["emblem"] = String(design["emblem"])
	if POLES.has(String(design.get("pole", ""))):
		clean["pole"] = String(design["pole"])
	if SIZES.has(String(design.get("size", ""))):
		clean["size"] = String(design["size"])
	clean["primary"] = clampi(int(design.get("primary", -1)), -1, PALETTE.size() - 1)
	clean["secondary"] = clampi(int(design.get("secondary", 5)), 0, PALETTE.size() - 1)
	clean["emblem_colour"] = clampi(int(design.get("emblem_colour", 3)), 0, PALETTE.size() - 1)
	return clean


## The building a banner placed at `world_position` would attach to, or -1.
func socket_near(world_position: Vector2) -> int:
	var best: int = -1
	var best_distance: float = SOCKET_REACH_CELLS * grid.cell_size
	for instance: BuildingInstance in building_manager.get_all():
		var definition: BuildingDefinition = building_manager.get_definition(instance.definition_id)
		if definition == null or instance.definition_id in ["wall", "moat"]:
			continue
		var cells: Vector2i = instance.get_footprint(definition)
		var centre: Vector2 = grid.cell_to_world_top_left(instance.origin) + Vector2(cells) * grid.cell_size * 0.5
		var reach: float = maxf(float(cells.x), float(cells.y)) * grid.cell_size * 0.5
		var distance: float = maxf(0.0, centre.distance_to(world_position) - reach)
		if distance < best_distance:
			best_distance = distance
			best = instance.id
	return best


func centre_of_socket(building_id: int) -> Vector2:
	var instance: BuildingInstance = building_manager.get_instance(building_id)
	if instance == null:
		return Vector2.ZERO
	var definition: BuildingDefinition = building_manager.get_definition(instance.definition_id)
	var cells: Vector2i = instance.get_footprint(definition)
	return grid.cell_to_world_top_left(instance.origin) + Vector2(cells) * grid.cell_size * 0.5


func place(world_position: Vector2, design: Dictionary, rotation: float = 0.0, snap_to_building: bool = true) -> int:
	var socket: int = socket_near(world_position) if snap_to_building else -1
	var banner: Dictionary = {
		"id": _next_id,
		"pos": centre_of_socket(socket) if socket >= 0 else world_position,
		"rot": fposmod(rotation, TAU),
		"socket": socket,
		"design": sanitize(design),
	}
	_next_id += 1
	banners.append(banner)
	_touch()
	return int(banner["id"])


func get_banner(banner_id: int) -> Dictionary:
	for banner: Dictionary in banners:
		if int(banner["id"]) == banner_id:
			return banner
	return {}


func remove(banner_id: int) -> bool:
	for index: int in range(banners.size()):
		if int(banners[index]["id"]) == banner_id:
			banners.remove_at(index)
			_touch()
			return true
	return false


func redesign(banner_id: int, design: Dictionary) -> void:
	var banner: Dictionary = get_banner(banner_id)
	if not banner.is_empty():
		banner["design"] = sanitize(design)
		_touch()


func rotate_banner(banner_id: int, rotation: float) -> void:
	var banner: Dictionary = get_banner(banner_id)
	if not banner.is_empty():
		banner["rot"] = fposmod(rotation, TAU)
		_touch()


func _on_building_removed(building_id: int) -> void:
	var before: int = banners.size()
	banners = banners.filter(func(banner: Dictionary) -> bool: return int(banner["socket"]) != building_id)
	if banners.size() != before:
		_touch()


func serialize() -> Dictionary:
	var saved: Array = []
	for banner: Dictionary in banners:
		var pos: Vector2 = banner["pos"]
		saved.append({"id": int(banner["id"]), "pos": [pos.x, pos.y], "rot": float(banner["rot"]), "socket": int(banner["socket"]), "design": (banner["design"] as Dictionary).duplicate()})
	return {"banners": saved, "next_id": _next_id}


func restore(state: Dictionary) -> void:
	banners.clear()
	_next_id = maxi(1, int(state.get("next_id", 1)))
	var saved: Variant = state.get("banners", [])
	if typeof(saved) == TYPE_ARRAY:
		for value: Variant in saved as Array:
			if typeof(value) != TYPE_DICTIONARY:
				continue
			var data: Dictionary = value
			var pair: Array = data.get("pos", [0, 0]) as Array
			var socket: int = int(data.get("socket", -1))
			if socket >= 0 and building_manager.get_instance(socket) == null:
				continue
			banners.append({
				"id": int(data.get("id", _next_id)), "pos": Vector2(float(pair[0]), float(pair[1])),
				"rot": float(data.get("rot", 0.0)), "socket": socket,
				"design": sanitize(data.get("design", {}) as Dictionary if typeof(data.get("design", {})) == TYPE_DICTIONARY else {}),
			})
			_next_id = maxi(_next_id, int(banners[-1]["id"]) + 1)
	_touch()
