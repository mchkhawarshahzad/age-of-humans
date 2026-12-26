class_name TestBehavior
extends RefCounted

## Regression tests for villager behaviour bugs found by the behaviour recorder (tools/soak.gd):
## work systems used to hand jobs to villagers who were asleep or walking to bed, so people went
## home, were sent back to the fields, and walked home again. Also covers the recorder itself.


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Off-duty villagers are left alone by work systems")
	session.start_new_game(4242)
	var population: PopulationManager = session.population_manager
	var id: int = population.get_all_nodes()[0].data.id
	var data: VillagerData = population.get_villager_data(id)
	a.check(not population.is_off_duty(id), "a free villager is on duty")
	var tree_cell: Vector2i = Vector2i(-1, -1)
	for tree: ResourceNode in session.world_manager.get_all_trees():
		tree_cell = tree.cell
		break
	for state: String in DailyLifeSystem.OFF_DUTY_STATES:
		data.life_state = state
		data.activity = GameEnums.Activity.IDLE
		a.check(population.is_off_duty(id), "%s is off duty" % state)
		a.equal(population.command_gather([id], tree_cell, true) if tree_cell.x >= 0 else 0, 0, "a work system cannot send a villager who is %s" % state)
		a.check(not population.start_walking_task(id, VillagerTask.move(id, data.position + Vector2(64, 0))), "an errand is refused while %s" % state)
		a.check(population.start_walking_task(id, VillagerTask.move(id, data.position + Vector2(64, 0)), true), "an emergency order may override %s" % state)
		population.cancel_tasks([id])
	data.life_state = DailyLifeSystem.SLEEPING
	data.activity = GameEnums.Activity.IDLE
	if tree_cell.x >= 0:
		a.equal(population.command_gather([id], tree_cell), 1, "the player's own order still works on a sleeper")
	population.cancel_tasks([id])
	data.life_state = ""
	data.inside_id = data.home_id
	a.check(population.is_off_duty(id), "someone indoors is off duty")
	data.inside_id = -1
	data.life_state = DailyLifeSystem.AT_FIRE
	a.check(not population.is_off_duty(id), "resting at the fire is not off duty (jobless people are put to work)")
	data.life_state = ""

	var original_check: Callable = population.bedtime_check
	population.bedtime_check = func(_id: int) -> bool: return true
	a.check(population.is_off_duty(id), "someone whose bedtime has come is off duty")
	if tree_cell.x >= 0:
		a.equal(population.command_gather([id], tree_cell, true), 0, "work areas and woodcutters send nobody to work at bedtime")
	population.bedtime_check = func(_id: int) -> bool: return false
	a.check(not population.is_off_duty(id), "in the daytime the same villager is on duty")
	population.bedtime_check = original_check

	a.section("A sleeping farm worker is not woken to tend the field")
	session.hauling_system.instant = false
	var farm_cell: Vector2i = _free_cell(session, "farm")
	if farm_cell.x >= 0:
		var farm: BuildingInstance = session.building_manager.add_building("farm", farm_cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
		session.workplace_system._register_building(farm)
		session.workplace_system.assign(farm.id, id)
		population.cancel_tasks([id])
		data.life_state = DailyLifeSystem.SLEEPING
		data.inside_id = data.home_id
		data.activity = GameEnums.Activity.IDLE
		for _i: int in range(60):
			session.hauling_system._tend_timer = 0.0
			session.hauling_system._tend_fields(2.0)
		a.equal(data.activity, GameEnums.Activity.IDLE, "the sleeper was given no walking job over 60 field sweeps")
		a.equal(data.current_task.type, GameEnums.TaskType.NONE, "the sleeper's task is still empty")
		data.life_state = ""
		data.inside_id = -1
		var woke: bool = false
		for _i: int in range(80):
			session.hauling_system._tend_timer = 0.0
			session.hauling_system._tend_fields(2.0)
			if data.activity == GameEnums.Activity.MOVING:
				woke = true
				break
		a.check(woke, "once awake, the same worker is sent into the field")
		population.cancel_tasks([id])
	session.hauling_system.instant = true

	a.section("Behaviour recorder")
	var recorder := BehaviorRecorder.new()
	recorder.enabled = true
	session.add_child(recorder)
	recorder.setup(population, session.building_manager, session.calendar_manager, session.daily_life)
	recorder.reset()
	var worker := VillagerData.new()
	worker.id = 9001
	worker.villager_name = "Test"
	worker.profession_id = "farmer"
	worker.workplace_id = 5
	worker.home_id = 6
	worker.current_task = VillagerTask.idle(9001)
	# Go home and back to the field four times in a few game days: the bug shape.
	for round_number: int in range(4):
		worker.life_state = DailyLifeSystem.TO_BED
		worker.transition_reason = "bedtime: walk home"
		for _step: int in range(8):
			recorder.clock += 0.5
			recorder._sample(worker, 0.5)
		worker.life_state = ""
		worker.current_task = VillagerTask.gather(9001, Vector2i(3, 3), Vector2(50, 50))
		for _step: int in range(8):
			recorder.clock += 0.5
			recorder._sample(worker, 0.5)
		worker.current_task = VillagerTask.idle(9001)
	a.check(recorder.warnings_of("ping_pong").size() >= 1, "going home and back to work over and over raises a ping-pong warning")
	var warning: Dictionary = recorder.warnings_of("ping_pong")[0]
	a.equal(int(warning["id"]), 9001, "the warning names the villager")
	a.check(String(warning["history"] if warning.has("history") else warning["recent"]).contains("to_bed"), "the warning carries the recent states")
	a.check(float((recorder.tracks[9001]["time_in"] as Dictionary).get("to_bed", 0.0)) > 10.0, "time spent in each state is recorded")
	recorder.reset()
	var steady := VillagerData.new()
	steady.id = 9002
	steady.profession_id = "farmer"
	steady.workplace_id = 5
	steady.current_task = VillagerTask.gather(9002, Vector2i(3, 3), Vector2(50, 50))
	for _step: int in range(400):
		recorder.clock += 0.5
		recorder._sample(steady, 0.5)
	a.equal(recorder.warnings.size(), 0, "a worker who just works raises no warning")
	var idle_worker := VillagerData.new()
	idle_worker.id = 9003
	idle_worker.profession_id = "farmer"
	idle_worker.current_task = VillagerTask.move(9003, Vector2(500, 500))
	idle_worker.position = Vector2(100, 100)
	idle_worker.activity = GameEnums.Activity.MOVING
	for _step: int in range(100):
		recorder.clock += 0.5
		recorder._sample(idle_worker, 0.5)
	a.check(recorder.warnings_of("stuck").size() >= 1, "a unit with a move order that never moves raises a stuck warning")
	recorder.queue_free()


func _free_cell(session: GameSession, definition_id: String) -> Vector2i:
	var center: Vector2i = session.config.get_vector2i("world.spawn_origin", Vector2i(59, 65))
	for radius: int in range(3, 28):
		for y: int in range(center.y - radius, center.y + radius + 1):
			for x: int in range(center.x - radius, center.x + radius + 1):
				var cell := Vector2i(x, y)
				if bool(session.building_manager.validate_placement(definition_id, cell, 0).get("ok", false)) and not session.world_manager.has_tree(cell):
					return cell
	return Vector2i(-1, -1)


func run_docks(a: TestAssertions, session: GameSession) -> void:
	a.section("Every valid dock site has a water berth")
	session.start_mode("naval", 7, 1, 2, -1, "", 0) if session.has_method("start_mode") else session.start_new_game(7)
	var checked: int = 0
	var bad: int = 0
	for rotation: int in range(4):
		for y: int in range(0, 128, 2):
			for x: int in range(0, 128, 2):
				var cell := Vector2i(x, y)
				if not bool(session.building_manager.validate_placement("dock", cell, rotation).get("ok", false)):
					continue
				var dock: BuildingInstance = session.building_manager.add_building("dock", cell, rotation, GameEnums.BuildingState.COMPLETE, true, 1.0)
				if dock == null:
					continue
				checked += 1
				var route: Dictionary = session.ship_system.route_for(dock.id)
				if (route["berth"] as Array).is_empty():
					bad += 1
				session.building_manager.remove_building(dock.id) if session.building_manager.has_method("remove_building") else null
				if checked >= 40:
					break
			if checked >= 40:
				break
		if checked >= 40:
			break
	a.check(checked > 0, "found dock sites on the map (%d)" % checked)
	a.equal(bad, 0, "no allowed dock lacks a berth")


func run_unreachable_home(a: TestAssertions, session: GameSession) -> void:
	a.section("A home whose door cannot be reached is replaced, not walked at all night")
	session.start_new_game(515)
	var population: PopulationManager = session.population_manager
	var life: DailyLifeSystem = session.daily_life
	life.auto_home_visits = true
	life.sleep_enabled = true
	var centre: Vector2i = session.config.get_vector2i("world.spawn_origin", Vector2i(59, 65))
	var houses: Array[BuildingInstance] = []
	for radius: int in range(4, 24, 4):
		for dx: int in [-radius, radius]:
			var cell := Vector2i(centre.x + dx, centre.y + radius / 2)
			if houses.size() < 2 and bool(session.building_manager.validate_placement("house", cell, 0).get("ok", false)):
				var house: BuildingInstance = session.building_manager.add_building("house", cell, 0, GameEnums.BuildingState.UNDER_CONSTRUCTION, true, 0.0)
				if house != null:
					session.building_manager.complete_building(house.id)
					houses.append(house)
	a.check(houses.size() == 2, "two houses were built")
	if houses.size() < 2:
		return
	var id: int = population.get_all_nodes()[0].data.id
	var data: VillagerData = population.get_villager_data(id)
	var node: Villager = population.get_villager_node(id)
	data.workplace_id = -1
	var door: Vector2 = life.door_position(houses[0].id)
	var door_cell: Vector2i = session.world_manager.grid.world_to_cell(door)
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			if dx != 0 or dy != 0:
				session.navigation.set_solid(door_cell + Vector2i(dx, dy), true)
	data.home_id = houses[0].id
	node.global_position = session.world_manager.grid.cell_to_world(centre)
	a.check(not life._reachable(node, door), "the walled-in door is reported unreachable")
	life._budget = 8
	life._go_to_bed(data, node)
	a.equal(data.home_id, houses[1].id, "the villager is rehomed to the reachable house")
	a.equal(data.life_state, DailyLifeSystem.TO_BED, "and sets off for it")
	a.check(life._is_blocked_home(id, houses[0].id), "the unreachable house is remembered as blocked")


func run_unreachable_walk(a: TestAssertions, session: GameSession) -> void:
	a.section("A walk to an unreachable spot is abandoned, not walked forever")
	session.start_new_game(616)
	var population: PopulationManager = session.population_manager
	var centre: Vector2i = session.config.get_vector2i("world.spawn_origin", Vector2i(59, 65))
	var id: int = population.get_all_nodes()[0].data.id
	var data: VillagerData = population.get_villager_data(id)
	var node: Villager = population.get_villager_node(id)
	data.workplace_id = -1
	var target_cell := Vector2i(centre.x + 10, centre.y + 6)
	for dy: int in range(-2, 3):
		for dx: int in range(-2, 3):
			if absi(dx) == 2 or absi(dy) == 2:
				session.navigation.set_solid(target_cell + Vector2i(dx, dy), true)
	var spot: Vector2 = session.world_manager.grid.cell_to_world(target_cell)
	node.global_position = session.world_manager.grid.cell_to_world(centre)
	a.check(population.start_walking_task(id, VillagerTask.move(id, spot), true), "the walk starts")
	var gave_up: Array = []
	population.path_gave_up.connect(func(who: int) -> void: gave_up.append(who))
	for _i: int in range(PopulationManager.MAX_PATH_RETRIES + 1):
		node.path = PackedVector2Array()
		population.reissue_task_path(id)
		population._note_retry_result(id)
	a.equal(gave_up, [id], "the villager gives up after repeated failed retries")
	a.equal(data.activity, GameEnums.Activity.IDLE, "and is idle again")
	a.check(data.current_task.unreachable, "the task is marked unreachable (not 'arrived')")


func run_fire_trips(a: TestAssertions, session: GameSession) -> void:
	a.section("Fire trips: no walk to the fire between two jobs, and callbacks back off")
	session.start_new_game(717)
	var life: DailyLifeSystem = session.daily_life
	var population: PopulationManager = session.population_manager
	a.check(DailyLifeSystem.IDLE_BEFORE_FIRE > 3.0 * 3.0, "idle time before the fire exceeds the job hand-out interval several times over")
	var id: int = population.get_all_nodes()[0].data.id
	var data: VillagerData = population.get_villager_data(id)
	data.workplace_id = -1
	# A trip that work cuts short doubles the wait; a long rest resets it.
	life._slice_count = 100
	life._set_state(data, DailyLifeSystem.TO_FIRE, "test")
	life._slice_count = 110
	life._set_state(data, "", "order: taken over")
	a.equal(int(life._fire_backoff.get(id, 1)), 2, "a trip cut short after 10 s doubles the wait")
	life._slice_count = 200
	life._set_state(data, DailyLifeSystem.TO_FIRE, "test")
	life._slice_count = 205
	life._set_state(data, "", "order: taken over")
	a.equal(int(life._fire_backoff.get(id, 1)), 4, "and again")
	life._slice_count = 300
	life._set_state(data, DailyLifeSystem.TO_FIRE, "test")
	life._slice_count = 305
	life._set_state(data, DailyLifeSystem.AT_FIRE, "arrived")
	life._slice_count = 400
	life._set_state(data, "", "order: taken over")
	a.check(not life._fire_backoff.has(id), "a proper rest at the fire resets it")
	a.equal(life.fire_interruptions, 2, "two interruptions were counted")


func run_soldier_needs(a: TestAssertions, session: GameSession) -> void:
	a.section("Soldiers eat and drink at their post")
	session.start_new_game(818)
	var life: DailyLifeSystem = session.daily_life
	var population: PopulationManager = session.population_manager
	var id: int = population.get_all_nodes()[0].data.id
	var data: VillagerData = population.get_villager_data(id)
	data.profession_id = "soldier"
	data.hunger = 90.0
	data.thirst = 90.0
	session.resource_manager.credit("food", 50, "test")
	session.resource_manager.credit("bread", 20, "test")
	var node: Villager = population.get_villager_node(id)
	life._budget = 8
	life._think(data, node, 0.5, false)
	a.check(data.thirst < 1.0, "a thirsty soldier drinks")
	a.check(data.hunger < 90.0, "a hungry soldier eats from the stores")


func run_short_path(a: TestAssertions, session: GameSession) -> void:
	a.section("A walk whose path ends short of a walled-in door is settled, not retried for ever")
	session.start_new_game(919)
	var population: PopulationManager = session.population_manager
	var id: int = population.get_all_nodes()[0].data.id
	var data: VillagerData = population.get_villager_data(id)
	var node: Villager = population.get_villager_node(id)
	data.workplace_id = -1
	var spot: Vector2 = node.global_position + Vector2(40, 32)  # ~51 px away: the real stuck case
	var task: VillagerTask = VillagerTask.move(id, spot)
	data.current_task = task
	data.activity = GameEnums.Activity.MOVING
	for _i: int in range(PopulationManager.MAX_PATH_RETRIES):
		node.set_path(PackedVector2Array([node.global_position + Vector2(8, 0)]))  # "closest reachable point"
		population._note_retry_result(id)
	a.check(task.completed, "the walk is settled after repeated short paths")
	a.check(not task.unreachable, "standing within a few cells counts as arrived")
	a.equal(data.activity, GameEnums.Activity.IDLE, "and the villager is free for work")
