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
signal deposit_exhausted(cell)
## Emitted when mining empties a deposit (not when a save is restored).
signal deposit_worked_out(resource_id)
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


## Climate zone per cell (BiomeMap), derived from the seed; never saved.
var biomes: PackedByteArray = PackedByteArray()
## Huntable game (see WildlifeSystem).
var wildlife := WildlifeSystem.new()


func get_biome(cell: Vector2i) -> int:
	if not grid.is_inside(cell) or biomes.size() <= grid.index(cell):
		return BiomeMap.TEMPERATE
	return int(biomes[grid.index(cell)])


## One of MapTypes.IDS; picks the generation preset for the next generate().
var map_type: String = "classic"


## Player choices layered on the preset: {"forest", "water", "resources", "roughness"} scales.
var map_options: Dictionary = {}
## How many derived seeds were rejected before this map passed validation. Saved, so a load builds
## the very same map. Old saves have none.
var map_attempt: int = 0
## New games try further derived seeds until MapValidator passes; loads replay the saved attempt.
var validate_new_maps: bool = false
const MAX_MAP_ATTEMPTS: int = 12
var last_problems: Array[String] = []


func generate(new_seed: int) -> bool:
	if grid == null or config == null:
		return false
	seed_value = new_seed
	last_problems = []
	if validate_new_maps:
		map_attempt = 0
		while map_attempt < MAX_MAP_ATTEMPTS:
			_generate_attempt()
			var verdict: Dictionary = MapValidator.check(grid.size, terrain, trees, stones, config.get_vector2i("world.keep_origin", Vector2i(62, 62)))
			if bool(verdict["ok"]):
				break
			last_problems = verdict["problems"]
			map_attempt += 1
		if map_attempt >= MAX_MAP_ATTEMPTS:
			# Nothing passed: the last attempt stays (its problems are in last_problems).
			map_attempt = MAX_MAP_ATTEMPTS - 1
	else:
		_generate_attempt()
	_finish_generation()
	return true


func _generate_attempt() -> void:
	var generator := MapGenerator.new()
	var resolved: String = MapTypes.resolve(map_type, seed_value)
	var preset: ConfigRepository = config.with_overrides(MapTypes.overrides_for(resolved))
	var tuned: ConfigRepository = preset.with_overrides(MapTypes.scaled(preset, map_options))
	generator.setup(grid.size, tuned)
	var generated_seed: int = seed_value if map_attempt == 0 else seed_value ^ (map_attempt * 0x9E3779B1)
	var result: Dictionary = generator.generate(generated_seed)
	terrain = result["terrain"]
	trees = result["trees"]
	stones = result["stones"]


func _finish_generation() -> void:
	var keep: Vector2i = config.get_vector2i("world.keep_origin", Vector2i(62, 62))
	biomes = BiomeMap.generate(grid.size, seed_value, terrain, GameEnums.Terrain.WATER, keep, MapTypes.climate_for(map_type, seed_value))
	wildlife.populate(grid, terrain, biomes, seed_value, keep)
	_apply_navigation_solids()
	_refresh_views()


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
	var value: int = int(terrain[grid.index(cell)])
	return _terrain_by_enum.get(value, null) as TerrainDefinition


func get_terrain_value(cell: Vector2i) -> int:
	if not grid.is_inside(cell) or terrain.is_empty():
		return GameEnums.Terrain.WATER
	return int(terrain[grid.index(cell)])


func get_terrain_id(cell: Vector2i) -> String:
	var definition: TerrainDefinition = _definition_at(cell)
	return definition.id if definition != null else "water"


## Terrain id that building rules see (fertile meadow and hills build like grass).
func get_build_terrain_id(cell: Vector2i) -> String:
	var definition: TerrainDefinition = _definition_at(cell)
	if definition == null:
		return "water"
	return definition.build_as if not definition.build_as.is_empty() else definition.id


func get_move_factor_at(world_position: Vector2) -> float:
	var definition: TerrainDefinition = _definition_at(grid.world_to_cell(world_position))
	return definition.move_factor if definition != null else 1.0


## Average farm or mine yield multiplier under a footprint.
func get_footprint_yield(origin: Vector2i, footprint: Vector2i, kind: String) -> float:
	var total: float = 0.0
	var count: int = 0
	for y: int in range(footprint.y):
		for x: int in range(footprint.x):
			var definition: TerrainDefinition = _definition_at(Vector2i(origin.x + x, origin.y + y))
			if definition == null:
				continue
			if kind == "mine":
				total += definition.mine_yield
			else:
				total += definition.farm_yield * BiomeMap.farm_yield(get_biome(Vector2i(origin.x + x, origin.y + y)))
			count += 1
	return total / float(count) if count > 0 else 1.0


func is_walkable_terrain(cell: Vector2i) -> bool:
	var definition: TerrainDefinition = _definition_at(cell)
	return definition != null and definition.walkable


func has_resource_node(cell: Vector2i) -> bool:
	var key: String = grid.cell_key(cell)
	# A felled tree leaves only a stump, which never blocks building.
	var tree: ResourceNode = trees.get(key, null) as ResourceNode
	return (tree != null and not tree.is_depleted() and not tree.sapling) or stones.has(key)


## Building over young trees uproots them.
func clear_saplings(origin: Vector2i, footprint: Vector2i) -> void:
	var cleared: bool = false
	for y: int in range(footprint.y):
		for x: int in range(footprint.x):
			var tree: ResourceNode = get_tree_node(origin + Vector2i(x, y))
			if tree != null and tree.sapling:
				tree.amount = 0
				tree.sapling = false
				cleared = true
	if cleared:
		_refresh_views()


