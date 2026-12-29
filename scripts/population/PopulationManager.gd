class_name PopulationManager
extends Node

## Owns individual villager identities, scheduled needs, and task assignment.
## Villager nodes handle only movement and presentation.

signal population_changed(count)
signal delivery_arrived(villager_id)

var config: ConfigRepository = null
var profession_definitions: Dictionary = {}
var id_generator: IdGenerator = null
var navigation: NavigationService = null
var world_manager: WorldManager = null
var units_layer: Node2D = null
var season_manager: SeasonManager = null
var hauling: HaulingSystem = null
var workplace_system: WorkplaceSystem = null
var building_manager: BuildingManager = null
var name_generator: NameGenerator = null

var villagers: Dictionary = {}
var nodes: Dictionary = {}
var _needs_cursor: int = 0
var _needs_batch: int = 8
var _path_retry_countdown: Dictionary = {}
## Optional `(villager_id) -> bool`: true when the villager should be heading to bed (set by the game session).
var bedtime_check: Callable = Callable()
var _path_retry_cursor: int = 0
var _adult_age: int = 16
var _old_age: int = 60


func setup(
	game_config: ConfigRepository,
	professions: Array[ProfessionDefinition],
	ids: IdGenerator,
	navigation_service: NavigationService,
	world: WorldManager,
	unit_parent: Node2D,
	seasons: SeasonManager
) -> void:
	config = game_config
	id_generator = ids
	navigation = navigation_service
	world_manager = world
	units_layer = unit_parent
	season_manager = seasons
	profession_definitions.clear()
	for definition: ProfessionDefinition in professions:
		profession_definitions[definition.id] = definition
	name_generator = NameGenerator.new()
	name_generator.setup(DefinitionRepository.load_names())
	_needs_batch = maxi(1, config.get_int("simulation.needs_update_batch", 8))
	_adult_age = maxi(1, config.get_int("population.adult_age", 16))
	_old_age = maxi(_adult_age + 1, config.get_int("population.old_age", 60))


func spawn_starting_population(
	count: int, origin_cell: Vector2i, seed_value: int, starting_home_id: int
) -> bool:
	clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 313
	var min_age: int = config.get_int("population.starting_age_min", 18)
	var max_age: int = maxi(min_age, config.get_int("population.starting_age_max", 38))
	for i: int in range(maxi(0, count)):
		var villager := VillagerData.new()
		villager.id = id_generator.next_id()
		villager.villager_name = name_generator.generate(i, seed_value)
		villager.age = rng.randi_range(min_age, max_age)
		villager.home_id = starting_home_id
		villager.workplace_id = -1
		villager.profession_id = "builder" if i == count - 1 else "woodcutter"
		villager.health = 100.0
		villager.hunger = 0.0
		villager.warmth = 100.0
		villager.morale = 75.0
		villager.life_stage = villager.get_life_stage(_adult_age, _old_age)
		villager.activity = GameEnums.Activity.IDLE
		villager.current_task = VillagerTask.idle(villager.id)
		var offset := Vector2(float(i % 3) - 1.0, float(int(i / 3))) * world_manager.grid.cell_size
		var spawn_world: Vector2 = world_manager.grid.cell_to_world(origin_cell) + offset
		villager.position = navigation.get_nearest_walkable_world(spawn_world)
		_create_villager(villager)
		EventBus.villager_spawned.emit(villager.id)
	population_changed.emit(get_population_count())
	return get_population_count() == count


## Adds one adult villager at the nearest walkable point to `spawn_world`.
func create_villager(home_id: int, spawn_world: Vector2) -> int:
	if world_manager == null or navigation == null:
		return -1
	var villager := VillagerData.new()
	villager.id = id_generator.next_id()
	villager.villager_name = name_generator.generate(villager.id, world_manager.seed_value)
	villager.age = maxi(config.get_int("population.starting_age_min", 18), _adult_age)
	villager.home_id = home_id
	villager.workplace_id = -1
	villager.profession_id = "woodcutter"
	villager.health = 100.0
	villager.warmth = 100.0
	villager.morale = 75.0
	villager.life_stage = villager.get_life_stage(_adult_age, _old_age)
	villager.activity = GameEnums.Activity.IDLE
	villager.current_task = VillagerTask.idle(villager.id)
	villager.position = navigation.get_nearest_walkable_world(spawn_world)
	_create_villager(villager)
	EventBus.villager_spawned.emit(villager.id)
	population_changed.emit(get_population_count())
	return villager.id


