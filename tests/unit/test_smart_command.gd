class_name TestSmartCommand
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Smart right-click commands")
	session.start_new_game(4242)
	var population: PopulationManager = session.population_manager
	var ids: Array[int] = []
	for node: Villager in population.get_all_nodes():
		ids.append(node.data.id)
	a.check(ids.size() >= 2, "villagers are available for orders")

	# No selection: nothing happens.
	session.selection_controller.clear_selection()
	a.equal(session._on_smart_command(Vector2(100, 100)), "", "right-click with no selection does nothing")

	var first: int = ids[0]
	session.selection_controller.selected_villagers = ids.duplicate()

	# Open ground -> move.
	var ground: Vector2i = _find_free_cell(session, "house")
	a.check(ground.x >= 0, "found open ground")
	var ground_world: Vector2 = session.grid.cell_to_world(ground)
	a.equal(session._on_smart_command(ground_world), SmartCommand.MOVE, "open ground means move")
	a.equal(population.get_villager_data(first).current_task.type, GameEnums.TaskType.MOVE, "villager received a move task")

	# Tree -> gather.
	var tree: ResourceNode = session.world_manager.get_all_trees()[0]
	var tree_world: Vector2 = session.grid.cell_to_world(tree.cell)
	a.equal(session._on_smart_command(tree_world), SmartCommand.GATHER, "a tree means gather")
	a.equal(population.get_villager_data(first).current_task.type, GameEnums.TaskType.GATHER, "villager received a gather task")

	# Construction site -> build.
	var placed: Dictionary = session.construction_manager.place_building("house", ground, 0, [])
	a.check(bool(placed.get("ok", false)), "house site placed")
	var site_id: int = int(placed.get("instance_id", -1))
	var decision: Dictionary = SmartCommand.classify(
		ground, session.building_manager, session.world_manager, session.workplace_system
	)
	a.equal(String(decision["action"]), SmartCommand.BUILD, "an unfinished building means build")
	a.equal(int(decision["building_id"]), site_id, "decision names the site")
	a.equal(session._on_smart_command(ground_world), SmartCommand.BUILD, "right-click assigns builders")
	var task: VillagerTask = population.get_villager_data(first).current_task
	a.check(
		task != null and task.type == GameEnums.TaskType.BUILD and task.target_id == site_id,
		"builders are sent to the site"
	)

	# Completed workplace -> work.
	var quarry_cell: Vector2i = _find_free_cell(session, "quarry")
	a.check(quarry_cell.x >= 0, "found a quarry cell")
	if quarry_cell.x >= 0:
		var quarry: BuildingInstance = session.building_manager.add_building(
			"quarry", quarry_cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0
		)
		a.check(quarry != null, "completed quarry exists")
		if quarry != null:
			session.workplace_system._register_building(quarry)
			var quarry_world: Vector2 = session.grid.cell_to_world(quarry_cell)
			a.equal(session._on_smart_command(quarry_world), SmartCommand.WORK, "a workplace means work")
			var workers: int = 0
			for id: int in ids:
				if session.workplace_system.get_assignment(id) == quarry.id:
					workers += 1
			a.check(workers > 0, "villagers were assigned to the workplace")

	# Completed non-workplace building -> move.
	var keep_origin: Vector2i = session.config.get_vector2i("world.keep_origin", Vector2i(62, 62))
	var keep_decision: Dictionary = SmartCommand.classify(
		keep_origin, session.building_manager, session.world_manager, session.workplace_system
	)
	a.equal(String(keep_decision["action"]), SmartCommand.GARRISON, "right-clicking the keep sends villagers to shelter")
	session.selection_controller.clear_selection()


func _find_free_cell(session: GameSession, definition_id: String) -> Vector2i:
	var center: Vector2i = session.config.get_vector2i("world.spawn_origin", Vector2i(59, 65))
	var definition: BuildingDefinition = session.building_manager.get_definition(definition_id)
	if definition == null:
		return Vector2i(-1, -1)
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
