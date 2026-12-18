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

	a.section("A gate can be built over an existing wall")
	var base: Vector2i = keep + Vector2i(-10, 12)
	var walls: Array[BuildingInstance] = []
	for k: int in range(6):
		var piece: BuildingInstance = session.building_manager.add_building("wall", base + Vector2i(k, 0), 0, GameEnums.BuildingState.COMPLETE, true, 1.0)
		if piece != null:
			walls.append(piece)
	a.equal(walls.size(), 6, "a six-piece wall stands")
	var over: Dictionary = session.building_manager.validate_placement("gate", base + Vector2i(1, 0), 0)
	a.check(bool(over.get("ok", false)), "a gate may be placed over four wall pieces")
	a.check(not bool(session.building_manager.validate_placement("tower", base + Vector2i(1, 0), 0).get("ok", false)), "other buildings still cannot be placed over a wall")
	session.resource_manager.credit("wood", mini(300, session.resource_manager.get_space("wood")), "test:gate_wood")
	session.resource_manager.credit("stone", mini(100, session.resource_manager.get_space("stone")), "test:gate_stone")
	var placed: Dictionary = session.construction_manager.place_building("gate", base + Vector2i(1, 0), 0, [])
	a.check(bool(placed.get("ok", false)), "the gate order is accepted")
	var remaining: int = 0
	for k: int in range(6):
		var here: BuildingInstance = session.building_manager.get_at_cell(base + Vector2i(k, 0))
		if here != null and here.definition_id == "wall":
			remaining += 1
	a.equal(remaining, 2, "the four wall pieces under the gate were taken down, the outer two stay")
	var gate_site: BuildingInstance = session.building_manager.get_at_cell(base + Vector2i(2, 0))
	a.check(gate_site != null and gate_site.definition_id == "gate", "a gate site stands in the gap")

	a.section("Demolishing refunds 50 to 80 percent")
	var house: BuildingInstance = null
	for r: int in range(3, 14):
		for dx: int in range(-r, r + 1):
			var cell: Vector2i = keep + Vector2i(dx, -r)
			if house == null and session.building_manager.validate_placement("house", cell, 0).get("ok", false):
				house = session.building_manager.add_building("house", cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
	a.check(house != null, "a house stands")
	if house != null:
		var hdef: BuildingDefinition = session.building_manager.get_definition("house")
		var cost_wood: int = int(hdef.costs.get("wood", 0))
		house.health = session.building_manager.max_health_of("house")
		a.approx(session.building_manager.refund_fraction(house), 0.8, 0.001, "a building in perfect repair returns 80%")
		house.health = 1.0
		a.check(absf(session.building_manager.refund_fraction(house) - 0.5) < 0.01, "a wreck returns about 50%")
		house.health = session.building_manager.max_health_of("house")
		var before: int = session.resource_manager.get_quantity("wood")
		session.resource_manager.debit("wood", before, "test:drain")
		session._on_demolish(house.id)
		var back: int = session.resource_manager.get_quantity("wood")
		a.check(back >= int(cost_wood * 0.5) and back <= int(cost_wood * 0.8) + 1, "demolishing a house returns 50-80%% of its wood (%d of %d)" % [back, cost_wood])
		a.check(back > int(cost_wood * 0.5) or cost_wood < 3, "a sound building returns more than the minimum")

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