## Only adults do jobs, build, gather or train as soldiers: children play and grow up, elders rest.
func is_working_age(villager_id: int) -> bool:
	var data: VillagerData = get_villager_data(villager_id)
	return data != null and data.life_stage == GameEnums.LifeStage.ADULT


## The settlement by age and duty: children and elders count towards housing but not the workforce.
func census(military_count: int) -> Dictionary:
	var result: Dictionary = {"adults": 0, "children": 0, "elders": 0, "assigned": 0, "available": 0, "military": military_count, "total": villagers.size()}
	for id: Variant in villagers.keys():
		var data: VillagerData = villagers[id] as VillagerData
		if data == null:
			continue
		match data.life_stage:
			GameEnums.LifeStage.CHILD:
				result["children"] += 1
			GameEnums.LifeStage.ELDER:
				result["elders"] += 1
			_:
				result["adults"] += 1
				if data.workplace_id >= 0 and data.profession_id != "soldier":
					result["assigned"] += 1
	result["available"] = get_idle_ids().size()
	return result


## Free villagers: standing still, no workplace, not soldiers.
func get_idle_ids() -> Array[int]:
	var result: Array[int] = []
	for id: Variant in villagers.keys():
		var data: VillagerData = villagers[id] as VillagerData
		if (
			data != null
			and data.activity == GameEnums.Activity.IDLE
			and data.workplace_id < 0
			and data.life_stage == GameEnums.LifeStage.ADULT
			and data.profession_id != "soldier"
			and (data.life_state == "" or data.life_state == "at_fire")
		):
			result.append(int(id))
		elif data != null and data.life_state == "to_fire" and data.workplace_id < 0:
			result.append(int(id))  # still walking to the fire: free for work
	result.sort()
	return result


func _create_villager(villager: VillagerData) -> Villager:
	var node := Villager.new()
	node.name = "Villager_%d" % villager.id
	units_layer.add_child(node)
	node.setup(villager, config, world_manager.grid.world_bounds())
	villagers[villager.id] = villager
	nodes[villager.id] = node
	return node


func clear() -> void:
	for id: Variant in nodes.keys():
		var node: Villager = nodes[id] as Villager
		if node != null and is_instance_valid(node):
			node.queue_free()
	villagers.clear()
	nodes.clear()
	_needs_cursor = 0
	_path_retry_countdown.clear()
	_path_retry_cursor = 0


## Removes a villager who died. Callers clear workplace or order state first.
func remove_villager(villager_id: int) -> bool:
	if not villagers.has(villager_id):
		return false
	var node: Villager = nodes.get(villager_id, null) as Villager
	if node != null and is_instance_valid(node):
		node.queue_free()
	villagers.erase(villager_id)
	nodes.erase(villager_id)
	_path_retry_countdown.erase(villager_id)
	population_changed.emit(get_population_count())
	return true


func has_villager(villager_id: int) -> bool:
	return villagers.has(villager_id)


func get_population_count() -> int:
	return villagers.size()


func get_villager_data(villager_id: int) -> VillagerData:
	return villagers.get(villager_id, null) as VillagerData


func get_villager_node(villager_id: int) -> Villager:
	return nodes.get(villager_id, null) as Villager


func get_all_nodes() -> Array[Villager]:
	var result: Array[Villager] = []
	for id: Variant in nodes.keys():
		var node: Villager = nodes[id] as Villager
		if node != null:
			result.append(node)
	return result


func get_villager_at_world(world_position: Vector2, radius: float = 14.0) -> int:
	var best_id: int = -1
	var best_distance: float = radius
	for id: Variant in nodes.keys():
		var node: Villager = nodes[id] as Villager
		if node == null or (node.data != null and node.data.inside_id >= 0):
			continue  # asleep indoors: nothing to click
		var distance: float = node.global_position.distance_to(world_position)
		if distance <= best_distance:
			best_distance = distance
			best_id = int(id)
	return best_id


## Group move shape (see Formation); cycled with C.
var formation: int = Formation.SQUARE


## Optional hook (ShipSystem.try_ferry): offered group moves first; returns true if it took over.
var ferry_hook: Callable = Callable()


