class_name TestMilitary
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Barracks, soldiers and combat")
	session.start_new_game(7171)
	var military: MilitarySystem = session.military_system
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
