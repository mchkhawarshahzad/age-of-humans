class_name TestSchedule
extends RefCounted

## The villager daily schedule and routine state machine: villagers go home for a reason (bedtime, a real
## need), not in a loop, and every change of routine is logged with its cause.


func run(a: TestAssertions, session: GameSession) -> void:
	await _test_multi_day(a, session)
	await _test_needs(a, session)
	await _test_orders_and_emergency(a, session)
	_test_save_load(a, session)


func _tick(session: GameSession, seconds: float) -> void:
	var simulation: Node = session.get_tree().root.get_node("SimulationManager")
	var steps: int = int(seconds * 30.0)
	for _step: int in range(steps):
		simulation.call("advance_real_seconds", 1.0 / 30.0)
		await session.get_tree().physics_frame


func _stamp(entry: Dictionary) -> float:
	return float(entry["day"]) + float(entry["progress"])


func _test_multi_day(a: TestAssertions, session: GameSession) -> void:
	a.section("Schedule: several day/night cycles")
	session.start_new_game(1)
	var life: DailyLifeSystem = session.daily_life
	life.auto_home_visits = true  # the home routine, as the player can switch it on in Settings
	life.sleep_enabled = true
	var simulation: Node = session.get_tree().root.get_node("SimulationManager")
	simulation.call("set_speed", 1.0)
	simulation.call("set_paused", false)
	session.calendar_manager.clock.restore(0, 0.3)
	life.transition_log.clear()
	# A forest work area keeps the free villagers busy by day.
	var tree: Variant = null
	for t: Variant in session.world_manager.get_all_trees():
		if t.amount > 0 and not t.sapling:
			tree = t
			break
	if tree != null:
		var area: int = session.work_area_system.add_area("forest", session.grid.cell_to_world(tree.cell), 8.0)
		session.work_area_system.set_max_workers(area, 5)
	await _tick(session, 8.0 * 6.0)  # six game days
	var entries: Array[Dictionary] = life.transition_log
	a.check(entries.size() > 0, "routine changes were logged (%d)" % entries.size())
	var no_reason: int = 0
	for entry: Dictionary in entries:
		if String(entry["reason"]) == "":
			no_reason += 1
	a.equal(no_reason, 0, "every routine change has a recorded reason")
	var entered: Dictionary = {}  # villager -> stamps of entering the house
	var bounce: int = 0
	var daytime_entries: int = 0
	var last_in: Dictionary = {}
	for entry: Dictionary in entries:
		var id: int = int(entry["id"])
		var progress: float = float(entry["progress"])
		if String(entry["to"]) == DailyLifeSystem.SLEEPING and String(entry["from"]) == DailyLifeSystem.TO_BED:
			if progress >= 0.3 and progress < 0.5:
				daytime_entries += 1
			if not entered.has(id):
				entered[id] = []
			(entered[id] as Array).append(_stamp(entry))
			last_in[id] = _stamp(entry)
		elif String(entry["from"]) == DailyLifeSystem.SLEEPING and last_in.has(id):
			if _stamp(entry) - float(last_in[id]) < 0.08:
				bounce += 1  # out of bed almost as soon as in
	a.equal(daytime_entries, 0, "nobody turns in for the night in the morning or at midday")
	a.equal(bounce, 0, "nobody walks home only to walk out again")
	var worst: int = 0
	for id: Variant in entered.keys():
		var stamps: Array = entered[id] as Array
		for i: int in range(stamps.size()):
			var in_day: int = 0
			for j: int in range(stamps.size()):
				if int(floor(float(stamps[j]) - 0.5)) == int(floor(float(stamps[i]) - 0.5)):
					in_day += 1
			worst = maxi(worst, in_day)
	a.check(worst <= 1, "at most one night at home per night (%d)" % worst)
	a.check(not entered.is_empty(), "villagers did go home at night")


