class_name TestPlaythrough
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Scripted first-settlement playthrough")
	var simulation: Node = TestAssertions.autoload("SimulationManager")
	var game_manager: Node = TestAssertions.autoload("GameManager")
	a.check(bool(session.call("start_new_game", 13579)), "new deterministic settlement starts")
	await session.get_tree().process_frame

	var start_inventory: Dictionary = session.resource_manager.get_snapshot()
	var starting_wood: int = int(start_inventory["wood"])
	var starting_season: String = String(session.calendar_manager.serialize()["season"])
	a.equal(
		session.population_manager.get_population_count(), 5, "five villagers begin the settlement"
	)
	a.equal(starting_wood, 100, "settlement begins with 100 wood")
	a.equal(starting_season, "spring", "settlement begins in spring")

	# Camera rotation must not alter world coordinates or entity positions.
	var villager: Villager = session.population_manager.get_all_nodes()[0]
	var world_position: Vector2 = villager.global_position
	for orientation: int in range(4):
		session.camera_controller.set_orientation(orientation)
		await session.get_tree().process_frame
		a.approx(
			villager.global_position.x,
			world_position.x,
			0.001,
			"orientation %d leaves villager world X unchanged" % orientation
		)
		session.camera_controller.rotate_camera(1)
	await session.get_tree().process_frame
	session.camera_controller.set_orientation(0)

	# Select all villagers through the screen-space selection controller.
	var full_rect := Rect2(Vector2.ZERO, session.camera_controller.get_viewport_rect().size)
	session.selection_controller.call("_select_villagers_in_rect", full_rect, false)
	var selected: Array = session.selection_controller.get_selected_villager_ids()
	a.equal(selected.size(), 5, "all five villagers can be group-selected")

	# Command wood gathering and place a house using the real construction pipeline.
	var tree: ResourceNode = _nearest_tree(session)
	a.check(tree != null, "a nearby tree is available")
	var site: Vector2i = _free_house_site(session)
	a.check(site.x >= 0, "a valid nearby house site is available")
	if tree == null or site.x < 0:
		return
	a.equal(
		session.population_manager.command_gather(selected, tree.cell),
		5,
		"gather command reaches five villagers"
	)

	# Long days: the test is about chopping and building, not about the nightly walk home.
	session.calendar_manager.clock.seconds_per_day = 80.0
	session.calendar_manager.clock.restore(0, 0.3)
	# Phase 1: run the actual central simulation clock for woodcutting.
	simulation.call("set_speed", 4.0)
	simulation.call("set_paused", false)
	Engine.time_scale = 4.0
	var tree_before: int = session.world_manager.get_tree_remaining(tree.cell)
	await _advance(simulation, session, 140)
	var wood_after_gather: int = int(session.resource_manager.get_snapshot()["wood"])
	a.check(wood_after_gather > starting_wood, "wood was gathered during real-time simulation")
	a.check(
		session.world_manager.get_tree_remaining(tree.cell) < tree_before,
		"resource node state changed during play"
	)

	session.calendar_manager.clock.seconds_per_day = 8.0
	# Phase 2: place a house and let the same villagers become builders.
	var place_result: Dictionary = session.construction_manager.place_building(
		"house", site, 0, selected
	)
	a.equal(
		bool(place_result.get("ok", false)), true, "house construction starts from player command"
	)
	var house: BuildingInstance = session.building_manager.get_instance(
		int(place_result.get("instance_id", -1))
	)
	a.check(house != null, "house instance exists")
	if house == null:
		return
	await _advance(simulation, session, 520)
	Engine.time_scale = 1.0
	simulation.call("set_paused", true)

	var ending_inventory: Dictionary = session.resource_manager.get_snapshot()
	a.check(
		int(ending_inventory["wood"]) > starting_wood, "wood remains credited after construction"
	)
	a.check(
		int(ending_inventory["stone"]) < int(start_inventory["stone"]),
		"house costs were deducted from stone"
	)
	a.check(house.is_complete(), "house completed during real-time simulation")
	a.check(house.completion_emitted, "completion was recorded exactly once")
	a.check(session.grid.is_occupied(site), "completed house still occupies its footprint")
	a.check(
		String(session.calendar_manager.serialize()["season"]) != starting_season,
		"season advanced during real-time simulation"
	)
	a.check(
		session.population_manager.get_population_count() >= 5,
		"population remains stable through the playthrough"
	)

	# Save and restore the finished settlement through the public autoload API.
	a.check(bool(game_manager.call("save_game")), "playthrough state saves")
	var before: Dictionary = session.call("serialize")
	a.check(bool(session.call("start_new_game", 24680)), "a second settlement can be started")
	a.equal(
		int(session.call("get_debug_snapshot")["world"]["seed"]),
		24680,
		"second settlement uses a different seed"
	)
	a.check(bool(game_manager.call("load_game")), "saved settlement loads")
	var after: Dictionary = session.call("serialize")
	a.equal(int(after["map_seed"]), int(before["map_seed"]), "playthrough seed restored")
	a.equal(
		after["resources"]["inventory"],
		before["resources"]["inventory"],
		"playthrough inventory restored"
	)
	a.equal(
		String(after["calendar"]["season"]),
		String(before["calendar"]["season"]),
		"playthrough season restored"
	)
	a.equal(
		int(after["buildings"].size()),
		int(before["buildings"].size()),
		"playthrough building count restored"
	)
	a.check(
		bool(session.building_manager.get_instance(house.id) != null),
		"completed house restored by stable ID"
	)


func _advance(simulation: Node, session: GameSession, frames: int) -> void:
	for _frame: int in range(frames):
		simulation.call("advance_real_seconds", 0.2)
		await session.get_tree().physics_frame


func _nearest_tree(session: GameSession) -> ResourceNode:
	var origin: Vector2 = session.grid.cell_to_world(
		session.config.get_vector2i("world.spawn_origin", Vector2i(59, 65))
	)
	var best: ResourceNode = null
	var best_distance: float = 1.0e12
	for node: ResourceNode in session.world_manager.get_all_trees():
		if node.is_depleted():
			continue
		var distance: float = session.grid.cell_to_world(node.cell).distance_to(origin)
		if distance < best_distance:
			best_distance = distance
			best = node
	return best


func _free_house_site(session: GameSession) -> Vector2i:
	var center: Vector2i = session.config.get_vector2i("world.spawn_origin", Vector2i(59, 65))
	for radius: int in range(2, 12):
		for y: int in range(center.y - radius, center.y + radius + 1):
			for x: int in range(center.x - radius, center.x + radius + 1):
				var cell := Vector2i(x, y)
				if bool(
					session.building_manager.validate_placement("house", cell, 0).get("ok", false)
				):
					return cell
	return Vector2i(-1, -1)