func command_move(villager_ids: Array, destination: Vector2, skip_ferry: bool = false) -> int:
	if not skip_ferry and ferry_hook.is_valid() and bool(ferry_hook.call(villager_ids, destination)):
		return villager_ids.size()
	var members: Array[int] = []
	var centre := Vector2.ZERO
	for value: Variant in villager_ids:
		var node: Villager = get_villager_node(int(value))
		if node != null and get_villager_data(int(value)) != null:
			members.append(int(value))
			centre += node.global_position
	if members.is_empty():
		return 0
	centre /= float(members.size())
	var spacing: float = world_manager.grid.cell_size * 0.8
	var places: Array[Vector2] = Formation.offsets(formation, members.size(), destination - centre, spacing)
	var index: int = 0
	var commanded: int = 0
	for villager_id: int in members:
		var node: Villager = get_villager_node(villager_id)
		var data: VillagerData = get_villager_data(villager_id)
		var target: Vector2 = navigation.get_nearest_walkable_world(destination + places[index])
		_path_retry_countdown.erase(villager_id)
		data.current_task = VillagerTask.move(villager_id, target)
		data.activity = GameEnums.Activity.MOVING
		node.set_path(navigation.find_path(node.global_position, target))
		EventBus.villager_state_changed.emit(villager_id)
		index += 1
		commanded += 1
	if commanded > 0:
		var reachable: bool = false
		for villager_id: int in members:
			var walker: Villager = get_villager_node(villager_id)
			if not walker.path.is_empty() or walker.global_position.distance_to(get_villager_data(villager_id).current_task.destination) < world_manager.grid.cell_size * 2.0:
				reachable = true
		# No route to the spot (water, walls, a closed pocket): show a red cross instead of a green ring.
		EventBus.destination_marked.emit(destination, "move" if reachable else "invalid", {"ids": members})
	return commanded


## True while daily life owns the villager (asleep, walking to bed, eating, drinking, indoors).
## Work systems that hand out jobs on their own must leave such people alone; only the player,
## or an emergency that passes `override_routine`, may give them an order.
func is_off_duty(villager_id: int) -> bool:
	var data: VillagerData = get_villager_data(villager_id)
	if data == null:
		return false
	if data.inside_id >= 0 or DailyLifeSystem.OFF_DUTY_STATES.has(data.life_state):
		return true
	# Bedtime has come: no new errands, or the walk home is never allowed to start while
	# work areas and hauling keep handing out the next job.
	return bedtime_check.is_valid() and bool(bedtime_check.call(villager_id))


## `automatic` marks a job handed out by a work system (not a player order): it is refused for
## off-duty villagers, so a sleeper is not woken to walk to a field in the middle of the night.
func command_gather(villager_ids: Array, cell: Vector2i, automatic: bool = false) -> int:
	if not world_manager.has_tree(cell):
		EventBus.notify("No tree at that location.", GameEnums.NotificationKind.WARNING)
		return 0
	var commanded: int = 0
	var index: int = 0
	for value: Variant in villager_ids:
		var villager_id: int = int(value)
		var node: Villager = get_villager_node(villager_id)
		var data: VillagerData = get_villager_data(villager_id)
		if node == null or data == null or data.life_stage != GameEnums.LifeStage.ADULT or (automatic and is_off_duty(villager_id)):
			continue
		var offset: Vector2i = _adjacent_offset(index)
		var work_cell: Vector2i = world_manager.grid.clamp_cell(cell + offset)
		var work_position: Vector2 = navigation.get_nearest_walkable_world(
			world_manager.grid.cell_to_world(work_cell)
		)
		_path_retry_countdown.erase(villager_id)
		data.current_task = VillagerTask.gather(villager_id, cell, work_position)
		_assign_profession(villager_id, "woodcutter")
		data.activity = GameEnums.Activity.MOVING
		node.set_path(navigation.find_path(node.global_position, work_position))
		EventBus.villager_state_changed.emit(villager_id)
		index += 1
		commanded += 1
	return commanded


