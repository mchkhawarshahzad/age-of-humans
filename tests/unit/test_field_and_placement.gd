class_name TestFieldAndPlacement
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Farmers never get stuck in the field")
	session.start_new_game(1)
	var keep: Vector2i = session.config.get_vector2i("world.keep_origin", Vector2i(62, 62))
	var farm: BuildingInstance = null
	for r: int in range(4, 20):
		for dy: int in range(-r, r + 1):
			for dx: int in range(-r, r + 1):
				var cell: Vector2i = keep + Vector2i(dx, dy)
				if farm == null and session.building_manager.validate_placement("farm", cell, 0).get("ok", false):
					farm = session.building_manager.add_building("farm", cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
	a.check(farm != null, "a farm stands")
	if farm == null:
		return
	session.workplace_system._register_building(farm)
	var farmer_id: int = session.population_manager.get_all_nodes()[0].data.id
	session.workplace_system.assign(farm.id, farmer_id)
	var unreachable: int = 0
	for _i: int in range(60):
		session.hauling_system._tend_timer = 0.0
		var data: VillagerData = session.population_manager.get_villager_data(farmer_id)
		data.activity = GameEnums.Activity.IDLE
		session.population_manager.get_villager_node(farmer_id).path = PackedVector2Array()
		session.hauling_system._tend_fields(2.0)
		var task: VillagerTask = data.current_task
		if data.activity == GameEnums.Activity.MOVING and task != null:
			var cell: Vector2i = session.grid.world_to_cell(task.destination)
			if not session.navigation.is_walkable_cell(cell):
				unreachable += 1
	a.equal(unreachable, 0, "a farmer is only ever sent to ground that can be walked on")

	a.section("Fields can be entered from any side")
	var hauling: HaulingSystem = session.hauling_system
	var size: Vector2i = farm.get_footprint(session.building_manager.get_definition("farm"))
	var mid_x: int = farm.origin.x + size.x / 2
	var mid_y: int = farm.origin.y + size.y / 2
	var from_north: Vector2 = session.grid.cell_to_world(Vector2i(mid_x, farm.origin.y - 8))
	var from_south: Vector2 = session.grid.cell_to_world(Vector2i(mid_x, farm.origin.y + size.y + 8))
	var from_west: Vector2 = session.grid.cell_to_world(Vector2i(farm.origin.x - 8, mid_y))
	var from_east: Vector2 = session.grid.cell_to_world(Vector2i(farm.origin.x + size.x + 8, mid_y))
	var north_door: Vector2i = session.grid.world_to_cell(hauling.door_position(farm, from_north))
	var south_door: Vector2i = session.grid.world_to_cell(hauling.door_position(farm, from_south))
	var west_door: Vector2i = session.grid.world_to_cell(hauling.door_position(farm, from_west))
	var east_door: Vector2i = session.grid.world_to_cell(hauling.door_position(farm, from_east))
	a.check(north_door.y < farm.origin.y, "a worker coming from the north enters on the north side")
	a.check(south_door.y >= farm.origin.y + size.y, "a worker coming from the south enters on the south side")
	a.check(west_door.x < farm.origin.x, "a worker coming from the west enters on the west side")
	a.check(east_door.x >= farm.origin.x + size.x, "a worker coming from the east enters on the east side")
	a.check(hauling.door_position(farm) == hauling.door_position(farm, Vector2.INF), "without a position the usual door is used")

	a.section("Placement ends cleanly")
	var hud: HUD = session.hud
	session._on_build_selected("house")
	a.equal(hud.active_building_id, "house", "choosing a building makes it the one being placed")
	# right-click cancel goes through the selection controller, not the session
	session.placement_manager.cancel()
	session.selection_controller.set_tool(GameEnums.Tool.SELECT)
	a.equal(hud.active_building_id, "", "cancelling placement clears the building shown in the centre pane")
	var villager_id: int = session.population_manager.get_all_nodes()[0].data.id
	hud._on_selection_changed([villager_id], -1)
	a.check(not hud.build_preview.visible, "selecting a villager afterwards shows the villager, not the old building")
	hud._on_selection_changed([], farm.id)
	a.check(not hud.build_preview.visible, "selecting a building afterwards shows that building")
	session.start_new_game(1)
