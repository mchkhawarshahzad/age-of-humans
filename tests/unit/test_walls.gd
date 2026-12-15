class_name TestWalls
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Wall segment placement interface")
	var wall: BuildingDefinition = session.building_manager.get_definition("wall")
	a.check(wall != null and wall.buildable, "wall segment definition is buildable")
	a.equal(wall.footprint, Vector2i.ONE, "wall segment occupies one cell")
	a.check(
		session.resource_manager.credit("wood", 20, "test:wall_budget"),
		"test budget is available for wall segments"
	)
	var cells: Array[Vector2i] = _find_free_cells(session, 2)
	a.equal(cells.size(), 2, "found two valid wall cells")
	if cells.size() < 2:
		return
	var before: int = session.building_manager.get_count()
	session.hud._on_wall_toggled(true)
	a.check(session.placement_manager.is_active(), "wall toggle begins placement")
	a.check(session.placement_manager.repeat_mode, "wall toggle enables repeat placement")
	a.equal(
		String(session.placement_manager.get_status().get("definition_id", "")),
		"wall",
		"active placement is a wall segment"
	)

	session.placement_manager.set_hover_world(session.grid.cell_to_world(cells[0]))
	var first: Dictionary = session.placement_manager.try_place([])
	a.equal(bool(first.get("ok", false)), true, "first wall segment is placed")
	a.check(session.placement_manager.is_active(), "placement stays active after first segment")
	a.equal(
		session.placement_manager.reason_code,
		"occupied",
		"repeat placement revalidates occupied cell"
	)
	a.check(
		session.hud.placement_status_label.text.contains("already occupies"),
		"repeat placement updates HUD immediately"
	)
	a.equal(
		session.building_manager.get_count(),
		before + 1,
		"first wall segment increases building count"
	)

	session.placement_manager.set_hover_world(session.grid.cell_to_world(cells[1]))
	var second: Dictionary = session.placement_manager.try_place([])
	a.equal(
		bool(second.get("ok", false)), true, "second wall segment is placed without reselecting"
	)
	a.check(session.placement_manager.is_active(), "placement stays active after second segment")
	a.equal(
		session.building_manager.get_count(),
		before + 2,
		"repeat placement creates two wall segments"
	)
	var first_id: int = int(first.get("instance_id", -1))
	var second_id: int = int(second.get("instance_id", -1))
	var view: BuildingsView = session.world_view.buildings_view
	a.equal(view.get_wall_connections(cells[0]), 0, "unfinished walls are not connected")
	a.check(_complete_wall(session, first_id), "first wall completes")
	a.equal(
		view.get_wall_connections(cells[0]),
		0,
		"completed wall does not connect to unfinished neighbor"
	)
	a.check(_complete_wall(session, second_id), "second wall completes")
	a.equal(
		view.get_wall_connections(cells[0]),
		BuildingsView.WALL_EAST,
		"completion refreshes first wall connection"
	)
	a.equal(
		view.get_wall_connections(cells[1]),
		BuildingsView.WALL_WEST,
		"completion refreshes second wall connection"
	)

	session.hud._on_wall_toggled(false)
	a.check(not session.placement_manager.is_active(), "wall toggle off cancels placement")
	a.check(not session.placement_manager.repeat_mode, "wall toggle off clears repeat mode")
	a.equal(session.selection_controller.tool, GameEnums.Tool.SELECT, "tool returns to selection")


func _complete_wall(session: GameSession, building_id: int) -> bool:
	var instance: BuildingInstance = session.building_manager.get_instance(building_id)
	if instance == null:
		return false
	var workers: Array = instance.assigned_workers.duplicate()
	if not session.building_manager.complete_building(building_id):
		return false
	session.population_manager.cancel_tasks(workers)
	var empty: Array[int] = []
	session.building_manager.assign_workers(building_id, empty)
	return true


func _find_free_cells(session: GameSession, count: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var center: Vector2i = session.config.get_vector2i("world.spawn_origin", Vector2i(59, 65))
	for radius: int in range(2, 20):
		for y: int in range(center.y - radius, center.y + radius + 1):
			for x: int in range(center.x - radius, center.x + radius + 1):
				var cell := Vector2i(x, y)
				var east: Vector2i = cell + Vector2i.RIGHT
				if (
					bool(
						session.building_manager.validate_placement("wall", cell, 0).get(
							"ok", false
						)
					)
					and bool(
						session.building_manager.validate_placement("wall", east, 0).get(
							"ok", false
						)
					)
				):
					result.append(cell)
					if count > 1:
						result.append(east)
					return result
	return result