func _test_needs(a: TestAssertions, session: GameSession) -> void:
	a.section("Schedule: meals and water by day")
	session.start_new_game(1)
	var life: DailyLifeSystem = session.daily_life
	session.calendar_manager.clock.restore(0, 0.4)
	var pool: Array[VillagerData] = []
	for id: Variant in session.population_manager.villagers.keys():
		var data: VillagerData = session.population_manager.villagers[id] as VillagerData
		if data.workplace_id < 0 and data.profession_id != "soldier" and data.life_stage == GameEnums.LifeStage.ADULT:
			pool.append(data)
	a.check(pool.size() >= 2, "free villagers exist")
	if pool.size() < 2:
		return
	var hungry: VillagerData = pool[0]
	var thirsty: VillagerData = pool[1]
	hungry.hunger = 80.0
	thirsty.thirst = 80.0
	var saw_eat: bool = false
	var saw_drink: bool = false
	for _second: int in range(40):
		for _frame: int in range(30):
			await session.get_tree().physics_frame
		life.on_simulation_tick(1.0)
		session.calendar_manager.clock.restore(0, 0.4)  # keep the working hours
		saw_eat = saw_eat or hungry.life_state == DailyLifeSystem.EATING
		saw_drink = saw_drink or thirsty.life_state == DailyLifeSystem.DRINKING
	a.check(saw_eat, "a hungry villager takes a meal break")
	a.check(saw_drink, "a thirsty villager goes to drink")
	a.check(hungry.hunger < 60.0, "the meal brought hunger down")
	a.check(thirsty.thirst < 60.0, "the drink brought thirst down")
	var phase: String = life.phase_of(0.4, hungry.id)
	a.equal(phase, "work", "0.4 of the day is morning work")
	a.equal(life.phase_of(0.5, hungry.id), "meal", "midday is the meal break")
	a.equal(life.phase_of(0.9, hungry.id), "night", "0.9 of the day is night")
	var info: Dictionary = life.debug_info(hungry.id)
	a.check(info.has("state") and info.has("previous") and info.has("reason") and info.has("next") and info.has("task_owner"), "the AI debug info is complete")


func _test_orders_and_emergency(a: TestAssertions, session: GameSession) -> void:
	a.section("Schedule: orders and emergencies")
	session.start_new_game(1)
	var life: DailyLifeSystem = session.daily_life
	session.calendar_manager.clock.restore(0, 0.4)
	var villager: VillagerData = null
	for id: Variant in session.population_manager.villagers.keys():
		var data: VillagerData = session.population_manager.villagers[id] as VillagerData
		if data.workplace_id < 0 and data.profession_id != "soldier" and data.life_stage == GameEnums.LifeStage.ADULT:
			villager = data
			break
	if villager == null:
		a.check(false, "a free villager exists")
		return
	villager.thirst = 80.0
	for _second: int in range(3):
		for _frame: int in range(30):
			await session.get_tree().physics_frame
		life.on_simulation_tick(1.0)
	a.check(villager.life_state == DailyLifeSystem.TO_DRINK or villager.life_state == DailyLifeSystem.DRINKING, "the villager is on a drink trip")
	var target: Vector2 = session.population_manager.get_villager_node(villager.id).global_position + Vector2(160, 0)
	session.population_manager.command_move([villager.id], target)
	for _second: int in range(2):
		for _frame: int in range(30):
			await session.get_tree().physics_frame
		life.on_simulation_tick(1.0)
	a.check(villager.life_state == "" or villager.life_state == DailyLifeSystem.WAKING, "a player order overrides the routine (%s)" % villager.life_state)
	a.check(String(villager.transition_reason) != "", "the override is logged with a reason")
	# Emergency: a raider at the keep wakes the sleepers and sends nobody to bed.
	session.calendar_manager.clock.restore(0, 0.9)
	villager.life_state = DailyLifeSystem.SLEEPING
	villager.inside_id = villager.home_id
	session.military_system.spawn_raider(session.military_system.get_keep_position() + Vector2(400, 0), -1, -1.0, "wolf")
	for _second: int in range(2):
		for _frame: int in range(30):
			await session.get_tree().physics_frame
		life.on_simulation_tick(1.0)
	a.check(villager.life_state != DailyLifeSystem.SLEEPING and villager.inside_id < 0, "an emergency wakes the sleepers")
	session.military_system.clear()


func _test_save_load(a: TestAssertions, session: GameSession) -> void:
	a.section("Schedule: save and load")
	for id: Variant in session.population_manager.villagers.keys():
		var data: VillagerData = session.population_manager.villagers[id] as VillagerData
		data.life_state = DailyLifeSystem.TO_EAT
		data.previous_state = DailyLifeSystem.TO_BED
		data.transition_reason = "hungry: go and eat"
		var copy: VillagerData = VillagerData.from_dictionary(data.serialize())
		a.equal(copy.life_state, DailyLifeSystem.TO_EAT, "the routine survives a save")
		a.equal(copy.previous_state, DailyLifeSystem.TO_BED, "the previous routine survives a save")
		a.equal(copy.transition_reason, "hungry: go and eat", "the reason survives a save")
		data.life_state = ""
		break
