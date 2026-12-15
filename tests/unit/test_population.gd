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
