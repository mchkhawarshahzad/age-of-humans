class_name MapGenerator
extends RefCounted

## Deterministic grassland generator. The same seed always produces the same
## terrain, forest clusters, stone deposits, and resource amounts.

var size: Vector2i = Vector2i(128, 128)
var config: ConfigRepository = null


func setup(grid_size: Vector2i, game_config: ConfigRepository) -> void:
	size = Vector2i(maxi(1, grid_size.x), maxi(1, grid_size.y))
	config = game_config


func generate(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var terrain := PackedByteArray()
	terrain.resize(size.x * size.y)
	terrain.fill(GameEnums.Terrain.GRASS)

	var water_density: float = clampf(config.get_float("world.water_density", 0.0), 0.0, 0.4)
	var forest_density: float = clampf(config.get_float("world.forest_density", 0.10), 0.0, 0.6)
	var stone_density: float = clampf(config.get_float("world.stone_density", 0.012), 0.0, 0.2)
	var cluster_passes: int = maxi(1, config.get_int("world.forest_cluster_passes", 2))
	var keep_origin: Vector2i = config.get_vector2i("world.keep_origin", Vector2i(62, 62))
	var spawn_origin: Vector2i = config.get_vector2i("world.spawn_origin", Vector2i(59, 65))
	var tree_wood: int = maxi(1, config.get_int("world.tree_wood", 30))

	# Water is optional in Prototype 0.1; small lakes are supported by the data model.
	if water_density > 0.0:
		var lake_count: int = maxi(1, int(water_density * 40.0))
		for _i: int in range(lake_count):
			var center := Vector2i(rng.randi_range(4, size.x - 5), rng.randi_range(4, size.y - 5))
			var radius: int = rng.randi_range(2, 5)
			for y: int in range(center.y - radius, center.y + radius + 1):
				for x: int in range(center.x - radius, center.x + radius + 1):
					var cell := Vector2i(x, y)
					if (
						_inside(cell)
						and Vector2(cell).distance_to(Vector2(center)) <= float(radius)
					):
						terrain[_index(cell)] = GameEnums.Terrain.WATER

	# Forest clusters avoid water and are stored as both terrain and resource nodes.
	var trees: Dictionary = {}
	var target_trees: int = int(float(size.x * size.y) * forest_density)
	var attempts: int = 0
	while trees.size() < target_trees and attempts < target_trees * cluster_passes * 6:
		attempts += 1
		var center := Vector2i(rng.randi_range(2, size.x - 3), rng.randi_range(2, size.y - 3))
		var cluster_radius: int = rng.randi_range(2, 5)
		for y: int in range(center.y - cluster_radius, center.y + cluster_radius + 1):
			for x: int in range(center.x - cluster_radius, center.x + cluster_radius + 1):
				var cell := Vector2i(x, y)
				if not _inside(cell) or terrain[_index(cell)] == GameEnums.Terrain.WATER:
					continue
				if Vector2(cell).distance_to(Vector2(center)) > float(cluster_radius) + 0.25:
					continue
				if rng.randf() > 0.72:
					continue
				var key: String = _key(cell)
				if trees.has(key):
					continue
				terrain[_index(cell)] = GameEnums.Terrain.FOREST
				trees[key] = ResourceNode.create_tree(cell, tree_wood)
				if trees.size() >= target_trees:
					break
			if trees.size() >= target_trees:
				break

	# Stone deposits are sparse, non-walkable terrain objects.
	var stones: Dictionary = {}
	var target_stones: int = int(float(size.x * size.y) * stone_density)
	var stone_attempts: int = 0
	while stones.size() < target_stones and stone_attempts < target_stones * 30:
		stone_attempts += 1
		var cell := Vector2i(rng.randi_range(1, size.x - 2), rng.randi_range(1, size.y - 2))
		var key: String = _key(cell)
		if terrain[_index(cell)] != GameEnums.Terrain.GRASS or stones.has(key):
			continue
		terrain[_index(cell)] = GameEnums.Terrain.STONE
		stones[key] = ResourceNode.create_stone(cell, 100)

	_clear_starting_area(terrain, trees, stones, keep_origin, 4)
	_clear_starting_area(terrain, trees, stones, spawn_origin, 3)
	# Terrain variety: fertile meadows, rocky hills and marshes. These come last so
	# the trees and deposits for a seed stay exactly as before.
	var special := {"keep": keep_origin, "spawn": spawn_origin}
	_paint_patch(terrain, trees, stones, keep_origin + Vector2i(10, 2), 3, GameEnums.Terrain.FERTILE)
	var patch_plan: Array = [
		[GameEnums.Terrain.FERTILE, "world.fertile_patches", 8, 3, 6],
		[GameEnums.Terrain.HILLS, "world.hills_patches", 6, 3, 6],
		[GameEnums.Terrain.MARSH, "world.marsh_patches", 4, 2, 4],
	]
	for plan: Array in patch_plan:
		var patches: int = maxi(0, config.get_int(String(plan[1]), int(plan[2])))
		for _i: int in range(patches):
			var center := Vector2i(rng.randi_range(6, size.x - 7), rng.randi_range(6, size.y - 7))
			var radius: int = rng.randi_range(int(plan[3]), int(plan[4]))
			var near_start: bool = false
			for anchor: Vector2i in special.values():
				if Vector2(center).distance_to(Vector2(anchor)) < float(radius + 12):
					near_start = true
			if not near_start:
				_paint_patch(terrain, trees, stones, center, radius, int(plan[0]))
	return {"terrain": terrain, "trees": trees, "stones": stones}


## Turns plain, empty grass inside a rough circle into another ground type.
func _paint_patch(
	terrain: PackedByteArray, trees: Dictionary, stones: Dictionary, center: Vector2i, radius: int, kind: int
) -> void:
	for y: int in range(center.y - radius, center.y + radius + 1):
		for x: int in range(center.x - radius, center.x + radius + 1):
			var cell := Vector2i(x, y)
			if not _inside(cell) or Vector2(cell).distance_to(Vector2(center)) > float(radius) + 0.2:
				continue
			var key: String = _key(cell)
			if terrain[_index(cell)] == GameEnums.Terrain.GRASS and not trees.has(key) and not stones.has(key):
				terrain[_index(cell)] = kind


func _clear_starting_area(
	terrain: PackedByteArray, trees: Dictionary, stones: Dictionary, center: Vector2i, radius: int
) -> void:
	for y: int in range(center.y - radius, center.y + radius + 1):
		for x: int in range(center.x - radius, center.x + radius + 1):
			var cell := Vector2i(x, y)
			if not _inside(cell):
				continue
			terrain[_index(cell)] = GameEnums.Terrain.GRASS
			var key: String = _key(cell)
			trees.erase(key)
			stones.erase(key)


func _inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < size.x and cell.y < size.y


func _index(cell: Vector2i) -> int:
	return cell.y * size.x + cell.x


func _key(cell: Vector2i) -> String:
	return "%d,%d" % [cell.x, cell.y]
