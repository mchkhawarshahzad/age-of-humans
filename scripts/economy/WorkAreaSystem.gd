class_name WorkAreaSystem
extends Node
## Player-marked work areas ("gather here"). Idle villagers go to the highest-priority enabled area
## that still has room and whose resource is wanted by the gathering limits: forest areas send
## them to fell trees inside the circle, the other kinds put them to work at the nearest matching
## camp, quarry, mine, lodge or hut in reach. Camps still make workers faster; areas just make sure
## nobody stands idle while the resource is needed.

const KINDS: Dictionary = {
	"forest": {"name": "Forest", "output": "wood", "colour": "#4f9a46"},
	"stone": {"name": "Stone", "output": "stone", "colour": "#b0b4b8"},
	"iron": {"name": "Iron", "output": "iron", "colour": "#c46a4a"},
	"gold": {"name": "Gold", "output": "gold", "colour": "#e6c240"},
	"hunting": {"name": "Hunting", "output": "meat", "colour": "#c9503c"},
	"fishing": {"name": "Fishing", "output": "fish", "colour": "#4aa0e0"},
	"berries": {"name": "Berries", "output": "apples", "colour": "#b04ab0"},
}
const DEFAULT_RADIUS_CELLS: float = 6.0
const MIN_RADIUS_CELLS: float = 2.0
const MAX_RADIUS_CELLS: float = 16.0
const DISPATCH_INTERVAL: float = 3.0
const CAMP_REACH_CELLS: float = 14.0  ## how far from the circle a camp may stand and still serve it

signal areas_changed

var world_manager: WorldManager = null
var population_manager: PopulationManager = null
var workplace_system: WorkplaceSystem = null
var areas: Array[Dictionary] = []
var _next_id: int = 1
var _clock: float = 0.0
var pending_kind: String = ""  ## kind the area tool will place
var pending_radius: float = DEFAULT_RADIUS_CELLS  ## mouse wheel changes this while aiming
var moving_id: int = -1
var _assigned: Dictionary = {}  ## area id -> villager ids this system sent (the worker limit counts only these)
var show_overlay: bool = false  ## the work-area window is open: the map draws every circle


func setup(world: WorldManager, population: PopulationManager, workplaces: WorkplaceSystem) -> void:
	world_manager = world
	population_manager = population
	workplace_system = workplaces


func reset() -> void:
	areas.clear()
	_assigned.clear()
	_next_id = 1
	_clock = 0.0
	areas_changed.emit()


func add_area(kind: String, center: Vector2, radius_cells: float = DEFAULT_RADIUS_CELLS) -> int:
	if not KINDS.has(kind):
		return -1
	var area: Dictionary = {
		"id": _next_id, "kind": kind, "center": center,
		"radius": clampf(radius_cells, MIN_RADIUS_CELLS, MAX_RADIUS_CELLS),
		"enabled": true, "max_workers": 3, "priority": 3,
	}
	_next_id += 1
	areas.append(area)
	areas_changed.emit()
	return int(area["id"])


func get_area(area_id: int) -> Dictionary:
	for area: Dictionary in areas:
		if int(area["id"]) == area_id:
			return area
	return {}


func remove_area(area_id: int) -> bool:
	_assigned.erase(area_id)
	for index: int in range(areas.size()):
		if int(areas[index]["id"]) == area_id:
			areas.remove_at(index)
			areas_changed.emit()
			return true
	return false


func move_area(area_id: int, center: Vector2) -> void:
	var area: Dictionary = get_area(area_id)
	if not area.is_empty():
		area["center"] = center
		areas_changed.emit()


func resize_area(area_id: int, radius_cells: float) -> void:
	var area: Dictionary = get_area(area_id)
	if not area.is_empty():
		area["radius"] = clampf(radius_cells, MIN_RADIUS_CELLS, MAX_RADIUS_CELLS)
		areas_changed.emit()


func set_enabled(area_id: int, on: bool) -> void:
	var area: Dictionary = get_area(area_id)
	if not area.is_empty():
		area["enabled"] = on
		areas_changed.emit()


func set_max_workers(area_id: int, count: int) -> void:
	var area: Dictionary = get_area(area_id)
	if not area.is_empty():
		area["max_workers"] = clampi(count, 0, 20)
		areas_changed.emit()


