extends RefCounted


class ChangeCounter:
	extends RefCounted
	var cells: Array[Vector2i] = []

	func changed(cell: Vector2i) -> void:
		cells.append(cell)


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Depleted resource tiles, rollback and legacy restoration")
	var world: WorldManager = session.world_manager
	var original: Dictionary = world.serialize()
	var resources: ResourceManager = session.resource_manager
	var tree: ResourceNode = null
	for candidate: ResourceNode in world.get_all_trees():
		if candidate.harvest_count == 0 and not candidate.is_depleted():
			tree = candidate
			break
	var stones: Array[ResourceNode] = world.get_all_stones()
	a.check(tree != null and not stones.is_empty(), "depletion fixtures available")
	if tree == null or stones.is_empty():
		return
	var stone: ResourceNode = stones[0]
	var tree_cell: Vector2i = tree.cell
	var stone_cell: Vector2i = stone.cell
	var initial_tree: Dictionary = tree.serialize()
	var count := ChangeCounter.new()
	EventBus.resource_node_changed.connect(count.changed)
	a.equal(world.get_terrain_id(tree_cell), "forest", "living tree keeps forest terrain")
	a.equal(world.get_terrain_id(stone_cell), "stone", "live deposit keeps stone terrain")
	a.check(not session.navigation.is_walkable_cell(stone_cell), "live deposit blocks navigation")
	a.check(world.has_resource_node(tree_cell), "living tree obstructs construction")
	a.check(
		not bool(session.building_manager.validate_placement("wall", tree_cell, 0).get("ok", true)),
		"living tree cannot be built on"
	)

	var amount_before: int = tree.amount
	var count_before: int = tree.harvest_count
	a.equal(world.harvest_tree(tree_cell, 1), 1, "partial harvest succeeds")
	a.equal(world.get_terrain_id(tree_cell), "forest", "partial harvest does not clear terrain")
	a.equal(count.cells.size(), 0, "partial harvest does not emit a terrain transition")
	world.refund_tree(tree_cell, 1, count_before)
	a.equal(tree.amount, amount_before, "partial refund restores amount")
	a.equal(count.cells.size(), 0, "partial refund does not emit a terrain transition")

	# Reject the credit after harvesting the last unit; rollback must restore the
	# node, its terrain, navigation, and active placement feedback.
	tree.amount = 1
	var wood: ResourceDefinition = resources.get_definition("wood")
	var wood_limit: int = wood.stack_limit
	wood.stack_limit = resources.get_quantity("wood")
	var old_harvest: int = tree.harvest_count
	session.placement_manager.begin("wall")
	session.placement_manager.set_hover_world(session.grid.cell_to_world(tree_cell))
	var task: VillagerTask = VillagerTask.gather(-1, tree_cell, Vector2.ZERO)
	a.check(
		not session.woodcutting_system._deliver_one_load(tree_cell, task),
		"failed credit rejects last wood load"
	)
	a.equal(tree.amount, 1, "rejected wood delivery refunds last unit")
	a.equal(tree.harvest_count, old_harvest, "wood rollback restores harvest sequence")
	a.equal(world.get_terrain_id(tree_cell), "forest", "wood rollback restores forest")
	a.check(not session.placement_manager.valid, "wood rollback restores invalid placement")
	a.equal(count.cells.size(), 2, "depletion and rollback notify both transitions")
	wood.stack_limit = wood_limit

	var stone_resource: ResourceDefinition = resources.get_definition("stone")
	var stone_limit: int = stone_resource.stack_limit
	stone_resource.stack_limit = resources.get_quantity("stone")
	stone.amount = 1
	var quarry: WorkplaceDefinition = null
	for definition: WorkplaceDefinition in DefinitionRepository.load_workplaces():
		if definition.id == "quarry_stone":
			quarry = definition
			break
	a.check(quarry != null, "quarry definition available")
	if quarry != null:
		var previous: int = stone.harvest_count
		a.equal(
			session.workplace_system._produce_from_stone(quarry, 999999, 1),
			0,
			"failed stone credit produces nothing"
		)
		a.equal(stone.amount, 1, "rejected stone delivery refunds last unit")
		a.equal(stone.harvest_count, previous, "stone rollback restores harvest sequence")
		a.equal(world.get_terrain_id(stone_cell), "stone", "stone rollback restores terrain")
		a.check(
			not session.navigation.is_walkable_cell(stone_cell),
			"stone rollback restores navigation obstacle"
		)
	stone_resource.stack_limit = stone_limit

	a.equal(world.harvest_tree(tree_cell, 1), 1, "tree can be depleted")
	a.equal(world.get_terrain_id(tree_cell), "grass", "depleted tree exposes grass")
	a.check(not world.has_tree(tree_cell), "depleted tree is not a gather target")
	a.check(world.get_tree_node(tree_cell) != null, "depleted tree tombstone remains for rollback")
	a.check(not world.has_resource_node(tree_cell), "depleted tree no longer obstructs placement")
	a.check(
		session.placement_manager.valid, "placement revalidates on depletion without mouse movement"
	)
	a.check(session.hud.placement_status_label.text.contains("Valid"), "HUD updates on depletion")
	a.equal(
		session.population_manager.command_gather([], tree_cell), 0, "gather rejects depleted tree"
	)
	a.equal(world.harvest_stone(stone_cell, 1), 1, "stone deposit can be depleted")
	a.equal(world.get_terrain_id(stone_cell), "grass", "depleted stone exposes grass")
	a.check(not world.has_stone(stone_cell), "depleted deposit is not active")
	a.check(session.navigation.is_walkable_cell(stone_cell), "depleted deposit opens navigation")
	var destination: Vector2 = session.grid.cell_to_world(stone_cell)
	var origin: Vector2 = session.navigation.get_nearest_walkable_world(
		session.grid.cell_to_world(stone_cell + Vector2i.RIGHT)
	)
	var path: PackedVector2Array = session.navigation.find_path(origin, destination)
	a.check(not path.is_empty(), "pathfinding reaches the cleared deposit")
	if not path.is_empty():
		a.equal(
			session.grid.world_to_cell(path[path.size() - 1]),
			stone_cell,
			"cleared deposit remains reachable after path update"
		)
	var marker: int = 2147483647
	a.check(
		session.grid.occupy_footprint(stone_cell, Vector2i.ONE, marker),
		"simulate occupied cleared cell"
	)
	world.refund_stone(stone_cell, 1, 0)
	a.check(
		not session.navigation.is_walkable_cell(stone_cell),
		"refund preserves occupied-cell navigation blocking"
	)
	session.grid.clear_footprint(stone_cell, Vector2i.ONE, marker)
	a.check(
		not session.navigation.is_walkable_cell(stone_cell),
		"refunded deposit still blocks after occupancy clears"
	)
	a.equal(world.harvest_stone(stone_cell, 1), 1, "deposit can be depleted again after refund")
	a.check(session.navigation.is_walkable_cell(stone_cell), "redepleted deposit opens navigation")
	a.check(
		bool(session.building_manager.validate_placement("wall", stone_cell, 0).get("ok", false)),
		"depleted deposit can be built on"
	)
	var terrain_view: TerrainManager = session.world_view.terrain_manager
	var variant: int = terrain_view._variant_for_cell(stone_cell, world.seed_value)
	a.equal(
		terrain_view.tile_map.get_cell_atlas_coords(stone_cell).x,
		variant,
		"cleared tile renders grass atlas"
	)
	var saved: Dictionary = world.serialize()
	session.placement_manager.cancel()
	a.check(world.restore(saved), "depleted nodes restore")
	a.equal(world.get_terrain_id(tree_cell), "grass", "depleted tree stays clear after restore")
	a.check(
		session.navigation.is_walkable_cell(stone_cell),
		"depleted stone stays walkable after restore"
	)
	path = session.navigation.find_path(origin, destination)
	a.check(not path.is_empty(), "pathfinding reaches restored cleared deposit")
	if not path.is_empty():
		a.equal(
			session.grid.world_to_cell(path[path.size() - 1]),
			stone_cell,
			"restored cleared deposit remains reachable"
		)
	a.equal(
		world.get_tree_harvest_count(tree_cell),
		old_harvest + 1,
		"harvest sequence survives restore"
	)
	a.equal(
		terrain_view.tile_map.get_cell_atlas_coords(stone_cell).x,
		variant,
		"restored cleared tile renders grass"
	)

	var legacy: Dictionary = {
		"seed": world.seed_value, "depleted_trees": [[tree_cell.x, tree_cell.y]]
	}
	a.check(world.restore(legacy), "legacy tree-only state restores")
	a.check(not world.has_tree(tree_cell), "legacy depleted tree remains cleared")
	a.equal(world.get_terrain_id(tree_cell), "grass", "legacy depleted tree exposes grass")
	a.check(
		not session.navigation.is_walkable_cell(stone_cell),
		"legacy unchanged deposit stays blocked"
	)
	legacy["depleted_trees"].append(["bad", 0])
	legacy["depleted_trees"].append([-1, 0])
	legacy["depleted_trees"].append([0.5, 1])
	legacy["resource_nodes"] = [{"kind": "tree", "cell": [999999, 999999]}, {"kind": "tree"}]
	a.check(world.restore(legacy), "invalid saved coordinates are safely ignored")
	a.check(not world.has_tree(tree_cell), "valid legacy coordinates still apply")
	legacy["resource_nodes"] = [initial_tree]
	a.check(world.restore(legacy), "explicit legacy node restores")
	a.check(world.has_tree(tree_cell), "explicit node record takes precedence over legacy list")
	a.equal(world.get_terrain_id(tree_cell), "forest", "restored live node keeps forest")
	EventBus.resource_node_changed.disconnect(count.changed)
	a.check(world.restore(original), "original world restored for remaining tests")
