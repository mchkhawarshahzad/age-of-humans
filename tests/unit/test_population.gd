class_name TestPopulation
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Individual population, selection and movement")
	var villagers: Array = session.population_manager.serialize()["villagers"]
	a.equal(villagers.size(), 5, "five starting villagers spawn")
	var ids: Dictionary = {}
	for entry: Variant in villagers:
		var data: Dictionary = entry
		ids[int(data["id"])] = true
	a.equal(ids.size(), 5, "villager IDs are unique")
	for entry: Variant in villagers:
		var data: Dictionary = entry
		a.check(String(data["name"]).length() > 2, "villager has an individual name")
		a.check(
			String(data["profession"]) == "woodcutter" or String(data["profession"]) == "builder",
			"villager has a prototype profession"
		)

	_test_fair_retries(a, session)
	session.camera_controller.set_orientation(0)
	await session.get_tree().process_frame
	var first: Villager = session.population_manager.get_all_nodes()[0]
	var screen_point: Vector2 = session.camera_controller.world_to_screen(first.global_position)
	session.selection_controller.call("_handle_single_click", screen_point, false)
	var selected: Array = session.selection_controller.get_selected_villager_ids()
	a.equal(selected.size(), 1, "single click selects one villager")
	a.equal(int(selected[0]), first.data.id, "single click selects the clicked villager")
	var group_rect := Rect2(Vector2(0, 0), session.camera_controller.get_viewport_rect().size)
	session.selection_controller.call("_select_villagers_in_rect", group_rect, false)
	a.check(
		session.selection_controller.get_selected_villager_ids().size() >= 2,
		"drag rectangle selects multiple villagers"
	)
	session.selection_controller.clear_selection()
	var selection_ids: Array = session.population_manager.villagers.keys()
	session.population_manager.set_selection(
		[selection_ids[0], selection_ids[2], selection_ids[0], -1]
	)
	for i: int in range(selection_ids.size()):
		a.equal(
			session.population_manager.get_villager_node(int(selection_ids[i])).is_selected(),
			i == 0 or i == 2,
			"selection membership is correct for villager %d" % i
		)
	session.population_manager.set_selection([])
	a.check(
		not session.population_manager.get_villager_node(int(selection_ids[0])).is_selected(),
		"clearing selection removes visual state"
	)

	var original_simulation: Dictionary = SimulationManager.serialize()
	SimulationManager.set_speed(1.0)
	Engine.time_scale = 4.0
	var moving_ids: Array[int] = []
	var destinations: Dictionary = {}
	for i: int in range(3):
		var node: Villager = session.population_manager.get_all_nodes()[i]
		var destination: Vector2 = session.navigation.get_nearest_walkable_world(
			node.global_position + Vector2(48.0 + 16.0 * float(i), 32.0)
		)
		moving_ids.append(node.data.id)
		destinations[node.data.id] = destination
	session.population_manager.command_move(moving_ids.duplicate(), destinations[moving_ids[0]])
	# Give each unit its own nearby destination for a simultaneous movement test.
	for villager_id: int in moving_ids:
		var node: Villager = session.population_manager.get_villager_node(villager_id)
		var path: PackedVector2Array = session.navigation.find_path(
			node.global_position, destinations[villager_id]
		)
		node.set_path(path)
	for _frame: int in range(240):
		var all_arrived: bool = true
		for villager_id: int in moving_ids:
			if not (
				session.population_manager.get_villager_node(villager_id).has_reached_destination()
			):
				all_arrived = false
				break
		if all_arrived:
			break
		await session.get_tree().physics_frame
	Engine.time_scale = 1.0
	SimulationManager.restore(original_simulation)
	var reached: int = 0
	var inside_bounds: bool = true
	var bounds: Rect2 = session.grid.world_bounds()
	for villager_id: int in moving_ids:
		var node: Villager = session.population_manager.get_villager_node(villager_id)
		if node.has_reached_destination():
			reached += 1
		if not bounds.has_point(node.global_position):
			inside_bounds = false
	a.equal(reached, 3, "multiple villagers reach their destinations")
	a.check(inside_bounds, "villagers remain inside map boundaries")
	var extreme_path: PackedVector2Array = session.navigation.find_path(
		Vector2(-1000, -1000), Vector2(1.0e6, 1.0e6)
	)
	var extreme_inside: bool = true
	for point: Vector2 in extreme_path:
		if not bounds.has_point(point):
			extreme_inside = false
	a.check(extreme_inside, "pathfinder clamps extreme coordinates inside the map")