## Sends villagers to hand-mine the deposit at `cell` (stone, iron or gold) from the nearest standing spot.
func command_mine(villager_ids: Array, cell: Vector2i, profession_id: String, automatic: bool = false) -> int:
	var commanded: int = 0
	for value: Variant in villager_ids:
		var villager_id: int = int(value)
		var node: Villager = get_villager_node(villager_id)
		var data: VillagerData = get_villager_data(villager_id)
		if node == null or data == null or data.life_stage != GameEnums.LifeStage.ADULT or (automatic and is_off_duty(villager_id)):
			continue
		var work_cell: Vector2i = world_manager.grid.clamp_cell(cell + _adjacent_offset(commanded))
		var work_position: Vector2 = navigation.get_nearest_walkable_world(world_manager.grid.cell_to_world(work_cell))
		_path_retry_countdown.erase(villager_id)
		data.current_task = VillagerTask.mine(villager_id, cell, work_position)
		_assign_profession(villager_id, profession_id)
		data.activity = GameEnums.Activity.MOVING
		node.set_path(navigation.find_path(node.global_position, work_position))
		EventBus.villager_state_changed.emit(villager_id)
		commanded += 1
	return commanded


func assign_builders(
	building_id: int, preferred_ids: Array, max_workers: int, origin: Vector2i, footprint: Vector2i
) -> int:
	var candidates: Array[int] = []
	for value: Variant in preferred_ids:
		var villager_id: int = int(value)
		if has_villager(villager_id) and is_working_age(villager_id) and not candidates.has(villager_id):
			candidates.append(villager_id)
	# Villagers the player selected all go to work; only automatic helpers are capped.
	var explicit: bool = not candidates.is_empty()
	if candidates.is_empty():
		candidates = _find_nearest_idle_villagers(origin, footprint, max_workers)
	if candidates.is_empty():
		return 0
	var limit: int = candidates.size() if explicit else mini(candidates.size(), maxi(1, max_workers))
	var assigned: int = 0
	for i: int in range(limit):
		if _assign_build_task(candidates[i], building_id, origin, footprint, i):
			assigned += 1
	return assigned


func _find_nearest_idle_villagers(origin: Vector2i, footprint: Vector2i, limit: int) -> Array[int]:
	var center: Vector2 = (
		world_manager.grid.cell_to_world(origin)
		+ Vector2(footprint) * world_manager.grid.cell_size * 0.5
	)
	var radius: float = (
		float(config.get_int("construction.builder_assign_radius_cells", 24))
		* world_manager.grid.cell_size
	)
	var candidates: Array[Dictionary] = []
	for id: Variant in villagers.keys():
		var villager_id: int = int(id)
		var data: VillagerData = get_villager_data(villager_id)
		var node: Villager = get_villager_node(villager_id)
		if data == null or node == null or data.life_stage != GameEnums.LifeStage.ADULT:
			continue
		# Automatic helpers never come from a workplace or the army.
		if data.workplace_id >= 0 or data.profession_id == "soldier":
			continue
		var distance: float = node.global_position.distance_to(center)
		if distance > radius:
			continue
		var idle_bonus: float = (
			0.0 if data.current_task.type == GameEnums.TaskType.NONE else 100000.0
		)
		candidates.append({"id": villager_id, "sort": distance + idle_bonus})
	candidates.sort_custom(func(a, b): return float(a["sort"]) < float(b["sort"]))
	var result: Array[int] = []
	for i: int in range(mini(limit, candidates.size())):
		result.append(int(candidates[i]["id"]))
	return result


func _assign_build_task(
	villager_id: int, building_id: int, origin: Vector2i, footprint: Vector2i, index: int
) -> bool:
	var node: Villager = get_villager_node(villager_id)
	var data: VillagerData = get_villager_data(villager_id)
	if node == null or data == null:
		return false
	var side: int = index % 4
	var candidate: Vector2i = origin
	match side:
		0:
			candidate = Vector2i(origin.x - 1, origin.y + index % maxi(1, footprint.y))
		1:
			candidate = Vector2i(origin.x + footprint.x, origin.y + index % maxi(1, footprint.y))
		2:
			candidate = Vector2i(origin.x + index % maxi(1, footprint.x), origin.y - 1)
		3:
			candidate = Vector2i(origin.x + index % maxi(1, footprint.x), origin.y + footprint.y)
	var work_cell: Vector2i = world_manager.grid.clamp_cell(candidate)
	var work_position: Vector2 = navigation.get_nearest_walkable_world(
		world_manager.grid.cell_to_world(work_cell)
	)
	_path_retry_countdown.erase(villager_id)
	data.current_task = VillagerTask.build(villager_id, building_id, origin, work_position)
	_assign_profession(villager_id, "builder")
	data.activity = GameEnums.Activity.MOVING
	node.set_path(navigation.find_path(node.global_position, work_position))
	EventBus.villager_state_changed.emit(villager_id)
	return true


