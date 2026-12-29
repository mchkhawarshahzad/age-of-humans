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
const HAND_INTERVAL: float = 3.0  ## seconds per load when mining by hand (a mine building is faster)
const HAND_YIELD: int = 2
const HAND_KINDS: Dictionary = {"stone": "stone_miner", "iron": "iron_miner", "gold": "gold_miner"}
const CAMP_REACH_CELLS: float = 14.0  ## how far from the circle a camp may stand and still serve it

signal areas_changed

var world_manager: WorldManager = null
var population_manager: PopulationManager = null
var workplace_system: WorkplaceSystem = null
var resource_manager: ResourceManager = null
var research: ResearchSystem = null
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


# --- Direct editing on the map -------------------------------------------------------
# Left-click a marked area to select it, drag inside it to move it, drag its rim (the handles)
# to resize it. Workers sent by the area are redirected as it changes.

var selected_id: int = -1
var drag_mode: String = ""  ## "move" | "resize" while a drag is in progress
var _drag_offset: Vector2 = Vector2.ZERO
var drag_valid: bool = true  ## the current position is allowed (not water, inside the map)
const RIM_CELLS: float = 1.2  ## grab distance of the rim, in cells


## "resize" on the rim, "move" inside, "" outside.
func hit_mode(area: Dictionary, world_position: Vector2) -> String:
	var distance: float = (area["center"] as Vector2).distance_to(world_position)
	var radius: float = radius_world(area)
	var rim: float = RIM_CELLS * world_manager.grid.cell_size
	if absf(distance - radius) <= rim:
		return "resize"
	return "move" if distance < radius else ""


## Selects the area under the point (the smallest wins when they overlap). False when none.
func select_at(world_position: Vector2) -> bool:
	var best: Dictionary = {}
	for area: Dictionary in areas:
		if hit_mode(area, world_position) == "":
			continue
		if best.is_empty() or float(area["radius"]) < float(best["radius"]):
			best = area
	selected_id = int(best["id"]) if not best.is_empty() else -1
	areas_changed.emit()
	return selected_id >= 0


func deselect() -> void:
	if selected_id >= 0 or drag_mode != "":
		selected_id = -1
		drag_mode = ""
		areas_changed.emit()


## Starts dragging the selected area when the press lands on it. True when a drag began.
func begin_drag(world_position: Vector2) -> bool:
	var area: Dictionary = get_area(selected_id)
	if area.is_empty():
		return false
	var mode: String = hit_mode(area, world_position)
	if mode == "":
		return false
	drag_mode = mode
	_drag_offset = (area["center"] as Vector2) - world_position
	return true


func is_valid_centre(center: Vector2) -> bool:
	var cell: Vector2i = world_manager.grid.world_to_cell(center)
	return world_manager.grid.is_inside(cell) and world_manager.is_walkable_terrain(cell)


func drag_to(world_position: Vector2) -> void:
	var area: Dictionary = get_area(selected_id)
	if area.is_empty() or drag_mode == "":
		return
	if drag_mode == "move":
		var target: Vector2 = world_position + _drag_offset
		drag_valid = is_valid_centre(target)
		if drag_valid:
			area["center"] = target
	else:
		var cells: float = (area["center"] as Vector2).distance_to(world_position) / world_manager.grid.cell_size
		area["radius"] = clampf(snappedf(cells, 0.5), MIN_RADIUS_CELLS, MAX_RADIUS_CELLS)
		drag_valid = true
	areas_changed.emit()


## Ends the drag and sends the area's workers to their new ground.
func end_drag() -> void:
	if drag_mode == "":
		return
	drag_mode = ""
	drag_valid = true
	redirect_workers(selected_id)
	areas_changed.emit()


## After a move or resize: workers outside the circle are sent to work inside it.
func redirect_workers(area_id: int) -> int:
	var area: Dictionary = get_area(area_id)
	if area.is_empty():
		return 0
	var moved: int = 0
	var ids: Array = (_assigned.get(area_id, []) as Array).duplicate()
	for id: Variant in ids:
		var node: Villager = population_manager.get_villager_node(int(id))
		if node == null:
			continue
		if not contains(area, node.global_position) or String(area["kind"]) != "forest":
			if _send(area, int(id)):
				moved += 1
	return moved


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
	if HAND_KINDS.has(String(area["kind"])):
		result.append_array(_hand_miners_in(area))
	for workplace: Dictionary in workplace_system.get_workplaces():
		var definition: WorkplaceDefinition = workplace_system.get_definition(String(workplace.get("definition_id", "")))
		if definition == null or definition.output_id != String(KINDS[area["kind"]]["output"]):
			continue
		if _camp_in_reach(area, int(workplace.get("building_id", -1))):
			for worker: Variant in workplace.get("workers", []):
				result.append(int(worker))
	return result