class LimitedNavigation:
	extends NavigationService
	var slots: int = 0
	var requests: Array[Vector2] = []

	func can_request_path() -> bool:
		return slots > 0

	func find_path(_from_world: Vector2, to_world: Vector2) -> PackedVector2Array:
		if slots > 0:
			slots -= 1
			requests.append(to_world)
		return PackedVector2Array()

	func get_nearest_walkable_world(point: Vector2) -> Vector2:
		return point


func _test_fair_retries(a: TestAssertions, session: GameSession) -> void:
	var limiter := AStarNavigationService.new()
	limiter._window_start_msec = Time.get_ticks_msec()
	limiter._requests_in_window = AStarNavigationService.MAX_REQUESTS_PER_SECOND - 1
	a.check(limiter.can_request_path(), "last navigation slot is available")
	a.check(limiter.can_request_path(), "availability checks do not consume a slot")
	a.check(limiter._consume_request_slot(), "final navigation slot can be consumed")
	a.check(not limiter.can_request_path(), "limiter reports an exhausted window")
	limiter._window_start_msec -= 1000
	a.check(limiter.can_request_path(), "a new time window replenishes request slots")
	var population: PopulationManager = session.population_manager
	var original_navigation: NavigationService = population.navigation
	var fake := LimitedNavigation.new()
	population.navigation = fake
	population._path_retry_cursor = 0
	population._path_retry_countdown.clear()
	var villagers: Array[Villager] = population.get_all_nodes()
	var saved: Array[Dictionary] = []
	for index: int in range(villagers.size()):
		var node: Villager = villagers[index]
		saved.append(
			{"task": node.data.current_task, "activity": node.data.activity, "path": node.path}
		)
		node.data.current_task = VillagerTask.move(node.data.id, Vector2(5000 + index * 30, 5000))
		node.data.activity = GameEnums.Activity.MOVING
		node.set_path(PackedVector2Array())
	fake.slots = 0
	population.on_simulation_tick(0.1)
	a.equal(fake.requests.size(), 0, "exhausted navigation slots do not issue retries")
	a.equal(population._path_retry_countdown.size(), 0, "waiting for a slot incurs no cooldown")
	for _tick: int in range(12):
		fake.slots = 1
		population.on_simulation_tick(0.1)
	a.equal(fake.requests.size(), 10, "one retry is issued per available slot")
	var per_destination: Dictionary = {}
	for destination: Vector2 in fake.requests:
		per_destination[destination] = int(per_destination.get(destination, 0)) + 1
	a.equal(per_destination.size(), villagers.size(), "all waiting villagers receive a retry")
	for destination: Variant in per_destination.keys():
		a.equal(per_destination[destination], 2, "unreachable villagers share slots fairly")
	var first_id: int = villagers[0].data.id
	population._path_retry_countdown[first_id] = 5
	fake.slots = 0
	population.command_move([first_id], Vector2(7000, 7000))
	a.check(
		not population._path_retry_countdown.has(first_id), "new command clears old retry cooldown"
	)
	population._path_retry_countdown[first_id] = 5
	population.cancel_tasks([first_id])
	a.check(not population._path_retry_countdown.has(first_id), "cancelling clears retry cooldown")
	a.equal(
		villagers[0].data.current_task.type,
		GameEnums.TaskType.NONE,
		"cancelled task cannot be retried"
	)
	for index: int in range(villagers.size()):
		var node: Villager = villagers[index]
		node.data.current_task = saved[index]["task"] as VillagerTask
		node.data.activity = int(saved[index]["activity"])
		node.set_path(saved[index]["path"] as PackedVector2Array)
	population._path_retry_countdown.clear()
	population._path_retry_cursor = 0
	population.navigation = original_navigation
