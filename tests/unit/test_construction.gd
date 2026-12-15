class_name TestConstruction
extends RefCounted


class SignalCounter:
	extends RefCounted
	var count: int = 0

	func on_building_completed(_building_id: int) -> void:
		count += 1


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Construction, occupancy and builders")
	var cell: Vector2i = _find_free_cell(session)
	a.check(cell.x >= 0, "found a valid cell for a house")
	if cell.x < 0:
		return
	var house: BuildingDefinition = session.building_manager.get_definition("house")
	var before_wood: int = session.resource_manager.get_quantity("wood")
	var before_stone: int = session.resource_manager.get_quantity("stone")
	var before_count: int = session.building_manager.get_count()

	session.placement_manager.begin("house")
	session.placement_manager.set_hover_world(
		session.grid.cell_to_world(
			session.config.get_vector2i("world.keep_origin", Vector2i(62, 62))
		)
	)
	a.equal(
		bool(session.placement_manager.get_status().get("valid", false)),
		false,
		"placement on the keep is invalid"
	)
	var keep_inventory: int = session.resource_manager.get_quantity("wood")
	var invalid_place: Dictionary = session.placement_manager.try_place([])
	a.equal(bool(invalid_place.get("ok", false)), false, "invalid placement is rejected")
	a.equal(
		session.resource_manager.get_quantity("wood"),
		keep_inventory,
		"invalid placement deducts no resources"
	)
	session.placement_manager.cancel()

	var result: Dictionary = session.construction_manager.place_building("house", cell, 0, [])
	a.equal(bool(result.get("ok", false)), true, "valid house placement succeeds")
	var instance: BuildingInstance = session.building_manager.get_instance(
		int(result.get("instance_id", -1))
	)
	a.check(instance != null, "building instance exists after placement")
	if instance == null:
		return
	a.equal(
		session.building_manager.get_count(), before_count + 1, "building count increases by one"
	)
	a.equal(
		session.resource_manager.get_quantity("wood"),
		before_wood - int(house.costs.get("wood", 0)),
		"wood deducted exactly once"
	)
	a.equal(
		session.resource_manager.get_quantity("stone"),
		before_stone - int(house.costs.get("stone", 0)),
		"stone deducted exactly once"
	)
	a.check(instance.costs_deducted, "building records that costs were deducted")
	a.equal(
		instance.state,
		GameEnums.BuildingState.UNDER_CONSTRUCTION,
		"new building starts under construction"
	)
	a.check(session.grid.is_occupied(cell), "building footprint occupies the logical grid")
	a.equal(
		bool(session.building_manager.validate_placement("house", cell, 0).get("ok", false)),
		false,
		"occupied cells cannot be reused"
	)
	var duplicate: Dictionary = session.construction_manager.place_building("house", cell, 0, [])
	a.equal(
		bool(duplicate.get("ok", false)), false, "duplicate placement on occupied cell is rejected"
	)
	a.equal(
		session.resource_manager.get_quantity("wood"),
		before_wood - int(house.costs.get("wood", 0)),
		"duplicate placement does not deduct resources again"
	)

	var villagers: Array[Villager] = session.population_manager.get_all_nodes()
	var preferred: Array = [villagers[0].data.id, villagers[1].data.id]
	var assigned: int = session.construction_manager.assign_builders_to_building(
		instance.id, preferred
	)
	a.check(assigned > 0, "builders are assigned to the construction site")
	for value: Variant in preferred:
		var villager_id: int = int(value)
		var node: Villager = session.population_manager.get_villager_node(villager_id)
		var data: VillagerData = session.population_manager.get_villager_data(villager_id)
		if node == null or data == null:
			continue
		node.set_path(PackedVector2Array())
		node.global_position = session.grid.cell_to_world(instance.origin)
		data.position = node.global_position
		session.population_manager.set_activity(villager_id, GameEnums.Activity.BUILDING)
	a.check(
		session.population_manager.get_active_builder_count(instance.id) > 0,
		"arrived builders contribute labour"
	)

	var counter := SignalCounter.new()
	var bus: Node = TestAssertions.autoload("EventBus")
	bus.connect("building_completed", counter.on_building_completed)
	var progress_before: float = instance.progress
	session.construction_manager.on_simulation_tick(house.construction_time + 1.0)
	a.check(instance.progress > progress_before, "builder labour advances construction progress")
	a.equal(
		instance.state,
		GameEnums.BuildingState.COMPLETE,
		"building completes when progress reaches one"
	)
	a.check(instance.completion_emitted, "completion is recorded on the instance")
	a.equal(counter.count, 1, "building_completed is emitted once")
	session.construction_manager.on_simulation_tick(house.construction_time + 1.0)
	a.equal(counter.count, 1, "building_completed is not emitted twice")
	bus.disconnect("building_completed", counter.on_building_completed)
	a.check(
		not session.building_manager.complete_building(instance.id),
		"duplicate completion call is rejected"
	)


func _find_free_cell(session: GameSession) -> Vector2i:
	var center: Vector2i = session.config.get_vector2i("world.spawn_origin", Vector2i(59, 65))
	for radius: int in range(2, 24):
		for y: int in range(center.y - radius, center.y + radius + 1):
			for x: int in range(center.x - radius, center.x + radius + 1):
				var cell := Vector2i(x, y)
				if (
					bool(
						session.building_manager.validate_placement("house", cell, 0).get(
							"ok", false
						)
					)
					and session.resource_manager.can_afford(
						session.building_manager.get_definition("house").costs
					)
				):
					return cell
	return Vector2i(-1, -1)
