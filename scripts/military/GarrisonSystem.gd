class_name GarrisonSystem
extends Node

## Shelter: villagers can take cover inside keeps, towers and barracks. The
## village bell sends everyone to the nearest shelter with room and rings them
## out again; single villagers can be ordered in, and a garrison can be released
## one by one or all at once. Sheltering villagers are hidden, idle and keep
## eating; on release they walk back to their old work.

signal garrison_changed(building_id)
signal bell_changed(active)
## Emitted only when the player rings the bell (for the sound effect).
signal bell_rung()

## Seconds a villager may take to reach shelter before being let in anyway.
const ARRIVE_TIMEOUT: float = 20.0
const ENTER_DISTANCE_CELLS: float = 1.6
## Residents flee when the building is down to this share of its health (85% damaged).
const EVACUATE_HEALTH: float = 0.15

var building_manager: BuildingManager = null
var population_manager: PopulationManager = null
var hauling_system: HaulingSystem = null
var grid: GridManager = null

var garrisons: Dictionary = {}  # building_id -> Array[int]
var where: Dictionary = {}  # villager_id -> building_id (inside)
var heading: Dictionary = {}  # villager_id -> {"building": int, "waited": float}
var saved_tasks: Dictionary = {}  # villager_id -> VillagerTask or null
var bell_active: bool = false
var _bell_timer: float = 0.0
## While the bell rings, stragglers (late arrivals, anyone pulled back to work) are called in again this often.
const BELL_RECALL_SECONDS: float = 1.5


## Optional hook (MilitarySystem.rally_destination): where soldiers leaving a building should go.
var rally_hook: Callable = Callable()


func setup(
	buildings: BuildingManager, population: PopulationManager, hauling: HaulingSystem,
	grid_manager: GridManager
) -> void:
	building_manager = buildings
	population_manager = population
	hauling_system = hauling
	grid = grid_manager
	building_manager.building_removed.connect(_on_building_removed)


func reset() -> void:
	garrisons.clear()
	where.clear()
	heading.clear()
	saved_tasks.clear()
	if bell_active:
		bell_active = false
		bell_changed.emit(false)


# --- queries -------------------------------------------------------------------

func capacity_of(building_id: int) -> int:
	var instance: BuildingInstance = building_manager.get_instance(building_id)
	if instance == null or not instance.is_complete():
		return 0
	var definition: BuildingDefinition = building_manager.get_definition(instance.definition_id)
	return definition.garrison_capacity if definition != null else 0


func count_in(building_id: int) -> int:
	return (garrisons.get(building_id, []) as Array).size()


func _incoming(building_id: int) -> int:
	var total: int = 0
	for id: Variant in heading.keys():
		if int((heading[id] as Dictionary)["building"]) == building_id:
			total += 1
	return total


func free_space(building_id: int) -> int:
	return maxi(0, capacity_of(building_id) - count_in(building_id) - _incoming(building_id))


func is_garrisoned(villager_id: int) -> bool:
	return where.has(villager_id)


func building_of(villager_id: int) -> int:
	return int(where.get(villager_id, -1))


func total_inside() -> int:
	return where.size()


## Nearest completed building with room, measured from a world position.
func nearest_shelter(world_position: Vector2) -> int:
	var best: int = -1
	var best_distance: float = INF
	for instance: BuildingInstance in building_manager.get_all():
		if free_space(instance.id) <= 0:
			continue
		var distance: float = _centre_of(instance).distance_to(world_position)
		if distance < best_distance:
			best_distance = distance
			best = instance.id
	return best


func _centre_of(instance: BuildingInstance) -> Vector2:
	var definition: BuildingDefinition = building_manager.get_definition(instance.definition_id)
	var cells: Vector2i = instance.get_footprint(definition)
	return grid.cell_to_world_top_left(instance.origin) + Vector2(cells) * grid.cell_size * 0.5


func _reach_of(instance: BuildingInstance) -> float:
	var definition: BuildingDefinition = building_manager.get_definition(instance.definition_id)
	var cells: Vector2i = instance.get_footprint(definition)
	return (maxf(float(cells.x), float(cells.y)) * 0.5 + ENTER_DISTANCE_CELLS) * grid.cell_size


# --- orders --------------------------------------------------------------------

## Sends villagers (never soldiers) to take cover in one building. Returns how
## many were accepted; the rest are refused when the building is full.
func send_to(villager_ids: Array, building_id: int) -> int:
	var instance: BuildingInstance = building_manager.get_instance(building_id)
	if instance == null or capacity_of(building_id) <= 0:
		return 0
	var accepted: int = 0
	for value: Variant in villager_ids:
		var id: int = int(value)
		if is_garrisoned(id) or heading.has(id) or free_space(building_id) <= 0:
			continue
		var data: VillagerData = population_manager.get_villager_data(id)
		if data == null or data.profession_id == "soldier":
			continue
		saved_tasks[id] = data.current_task if _worth_resuming(data.current_task) else null
		heading[id] = {"building": building_id, "waited": 0.0}
		var door: Vector2 = _door(instance)
		population_manager.start_walking_task(id, VillagerTask.move(id, door), true)
		accepted += 1
	return accepted