func _adjacent_offset(index: int) -> Vector2i:
	var offsets: Array[Vector2i] = [
		Vector2i(1, 0),
		Vector2i(-1, 0),
		Vector2i(0, 1),
		Vector2i(0, -1),
		Vector2i(1, 1),
		Vector2i(-1, -1),
		Vector2i(1, -1),
		Vector2i(-1, 1),
	]
	return offsets[index % offsets.size()]


func _assign_profession(villager_id: int, profession_id: String) -> void:
	var definition: ProfessionDefinition = (
		profession_definitions.get(profession_id, null) as ProfessionDefinition
	)
	if definition == null or not definition.prototype_enabled:
		return
	var data: VillagerData = get_villager_data(villager_id)
	if data != null:
		data.profession_id = profession_id


func reissue_task_path(villager_id: int) -> void:
	var node: Villager = get_villager_node(villager_id)
	var data: VillagerData = get_villager_data(villager_id)
	if node == null or data == null or data.current_task == null:
		return
	if data.current_task.type == GameEnums.TaskType.NONE or data.current_task.completed:
		return
	node.set_path(navigation.find_path(node.global_position, data.current_task.destination))


## A building has just been put down: anyone standing on its ground is moved out to the nearest
## open spot, and anyone whose walk crosses it (or ends in it) gets a fresh route. Without this a
## villager or soldier caught under a new site stays frozen until the player moves them by hand.
func unblock_area(origin: Vector2i, footprint: Vector2i) -> int:
	if navigation == null:
		return 0
	var area := Rect2i(origin, footprint)
	var fixed: int = 0
	for id: Variant in nodes.keys():
		var node: Villager = nodes[id] as Villager
		var data: VillagerData = villagers.get(id, null) as VillagerData
		if node == null or data == null or not node.visible and data.activity == GameEnums.Activity.GARRISONED:
			continue
		var changed: bool = false
		if area.has_point(navigation.world_to_cell(node.global_position)):
			var spot: Vector2 = navigation.get_nearest_walkable_world(node.global_position)
			node.global_position = spot
			data.position = spot
			changed = true
		var task: VillagerTask = data.current_task
		if task != null and task.type != GameEnums.TaskType.NONE and not task.completed:
			if area.has_point(navigation.world_to_cell(task.destination)) and task.type != GameEnums.TaskType.BUILD:
				task.destination = navigation.get_nearest_walkable_world(task.destination)
				changed = true
			if not changed:
				for point: Vector2 in node.path:
					if area.has_point(navigation.world_to_cell(point)):
						changed = true
						break
			if changed:
				reissue_task_path(int(id))
		if changed:
			fixed += 1
	return fixed


## Starts a walking task (move or deliver) for one villager.
func start_walking_task(villager_id: int, task: VillagerTask, override_routine: bool = false) -> bool:
	var node: Villager = get_villager_node(villager_id)
	var data: VillagerData = get_villager_data(villager_id)
	if node == null or data == null or task == null:
		return false
	# Daily life's own walks and emergency orders (garrison, posts) may interrupt a routine; the
	# work systems' errands may not.
	if not override_routine and task.target_id != DailyLifeSystem.MOVE_MARK and is_off_duty(villager_id):
		return false
	_path_retry_countdown.erase(villager_id)
	data.current_task = task
	data.activity = GameEnums.Activity.MOVING
	node.set_path(navigation.find_path(node.global_position, task.destination))
	EventBus.villager_state_changed.emit(villager_id)
	return true


func set_activity(villager_id: int, activity: int) -> void:
	var data: VillagerData = get_villager_data(villager_id)
	if data == null or data.activity == activity:
		return
	data.activity = activity
	EventBus.villager_state_changed.emit(villager_id)


func is_villager_near(villager_id: int, world_position: Vector2, distance: float) -> bool:
	var node: Villager = get_villager_node(villager_id)
	return node != null and node.global_position.distance_to(world_position) <= distance


