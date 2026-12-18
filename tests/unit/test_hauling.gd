class_name TestHauling
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Workers carry goods to storage and return")
	var hauling: HaulingSystem = session.hauling_system
	a.check(hauling != null, "session owns a hauling system")
	hauling.instant = false
	session.start_new_game(6161)
	var population: PopulationManager = session.population_manager
	var resources: ResourceManager = session.resource_manager

	# Workplace: the product stays at the building until a worker delivers it.
	var farm_cell: Vector2i = _find_free_cell(session, "farm")
	a.check(farm_cell.x >= 0, "found land for a farm")
	if farm_cell.x < 0:
		hauling.instant = true
		return
	var farm: BuildingInstance = session.building_manager.add_building(
		"farm", farm_cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0
	)
	session.workplace_system._register_building(farm)
	var worker_id: int = population.get_all_nodes()[0].data.id
	a.check(bool(session.workplace_system.assign(farm.id, worker_id).get("ok", false)), "farmer assigned")
	var data: VillagerData = population.get_villager_data(worker_id)
	a.equal(data.current_task.type, GameEnums.TaskType.MOVE, "new worker walks to the workplace")
	a.equal(data.activity, GameEnums.Activity.MOVING, "worker is walking, not yet working")

	# Arrive: the worker goes inside.
	population.cancel_tasks([worker_id])
	var node: Villager = population.get_villager_node(worker_id)
	node._process(0.0)
	a.check(node.visible, "a farmer stays visible, tending the field")
	node.data.profession_id = "baker"
	node._process(0.0)
	a.check(not node.visible, "an indoor worker is hidden inside the building")
	node.data.profession_id = "farmer"
	node._process(0.0)

	var wheat_before: int = resources.get_quantity("wheat")
	session.workplace_system.on_simulation_tick(12.0, 0.0, 8.0)
	a.equal(resources.get_quantity("wheat"), wheat_before, "grain is not in stock before delivery")
	a.equal(data.current_task.type, GameEnums.TaskType.DELIVER, "the farmer carries the grain out")
	a.equal(data.activity, GameEnums.Activity.MOVING, "the carrier is on the road")
	node._process(0.0)
	a.check(node.visible, "a carrying villager is visible")
	population.delivery_arrived.emit(worker_id)
	a.equal(resources.get_quantity("wheat"), wheat_before + 6, "delivery adds the grain to stock")
	a.equal(data.current_task.type, GameEnums.TaskType.MOVE, "the farmer heads back to the farm")

	# Woodcutter: loads of wood are carried to storage, then the tree work resumes.
	var tree: ResourceNode = null
	for candidate: ResourceNode in session.world_manager.get_all_trees():
		if candidate.amount >= 15:
			tree = candidate
			break
	a.check(tree != null, "found a tall tree")
	if tree != null:
		var cutter_id: int = population.get_all_nodes()[1].data.id
		population.command_gather([cutter_id], tree.cell)
		population.set_activity(cutter_id, GameEnums.Activity.GATHERING)
		var wood_before: int = resources.get_quantity("wood")
		session.woodcutting_system.on_simulation_tick(10.0)
		a.equal(resources.get_quantity("wood"), wood_before, "wood is not in stock until delivered")
		var cutter: VillagerData = population.get_villager_data(cutter_id)
		a.equal(cutter.current_task.type, GameEnums.TaskType.DELIVER, "woodcutter carries a full load")
		var carried: int = hauling.get_load_amount(cutter_id)
		a.check(carried >= HaulingSystem.CARRY_CAPACITY, "a full load is carried")
		population.delivery_arrived.emit(cutter_id)
		a.equal(resources.get_quantity("wood"), wood_before + carried, "delivery adds the wood")
		a.equal(cutter.current_task.type, GameEnums.TaskType.GATHER, "woodcutter goes back to the trees")

	# A villager assigned to a woodcutter's camp finds and fells trees on their own.
	var camp_cell: Vector2i = _find_free_cell(session, "woodcutter")
	if camp_cell.x >= 0:
		var camp: BuildingInstance = session.building_manager.add_building(
			"woodcutter", camp_cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0
		)
		session.workplace_system._register_building(camp)
		var chopper_id: int = population.get_all_nodes()[2].data.id
		population.cancel_tasks([chopper_id])
		var assigned: Dictionary = session.workplace_system.assign(camp.id, chopper_id)
		a.check(bool(assigned.get("ok", false)), "a villager can be assigned to the woodcutter camp: " + str(assigned))
		population.cancel_tasks([chopper_id])
		hauling._tend_timer = 0.0
		hauling._tend_fields(1.0)
		var chopper: VillagerData = population.get_villager_data(chopper_id)
		a.equal(chopper.current_task.type, GameEnums.TaskType.GATHER, "the camp worker heads for a tree by themselves")
		a.check(session.world_manager.has_tree(chopper.current_task.target_cell), "the chosen tree exists")
		var wood_stock: int = resources.get_quantity("wood")
		session.workplace_system.on_simulation_tick(60.0, 0.5, 240.0)
		a.equal(resources.get_quantity("wood"), wood_stock, "the camp makes no wood out of thin air")
	hauling.instant = true
	_test_quarry_slots(a, session)


func _test_quarry_slots(a: TestAssertions, session: GameSession) -> void:
	var fake := BuildingInstance.new()
	fake.origin = Vector2i(10, 10)
	var seen: Dictionary = {}
	for i: int in range(1, 4):
		var cell: Vector2i = session.hauling_system.quarry_slot_cell(fake, Vector2i(2, 2), i)
		a.check(not seen.has(cell), "quarry workers get distinct work spots")
		a.check(cell.y <= 11, "quarry work spots keep the door side clear")
		seen[cell] = true
	a.check(Villager.OPEN_AIR_PROFESSIONS.has("stone_miner"), "stone miners stay visible at the quarry")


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