func has_tree(cell: Vector2i) -> bool:
	return trees.has(grid.cell_key(cell))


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
	var harvested: int = node.harvest(maxi(0, amount))
	if harvested > 0:
		_refresh_views()
	return harvested


func refund_tree(cell: Vector2i, amount: int, previous_harvest_count: int) -> void:
	var node: ResourceNode = get_tree_node(cell)
	if node == null:
		return
	node.refund(amount, previous_harvest_count)
	_refresh_views()


func get_all_trees() -> Array[ResourceNode]:
	var result: Array[ResourceNode] = []
	for key: Variant in trees.keys():
		var node: ResourceNode = trees[key] as ResourceNode
		if node != null:
			result.append(node)
	return result


func has_stone(cell: Vector2i) -> bool:
	return stones.has(grid.cell_key(cell))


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
	var harvested: int = node.harvest(maxi(0, amount))
	if harvested > 0:
		if node.is_depleted():
			retire_deposit(cell)
			deposit_worked_out.emit(node.resource_id)
		_refresh_views()
	return harvested

## An exhausted deposit leaves bare, walkable grass behind.
func retire_deposit(cell: Vector2i) -> void:
	var key: String = grid.cell_key(cell)
	if not stones.has(key):
		return
	stones.erase(key)
	if terrain[grid.index(cell)] == GameEnums.Terrain.STONE:
		terrain[grid.index(cell)] = GameEnums.Terrain.GRASS
	if navigation != null and not grid.is_occupied(cell):
		navigation.set_solid(cell, false)
	deposit_exhausted.emit(cell)


func refund_stone(cell: Vector2i, amount: int, previous_harvest_count: int) -> void:
	var node: ResourceNode = get_stone_node(cell)
	if node == null:
		return
	node.refund(amount, previous_harvest_count)
	_refresh_views()


## True when a live deposit of `deposit_id` lies within `radius` cells of the footprint.
func deposit_near(origin: Vector2i, footprint: Vector2i, deposit_id: String, radius: int) -> bool:
	for y: int in range(origin.y - radius, origin.y + footprint.y + radius):
		for x: int in range(origin.x - radius, origin.x + footprint.x + radius):
			var node: ResourceNode = get_stone_node(Vector2i(x, y))
			if node != null and not node.is_depleted() and node.resource_id == deposit_id:
				return true
	return false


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


## Felled trees slowly grow back as saplings (a third of their wood). Returns
## how many sprouted. Cells now under a building stay bare.
func regrow_trees(chance: float, rng: RandomNumberGenerator) -> int:
	var sprouted: int = 0
	for key: Variant in trees.keys():
		var node: ResourceNode = trees[key] as ResourceNode
		if node == null or not node.is_depleted():
			continue
		if grid.is_occupied(node.cell) or rng.randf() >= chance:
			continue
		node.amount = maxi(1, node.initial_amount / 3)
		node.harvest_count = 0
		node.sapling = true
		sprouted += 1
	if sprouted > 0:
		_refresh_views()
	return sprouted


## Stumps rot away after `lifetime` seconds so the ground is clear again;
## now and then one sprouts as a sapling instead. Returns how many changed.
func decay_stumps(step: float, rng: RandomNumberGenerator, lifetime: float = 30.0) -> int:
	var changed: int = 0
	for key: Variant in trees.keys():
		var node: ResourceNode = trees[key] as ResourceNode
		if node == null or not node.is_depleted() or node.sapling:
			continue
		node.stump_time += step
		if node.stump_time < lifetime:
			continue
		if rng.randf() < 0.25:
			node.amount = maxi(1, node.initial_amount / 3)
			node.harvest_count = 0
			node.sapling = true
			node.stump_time = 0.0
		else:
			trees.erase(key)
		changed += 1
	if changed > 0:
		_refresh_views()
	return changed


func _refresh_views() -> void:
	if view == null:
		return
	view.render_terrain3d(terrain, seed_value, biomes)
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
	return {"seed": seed_value, "map_type": map_type, "map_options": map_options.duplicate(), "map_attempt": map_attempt, "depleted_trees": depleted, "resource_nodes": nodes, "wildlife": wildlife.serialize()}


func restore(state: Dictionary) -> bool:
	if typeof(state) != TYPE_DICTIONARY:
		return false
	var saved_seed: int = int(state.get("seed", GameSettings.get_default_seed()))
	map_type = String(state.get("map_type", "classic")) if MapTypes.is_valid(String(state.get("map_type", "classic"))) else "classic"
	map_options = (state.get("map_options", {}) as Dictionary).duplicate() if typeof(state.get("map_options", {})) == TYPE_DICTIONARY else {}
	var saved_attempt: int = clampi(int(state.get("map_attempt", 0)), 0, MAX_MAP_ATTEMPTS)
	var was_validating: bool = validate_new_maps
	validate_new_maps = false
	map_attempt = saved_attempt
	var generated: bool = generate(saved_seed)
	validate_new_maps = was_validating
	if not generated:
		return false
	if typeof(state.get("wildlife", null)) == TYPE_DICTIONARY:
		wildlife.restore(state["wildlife"] as Dictionary)
	var nodes: Variant = state.get("resource_nodes", [])
	if typeof(nodes) == TYPE_ARRAY:
		for entry: Variant in nodes:
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			var node: ResourceNode = ResourceNode.from_dictionary(entry)
			var key: String = grid.cell_key(node.cell)
			if node.kind == "stone":
				stones[key] = node
			else:
				trees[key] = node
	for key: Variant in stones.keys():
		var spent: ResourceNode = stones[key] as ResourceNode
		if spent != null and spent.is_depleted():
			retire_deposit(spent.cell)
	_refresh_views()
	return true