func get_active_tasks(task_type: int) -> Array[VillagerTask]:
	var result: Array[VillagerTask] = []
	for id: Variant in villagers.keys():
		var data: VillagerData = villagers[id] as VillagerData
		if (
			data != null
			and data.current_task != null
			and data.current_task.type == task_type
			and not data.current_task.completed
		):
			result.append(data.current_task)
	return result


func get_active_builder_count(building_id: int) -> int:
	var count: int = 0
	for id: Variant in villagers.keys():
		var data: VillagerData = villagers[id] as VillagerData
		if data == null or data.current_task == null:
			continue
		if (
			data.current_task.type == GameEnums.TaskType.BUILD
			and data.current_task.target_id == building_id
			and data.activity == GameEnums.Activity.BUILDING
		):
			count += 1
	return count


func get_assigned_builder_ids(building_id: int) -> Array[int]:
	var result: Array[int] = []
	for id: Variant in villagers.keys():
		var data: VillagerData = villagers[id] as VillagerData
		if (
			data != null
			and data.current_task != null
			and data.current_task.type == GameEnums.TaskType.BUILD
			and data.current_task.target_id == building_id
		):
			result.append(data.id)
	return result


func cancel_tasks(villager_ids: Array) -> void:
	for value: Variant in villager_ids:
		var villager_id: int = int(value)
		var data: VillagerData = get_villager_data(villager_id)
		var node: Villager = get_villager_node(villager_id)
		if data == null or node == null:
			continue
		_path_retry_countdown.erase(villager_id)
		data.current_task = VillagerTask.idle(villager_id)
		data.activity = GameEnums.Activity.IDLE
		node.set_path(PackedVector2Array())
		EventBus.villager_state_changed.emit(villager_id)


func complete_task(villager_id: int) -> void:
	cancel_tasks([villager_id])


func set_selection(villager_ids: Array) -> void:
	var selected: Dictionary = {}
	for id: Variant in villager_ids:
		selected[int(id)] = true
	for id: Variant in nodes.keys():
		var node: Villager = nodes[id] as Villager
		if node != null:
			node.set_selected(selected.has(int(id)))


func set_camera_rotation(radians: float) -> void:
	for id: Variant in nodes.keys():
		var node: Villager = nodes[id] as Villager
		if node != null:
			node.set_camera_rotation(radians)


func on_simulation_tick(_step: float) -> void:
	var ids: Array = nodes.keys()
	var retry_ready: Dictionary = {}
	for id: Variant in ids:
		var node: Villager = nodes[id] as Villager
		var data: VillagerData = villagers[id] as VillagerData
		if node == null or data == null or data.current_task == null:
			continue
		if not node.has_reached_destination():
			continue
		if data.activity == GameEnums.Activity.MOVING:
			var distance_to_task: float = node.global_position.distance_to(
				data.current_task.destination
			)
			if distance_to_task > node.arrival_distance * 2.0:
				# Empty paths can be throttled or unreachable. Cool down attempted
				# retries, but do not penalize requests still waiting for a slot.
				var countdown: int = int(_path_retry_countdown.get(data.id, 0))
				if countdown > 0:
					_path_retry_countdown[data.id] = countdown - 1
				else:
					retry_ready[data.id] = true
				continue
		match data.current_task.type:
			GameEnums.TaskType.MOVE:
				data.current_task.completed = true
				set_activity(data.id, GameEnums.Activity.IDLE)
			GameEnums.TaskType.GATHER:
				set_activity(data.id, GameEnums.Activity.GATHERING)
			GameEnums.TaskType.BUILD:
				set_activity(data.id, GameEnums.Activity.BUILDING)
			GameEnums.TaskType.DELIVER:
				# The hauling system deposits the load and always gives a new order.
				delivery_arrived.emit(data.id)
	_retry_paths_round_robin(ids, retry_ready)


func _retry_paths_round_robin(ids: Array, retry_ready: Dictionary) -> void:
	if ids.is_empty() or retry_ready.is_empty() or navigation == null:
		return
	var start: int = _path_retry_cursor % ids.size()
	for offset: int in range(ids.size()):
		var index: int = (start + offset) % ids.size()
		var villager_id: int = int(ids[index])
		if not retry_ready.has(villager_id):
			continue
		if not navigation.can_request_path():
			_path_retry_cursor = index
			return
		reissue_task_path(villager_id)
		_path_retry_countdown[villager_id] = 5
		_path_retry_cursor = (index + 1) % ids.size()
		_note_retry_result(villager_id)