## Villagers this area sent to mine by hand that are still on the job.
func _hand_miners_in(area: Dictionary) -> Array[int]:
	var result: Array[int] = []
	var kept: Array = []
	for value: Variant in _assigned.get(int(area["id"]), []):
		var id: int = int(value)
		var data: VillagerData = population_manager.villagers.get(id) as VillagerData
		if data != null and data.current_task != null and data.current_task.target_id == VillagerTask.MINING and not data.current_task.completed:
			kept.append(id)
			result.append(id)
	_assigned[int(area["id"])] = kept
	return result


## The nearest live deposit of the area's resource inside the circle, or (-1,-1).
func nearest_deposit(area: Dictionary, from: Vector2) -> Vector2i:
	var grid: GridManager = world_manager.grid
	var output: String = String(KINDS[area["kind"]]["output"])
	var centre_cell: Vector2i = grid.world_to_cell(area["center"] as Vector2)
	var reach: int = int(ceil(float(area["radius"])))
	var best := Vector2i(-1, -1)
	var best_distance: float = INF
	for y: int in range(centre_cell.y - reach, centre_cell.y + reach + 1):
		for x: int in range(centre_cell.x - reach, centre_cell.x + reach + 1):
			var cell := Vector2i(x, y)
			if not grid.is_inside(cell):
				continue
			var node: ResourceNode = world_manager.get_stone_node(cell)
			if node == null or node.is_depleted() or node.resource_id != output:
				continue
			var world: Vector2 = grid.cell_to_world(cell)
			if not contains(area, world):
				continue
			var distance: float = from.distance_to(world)
			if distance < best_distance:
				best_distance = distance
				best = cell
	return best


func _camp_in_reach(area: Dictionary, building_id: int) -> bool:
	var instance: BuildingInstance = workplace_system.building_manager.get_instance(building_id)
	if instance == null:
		return false
	var at: Vector2 = world_manager.grid.cell_to_world(instance.origin)
	return (area["center"] as Vector2).distance_to(at) <= radius_world(area) + CAMP_REACH_CELLS * world_manager.grid.cell_size


func on_simulation_tick(step: float) -> void:
	if population_manager == null:
		return
	_mine_by_hand(step)
	if areas.is_empty():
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
	if HAND_KINDS.has(String(area["kind"])) and nearest_deposit(area, area["center"] as Vector2).x < 0:
		return "no_deposit"
	var any_camp: bool = false
	for workplace: Dictionary in workplace_system.get_workplaces():
		var definition: WorkplaceDefinition = workplace_system.get_definition(String(workplace.get("definition_id", "")))
		var building_id: int = int(workplace.get("building_id", -1))
		if definition == null or definition.output_id != output or not _camp_in_reach(area, building_id):
			continue
		any_camp = true
		if workplace_system.free_slots(building_id) > 0:
			return ""
	if HAND_KINDS.has(String(area["kind"])):
		return ""  # no mine with a free place, but villagers dig by hand
	return "no_slots" if any_camp else "no_camp"


