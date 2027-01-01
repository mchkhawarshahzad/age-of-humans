class_name HaulingSystem
extends Node

## Physical goods transport. Workers pick up what they produce, walk it to the
## nearest storage building, deposit it (the only moment the inventory grows)
## and walk back to work. While `instant` is true, goods are credited
## immediately and workers do not walk, which keeps unit tests deterministic.

const CARRY_CAPACITY: int = 10

var instant: bool = false
var population_manager: PopulationManager = null
var building_manager: BuildingManager = null
var resource_manager: ResourceManager = null
var world_manager: WorldManager = null
var navigation: Variant = null
var woodcutting_system: WoodcuttingSystem = null
var workplace_system: Node = null
# villager id (String) -> {"resource": String, "amount": int}
var _loads: Dictionary = {}
# villager id (String) -> {"kind": "workplace"|"tree"|"none", "building_id": int, "cell": [x, y]}
var _trips: Dictionary = {}
var _deposit_counter: int = 0
var _tend_timer: float = 0.0


func setup(
	population: PopulationManager,
	buildings: BuildingManager,
	resources: ResourceManager,
	world: WorldManager,
	navigation_service: Variant
) -> void:
	population_manager = population
	building_manager = buildings
	resource_manager = resources
	world_manager = world
	navigation = navigation_service
	if not population_manager.delivery_arrived.is_connected(_on_delivery_arrived):
		population_manager.delivery_arrived.connect(_on_delivery_arrived)


func clear() -> void:
	_loads.clear()
	_trips.clear()


func serialize() -> Dictionary:
	return {"loads": _loads.duplicate(true), "trips": _trips.duplicate(true)}


func restore(state: Dictionary) -> void:
	clear()
	var loads: Variant = state.get("loads", {})
	if typeof(loads) == TYPE_DICTIONARY:
		for key: Variant in loads:
			var entry: Variant = loads[key]
			if typeof(entry) == TYPE_DICTIONARY:
				_loads[String(key)] = {
					"resource": String(entry.get("resource", "")),
					"amount": int(entry.get("amount", 0)),
				}
	var trips: Variant = state.get("trips", {})
	if typeof(trips) == TYPE_DICTIONARY:
		for key: Variant in trips:
			if typeof(trips[key]) == TYPE_DICTIONARY:
				_trips[String(key)] = (trips[key] as Dictionary).duplicate(true)


func get_load_amount(villager_id: int) -> int:
	return int((_loads.get(str(villager_id), {}) as Dictionary).get("amount", 0))


func get_load_resource(villager_id: int) -> String:
	return String((_loads.get(str(villager_id), {}) as Dictionary).get("resource", ""))


func is_hauling(villager_id: int) -> bool:
	return _trips.has(str(villager_id))


## Adds goods to what a villager is holding. In instant mode they go straight to stock.
func pick_up(villager_id: int, resource_id: String, amount: int) -> void:
	if amount <= 0:
		return
	if instant:
		_credit(villager_id, resource_id, amount)
		return
	var key: String = str(villager_id)
	var held: Dictionary = _loads.get(key, {"resource": resource_id, "amount": 0})
	if String(held.get("resource", "")) != resource_id:
		# A villager holds one kind of good; flush the old one first.
		_credit(villager_id, String(held.get("resource", "")), int(held.get("amount", 0)))
		held = {"resource": resource_id, "amount": 0}
	held["amount"] = int(held.get("amount", 0)) + amount
	_loads[key] = held


## Sends a villager to the nearest storage with what they hold.
## `return_info` says where to go afterwards. False means nothing could be sent.
func dispatch(villager_id: int, return_info: Dictionary) -> bool:
	var key: String = str(villager_id)
	var held: Dictionary = _loads.get(key, {})
	if held.is_empty() or int(held.get("amount", 0)) <= 0:
		return false
	var node: Villager = population_manager.get_villager_node(villager_id)
	if node == null:
		return false
	var storage: BuildingInstance = find_storage(String(held["resource"]), node.global_position)
	if storage == null:
		return false
	var task: VillagerTask = VillagerTask.deliver(villager_id, storage.id, door_position(storage))
	if not population_manager.start_walking_task(villager_id, task):
		return false
	_trips[key] = return_info.duplicate(true)
	return true


## Walks a worker to the door of their workplace; they go inside on arrival.
func send_to_workplace(villager_id: int, building_id: int) -> void:
	if instant:
		return
	var instance: BuildingInstance = building_manager.get_instance(building_id)
	if instance == null:
		return
	var node: Villager = population_manager.get_villager_node(villager_id)
	population_manager.start_walking_task(
		villager_id, VillagerTask.move(villager_id, door_position(instance, node.global_position if node != null else Vector2.INF))
	)