## A walk whose path keeps coming back empty (a door behind walls, water in the way) is abandoned
## after this many retries, instead of leaving the villager "walking" forever.
const MAX_PATH_RETRIES: int = 6
var _path_failures: Dictionary = {}  ## villager id -> {"task": VillagerTask, "count": int}

signal path_gave_up(villager_id: int)


func _note_retry_result(villager_id: int) -> void:
	var data: VillagerData = get_villager_data(villager_id)
	var node: Villager = get_villager_node(villager_id)
	if data == null or node == null or data.current_task == null:
		return
	# A partial path (the finder's "closest reachable point") ends short of the goal: that is a failure too.
	# The same distance the retry loop uses to decide a villager has not arrived, so a path that ends
	# short of it can never be mistaken for success (it used to allow a whole cell of slack, which hid
	# a stone miner standing 45 px from the quarry door for three days).
	var reaches: bool = not node.path.is_empty() and node.path[node.path.size() - 1].distance_to(data.current_task.destination) <= node.arrival_distance * 2.0
	if reaches:
		_path_failures.erase(villager_id)
		return
	var entry: Dictionary = _path_failures.get(villager_id, {})
	if entry.get("task") != data.current_task:
		entry = {"task": data.current_task, "count": 0}
	entry["count"] = int(entry["count"]) + 1
	_path_failures[villager_id] = entry
	if int(entry["count"]) >= MAX_PATH_RETRIES:
		_path_failures.erase(villager_id)
		data.current_task.completed = true
		# Standing at the closest reachable spot, a few cells from a door that is walled in, counts as
		# arrived (a worker simply works from there); anywhere farther the walk really failed.
		data.current_task.unreachable = node.global_position.distance_to(data.current_task.destination) > world_manager.grid.cell_size * 3.0
		set_activity(villager_id, GameEnums.Activity.IDLE)
		path_gave_up.emit(villager_id)


func on_day_passed(_day: int, _season_id: String, _year: int) -> void:
	if villagers.is_empty() or config == null or season_manager == null:
		return
	var ids: Array = villagers.keys()
	var count: int = mini(_needs_batch, ids.size())
	var hunger_gain: float = config.get_float("population.hunger_gain_per_day", 4.0)
	var warmth_recovery: float = config.get_float("population.warmth_recovery_per_day", 5.0)
	var warmth_loss: float = season_manager.get_modifier("warmth_loss", 0.0)
	var health_recovery: float = (
		config.get_float("population.health_regen_per_day", 0.5)
		* season_manager.get_modifier("health_recovery", 1.0)
	)
	for i: int in range(count):
		var index: int = (_needs_cursor + i) % ids.size()
		var data: VillagerData = villagers[ids[index]] as VillagerData
		if data == null:
			continue
		data.hunger = clampf(data.hunger + hunger_gain, 0.0, 100.0)
		if warmth_loss > 0.0:
			data.warmth = clampf(data.warmth - warmth_loss, 0.0, 100.0)
		else:
			data.warmth = clampf(data.warmth + warmth_recovery, 0.0, 100.0)
		if data.warmth < 20.0:
			data.health = clampf(data.health - 1.0, 0.0, 100.0)
		elif data.hunger < 80.0:
			data.health = clampf(data.health + health_recovery, 0.0, 100.0)
		data.morale = clampf((data.health + (100.0 - data.hunger) + data.warmth) / 3.0, 0.0, 100.0)
		data.life_stage = data.get_life_stage(_adult_age, _old_age)
		EventBus.villager_state_changed.emit(data.id)
	_needs_cursor = (_needs_cursor + count) % ids.size()


func assign_workplace(villager_id: int, building_id: int, profession_id: String) -> bool:
	var data: VillagerData = get_villager_data(villager_id)
	if data == null or profession_id.is_empty():
		return false
	if data.life_stage != GameEnums.LifeStage.ADULT and (building_id >= 0 or profession_id == "soldier"):
		return false  # children and elders hold no jobs and never become soldiers
	data.workplace_id = building_id
	data.profession_id = profession_id
	EventBus.villager_state_changed.emit(villager_id)
	return true


func clear_workplace(villager_id: int) -> bool:
	var data: VillagerData = get_villager_data(villager_id)
	if data == null:
		return false
	data.workplace_id = -1
	EventBus.villager_state_changed.emit(villager_id)
	return true