## Hand miners chip away at their deposit and credit each load straight to the stores.
## When it is worked out they move to the next deposit inside the same circle.
func _mine_by_hand(step: float) -> void:
	if resource_manager == null:
		return
	for task: VillagerTask in population_manager.get_active_tasks(GameEnums.TaskType.GATHER):
		if task.completed or task.target_id != VillagerTask.MINING:
			continue
		var data: VillagerData = population_manager.get_villager_data(task.villager_id)
		if data == null:
			continue
		var cell: Vector2i = task.target_cell
		var node: ResourceNode = world_manager.get_stone_node(cell)
		var area: Dictionary = _area_at(world_manager.grid.cell_to_world(cell), true)
		if area.is_empty() or not bool(area["enabled"]):
			population_manager.complete_task(task.villager_id)  # the area was removed or switched off
			continue
		var output: String = String(KINDS[area["kind"]]["output"])
		if node == null or node.is_depleted():
			var next_cell: Vector2i = nearest_deposit(area, world_manager.grid.cell_to_world(cell))
			var profession: String = String(HAND_KINDS.get(String(area["kind"]), "stone_miner"))
			if next_cell.x < 0 or population_manager.command_mine([task.villager_id], next_cell, profession, true) <= 0:
				population_manager.complete_task(task.villager_id)
			continue
		if data.activity != GameEnums.Activity.GATHERING:
			continue
		if workplace_system.limits != null and not workplace_system.limits.wants_more(output):
			population_manager.complete_task(task.villager_id)
			continue
		task.work_accumulator += step * (1.0 + (research.bonus("work_speed", output) if research != null else 0.0))
		if task.work_accumulator < HAND_INTERVAL:
			continue
		var space: int = resource_manager.get_space(output)
		if space <= 0:
			task.work_accumulator = HAND_INTERVAL
			EventBus.storage_full.emit(ResourceManager.storage_group_of(output))
			continue
		task.work_accumulator -= HAND_INTERVAL
		var yield_amount: int = maxi(1, int(round(float(HAND_YIELD) * (1.0 + (research.bonus("yield", output) if research != null else 0.0)))))
		var previous_count: int = world_manager.get_stone_harvest_count(cell)
		var harvested: int = world_manager.harvest_stone(cell, mini(yield_amount, space))
		if harvested <= 0:
			continue
		var source_id: String = "handmine:%d,%d:%d" % [cell.x, cell.y, previous_count + 1]
		if resource_manager.credit(output, harvested, source_id, "Mining"):
			EventBus.resource_gained.emit(output, harvested, "Mining")
		else:
			world_manager.refund_stone(cell, harvested, previous_count)


func _area_at(world_position: Vector2, only_enabled: bool = false) -> Dictionary:
	for area: Dictionary in areas:
		if only_enabled and not bool(area["enabled"]):
			continue
		if contains(area, world_position) and HAND_KINDS.has(String(area["kind"])):
			return area
	return {}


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


## Manual assignment: sends the given villagers to an area (up to its worker limit). Villagers who
## have a workplace are left alone. Returns how many went.
func assign_villagers(area_id: int, villager_ids: Array) -> int:
	var area: Dictionary = get_area(area_id)
	if area.is_empty():
		return 0
	var room: int = int(area["max_workers"]) - workers_in(area).size()
	var sent: int = 0
	for id: Variant in villager_ids:
		if room <= 0:
			break
		var data: VillagerData = population_manager.get_villager_data(int(id))
		if data == null or data.workplace_id >= 0 or data.life_stage != GameEnums.LifeStage.ADULT or data.profession_id == "soldier":
			continue
		if data.inside_id >= 0 or data.life_state == "sleeping":
			continue
		if _send(area, int(id)):
			sent += 1
			room -= 1
	return sent


## Frees every villager this area sent: they go back to the fire and are available again.
func release_area(area_id: int) -> int:
	var area: Dictionary = get_area(area_id)
	if area.is_empty():
		return 0
	var ids: Array[int] = workers_in(area)
	population_manager.cancel_tasks(ids)
	_assigned.erase(area_id)
	return ids.size()


func _send(area: Dictionary, villager_id: int) -> bool:
	if String(area["kind"]) == "forest":
		var cell: Vector2i = nearest_tree(area, population_manager.get_villager_node(villager_id).global_position)
		if cell.x < 0:
			return false
		if population_manager.command_gather([villager_id], cell, true) <= 0:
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
	if best >= 0 and bool(workplace_system.assign(best, villager_id).get("ok", false)):
		return true
	# No mine or quarry with a free place: dig by hand, slower, straight from the deposit.
	if HAND_KINDS.has(String(area["kind"])):
		var node: Villager = population_manager.get_villager_node(villager_id)
		var deposit: Vector2i = nearest_deposit(area, node.global_position if node != null else area["center"] as Vector2)
		if deposit.x >= 0 and population_manager.command_mine([villager_id], deposit, String(HAND_KINDS[String(area["kind"])]), true) > 0:
			var list: Array = _assigned.get(int(area["id"]), [])
			list.append(villager_id)
			_assigned[int(area["id"])] = list
			return true
	return false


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