func _door(instance: BuildingInstance) -> Vector2:
	if hauling_system != null:
		return hauling_system.door_position(instance)
	return _centre_of(instance)


func _worth_resuming(task: VillagerTask) -> bool:
	if task == null or task.completed:
		return false
	return task.type in [GameEnums.TaskType.GATHER, GameEnums.TaskType.BUILD, GameEnums.TaskType.DELIVER]


## Toggles the village bell. Ringing sends every non-soldier villager to the
## nearest shelter with room; ringing again lets everyone out.
func ring_bell() -> void:
	bell_active = not bell_active
	bell_rung.emit()
	if bell_active:
		_bell_timer = 0.0
		var counts: Vector2i = _shelter_everyone()
		var sheltered: int = counts.x
		var left_out: int = counts.y
		if sheltered == 0:
			EventBus.notify("No shelter with room: build towers or enlarge the keep.", GameEnums.NotificationKind.WARNING)
		else:
			EventBus.notify("The bell rings: villagers take shelter.", GameEnums.NotificationKind.WARNING)
			if left_out > 0:
				EventBus.notify(Tx.t("%d villager(s) found no room in any shelter.") % left_out, GameEnums.NotificationKind.WARNING)
	else:
		release_all()
		EventBus.notify("The bell rings again: villagers return to work.", GameEnums.NotificationKind.INFO)
	bell_changed.emit(bell_active)


## Sends every villager who is neither inside nor on the way to the nearest shelter with room.
## Returns (sent, found no room).
func _shelter_everyone() -> Vector2i:
	var sent: int = 0
	var left_out: int = 0
	for node: Villager in population_manager.get_all_nodes():
		if node.data == null or is_garrisoned(node.data.id) or heading.has(node.data.id):
			continue
		if node.data.profession_id == "soldier":
			continue
		var shelter: int = nearest_shelter(node.global_position)
		if shelter < 0:
			left_out += 1
			continue
		sent += send_to([node.data.id], shelter)
	return Vector2i(sent, left_out)


## Lets out `count` villagers (or everyone when count < 0). Returns how many left.
func release(building_id: int, count: int = -1) -> int:
	var inside: Array = garrisons.get(building_id, [])
	var released: int = 0
	while not inside.is_empty() and (count < 0 or released < count):
		var id: int = int(inside.pop_front())
		_leave(id, building_id)
		released += 1
	if inside.is_empty():
		garrisons.erase(building_id)
	if released > 0:
		garrison_changed.emit(building_id)
	return released


func release_all() -> int:
	var total: int = 0
	for building_id: Variant in garrisons.keys():
		total += release(int(building_id), -1)
	# Anyone still on the way simply carries on with their old work.
	for id: Variant in heading.keys():
		_resume(int(id))
	heading.clear()
	return total


func _leave(villager_id: int, building_id: int) -> void:
	where.erase(villager_id)
	var node: Villager = population_manager.get_villager_node(villager_id)
	var data: VillagerData = population_manager.get_villager_data(villager_id)
	var instance: BuildingInstance = building_manager.get_instance(building_id)
	if node == null or data == null:
		saved_tasks.erase(villager_id)
		return
	if instance != null:
		var door: Vector2 = _door(instance)
		node.global_position = door
		data.position = door
	data.activity = GameEnums.Activity.IDLE
	node.visible = true
	_resume(villager_id)
	# A rally point on the building sends soldiers coming out straight there.
	if rally_hook.is_valid() and data.profession_id == "soldier":
		var rally: Variant = rally_hook.call(building_id)
		if rally is Vector2:
			population_manager.command_move([villager_id], rally)


## Sends a villager back to what they were doing before taking cover.
func _resume(villager_id: int) -> void:
	var data: VillagerData = population_manager.get_villager_data(villager_id)
	if data == null:
		saved_tasks.erase(villager_id)
		return
	if data.activity == GameEnums.Activity.GARRISONED:
		data.activity = GameEnums.Activity.IDLE
	var task: VillagerTask = saved_tasks.get(villager_id, null) as VillagerTask
	saved_tasks.erase(villager_id)
	if task != null:
		population_manager.start_walking_task(villager_id, task, true)
	elif data.workplace_id >= 0 and hauling_system != null:
		hauling_system.send_to_workplace(villager_id, data.workplace_id)
	else:
		population_manager.cancel_tasks([villager_id])