func set_priority(area_id: int, priority: int) -> void:
	var area: Dictionary = get_area(area_id)
	if not area.is_empty():
		area["priority"] = clampi(priority, 1, 5)
		areas_changed.emit()


## Mouse wheel: resizes the area under `world_position` (window open) and returns true if one was changed.
func scroll_resize(world_position: Vector2, direction: int) -> bool:
	for area: Dictionary in areas:
		if contains(area, world_position):
			resize_area(int(area["id"]), float(area["radius"]) + float(direction))
			return true
	return false


func radius_world(area: Dictionary) -> float:
	return float(area["radius"]) * world_manager.grid.cell_size


func contains(area: Dictionary, world_position: Vector2) -> bool:
	return (area["center"] as Vector2).distance_to(world_position) <= radius_world(area)


## Villagers working this area. Forest: those sent here that are still felling trees inside the circle
## (villagers you ordered by hand do not use up the limit). Other kinds: workers of camps in reach.
func workers_in(area: Dictionary) -> Array[int]:
	var result: Array[int] = []
	if String(area["kind"]) == "forest":
		var kept: Array = []
		for value: Variant in _assigned.get(int(area["id"]), []):
			var id: int = int(value)
			var data: VillagerData = population_manager.villagers.get(id) as VillagerData
			if data != null and data.current_task != null and data.current_task.type == GameEnums.TaskType.GATHER and not data.current_task.completed:
				if contains(area, world_manager.grid.cell_to_world(data.current_task.target_cell)):
					kept.append(id)
					result.append(id)
		_assigned[int(area["id"])] = kept
		return result
	for workplace: Dictionary in workplace_system.get_workplaces():
		var definition: WorkplaceDefinition = workplace_system.get_definition(String(workplace.get("definition_id", "")))
		if definition == null or definition.output_id != String(KINDS[area["kind"]]["output"]):
			continue
		if _camp_in_reach(area, int(workplace.get("building_id", -1))):
			for worker: Variant in workplace.get("workers", []):
				result.append(int(worker))
	return result


func _camp_in_reach(area: Dictionary, building_id: int) -> bool:
	var instance: BuildingInstance = workplace_system.building_manager.get_instance(building_id)
	if instance == null:
		return false
	var at: Vector2 = world_manager.grid.cell_to_world(instance.origin)
	return (area["center"] as Vector2).distance_to(at) <= radius_world(area) + CAMP_REACH_CELLS * world_manager.grid.cell_size


func on_simulation_tick(step: float) -> void:
	if areas.is_empty() or population_manager == null:
		return
	_clock += step
	if _clock < DISPATCH_INTERVAL:
		return
	_clock = 0.0
	dispatch()


## Why an area is not (fully) staffed: "" when fine, else off / limit / no_trees / no_camp / no_slots.
## Stone, iron, gold, hunting, fishing and berries are worked through a camp or mine standing near the circle.
func status_of(area: Dictionary) -> String:
	if not bool(area["enabled"]):
		return "off"
	var output: String = String(KINDS[area["kind"]]["output"])
	if workplace_system.limits != null and not workplace_system.limits.wants_more(output):
		return "limit"
	if String(area["kind"]) == "forest":
		return "" if nearest_tree(area, area["center"] as Vector2).x >= 0 else "no_trees"
	var any_camp: bool = false
	for workplace: Dictionary in workplace_system.get_workplaces():
		var definition: WorkplaceDefinition = workplace_system.get_definition(String(workplace.get("definition_id", "")))
		var building_id: int = int(workplace.get("building_id", -1))
		if definition == null or definition.output_id != output or not _camp_in_reach(area, building_id):
			continue
		any_camp = true
		if workplace_system.free_slots(building_id) > 0:
			return ""
	return "no_slots" if any_camp else "no_camp"


## Sends idle villagers to areas, best priority first. Returns how many were sent.
func dispatch() -> int:
	var idle: Array[int] = population_manager.get_idle_ids()
	if idle.is_empty():
		return 0
	var order: Array[Dictionary] = areas.duplicate()
	order.sort_custom(func(first: Dictionary, second: Dictionary) -> bool: return int(first["priority"]) > int(second["priority"]))
	var sent: int = 0
	for area: Dictionary in order:
		if idle.is_empty():
			break
		if not bool(area["enabled"]):
			continue
		var output: String = String(KINDS[area["kind"]]["output"])
		if workplace_system.limits != null and not workplace_system.limits.wants_more(output):
			continue
		var room: int = int(area["max_workers"]) - workers_in(area).size()
		while room > 0 and not idle.is_empty():
			var villager_id: int = idle[0]
			if _send(area, villager_id):
				sent += 1
				room -= 1
				idle.remove_at(0)
			else:
				break
	return sent


