class_name TestProduction
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Building-linked production chains")
	var definitions: Array[WorkplaceDefinition] = DefinitionRepository.load_workplaces()
	a.equal(definitions.size(), 14, "fourteen static workplace definitions load")
	for definition: WorkplaceDefinition in definitions:
		a.check(definition.is_valid(), "workplace definition valid: " + definition.id)
	a.check(session.workplace_system != null, "session owns a workplace system")
	a.equal(
		session.workplace_system.definitions.size(), 14, "workplace system registers fourteen chains"
	)

	var quarry_cell: Vector2i = _find_free_cell(session, "quarry")
	a.check(quarry_cell.x >= 0, "found a valid quarry cell")
	if quarry_cell.x < 0:
		return
	var quarry: BuildingInstance = session.building_manager.add_building(
		"quarry", quarry_cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0
	)
	a.check(quarry != null, "completed quarry can be created")
	if quarry == null:
		return
	session.workplace_system.reset_state()
	var quarry_info: Dictionary = session.workplace_system.get_workplace_info(quarry.id)
	a.check(not quarry_info.is_empty(), "completed quarry registers a workplace")
	var before_duplicate: int = session.workplace_system.get_workplaces().size()
	session.workplace_system._register_building(quarry)
	a.equal(
		session.workplace_system.get_workplaces().size(),
		before_duplicate,
		"indexed registration rejects duplicate IDs"
	)
	var snapshots: Array[Dictionary] = session.workplace_system.get_workplaces()
	snapshots[0]["building_id"] = -999
	a.check(
		not session.workplace_system.get_workplace(quarry.id).is_empty(),
		"snapshot mutation does not affect indexed workplace"
	)
	a.check(
		session.workplace_system.get_workplace(-999).is_empty(), "unknown index lookup is empty"
	)
	a.equal(
		String(quarry_info.get("profession_id", "")), "stone_miner", "quarry requires stone miners"
	)
	a.equal(String(quarry_info.get("output_id", "")), "stone", "quarry outputs stone")

	var villagers: Array[Villager] = session.population_manager.get_all_nodes()
	var selector: SelectionController = session.selection_controller
	selector.set_tool(GameEnums.Tool.SELECT)
	session.camera_controller.set_orientation(0)
	await session.get_tree().process_frame
	selector._handle_single_click(
		session.camera_controller.world_to_screen(villagers[0].global_position), false
	)
	var clicked: Array[int] = selector.get_selected_villager_ids()
	a.check(not clicked.is_empty(), "a villager is selected before choosing workplace")
	if clicked.is_empty():
		return
	var miner_id: int = clicked[0]
	selector._handle_single_click(
		session.camera_controller.world_to_screen(session.grid.cell_to_world(quarry.origin)), true
	)
	a.equal(
		selector.get_selected_building_id(),
		quarry.id,
		"shift-click selects workplace with villagers"
	)
	a.check(
		selector.get_selected_villager_ids().has(miner_id),
		"shift-click preserves villager selection"
	)
	session.hud._on_assign_workers()
	a.equal(
		session.workplace_system.get_assignment(miner_id), quarry.id, "HUD assigns selected worker"
	)
	a.equal(session.workplace_system.get_assignment(miner_id), quarry.id, "assignment is recorded")
	a.equal(
		session.population_manager.get_villager_data(miner_id).profession_id,
		"stone_miner",
		"workplace assignment updates profession"
	)
	a.equal(
		session.population_manager.get_villager_data(miner_id).workplace_id,
		quarry.id,
		"workplace assignment links the villager to the building"
	)
	a.equal(
		bool(session.workplace_system.assign(quarry.id, miner_id).get("ok", false)),
		false,
		"a villager cannot take two workplaces"
	)

	var harvest_before: int = _stone_harvests(session)
	var stone_before: int = session.resource_manager.get_quantity("stone")
	session.workplace_system.on_simulation_tick(8.0, 0.0, 8.0)
	a.equal(
		session.resource_manager.get_quantity("stone"),
		stone_before + 2,
		"one quarry cycle credits two stone atomically"
	)
	var miner: VillagerData = session.population_manager.get_villager_data(miner_id)
	miner.activity = GameEnums.Activity.MOVING
	var before_busy_tick: int = session.resource_manager.get_quantity("stone")
	session.workplace_system.on_simulation_tick(8.0, 0.0, 8.0)
	a.equal(
		session.resource_manager.get_quantity("stone"),
		before_busy_tick,
		"busy worker does not produce remotely"
	)
	miner.activity = GameEnums.Activity.IDLE
	a.check(_stone_harvests(session) > harvest_before, "quarry consumes a nearby stone deposit")
	a.check(
		session.workplace_system.get_progress(quarry.id) >= 0.0,
		"quarry progress remains nonnegative"
	)

	var invalid_save: Dictionary = SaveSerializer.pack(session.serialize())
	invalid_save["workplaces"]["workplaces"] = [{"building_id": quarry.id, "workers": [null]}]
	a.equal(
		bool(SaveValidator.validate(invalid_save).get("ok", false)),
		false,
		"malformed workplace worker is rejected"
	)
	var saved: Dictionary = session.workplace_system.serialize()
	a.equal(
		int((saved.get("workplaces", []) as Array).size()), 1, "workplace state serializes one site"
	)
	a.check(session.workplace_system.unassign(miner_id), "worker can be unassigned")
	a.equal(session.workplace_system.get_assignment(miner_id), -1, "assignment is cleared")
	session.workplace_system.restore(saved)
	a.check(
		not session.workplace_system.get_workplace(quarry.id).is_empty(),
		"restore rebuilds workplace index"
	)
	a.equal(
		session.workplace_system.get_assignment(miner_id),
		quarry.id,
		"workplace assignments restore"
	)
	a.equal(
		session.population_manager.get_villager_data(miner_id).workplace_id,
		quarry.id,
		"restored assignment re-links villager to workplace"
	)

	var bakery_cell: Vector2i = _find_free_cell(session, "bakery")
	a.check(bakery_cell.x >= 0, "found a valid bakery cell")
	if bakery_cell.x < 0:
		return
	var bakery: BuildingInstance = session.building_manager.add_building(
		"bakery", bakery_cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0
	)
	a.check(bakery != null, "completed bakery can be created")
	if bakery == null:
		return
	session.workplace_system.reset_state()
	var baker_id: int = villagers[1].data.id
	a.equal(
		bool(session.workplace_system.assign(bakery.id, baker_id).get("ok", false)),
		true,
		"villager can be assigned to bakery"
	)
	var flour_before: int = session.resource_manager.get_quantity("flour")
	var wood_before: int = session.resource_manager.get_quantity("wood")
	var bread_before: int = session.resource_manager.get_quantity("bread")
	session.workplace_system.on_simulation_tick(12.0, 0.0, 8.0)
	a.equal(
		session.resource_manager.get_quantity("bread"),
		bread_before + 5,
		"bakery cycle produces five bread"
	)
	a.equal(
		session.resource_manager.get_quantity("flour"),
		flour_before - 1,
		"bakery cycle consumes one flour"
	)
	a.equal(
		session.resource_manager.get_quantity("wood"),
		wood_before - 1,
		"bakery cycle consumes one wood"
	)

	var available_flour: int = session.resource_manager.get_quantity("flour")
	a.check(
		session.resource_manager.debit("flour", available_flour, "test:drain_flour"),
		"flour can be drained for atomicity check"
	)
	var wood_at_failure: int = session.resource_manager.get_quantity("wood")
	var bread_at_failure: int = session.resource_manager.get_quantity("bread")
	session.workplace_system.on_simulation_tick(12.0, 0.0, 8.0)
	a.equal(
		session.resource_manager.get_quantity("wood"),
		wood_at_failure,
		"failed recipe consumes no wood"
	)
	a.equal(
		session.resource_manager.get_quantity("bread"),
		bread_at_failure,
		"failed recipe produces no bread"
	)
	a.check(
		session.resource_manager.credit("flour", available_flour, "test:refill_flour"),
		"flour stock is restored after atomicity check"
	)


func _find_free_cell(session: GameSession, definition_id: String) -> Vector2i:
	var center: Vector2i = session.config.get_vector2i("world.spawn_origin", Vector2i(59, 65))
	var definition: BuildingDefinition = session.building_manager.get_definition(definition_id)
	if definition == null:
		return Vector2i(-1, -1)
	for radius: int in range(2, 28):
		for y: int in range(center.y - radius, center.y + radius + 1):
			for x: int in range(center.x - radius, center.x + radius + 1):
				var cell := Vector2i(x, y)
				if (
					bool(
						session.building_manager.validate_placement(definition_id, cell, 0).get(
							"ok", false
						)
					)
					and session.resource_manager.can_afford(definition.costs)
				):
					return cell
	return Vector2i(-1, -1)


func _stone_harvests(session: GameSession) -> int:
	var total: int = 0
	for node: ResourceNode in session.world_manager.get_all_stones():
		if node.resource_id == "stone":
			total += node.harvest_count
	return total
