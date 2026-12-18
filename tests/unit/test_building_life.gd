class_name TestBuildingLife
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Demolish, working state and building animations")
	session.start_new_game(8181)
	var buildings: BuildingManager = session.building_manager
	var resources: ResourceManager = session.resource_manager
	var view: BuildingsView = session.world_view.buildings_view
	a.check(view != null and view.working_provider.is_valid(), "view can ask whether a workplace works")

	# A new site, then completion, each start an effect.
	var cell: Vector2i = _find_free_cell(session, "house")
	a.check(cell.x >= 0, "found land for a house")
	if cell.x < 0:
		return
	var effects_before: int = view.get_effect_count()
	var house: BuildingInstance = buildings.add_building(
		"house", cell, 0, GameEnums.BuildingState.UNDER_CONSTRUCTION, false, 0.0
	)
	a.check(house != null, "house site exists")
	if house == null:
		return
	a.check(view.get_effect_count() > effects_before, "placing a site starts an animation")
	effects_before = view.get_effect_count()
	buildings.complete_building(house.id)
	buildings._refresh_view()
	a.check(view.get_effect_count() > effects_before, "completing a building starts an animation")

	# Demolishing refunds half the cost and frees the land.
	var wood_before: int = resources.get_quantity("wood")
	var stone_before: int = resources.get_quantity("stone")
	effects_before = view.get_effect_count()
	a.check(session._on_demolish(house.id), "a house can be demolished")
	a.check(buildings.get_instance(house.id) == null, "the building is gone")
	a.check(buildings.get_at_cell(cell) == null, "its tiles are free again")
	var wood_back: int = resources.get_quantity("wood") - wood_before
	var stone_back: int = resources.get_quantity("stone") - stone_before
	a.check(wood_back >= 12 and wood_back <= 20, "50-80%% of the wood is refunded (%d of 25)" % wood_back)
	a.check(stone_back >= 2 and stone_back <= 4, "50-80%% of the stone is refunded (%d of 5)" % stone_back)
	a.check(view.get_effect_count() > effects_before, "demolishing starts a collapse animation")

	# The keep is protected.
	var keep_id: int = -1
	for building: BuildingInstance in buildings.get_all():
		if building.definition_id == "keep":
			keep_id = building.id
	a.check(not session._on_demolish(keep_id), "the keep cannot be demolished")
	a.check(buildings.get_instance(keep_id) != null, "the keep still stands")

	# Workers are released when their workplace is demolished.
	var farm_cell: Vector2i = _find_free_cell(session, "farm")
	if farm_cell.x >= 0:
		var farm: BuildingInstance = buildings.add_building(
			"farm", farm_cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0
		)
		session.workplace_system._register_building(farm)
		var farmer_id: int = session.population_manager.get_all_nodes()[0].data.id
		a.check(not session.workplace_system.is_working(farm.id), "an empty farm is not working")
		a.check(
			bool(session.workplace_system.assign(farm.id, farmer_id).get("ok", false)),
			"a farmer is assigned"
		)
		var definition: WorkplaceDefinition = session.workplace_system.get_definition("farm_wheat")
		var on_shift: bool = definition.is_on_shift(session.calendar_manager.clock.get_day_progress())
		a.equal(
			session.workplace_system.is_working(farm.id), on_shift, "a staffed farm works during its shift"
		)
		# Placing a new site must not pull the farmer off the farm.
		var site_cell: Vector2i = _find_free_cell(session, "house")
		session.selection_controller.clear_selection()
		session.selection_controller.selected_villagers.append(farmer_id)
		var placed: Dictionary = session.construction_manager.place_building("house", site_cell, 0, [farmer_id])
		a.check(bool(placed.get("ok", false)), "a house site is placed")
		a.equal(session.workplace_system.get_assignment(farmer_id), farm.id, "the farmer keeps the farm")
		a.equal(session.population_manager.get_villager_data(farmer_id).profession_id, "farmer", "the farmer stays a farmer")
		var farmer_task: VillagerTask = session.population_manager.get_villager_data(farmer_id).current_task
		a.check(farmer_task == null or farmer_task.type != GameEnums.TaskType.BUILD, "the farmer is not sent to build")
		# A deliberate right-click on the site does reassign them.
		var site_world: Vector2 = session.grid.cell_to_world(site_cell)
		a.equal(session._on_smart_command(site_world), SmartCommand.BUILD, "right-clicking the site orders building")
		a.equal(session.workplace_system.get_assignment(farmer_id), -1, "an explicit order releases the workplace")
		session.workplace_system.assign(farm.id, farmer_id)
		a.check(session._on_demolish(farm.id), "the farm can be demolished")
		a.equal(session.workplace_system.get_assignment(farmer_id), -1, "the farmer is released")
		a.check(session.workplace_system.get_workplace(farm.id).is_empty(), "the workplace is forgotten")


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