## Where goods go, in order of preference: wood to the nearest woodcutter's
## lodge, then the storehouse; stone, iron and other materials to a storehouse;
## food to a granary; and the keep when nothing better is built.
const DROP_PREFERENCE: Dictionary = {
	"wood": ["woodcutter", "storage"],
	"materials": ["storage"],
	"food": ["granary"],
	"goods": ["storage"],
}


func find_storage(resource_id: String, from_position: Vector2) -> BuildingInstance:
	var group: String = ResourceManager.storage_group_of(resource_id)
	var tiers: Array = []
	if DROP_PREFERENCE.has(resource_id):
		tiers = DROP_PREFERENCE[resource_id]
	elif DROP_PREFERENCE.has(group):
		tiers = DROP_PREFERENCE[group]
	for definition_id: String in tiers:
		var found: BuildingInstance = _nearest_of(definition_id, from_position)
		if found != null:
			return found
	var keep: BuildingInstance = _nearest_of("keep", from_position)
	if keep != null:
		return keep
	# Last resort: any finished building that can hold this kind of good.
	var best: BuildingInstance = null
	var best_distance: float = INF
	for instance: BuildingInstance in building_manager.get_all():
		if not instance.is_complete():
			continue
		var definition: BuildingDefinition = building_manager.get_definition(instance.definition_id)
		if definition == null or int(definition.storage_capacity.get(group, 0)) <= 0:
			continue
		var distance: float = _center_of(instance, definition).distance_to(from_position)
		if distance < best_distance:
			best_distance = distance
			best = instance
	return best


func _nearest_of(definition_id: String, from_position: Vector2) -> BuildingInstance:
	var best: BuildingInstance = null
	var best_distance: float = INF
	for instance: BuildingInstance in building_manager.get_all():
		if instance.definition_id != definition_id or not instance.is_complete():
			continue
		var definition: BuildingDefinition = building_manager.get_definition(instance.definition_id)
		if definition == null:
			continue
		var distance: float = _center_of(instance, definition).distance_to(from_position)
		if distance < best_distance:
			best_distance = distance
			best = instance
	return best


## Open-air workplaces (fields, orchards, pens) can be entered from any side.
const OPEN_SIDED: Array[String] = ["farm", "orchard", "sheep_pen", "pasture", "cattle_pasture"]


## Where people go to enter a building. Most buildings have a front door on the south side; fields,
## orchards and pens have no door at all, so workers come in from whichever side is nearest to
## `from` (pass the worker's position).
func door_position(instance: BuildingInstance, from: Vector2 = Vector2.INF) -> Vector2:
	var definition: BuildingDefinition = building_manager.get_definition(instance.definition_id)
	var footprint: Vector2i = instance.get_footprint(definition)
	var grid: GridManager = world_manager.grid
	if OPEN_SIDED.has(instance.definition_id) and from.is_finite():
		var best: Vector2i = instance.front_cell(footprint)
		var best_distance: float = INF
		for x: int in range(instance.origin.x - 1, instance.origin.x + footprint.x + 1):
			for y: int in range(instance.origin.y - 1, instance.origin.y + footprint.y + 1):
				var on_ring: bool = x < instance.origin.x or y < instance.origin.y or x >= instance.origin.x + footprint.x or y >= instance.origin.y + footprint.y
				var cell := Vector2i(x, y)
				if not on_ring or not grid.is_inside(cell) or not navigation.is_walkable_cell(cell):
					continue
				var distance: float = grid.cell_to_world(cell).distance_to(from)
				if distance < best_distance:
					best_distance = distance
					best = cell
		return navigation.get_nearest_walkable_world(grid.cell_to_world(grid.clamp_cell(best)))
	var door_cell: Vector2i = instance.front_cell(footprint)
	return navigation.get_nearest_walkable_world(grid.cell_to_world(grid.clamp_cell(door_cell)))


## Anyone holding goods without a delivery in progress drops them in stock.
func on_simulation_tick(step: float) -> void:
	if instant:
		return
	_tend_fields(step)
	# A trip whose delivery order was replaced (player command) is abandoned.
	for key: Variant in _trips.keys():
		var data_for_trip: VillagerData = population_manager.get_villager_data(int(key))
		if (
			data_for_trip == null
			or data_for_trip.current_task == null
			or data_for_trip.current_task.type != GameEnums.TaskType.DELIVER
		):
			_trips.erase(key)
	for key: Variant in _loads.keys():
		if _trips.has(String(key)):
			continue
		var villager_id: int = int(key)
		var data: VillagerData = population_manager.get_villager_data(villager_id)
		var keeps_working: bool = (
			data != null
			and data.current_task != null
			and data.current_task.type == GameEnums.TaskType.GATHER
		)
		if keeps_working:
			continue
		var held: Dictionary = _loads[key]
		_loads.erase(key)
		_credit(villager_id, String(held.get("resource", "")), int(held.get("amount", 0)))


