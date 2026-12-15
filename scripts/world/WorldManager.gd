class_name WorldManager
extends Node

## Owns logical terrain, deterministic seed, and harvestable resource nodes.
## Rendering is delegated to WorldView; navigation is kept independent.

var grid: GridManager = null
var config: ConfigRepository = null
var view: WorldView = null
var navigation: NavigationService = null
var terrain_definitions: Array[TerrainDefinition] = []
var terrain: PackedByteArray = PackedByteArray()
var trees: Dictionary = {}
var stones: Dictionary = {}
var seed_value: int = 0
var _terrain_by_enum: Dictionary = {}
var _terrain_by_id: Dictionary = {}


func setup(
	grid_manager: GridManager,
	game_config: ConfigRepository,
	world_view: WorldView,
	navigation_service: NavigationService
) -> bool:
	grid = grid_manager
	config = game_config
	view = world_view
	navigation = navigation_service
	terrain_definitions = DefinitionRepository.load_terrains()
	if terrain_definitions.is_empty():
		push_error("WorldManager: no terrain definitions loaded.")
		return false
	for definition: TerrainDefinition in terrain_definitions:
		_terrain_by_enum[definition.enum_value] = definition
		_terrain_by_id[definition.id] = definition
	return true


func generate(new_seed: int) -> bool:
	if grid == null or config == null:
		return false
	seed_value = new_seed
	var generator := MapGenerator.new()
	generator.setup(grid.size, config)
	var result: Dictionary = generator.generate(seed_value)
	terrain = result["terrain"]
	trees = result["trees"]
	stones = result["stones"]
	_apply_navigation_solids()
	_refresh_views()
	return true


func _apply_navigation_solids() -> void:
	if navigation == null:
		return
	for y: int in range(grid.size.y):
		for x: int in range(grid.size.x):
			var cell := Vector2i(x, y)
			var definition: TerrainDefinition = _definition_at(cell)
			var solid: bool = definition != null and not definition.walkable
			if grid.is_occupied(cell):
				solid = true
			navigation.set_solid(cell, solid)


func _definition_at(cell: Vector2i) -> TerrainDefinition:
	if not grid.is_inside(cell) or terrain.is_empty():
		return null
	return _terrain_by_enum.get(get_terrain_value(cell), null) as TerrainDefinition


func get_terrain_value(cell: Vector2i) -> int:
	if not grid.is_inside(cell) or terrain.is_empty():
		return GameEnums.Terrain.WATER
	var base: int = int(terrain[grid.index(cell)])
	# Keep original terrain and depleted nodes as tombstones for rollback and
	# save compatibility; derive the cleared surface from the node's state.
	if base == GameEnums.Terrain.FOREST:
		var tree: ResourceNode = get_tree_node(cell)
		if tree != null and tree.is_depleted():
			return GameEnums.Terrain.GRASS
	elif base == GameEnums.Terrain.STONE:
		var stone: ResourceNode = get_stone_node(cell)
		if stone != null and stone.is_depleted():
			return GameEnums.Terrain.GRASS
	return base


func get_terrain_id(cell: Vector2i) -> String:
	var definition: TerrainDefinition = _definition_at(cell)
	return definition.id if definition != null else "water"


func is_walkable_terrain(cell: Vector2i) -> bool:
	var definition: TerrainDefinition = _definition_at(cell)
	return definition != null and definition.walkable


func has_resource_node(cell: Vector2i) -> bool:
	return has_tree(cell) or has_stone(cell)


func has_tree(cell: Vector2i) -> bool:
	var node: ResourceNode = get_tree_node(cell)
	return node != null and not node.is_depleted()


# Getters retain depleted tombstones for refunds and stable harvest IDs.
# Use has_tree / has_stone to test whether a source is still harvestable.
func get_tree_node(cell: Vector2i) -> ResourceNode:
	return trees.get(grid.cell_key(cell), null) as ResourceNode


func get_tree_remaining(cell: Vector2i) -> int:
	var node: ResourceNode = get_tree_node(cell)
	if node == null:
		return 0
	return int(node.amount)


func get_tree_harvest_count(cell: Vector2i) -> int:
	var node: ResourceNode = get_tree_node(cell)
	if node == null:
		return 0
	return int(node.harvest_count)


func harvest_tree(cell: Vector2i, amount: int) -> int:
	var node: ResourceNode = get_tree_node(cell)
	if node == null:
		return 0
	var was_depleted: bool = node.is_depleted()
	var harvested: int = node.harvest(maxi(0, amount))
	if harvested > 0:
		_resource_changed(node, was_depleted)
	return harvested


func refund_tree(cell: Vector2i, amount: int, previous_harvest_count: int) -> void:
	var node: ResourceNode = get_tree_node(cell)
	if node == null:
		return
	var was_depleted: bool = node.is_depleted()
	node.refund(amount, previous_harvest_count)
	_resource_changed(node, was_depleted)


func get_all_trees() -> Array[ResourceNode]:
	var result: Array[ResourceNode] = []
	for key: Variant in trees.keys():
		var node: ResourceNode = trees[key] as ResourceNode
		if node != null:
			result.append(node)
	return result


func has_stone(cell: Vector2i) -> bool:
	var node: ResourceNode = get_stone_node(cell)
	return node != null and not node.is_depleted()


func get_stone_node(cell: Vector2i) -> ResourceNode:
	return stones.get(grid.cell_key(cell), null) as ResourceNode


func get_stone_remaining(cell: Vector2i) -> int:
	var node: ResourceNode = get_stone_node(cell)
	if node == null:
		return 0
	return int(node.amount)


