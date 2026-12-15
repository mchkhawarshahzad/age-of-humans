class_name TestEconomy
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Economy, transactions and woodcutting")
	var resources: ResourceManager = session.resource_manager
	var starting: Dictionary = resources.get_snapshot()
	a.equal(int(starting["wood"]), 100, "starting wood is 100")
	a.equal(int(starting["stone"]), 50, "starting stone is 50")
	a.equal(int(starting["food"]), 100, "starting food is 100")
	a.check(not resources.debit("wood", 100000, "test:negative"), "overdraft is rejected")
	a.equal(resources.get_quantity("wood"), 100, "inventory cannot become negative")

	var atomic := ResourceTransaction.create("test:atomic", "atomic validation")
	atomic.add_debit("wood", 10)
	atomic.add_credit("unknown_resource", 5)
	var atomic_result: Dictionary = resources.try_apply(atomic)
	a.equal(
		bool(atomic_result.get("ok", false)), false, "transaction with unknown credit is rejected"
	)
	a.equal(resources.get_quantity("wood"), 100, "failed transaction leaves inventory unchanged")

	var duplicate_before: int = resources.get_quantity("wood")
	a.check(
		resources.credit("wood", 1, "test:duplicate"), "first transaction with source ID succeeds"
	)
	a.check(
		not resources.credit("wood", 1, "test:duplicate"),
		"duplicate transaction source is rejected"
	)
	a.equal(
		resources.get_quantity("wood"), duplicate_before + 1, "duplicate source credits only once"
	)

	var tree: ResourceNode = _nearest_tree(session)
	a.check(tree != null, "found a harvestable tree")
	if tree == null:
		return
	var villager: Villager = session.population_manager.get_all_nodes()[0]
	var villager_id: int = villager.data.id
	var cell: Vector2i = tree.cell
	var before_wood: int = resources.get_quantity("wood")
	var before_amount: int = session.world_manager.get_tree_remaining(cell)
	session.population_manager.command_gather([villager_id], cell)
	var task: VillagerTask = session.population_manager.get_villager_data(villager_id).current_task
	villager.set_path(PackedVector2Array())
	villager.global_position = session.grid.cell_to_world(cell)
	session.population_manager.set_activity(villager_id, GameEnums.Activity.GATHERING)
	var interval: float = session.woodcutting_system.gather_interval
	session.woodcutting_system.on_simulation_tick(interval + 0.01)
	var first_load: int = resources.get_quantity("wood") - before_wood
	a.check(first_load > 0, "woodcutting credits wood inventory")
	a.equal(
		session.world_manager.get_tree_remaining(cell),
		before_amount - first_load,
		"tree amount decreases by delivered wood"
	)
	a.check(task.harvest_cycle >= 1, "harvest cycle advances once")
	session.woodcutting_system.on_simulation_tick(0.0)
	a.equal(
		resources.get_quantity("wood"),
		before_wood + first_load,
		"no duplicate reward on zero-time tick"
	)
	session.woodcutting_system.on_simulation_tick(interval)
	a.equal(
		resources.get_quantity("wood"),
		before_wood + first_load * 2,
		"second harvest credits a second, distinct load"
	)

	var second_villager: Villager = session.population_manager.get_all_nodes()[1]
	var before_multi: int = resources.get_quantity("wood")
	session.population_manager.command_gather([villager_id, second_villager.data.id], cell)
	for node: Villager in [villager, second_villager]:
		node.set_path(PackedVector2Array())
		node.global_position = session.grid.cell_to_world(cell)
		session.population_manager.set_activity(node.data.id, GameEnums.Activity.GATHERING)
	session.woodcutting_system.on_simulation_tick(interval)
	a.check(
		resources.get_quantity("wood") >= before_multi + first_load,
		"multiple villagers can gather the same resource"
	)
	session.population_manager.cancel_tasks([villager_id, second_villager.data.id])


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