## Farmers wander between spots inside their field while they work.
func _tend_fields(step: float) -> void:
	_tend_timer -= step
	if _tend_timer > 0.0 or workplace_system == null:
		return
	_tend_timer = 2.0
	var grid: GridManager = world_manager.grid
	_send_woodcutters(grid)
	_station_quarry_workers(grid)
	for instance: BuildingInstance in building_manager.get_all():
		if instance.definition_id != "farm" or not instance.is_complete():
			continue
		var workplace: Dictionary = workplace_system.get_workplace(instance.id)
		if workplace.is_empty():
			continue
		var definition: BuildingDefinition = building_manager.get_definition(instance.definition_id)
		var footprint: Vector2i = instance.get_footprint(definition)
		for value: Variant in workplace.get("workers", []):
			var villager_id: int = int(value)
			var data: VillagerData = population_manager.get_villager_data(villager_id)
			var node: Villager = population_manager.get_villager_node(villager_id)
			if data == null or node == null or data.activity != GameEnums.Activity.IDLE or not node.path.is_empty() or population_manager.is_off_duty(villager_id):
				continue
			if randf() > 0.6:
				continue
			var cell := Vector2i(
				instance.origin.x + randi_range(0, maxi(0, footprint.x - 1)),
				instance.origin.y + randi_range(0, maxi(0, footprint.y - 1))
			)
			# Field cells are solid, so the walk ends at the nearest open ground; a target that
			# cannot be reached would leave the farmer "moving" for ever and halt production.
			var spot: Vector2 = navigation.get_nearest_walkable_world(grid.cell_to_world(grid.clamp_cell(cell)))
			population_manager.start_walking_task(villager_id, VillagerTask.move(villager_id, spot))


## Quarry workers each take their own spot on the rock face around the quarry and
## stay there swinging the pickaxe (the production itself stays in WorkplaceSystem).
## True when a path from the villager reaches `spot`. A throttled request (no slot left this
## second) counts as "not now", so the caller tries again on its next sweep.
func _can_walk_to(node: Villager, spot: Vector2) -> bool:
	var navigation: Variant = population_manager.navigation
	if navigation == null:
		return true
	var path: PackedVector2Array = navigation.find_path(node.global_position, spot)
	return not path.is_empty() and path[path.size() - 1].distance_to(spot) <= node.arrival_distance * 2.0


func quarry_slot_cell(instance: BuildingInstance, footprint: Vector2i, index: int) -> Vector2i:
	var ring: Array[Vector2i] = []
	for x: int in range(-1, footprint.x + 1):
		for y: int in range(-1, footprint.y + 1):
			if x >= 0 and x < footprint.x and y >= 0 and y < footprint.y:
				continue
			var cell_offset := Vector2i(x, y)
			var front: Vector2i = instance.front_dir()
			if (front.y == 1 and y == footprint.y) or (front.y == -1 and y == -1) or (front.x == -1 and x == -1) or (front.x == 1 and x == footprint.x):
				continue  # the whole door side stays clear
			ring.append(instance.origin + cell_offset)
	if ring.is_empty():
		return instance.origin
	return ring[(index * 3) % ring.size()]


func _station_quarry_workers(grid: GridManager) -> void:
	for instance: BuildingInstance in building_manager.get_all():
		if instance.definition_id != "quarry" or not instance.is_complete():
			continue
		var workplace: Dictionary = workplace_system.get_workplace(instance.id)
		if workplace.is_empty():
			continue
		var definition: BuildingDefinition = building_manager.get_definition(instance.definition_id)
		var footprint: Vector2i = instance.get_footprint(definition)
		var index: int = 0
		for value: Variant in workplace.get("workers", []):
			var villager_id: int = int(value)
			index += 1
			var data: VillagerData = population_manager.get_villager_data(villager_id)
			var node: Villager = population_manager.get_villager_node(villager_id)
			if data == null or node == null or data.activity != GameEnums.Activity.IDLE or not node.path.is_empty() or population_manager.is_off_duty(villager_id):
				continue
			if get_load_amount(villager_id) > 0:
				continue
			var spot: Vector2 = Vector2.ZERO
			var found: bool = false
			# Try the worker's own slot first, then the others: a slot behind water or walls is
			# unreachable and used to keep the worker walking at it forever.
			for attempt: int in range(4):
				spot = grid.cell_to_world(grid.clamp_cell(quarry_slot_cell(instance, footprint, index + attempt)))
				if node.global_position.distance_to(spot) < 10.0:
					found = true
					break
				if _can_walk_to(node, spot):
					found = true
					break
			if not found or node.global_position.distance_to(spot) < 10.0:
				continue
			population_manager.start_walking_task(villager_id, VillagerTask.move(villager_id, spot))


