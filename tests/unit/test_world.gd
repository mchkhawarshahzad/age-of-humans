class_name TestWorld
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("World generation and grid")
	var snapshot: Dictionary = session.world_manager.get_snapshot()
	a.equal(snapshot["size"][0], 128, "world width is 128 logical cells")
	a.equal(snapshot["size"][1], 128, "world height is 128 logical cells")
	a.approx(float(snapshot["cell_size"]), 32.0, 0.001, "cell size is 32 world units")
	a.check(int(snapshot["tree_count"]) > 0, "trees generated")
	a.check(int(snapshot["stone_count"]) > 0, "stone deposits generated")
	a.check(int(snapshot["walkable_cells"]) > 0, "walkable terrain exists")
	var forest: TerrainDefinition = null
	for definition: TerrainDefinition in session.terrain_definitions:
		if definition.id == "forest":
			forest = definition
	a.equal(forest.id, "forest", "forest remains a distinct logical terrain type")
	if not session.world_manager.trees.is_empty():
		var tree_node: ResourceNode = session.world_manager.trees.values()[0] as ResourceNode
		a.equal(
			session.world_manager.get_terrain_id(tree_node.cell),
			"forest",
			"tree cells retain forest terrain"
		)
		a.check(
			session.world_manager.is_walkable_terrain(tree_node.cell),
			"forest walkability is unchanged"
		)
	if not session.world_manager.stones.is_empty():
		var stone_node: ResourceNode = session.world_manager.stones.values()[0] as ResourceNode
		a.equal(
			session.world_manager.get_terrain_id(stone_node.cell),
			"stone",
			"deposit cells retain stone terrain"
		)
		a.check(
			not session.world_manager.is_walkable_terrain(stone_node.cell),
			"stone walkability is unchanged"
		)

	var generator_a := MapGenerator.new()
	generator_a.setup(session.grid.size, session.config)
	var generator_b := MapGenerator.new()
	generator_b.setup(session.grid.size, session.config)
	var first: Dictionary = generator_a.generate(424242)
	var second: Dictionary = generator_b.generate(424242)
	var third: Dictionary = generator_a.generate(424243)
	a.equal(first["terrain"], second["terrain"], "same seed produces identical terrain")
	a.equal(
		_resource_signature(first["trees"]),
		_resource_signature(second["trees"]),
		"same seed produces identical trees"
	)
	a.equal(
		_resource_signature(first["stones"]),
		_resource_signature(second["stones"]),
		"same seed produces identical stone deposits"
	)
	a.check(first["terrain"] != third["terrain"], "different seed produces different terrain")

	a.check(not session.grid.is_inside(Vector2i(-1, 0)), "negative X is outside map")
	a.check(not session.grid.is_inside(Vector2i(0, 128)), "Y == height is outside map")
	a.equal(
		session.grid.clamp_cell(Vector2i(999, -5)),
		Vector2i(127, 0),
		"out-of-bounds cells clamp to map"
	)
	var bounds: Rect2 = session.grid.world_bounds()
	a.check(
		bounds.has_point(session.grid.clamp_world(Vector2(-1000, 99999))),
		"world position clamps inside bounds"
	)
	var far_destination: Vector2 = session.navigation.get_nearest_walkable_world(
		Vector2(-500, -500)
	)
	a.check(bounds.has_point(far_destination), "navigation destination stays inside map")
	a.check(
		not session.navigation.is_walkable_cell(Vector2i(-1, -1)),
		"navigation rejects out-of-bounds cells"
	)


func _resource_signature(nodes: Variant) -> String:
	var parts: PackedStringArray = PackedStringArray()
	if typeof(nodes) == TYPE_DICTIONARY:
		var dictionary: Dictionary = nodes
		for key: Variant in dictionary.keys():
			var node: ResourceNode = dictionary[key] as ResourceNode
			if node != null:
				parts.append(
					"%s:%d:%d" % [String(key), node.amount, node.cell.x * 1000 + node.cell.y]
				)
	parts.sort()
	return "|".join(parts)