func apply_housing_morale(delta: float) -> void:
	if is_zero_approx(delta):
		return
	for id: Variant in villagers.keys():
		var data: VillagerData = villagers[id] as VillagerData
		if data == null:
			continue
		data.morale = clampf(data.morale + delta, 0.0, 100.0)
		EventBus.villager_state_changed.emit(data.id)


func apply_food_shortage(_shortage: int, health_loss: float) -> void:
	for id: Variant in villagers.keys():
		var data: VillagerData = villagers[id] as VillagerData
		if data == null:
			continue
		data.health = clampf(data.health - maxf(0.0, health_loss), 0.0, 100.0)
		data.morale = clampf(data.morale - 1.0, 0.0, 100.0)
		EventBus.villager_state_changed.emit(data.id)


func _rank_suffix(data: VillagerData) -> String:
	if data.profession_id != "soldier" or not rank_provider.is_valid():
		return ""
	var rank: int = clampi(int(rank_provider.call(data.id)), 0, RANK_NAMES.size() - 1)
	return "" if rank == 0 else " (%s)" % RANK_NAMES[rank]


## Optional hook (soldier id -> rank 0..2) set by the session for veterancy.
var rank_provider: Callable = Callable()
const RANK_NAMES: Array[String] = ["", "Veteran", "Elite"]


func get_villager_info(villager_id: int) -> Dictionary:
	var data: VillagerData = get_villager_data(villager_id)
	var node: Villager = get_villager_node(villager_id)
	if data == null or node == null:
		return {}
	var profession: ProfessionDefinition = (
		profession_definitions.get(data.profession_id, null) as ProfessionDefinition
	)
	var status: Dictionary = VillagerStatus.describe(data, self)
	var display_profession: String = VillagerStatus.display_profession(data, self)
	return {
		"id": data.id,
		"name": data.villager_name,
		"profession": _profession_text(data, profession, display_profession),
		"age": data.age,
		"life_stage": data.life_stage,
		"spouse_id": data.spouse_id,
		"profession_id": data.profession_id,
		"task_type":
		data.current_task.type if data.current_task != null else GameEnums.TaskType.NONE,
		"health": data.health,
		"hunger": data.hunger,
		"thirst": data.thirst,
		"fatigue": data.fatigue,
		"warmth": data.warmth,
		"morale": data.morale,
		"activity": data.activity,
		"task": String(status["text"]),
		"status": status,
		"display_profession_id": display_profession,
		"movement": node.get_movement_status(),
		"position": [data.position.x, data.position.y],
	}


func _profession_text(data: VillagerData, profession: ProfessionDefinition, display_id: String = "") -> String:
	if data.life_stage == GameEnums.LifeStage.CHILD:
		return "Child"
	if data.life_stage == GameEnums.LifeStage.ELDER:
		return "Retired elder"
	if display_id != "" and display_id != data.profession_id:
		var shown: ProfessionDefinition = profession_definitions.get(display_id, null) as ProfessionDefinition
		return (shown.display_name if shown != null else display_id.capitalize()) + _rank_suffix(data)
	return (profession.display_name if profession != null else data.profession_id) + _rank_suffix(data)


func serialize() -> Dictionary:
	var result: Array = []
	for id: Variant in villagers.keys():
		var data: VillagerData = villagers[id] as VillagerData
		if data != null:
			var node: Villager = get_villager_node(data.id)
			if node != null:
				data.position = node.global_position
			result.append(data.serialize())
	return {"villagers": result, "needs_cursor": _needs_cursor}


func restore(state: Dictionary) -> bool:
	if typeof(state) != TYPE_DICTIONARY:
		return false
	var saved: Variant = state.get("villagers", null)
	if typeof(saved) != TYPE_ARRAY:
		return false
	clear()
	for entry: Variant in saved:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var data: VillagerData = VillagerData.from_dictionary(entry)
		if data.id < 0:
			continue
		id_generator.observe(data.id)
		var node: Villager = _create_villager(data)
		if (
			data.current_task != null
			and data.current_task.type != GameEnums.TaskType.NONE
			and not data.current_task.completed
		):
			node.set_path(navigation.find_path(node.global_position, data.current_task.destination))
	_needs_cursor = maxi(0, int(state.get("needs_cursor", 0)))
	population_changed.emit(get_population_count())
	return true