## Villagers assigned to a woodcutter's camp pick a nearby tree themselves, fell it,
## carry the wood back and carry on; two workers avoid choosing the same tree.
func _send_woodcutters(grid: GridManager) -> void:
	if woodcutting_system == null or workplace_system == null:
		return
	var targeted: Dictionary = {}
	for node: Villager in population_manager.get_all_nodes():
		var task: VillagerTask = node.data.current_task if node.data != null else null
		if task != null and task.type == GameEnums.TaskType.GATHER:
			targeted[task.target_cell] = true
	for instance: BuildingInstance in building_manager.get_all():
		if instance.definition_id != "woodcutter" or not instance.is_complete():
			continue
		var workplace: Dictionary = workplace_system.get_workplace(instance.id)
		if workplace.is_empty() or resource_manager.get_space("wood") <= 0:
			continue  # no room for more wood: the crew waits at the camp
		var camp_cell: Vector2i = instance.origin
		for value: Variant in workplace.get("workers", []):
			var villager_id: int = int(value)
			var data: VillagerData = population_manager.get_villager_data(villager_id)
			var node: Villager = population_manager.get_villager_node(villager_id)
			if data == null or node == null or data.activity != GameEnums.Activity.IDLE or not node.path.is_empty() or population_manager.is_off_duty(villager_id):
				continue
			if get_load_amount(villager_id) > 0:
				continue
			var tree_cell := Vector2i(-1, -1)
			for attempt: int in range(4):
				var around: Vector2i = camp_cell + Vector2i(randi_range(-3, 3), randi_range(-3, 3)) * (1 if attempt == 0 else attempt * 2)
				var found: Vector2i = woodcutting_system.find_nearest_tree(grid.clamp_cell(around), WoodcuttingSystem.SEARCH_RADIUS)
				if found.x >= 0 and (not targeted.has(found) or attempt == 3):
					tree_cell = found
					break
			if tree_cell.x >= 0 and population_manager.command_gather([villager_id], tree_cell, true) > 0:
				targeted[tree_cell] = true


## Drops a villager's load into stock right now (unassigned, demolished, died).
func flush(villager_id: int) -> void:
	var key: String = str(villager_id)
	_trips.erase(key)
	if _loads.has(key):
		var held: Dictionary = _loads[key]
		_loads.erase(key)
		_credit(villager_id, String(held.get("resource", "")), int(held.get("amount", 0)))


func _on_delivery_arrived(villager_id: int) -> void:
	var key: String = str(villager_id)
	var held: Dictionary = _loads.get(key, {})
	var trip: Dictionary = _trips.get(key, {})
	_loads.erase(key)
	_trips.erase(key)
	var leftover: int = _credit(villager_id, String(held.get("resource", "")), int(held.get("amount", 0)))
	var kind: String = String(trip.get("kind", "none"))
	if kind == "workplace":
		var building_id: int = int(trip.get("building_id", -1))
		if leftover > 0 and workplace_system != null:
			workplace_system.call("stash", building_id, leftover)
		var instance: BuildingInstance = building_manager.get_instance(building_id)
		var data: VillagerData = population_manager.get_villager_data(villager_id)
		if instance != null and data != null and data.workplace_id == building_id:
			send_to_workplace(villager_id, building_id)
			return
	elif kind == "tree" and woodcutting_system != null:
		var raw: Array = trip.get("cell", [-1, -1])
		var cell := Vector2i(int(raw[0]), int(raw[1]))
		if not world_manager.has_tree(cell) or world_manager.get_tree_remaining(cell) <= 0:
			cell = woodcutting_system.find_nearest_tree(cell, WoodcuttingSystem.SEARCH_RADIUS)
		if cell.x >= 0 and population_manager.command_gather([villager_id], cell, true) > 0:
			return
	population_manager.complete_task(villager_id)


## Credits goods to stock; returns what did not fit.
func _credit(villager_id: int, resource_id: String, amount: int) -> int:
	if amount <= 0 or resource_id.is_empty():
		return 0
	var fit: int = mini(amount, resource_manager.get_space(resource_id))
	if fit > 0:
		_deposit_counter += 1
		var source_id: String = (
			"haul:%d:%d:%d" % [villager_id, Time.get_ticks_usec(), _deposit_counter]
		)
		if resource_manager.credit(resource_id, fit, source_id, "Delivery"):
			EventBus.resource_gained.emit(resource_id, fit, "Delivery")
		else:
			fit = 0
	if amount - fit > 0:
		EventBus.storage_full.emit(ResourceManager.storage_group_of(resource_id))
	return amount - fit


func _center_of(instance: BuildingInstance, definition: BuildingDefinition) -> Vector2:
	var footprint: Vector2i = instance.get_footprint(definition)
	var grid: GridManager = world_manager.grid
	return grid.cell_to_world(instance.origin) + Vector2(footprint) * grid.cell_size * 0.5
