class_name TestMilitary
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Barracks, soldiers and combat")
	session.start_new_game(7171)
	var military: MilitarySystem = session.military_system
	_check_line_of_sight(a, session)
	var population: PopulationManager = session.population_manager
	var resources: ResourceManager = session.resource_manager
	a.check(military != null, "session owns a military system")
	a.check(military.get_enemy_count() == 0, "no raiders at the start")
	var barracks_definition: BuildingDefinition = session.building_manager.get_definition("barracks")
	a.check(barracks_definition != null and barracks_definition.buildable, "barracks can be built")

	var ids: Array[int] = []
	for node: Villager in population.get_all_nodes():
		ids.append(node.data.id)
	a.check(ids.size() >= 5, "enough villagers for the military test")
	if ids.size() < 5:
		return

	# Training needs a finished barracks.
	a.check(not bool(military.train(-1, ids[0]).get("ok", true)), "no barracks, no training")
	var cell: Vector2i = _find_free_cell(session, "barracks")
	a.check(cell.x >= 0, "found land for a barracks")
	if cell.x < 0:
		return
	var barracks: BuildingInstance = session.building_manager.add_building(
		"barracks", cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0
	)
	a.check(barracks != null, "completed barracks exists")
	if barracks == null:
		return
	a.equal(military.get_soldier_capacity(), 5, "a barracks houses five soldiers")

	var wood_before: int = resources.get_quantity("wood")
	var trained: Dictionary = military.train(barracks.id, ids[0])
	a.check(bool(trained.get("ok", false)), "a villager can be trained")
	a.equal(population.get_villager_data(ids[0]).profession_id, "soldier", "trained villager is a soldier")
	a.equal(resources.get_quantity("wood"), wood_before - 10, "training costs ten wood")
	a.check(
		not bool(military.train(barracks.id, ids[0]).get("ok", true)), "a soldier cannot be trained twice"
	)

	# Right-clicking the barracks trains the selected villagers.
	session.selection_controller.clear_selection()
	session.selection_controller.selected_villagers.append(ids[1])
	var barracks_world: Vector2 = session.grid.cell_to_world(cell)
	a.equal(session._on_smart_command(barracks_world), SmartCommand.TRAIN, "right-click on barracks trains")
	a.equal(population.get_villager_data(ids[1]).profession_id, "soldier", "right-click trained a soldier")
	a.equal(military.get_soldier_ids().size(), 2, "two soldiers so far")

	# Training is refused without wood.
	resources.debit("wood", resources.get_quantity("wood"), "test:clear_wood")
	a.check(
		not bool(military.train(barracks.id, ids[2]).get("ok", true)), "no wood, no training"
	)
	a.equal(population.get_villager_data(ids[2]).profession_id != "soldier", true, "villager stays civilian")
	resources.credit("wood", 50, "test:add_wood")

	# Soldiers attack when right-clicking a raider; civilians cannot.
	var soldier_node: Villager = population.get_villager_node(ids[0])
	var raider_spot: Vector2 = soldier_node.global_position + Vector2(20, 0)
	var raider_id: int = military.spawn_raider(raider_spot)
	a.check(raider_id > 0, "a raider spawns")
	a.equal(military.get_enemy_count(), 1, "one raider exists")
	a.equal(military.get_enemy_at(raider_spot), raider_id, "the raider can be picked")
	session.selection_controller.clear_selection()
	session.selection_controller.selected_villagers.append(ids[4])
	a.equal(session._on_smart_command(raider_spot), "", "civilians cannot attack")
	session.selection_controller.clear_selection()
	session.selection_controller.selected_villagers.append(ids[0])
	a.equal(session._on_smart_command(raider_spot), SmartCommand.ATTACK, "soldier right-click attacks")
	a.equal(int(military.orders.get(ids[0], -1)), raider_id, "attack order recorded")
	session._on_stop()
	a.check(not military.orders.has(ids[0]), "Stop clears attack orders")
	military.order_attack([ids[0]], raider_id)

	var raider: Raider = military.get_enemy(raider_id)
	var health_before: float = raider.health
	military.on_simulation_tick(0.1)
	a.check(
		raider.health <= health_before - MilitarySystem.SOLDIER_DAMAGE + 0.01,
		"a soldier strike deals damage"
	)
	var ticks: int = 0
	while military.get_enemy_count() > 0 and ticks < 300:
		military.on_simulation_tick(0.1)
		ticks += 1
	a.equal(military.get_enemy_count(), 0, "soldiers defeat the raider")
	a.check(not military.orders.has(ids[0]), "orders end when the target dies")
	a.check(population.has_villager(ids[0]), "the soldier survived")

	# A raider kills a weak villager, who is removed from every system.
	var victim: int = ids[4]
	var victim_node: Villager = population.get_villager_node(victim)
	population.get_villager_data(victim).health = 5.0
	session.selection_controller.clear_selection()
	session.selection_controller.selected_villagers.append(victim)
	var count_before: int = population.get_population_count()
	military.spawn_raider(victim_node.global_position)
	military.on_simulation_tick(0.1)
	a.check(not population.has_villager(victim), "the weak villager was killed")
	a.equal(population.get_population_count(), count_before - 1, "population drops by one")
	a.check(
		not session.selection_controller.get_selected_villager_ids().has(victim),
		"a dead villager is deselected"
	)
	military.clear()
	a.equal(military.get_enemy_count(), 0, "clear removes raiders")

	# Raids, release and persistence.
	var raid: Array[int] = military.spawn_raid(3)
	a.equal(raid.size(), 3, "a raid brings three raiders")
	var one_id: int = int(raid[0])
	military.get_enemy(one_id).health = 30.0
	var saved: Dictionary = military.serialize()
	military.clear()
	a.equal(military.get_enemy_count(), 0, "cleared before restore")
	a.check(military.restore(saved), "raiders restore")
	a.equal(military.get_enemy_count(), 3, "all raiders restored")
	a.approx(military.get_enemy(one_id).health, 30.0, 0.01, "raider health restored")
	a.check(session.serialize().has("military"), "military state is part of the save")
	military.clear()
	a.check(military.release(ids[0]), "a soldier can return to civilian life")
	a.equal(population.get_villager_data(ids[0]).profession_id, "woodcutter", "released soldier is a woodcutter")

	# --- Quick training and rally points ---
	# Rally points persist and one-click training uses a free villager.
	military.set_rally(barracks.id, Vector2(500, 500))
	a.check(military.has_rally(barracks.id), "rally point stored")
	var saved_state: Dictionary = military.serialize()
	var rally_json: Dictionary = saved_state["rally"]
	a.equal(rally_json.size(), 1, "rally serialised")
	var idle_before: int = population.get_idle_ids().size()
	var quick: Dictionary = military.train_from_idle(barracks.id, true)
	a.check(bool(quick.get("ok", false)), "train_from_idle recruits an idle villager")
	a.check(idle_before >= 1, "an idle villager existed")
	a.check(military.archers.size() >= 1, "quick archer training sets the archer role")
	military.clear_rally(barracks.id)
	a.check(not military.has_rally(barracks.id), "rally can be cleared")

	# Soldiers are trained from scratch: no villager first, just housing and wood.
	for soldier_id: int in military.get_soldier_ids():
		military.release(soldier_id)
	resources.credit("wood", 100, "test:train_new")
	var house_cell: Vector2i = _find_free_cell(session, "house")
	if house_cell.x >= 0:
		session.building_manager.add_building("house", house_cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
	var housing_room: int = session.building_manager.get_total_housing_capacity() - population.get_population_count()
	a.check(housing_room >= 1, "there is a free housing slot for a new soldier")
	if housing_room >= 1:
		var people_before: int = population.get_population_count()
		var wood_now: int = resources.get_quantity("wood")
		var fresh: Dictionary = military.train_new(barracks.id, false)
		a.check(bool(fresh.get("ok", false)), "a spearman can be trained without a spare villager")
		a.equal(population.get_population_count(), people_before + 1, "the new soldier takes a housing slot")
		a.check(military.is_soldier(int(fresh.get("id", -1))), "the new person is a soldier")
		a.equal(resources.get_quantity("wood"), wood_now - MilitarySystem.unit_cost(false), "the spearman cost is paid in wood")
		var full_housing: int = session.building_manager.get_total_housing_capacity() - population.get_population_count()
		a.check(not bool(military.train_new(barracks.id, true).get("ok", true)), "a barracks does not train archers")
		var saved_age: Callable = session.building_manager.age_lookup
		var saved_tech: Callable = session.building_manager.tech_lookup
		session.building_manager.age_lookup = Callable()  # the range needs the Medieval Age; this test is about training
		session.building_manager.tech_lookup = Callable()
		var range_cell: Vector2i = _find_free_cell(session, "archery_range")
		var archery: BuildingInstance = null
		if range_cell.x >= 0:
			archery = session.building_manager.add_building("archery_range", range_cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
		session.building_manager.age_lookup = saved_age
		session.building_manager.tech_lookup = saved_tech
		a.check(archery != null, "an archery range stands")
		a.check(military.get_soldier_capacity() >= 10, "ranges add quarters like barracks")
		a.check(military.can_rally(archery.id) if archery != null else false, "an archery range can have a rally point")
		full_housing = session.building_manager.get_total_housing_capacity() - population.get_population_count()
		if archery != null and full_housing > 0:
			a.check(not bool(military.train_new(archery.id, false).get("ok", true)), "an archery range does not train spearmen")
			var archer_result: Dictionary = military.train_new(archery.id, true)
			a.check(bool(archer_result.get("ok", false)), "an archer is trained at the archery range")
			a.check(military.is_archer(int(archer_result.get("id", -1))), "the new soldier is an archer")
			# Ordering archers at a far target announces it (and they still shoot, not punch).
			var far_raider: int = military.spawn_raider(Vector2(population.get_villager_node(int(archer_result["id"])).global_position.x + 900.0, population.get_villager_node(int(archer_result["id"])).global_position.y))
			var heard: Array = [0]
			military.target_out_of_range.connect(func(count: int) -> void: heard[0] += count)
			a.equal(military.order_attack([int(archer_result["id"])], far_raider), 1, "the archer takes the order")
			a.equal(heard[0], 1, "archers ordered at a far target say it is out of range")
			military.clear()
	a.check(TrainingQueue.MAX_PER_BUILDING >= 20, "production queues hold at least 20 units")
	a.equal(MilitarySystem.unit_cost(true), 15, "an archer costs 15 wood")

	# Builders of a finished workplace stay on as its workers.
	var farm_cell: Vector2i = _find_free_cell(session, "farm")
	if farm_cell.x >= 0:
		var farm: BuildingInstance = session.building_manager.add_building(
			"farm", farm_cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0
		)
		session.workplace_system._register_building(farm)
		var crew: Array = []
		for node: Villager in population.get_all_nodes():
			if node.data.workplace_id < 0 and not military.is_soldier(node.data.id) and crew.size() < 2:
				crew.append(node.data.id)
		var leftover: Array = session.construction_manager._staff_new_workplace(crew, farm)
		a.equal(leftover.size(), 0, "every builder is kept on as a farm worker")
		for worker_id: Variant in crew:
			a.equal(session.workplace_system.get_assignment(int(worker_id)), farm.id, "the builder works the farm")



func _find_free_cell(session: GameSession, definition_id: String) -> Vector2i:
	var center: Vector2i = session.config.get_vector2i("world.spawn_origin", Vector2i(59, 65))
	for radius: int in range(2, 28):
		for y: int in range(center.y - radius, center.y + radius + 1):
			for x: int in range(center.x - radius, center.x + radius + 1):
				var cell := Vector2i(x, y)
				var ok: bool = bool(
					session.building_manager.validate_placement(definition_id, cell, 0).get("ok", false)
				)
				if ok and not session.world_manager.has_tree(cell):
					return cell
	return Vector2i(-1, -1)


func check_queue_controls(a: TestAssertions) -> void:
	a.section("Production queue controls")
	var queue := TrainingQueue.new()
	var allowed: Array = [false]
	var made: Array = [0]
	queue.finish = func(_job: Dictionary) -> Dictionary:
		if not bool(allowed[0]):
			return {"ok": false, "reason": "No free housing."}
		made[0] += 1
		return {"ok": true}
	var heard: Array = []
	queue.job_blocked.connect(func(_job: Dictionary, reason: String) -> void: heard.append(reason))
	queue.enqueue("spearman", 7)
	for _i: int in range(30):
		queue.on_simulation_tick(0.5)
	a.equal(queue.queued_at(7), 1, "a unit that cannot be made waits instead of vanishing")
	a.equal(queue.status_reason(7, "Paused"), "No free housing.", "the panel can say why production stopped")
	a.equal(heard.size(), 1, "the player is told once, not every retry")
	allowed[0] = true
	for _i: int in range(6):
		queue.on_simulation_tick(0.5)
	a.equal(made[0], 1, "it is made as soon as the cause is gone")
	a.equal(queue.status_reason(7, "Paused"), "", "the reason clears")
	# pause
	queue.enqueue("spearman", 7)
	queue.set_paused(7, true)
	for _i: int in range(40):
		queue.on_simulation_tick(0.5)
	a.equal(made[0], 1, "a paused building makes nothing")
	a.equal(queue.status_reason(7, "Paused"), "Paused", "pause is shown as the reason")
	queue.set_paused(7, false)
	for _i: int in range(40):
		queue.on_simulation_tick(0.5)
	a.equal(made[0], 2, "resuming carries on")
	# continuous production
	queue.set_repeating(7, "spearman")
	queue.enqueue("spearman", 7)
	for _i: int in range(120):
		queue.on_simulation_tick(0.5)
	a.check(made[0] >= 5, "continuous production keeps queueing (%d made)" % made[0])
	var saved: Dictionary = queue.serialize_state()
	queue.reset()
	queue.restore_state(saved)
	a.check(queue.is_repeating(7), "the repeat setting survives a save")
	queue.enqueue("spearman", 7)
	queue.cancel_job(7, 0)
	a.check(not queue.is_repeating(7), "emptying the queue by hand ends continuous production")


func check_cavalry(a: TestAssertions, session: GameSession) -> void:
	a.section("Stable and horsemen")
	session.start_new_game(1)
	var military: MilitarySystem = session.military_system
	var saved_age: Callable = session.building_manager.age_lookup
	var saved_tech: Callable = session.building_manager.tech_lookup
	session.building_manager.age_lookup = Callable()
	session.building_manager.tech_lookup = Callable()
	var spot := Vector2i(-1, -1)
	var keep: Vector2i = session.config.get_vector2i("world.keep_origin", Vector2i(62, 62))
	for radius: int in range(8, 30):
		for dx: int in range(-radius, radius + 1):
			var cell: Vector2i = keep + Vector2i(dx, radius)
			if bool(session.building_manager.validate_placement("stable", cell, 0).get("ok", false)):
				spot = cell
				break
		if spot.x >= 0:
			break
	a.check(spot.x >= 0, "a stable can be placed")
	var stable: BuildingInstance = session.building_manager.add_building("stable", spot, 0, GameEnums.BuildingState.COMPLETE, false, 1.0) if spot.x >= 0 else null
	session.building_manager.age_lookup = saved_age
	session.building_manager.tech_lookup = saved_tech
	if stable == null:
		return
	for _h: int in range(3):  # quarters for the new riders
		for radius: int in range(6, 30):
			var placed: bool = false
			for dx: int in range(-radius, radius + 1):
				var cell: Vector2i = keep + Vector2i(dx, -radius)
				if bool(session.building_manager.validate_placement("house", cell, 0).get("ok", false)):
					session.building_manager.add_building("house", cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
					placed = true
					break
			if placed:
				break
	a.equal(MilitarySystem.TRAINERS["stable"], "horseman", "the stable trains horsemen")
	session.resource_manager.credit("wood", 500, "test")
	var spear: Dictionary = military.train_unit(stable.id, "spearman")
	a.check(not bool(spear["ok"]), "the stable refuses spearmen")
	var result: Dictionary = military.train_unit(stable.id, "horseman")
	a.check(bool(result["ok"]), "the stable trains a horseman (%s)" % String(result.get("reason", "")))
	if not bool(result["ok"]):
		return
	var id: int = int(result["id"])
	a.check(military.is_cavalry(id) and military.is_soldier(id) and not military.is_archer(id), "the horseman is a mounted soldier")
	var node: Villager = session.population_manager.get_villager_node(id)
	a.approx(node.move_speed, node.config_move_speed * MilitarySystem.HORSEMAN_SPEED, 0.01, "riders move faster")
	var queued: bool = session.training_queue.enqueue("horseman", stable.id)
	a.check(queued and session.training_queue.seconds_for("horseman") > session.training_queue.seconds_for("archer"), "horsemen take longer than archers")
	var saved: Dictionary = military.serialize()
	military.release(id)
	a.check(not military.is_cavalry(id), "a released rider is a civilian again")
	military.cavalry.clear()
	military.restore(saved)
	a.check(military.cavalry.has(id), "riders survive a save")


func check_siege(a: TestAssertions, session: GameSession) -> void:
	a.section("Siege workshop and engines")
	session.start_new_game(1)
	var military: MilitarySystem = session.military_system
	var saved_age: Callable = session.building_manager.age_lookup
	var saved_tech: Callable = session.building_manager.tech_lookup
	session.building_manager.age_lookup = Callable()
	session.building_manager.tech_lookup = Callable()
	var keep: Vector2i = session.config.get_vector2i("world.keep_origin", Vector2i(62, 62))
	var workshop: BuildingInstance = null
	for radius: int in range(8, 30):
		for dx: int in range(-radius, radius + 1):
			var cell: Vector2i = keep + Vector2i(dx, radius)
			if bool(session.building_manager.validate_placement("siege_workshop", cell, 0).get("ok", false)):
				workshop = session.building_manager.add_building("siege_workshop", cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
				break
		if workshop != null:
			break
	for _h: int in range(3):
		for radius: int in range(6, 30):
			var placed: bool = false
			for dx: int in range(-radius, radius + 1):
				var cell: Vector2i = keep + Vector2i(dx, -radius)
				if bool(session.building_manager.validate_placement("house", cell, 0).get("ok", false)):
					session.building_manager.add_building("house", cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
					placed = true
					break
			if placed:
				break
	session.building_manager.age_lookup = saved_age
	session.building_manager.tech_lookup = saved_tech
	a.check(workshop != null, "a siege workshop stands")
	if workshop == null:
		return
	a.check(MilitarySystem.can_train("siege_workshop", "ram") and MilitarySystem.can_train("siege_workshop", "catapult"), "the workshop builds rams and catapults")
	a.check(not MilitarySystem.can_train("siege_workshop", "archer"), "and nothing else")
	var saved_cap: Callable = session.resource_manager.capacity_provider
	session.resource_manager.capacity_provider = Callable()  # storage sheds are not what is being tested
	for resource_id: String in ["wood", "stone", "iron"]:
		session.resource_manager.credit(resource_id, 400, "test_siege_" + resource_id)
	var wood_before: int = session.resource_manager.get_quantity("wood")
	var stone_before: int = session.resource_manager.get_quantity("stone")
	var ram: Dictionary = military.train_unit(workshop.id, "ram")
	a.check(bool(ram["ok"]), "a ram is built (%s)" % String(ram.get("reason", "")))
	a.equal(wood_before - session.resource_manager.get_quantity("wood"), 60, "a ram costs 60 wood")
	a.equal(stone_before - session.resource_manager.get_quantity("stone"), 10, "and 10 stone")
	var catapult: Dictionary = military.train_unit(workshop.id, "catapult")
	a.check(bool(catapult["ok"]), "a catapult is built (%s; wood %d stone %d iron %d)" % [String(catapult.get("reason", "")), session.resource_manager.get_quantity("wood"), session.resource_manager.get_quantity("stone"), session.resource_manager.get_quantity("iron")])
	if not bool(ram["ok"]) or not bool(catapult["ok"]):
		return
	var ram_id: int = int(ram["id"])
	var catapult_id: int = int(catapult["id"])
	a.check(military.is_siege(ram_id) and military.siege[ram_id] == "ram" and military.is_soldier(ram_id), "the ram is a siege soldier")
	var ram_node: Villager = session.population_manager.get_villager_node(ram_id)
	a.approx(ram_node.move_speed, ram_node.config_move_speed * 0.75, 0.01, "rams are slow")
	a.check(MilitarySystem.SIEGE_STRUCTURE_FACTOR["ram"] > 1.0 and MilitarySystem.SIEGE_UNIT_FACTOR["ram"] < 1.0, "rams favour structures over people")
	# A stone-poor treasury refuses cleanly and loses nothing.
	session.resource_manager.debit("stone", session.resource_manager.get_quantity("stone"), "test_empty")
	var wood_now: int = session.resource_manager.get_quantity("wood")
	var broke: Dictionary = military.train_unit(workshop.id, "catapult")
	a.check(not bool(broke["ok"]) and session.resource_manager.get_quantity("wood") == wood_now, "no stone: refused and no wood is taken")
	# Hitting a rival structure: a ram does far more than a spearman.
	military.spawn_raider(session.grid.cell_to_world(workshop.origin + Vector2i(10, 10)), -1, -1.0, "raider")
	var saved: Dictionary = military.serialize()
	military.release(ram_id)
	a.check(not military.is_siege(ram_id), "a released engine crew is civilian again")
	military.siege.clear()
	military.restore(saved)
	a.check(military.siege.get(catapult_id, "") == "catapult", "engines survive a save")
	session.resource_manager.capacity_provider = saved_cap


## Archers cannot shoot through a mountain, but can through anything else.
func _check_line_of_sight(a: TestAssertions, session: GameSession) -> void:
	var military: MilitarySystem = session.military_system
	var cell: float = float(session.grid.cell_size)
	var from := Vector2(cell * 20.5, cell * 20.5)
	var to := Vector2(cell * 30.5, cell * 20.5)
	var saved: Callable = military.terrain_at
	military.terrain_at = func(_c: Vector2i) -> int: return GameEnums.Terrain.GRASS
	a.check(not military.shot_blocked(from, to), "open ground does not block a shot")
	military.terrain_at = func(c: Vector2i) -> int: return GameEnums.Terrain.MOUNTAIN if c.x == 25 else GameEnums.Terrain.GRASS
	a.check(military.shot_blocked(from, to), "a mountain between archer and target blocks the shot")
	a.check(not military.shot_blocked(from, from + Vector2(cell * 2.0, 0.0)), "a target right next to the archer is always in view")
	military.terrain_at = func(c: Vector2i) -> int: return GameEnums.Terrain.MOUNTAIN if c.x == 21 else GameEnums.Terrain.GRASS
	a.check(not military.shot_blocked(from, to), "a mountain at the archer's own feet does not block")
	military.terrain_at = Callable()
	a.check(not military.shot_blocked(from, to), "without terrain data nothing blocks")
	military.terrain_at = saved