func get_stone_harvest_count(cell: Vector2i) -> int:
	var node: ResourceNode = get_stone_node(cell)
	if node == null:
		return 0
	return int(node.harvest_count)


func harvest_stone(cell: Vector2i, amount: int) -> int:
	var node: ResourceNode = get_stone_node(cell)
	if node == null:
		return 0
	var was_depleted: bool = node.is_depleted()
	var harvested: int = node.harvest(maxi(0, amount))
	if harvested > 0:
		_resource_changed(node, was_depleted)
	return harvested


func refund_stone(cell: Vector2i, amount: int, previous_harvest_count: int) -> void:
	var node: ResourceNode = get_stone_node(cell)
	if node == null:
		return
	var was_depleted: bool = node.is_depleted()
	node.refund(amount, previous_harvest_count)
	_resource_changed(node, was_depleted)


# Recompute only the affected cell; normal partial harvests need no tile-map rebuild.
func _resource_changed(node: ResourceNode, was_depleted: bool) -> void:
	if node.is_depleted() != was_depleted:
		_update_navigation_cell(node.cell)
		if view != null and view.terrain_manager != null:
			view.terrain_manager.render_cell(node.cell, get_terrain_value(node.cell), seed_value)
		EventBus.resource_node_changed.emit(node.cell)
	if view != null:
		view.render_resources(trees, stones)


func _update_navigation_cell(cell: Vector2i) -> void:
	if navigation != null and grid.is_inside(cell):
		navigation.set_solid(cell, grid.is_occupied(cell) or not is_walkable_terrain(cell))


func get_all_stones() -> Array[ResourceNode]:
	var result: Array[ResourceNode] = []
	for key: Variant in stones.keys():
		var node: ResourceNode = stones[key] as ResourceNode
		if node != null:
			result.append(node)
	return result


func get_snapshot() -> Dictionary:
	var walkable: int = 0
	for y: int in range(grid.size.y):
		for x: int in range(grid.size.x):
			if is_walkable_terrain(Vector2i(x, y)):
				walkable += 1
	return {
		"seed": seed_value,
		"size": [grid.size.x, grid.size.y],
		"cell_size": grid.cell_size,
		"tree_count": trees.size(),
		"stone_count": stones.size(),
		"walkable_cells": walkable,
	}


func _refresh_views() -> void:
	if view == null:
		return
	var visible_terrain: PackedByteArray = terrain.duplicate()
	for node: ResourceNode in get_all_trees() + get_all_stones():
		if node != null and node.is_depleted() and grid.is_inside(node.cell):
			visible_terrain[grid.index(node.cell)] = get_terrain_value(node.cell)
	view.terrain_manager.render(visible_terrain, seed_value)
	view.render_resources(trees, stones)


func serialize() -> Dictionary:
	var depleted: Array = []
	var nodes: Array = []
	for key: Variant in trees.keys():
		var tree: ResourceNode = trees[key] as ResourceNode
		if tree == null:
			continue
		if tree.is_depleted():
			depleted.append([tree.cell.x, tree.cell.y])
		if tree.amount != tree.initial_amount or tree.harvest_count > 0:
			nodes.append(tree.serialize())
	for key: Variant in stones.keys():
		var stone: ResourceNode = stones[key] as ResourceNode
		if stone != null and (stone.amount != stone.initial_amount or stone.harvest_count > 0):
			nodes.append(stone.serialize())
	return {"seed": seed_value, "depleted_trees": depleted, "resource_nodes": nodes}


func restore(state: Dictionary) -> bool:
	if typeof(state) != TYPE_DICTIONARY:
		return false
	var saved_seed: int = int(state.get("seed", config.get_default_seed()))
	if not generate(saved_seed):
		return false
	# Older schema-1 saves may only have the legacy depleted tree list.
	# Explicit resource node records, when present, take precedence.
	var depleted: Variant = state.get("depleted_trees", [])
	if typeof(depleted) == TYPE_ARRAY:
		for raw_cell: Variant in depleted:
			if not _valid_saved_cell(raw_cell):
				continue
			var parts: Array = raw_cell
			var cell := Vector2i(int(parts[0]), int(parts[1]))
			var tree: ResourceNode = get_tree_node(cell)
			if tree != null:
				tree.amount = 0
	var nodes: Variant = state.get("resource_nodes", [])
	if typeof(nodes) == TYPE_ARRAY:
		for entry: Variant in nodes:
			if typeof(entry) != TYPE_DICTIONARY or not _valid_saved_cell(entry.get("cell", null)):
				continue
			var node: ResourceNode = ResourceNode.from_dictionary(entry)
			var key: String = grid.cell_key(node.cell)
			if node.kind == "stone":
				stones[key] = node
			else:
				trees[key] = node
	# generate() applied navigation before saved depletion was overlaid.
	_apply_navigation_solids()
	_refresh_views()
	return true


func _valid_saved_cell(value: Variant) -> bool:
	if typeof(value) != TYPE_ARRAY or (value as Array).size() != 2:
		return false
	var parts: Array = value
	for i: int in range(2):
		if typeof(parts[i]) not in [TYPE_INT, TYPE_FLOAT]:
			return false
		var coordinate: float = float(parts[i])
		var limit: int = grid.size.x if i == 0 else grid.size.y
		if (
			not is_finite(coordinate)
			or coordinate < 0
			or coordinate >= limit
			or floor(coordinate) != coordinate
		):
			return false
	return true