func _send(area: Dictionary, villager_id: int) -> bool:
	if String(area["kind"]) == "forest":
		var cell: Vector2i = nearest_tree(area, population_manager.get_villager_node(villager_id).global_position)
		if cell.x < 0:
			return false
		if population_manager.command_gather([villager_id], cell) <= 0:
			return false
		var list: Array = _assigned.get(int(area["id"]), [])
		list.append(villager_id)
		_assigned[int(area["id"])] = list
		return true
	var output: String = String(KINDS[area["kind"]]["output"])
	var best: int = -1
	var best_distance: float = INF
	for workplace: Dictionary in workplace_system.get_workplaces():
		var definition: WorkplaceDefinition = workplace_system.get_definition(String(workplace.get("definition_id", "")))
		var building_id: int = int(workplace.get("building_id", -1))
		if definition == null or definition.output_id != output or workplace_system.free_slots(building_id) <= 0 or not _camp_in_reach(area, building_id):
			continue
		var instance: BuildingInstance = workplace_system.building_manager.get_instance(building_id)
		var distance: float = (area["center"] as Vector2).distance_to(world_manager.grid.cell_to_world(instance.origin))
		if distance < best_distance:
			best_distance = distance
			best = building_id
	return best >= 0 and bool(workplace_system.assign(best, villager_id).get("ok", false))


## The standing tree inside the circle that is closest to `from`, or (-1,-1).
func nearest_tree(area: Dictionary, from: Vector2) -> Vector2i:
	var grid: GridManager = world_manager.grid
	var centre_cell: Vector2i = grid.world_to_cell(area["center"] as Vector2)
	var reach: int = int(ceil(float(area["radius"])))
	var best := Vector2i(-1, -1)
	var best_distance: float = INF
	for y: int in range(centre_cell.y - reach, centre_cell.y + reach + 1):
		for x: int in range(centre_cell.x - reach, centre_cell.x + reach + 1):
			var cell := Vector2i(x, y)
			if not grid.is_inside(cell) or world_manager.get_tree_remaining(cell) <= 0:
				continue
			var node: ResourceNode = world_manager.get_tree_node(cell)
			if node == null or node.sapling:
				continue
			var world: Vector2 = grid.cell_to_world(cell)
			if not contains(area, world):
				continue
			var distance: float = from.distance_to(world)
			if distance < best_distance:
				best_distance = distance
				best = cell
	return best


func serialize() -> Dictionary:
	var saved: Array = []
	for area: Dictionary in areas:
		var center: Vector2 = area["center"]
		saved.append({
			"id": int(area["id"]), "kind": String(area["kind"]), "center": [center.x, center.y],
			"radius": float(area["radius"]), "enabled": bool(area["enabled"]),
			"max_workers": int(area["max_workers"]), "priority": int(area["priority"]),
		})
	return {"areas": saved, "next_id": _next_id}


func restore(state: Dictionary) -> void:
	areas.clear()
	_assigned.clear()
	_next_id = maxi(1, int(state.get("next_id", 1)))
	var saved: Variant = state.get("areas", [])
	if typeof(saved) == TYPE_ARRAY:
		for value: Variant in saved as Array:
			if typeof(value) != TYPE_DICTIONARY or not KINDS.has(String((value as Dictionary).get("kind", ""))):
				continue
			var data: Dictionary = value
			var pair: Array = data.get("center", [0, 0]) as Array
			areas.append({
				"id": int(data.get("id", _next_id)), "kind": String(data["kind"]),
				"center": Vector2(float(pair[0]), float(pair[1])),
				"radius": clampf(float(data.get("radius", DEFAULT_RADIUS_CELLS)), MIN_RADIUS_CELLS, MAX_RADIUS_CELLS),
				"enabled": bool(data.get("enabled", true)),
				"max_workers": clampi(int(data.get("max_workers", 3)), 0, 20),
				"priority": clampi(int(data.get("priority", 3)), 1, 5),
			})
			_next_id = maxi(_next_id, int(areas[-1]["id"]) + 1)
	areas_changed.emit()
