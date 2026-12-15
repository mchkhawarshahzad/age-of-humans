extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Cleared sites and buildings survive save/load")
	a.check(session.start_new_game(3581321), "fresh settlement starts for cleared-site save")
	var world: WorldManager = session.world_manager
	var trees: Array[ResourceNode] = world.get_all_trees()
	var stones: Array[ResourceNode] = world.get_all_stones()
	a.check(not trees.is_empty() and not stones.is_empty(), "save fixtures are available")
	if trees.is_empty() or stones.is_empty():
		return
	var tree: ResourceNode = trees[0]
	var stone: ResourceNode = stones[0]
	var tree_cell: Vector2i = tree.cell
	var stone_cell: Vector2i = stone.cell
	a.check(world.harvest_tree(tree_cell, tree.amount) > 0, "clear tree for save fixture")
	a.check(world.harvest_stone(stone_cell, stone.amount) > 0, "clear stone for save fixture")
	var tree_wall: BuildingInstance = session.building_manager.add_building(
		"wall", tree_cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0
	)
	var stone_wall: BuildingInstance = session.building_manager.add_building(
		"wall", stone_cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0
	)
	a.check(tree_wall != null and stone_wall != null, "buildings can occupy both cleared sites")
	if tree_wall == null or stone_wall == null:
		return
	var tree_wall_id: int = tree_wall.id
	var stone_wall_id: int = stone_wall.id
	a.check(GameManager.save_game(), "cleared-site settlement saves to isolated path")
	a.check(session.start_new_game(3581322), "different settlement starts before load")
	a.check(GameManager.load_game(), "cleared-site settlement reloads")
	a.equal(world.get_terrain_id(tree_cell), "grass", "tree clearing survives disk reload")
	a.equal(world.get_terrain_id(stone_cell), "grass", "stone clearing survives disk reload")
	a.check(
		not world.has_tree(tree_cell) and not world.has_stone(stone_cell),
		"depleted nodes remain inactive"
	)
	a.check(
		session.building_manager.get_instance(tree_wall_id) != null,
		"building on cleared tree survives reload"
	)
	a.check(
		session.building_manager.get_instance(stone_wall_id) != null,
		"building on cleared stone survives reload"
	)
	a.equal(
		session.grid.get_occupant(tree_cell), tree_wall_id, "tree-site building occupancy restores"
	)
	a.equal(
		session.grid.get_occupant(stone_cell),
		stone_wall_id,
		"stone-site building occupancy restores"
	)
	a.check(
		not session.navigation.is_walkable_cell(stone_cell),
		"restored building blocks cleared stone cell"
	)