func _enter(villager_id: int, building_id: int) -> void:
	heading.erase(villager_id)
	var node: Villager = population_manager.get_villager_node(villager_id)
	var data: VillagerData = population_manager.get_villager_data(villager_id)
	var instance: BuildingInstance = building_manager.get_instance(building_id)
	if node == null or data == null or instance == null:
		return
	if not garrisons.has(building_id):
		garrisons[building_id] = []
	(garrisons[building_id] as Array).append(villager_id)
	where[villager_id] = building_id
	population_manager.cancel_tasks([villager_id])
	data.activity = GameEnums.Activity.GARRISONED
	var centre: Vector2 = _centre_of(instance)
	node.global_position = centre
	data.position = centre
	node.visible = false
	EventBus.villager_state_changed.emit(villager_id)
	garrison_changed.emit(building_id)


# --- simulation ----------------------------------------------------------------

func on_simulation_tick(step: float) -> void:
	if bell_active:
		_bell_timer += step
		if _bell_timer >= BELL_RECALL_SECONDS:
			_bell_timer = 0.0
			_shelter_everyone()
	for id: Variant in heading.keys():
		var entry: Dictionary = heading[id]
		var building_id: int = int(entry["building"])
		var instance: BuildingInstance = building_manager.get_instance(building_id)
		var node: Villager = population_manager.get_villager_node(int(id))
		if instance == null or node == null:
			heading.erase(id)
			saved_tasks.erase(id)
			continue
		entry["waited"] = float(entry["waited"]) + step
		var close: bool = node.global_position.distance_to(_centre_of(instance)) <= _reach_of(instance)
		if close or float(entry["waited"]) >= ARRIVE_TIMEOUT:
			_enter(int(id), building_id)
			continue
		var data: VillagerData = population_manager.get_villager_data(int(id))
		if data != null and data.activity == GameEnums.Activity.IDLE:
			# The walk ended (blocked path?): try again.
			population_manager.start_walking_task(int(id), VillagerTask.move(int(id), _door(instance)), true)
	# A shelter that has taken heavy damage turns everyone out.
	for building_id: Variant in garrisons.keys():
		var hurt: BuildingInstance = building_manager.get_instance(int(building_id))
		if hurt != null and hurt.health <= building_manager.max_health_of(hurt.definition_id) * EVACUATE_HEALTH:
			var left: int = release(int(building_id), -1)
			if left > 0:
				EventBus.notify("The shelter is about to fall: villagers flee outside!", GameEnums.NotificationKind.ERROR)
	# Drop residents who have died.
	for building_id: Variant in garrisons.keys():
		var inside: Array = garrisons[building_id]
		for i: int in range(inside.size() - 1, -1, -1):
			if not population_manager.has_villager(int(inside[i])):
				where.erase(int(inside[i]))
				saved_tasks.erase(int(inside[i]))
				inside.remove_at(i)


func _on_building_removed(building_id: int) -> void:
	# A destroyed shelter spills everyone out next to where it stood.
	var inside: Array = garrisons.get(building_id, [])
	for value: Variant in inside:
		var id: int = int(value)
		where.erase(id)
		var node: Villager = population_manager.get_villager_node(id)
		if node != null:
			node.visible = true
		_resume(id)
	garrisons.erase(building_id)
	for id: Variant in heading.keys():
		if int((heading[id] as Dictionary)["building"]) == building_id:
			heading.erase(id)
			_resume(int(id))


# --- persistence ---------------------------------------------------------------

func serialize() -> Dictionary:
	var entries: Array = []
	for building_id: Variant in garrisons.keys():
		var ids: Array = []
		for id: Variant in garrisons[building_id]:
			var task: VillagerTask = saved_tasks.get(int(id), null) as VillagerTask
			ids.append({"id": int(id), "task": task.serialize() if task != null else {}})
		entries.append({"building": int(building_id), "villagers": ids})
	return {"bell": bell_active, "garrisons": entries}


func restore(state: Dictionary) -> void:
	reset()
	bell_active = bool(state.get("bell", false))
	var entries: Variant = state.get("garrisons", [])
	if typeof(entries) != TYPE_ARRAY:
		return
	for entry: Variant in entries:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var building_id: int = int((entry as Dictionary).get("building", -1))
		if building_manager.get_instance(building_id) == null:
			continue
		for item: Variant in (entry as Dictionary).get("villagers", []):
			if typeof(item) != TYPE_DICTIONARY:
				continue
			var id: int = int((item as Dictionary).get("id", -1))
			var node: Villager = population_manager.get_villager_node(id)
			var data: VillagerData = population_manager.get_villager_data(id)
			if node == null or data == null:
				continue
			if not garrisons.has(building_id):
				garrisons[building_id] = []
			(garrisons[building_id] as Array).append(id)
			where[id] = building_id
			data.activity = GameEnums.Activity.GARRISONED
			node.visible = false
			var raw: Variant = (item as Dictionary).get("task", {})
			if typeof(raw) == TYPE_DICTIONARY and not (raw as Dictionary).is_empty():
				saved_tasks[id] = VillagerTask.from_dictionary(raw)
	bell_changed.emit(bell_active)
