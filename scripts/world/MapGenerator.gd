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
		stones[key] = ResourceNode.create_stone(cell, 300)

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
	# Rivers and mountain ranges come last, from their own random stream, so the
	# forests and deposits for a seed stay as they were.
	var geo := RandomNumberGenerator.new()
	geo.seed = seed_value ^ 0x5EED5
	var anchors: Array[Vector2i] = [keep_origin, spawn_origin]
	var sea: String = String(config.get_value("world.sea", ""))
	if not sea.is_empty():
		_apply_sea(terrain, trees, stones, seed_value, sea, clampf(config.get_float("world.sea_level", 0.3), 0.0, 0.6), keep_origin)
	_river_laterals.clear()
	_river_axis = -1
	for _r: int in range(maxi(0, config.get_int("world.rivers", 1))):
		_carve_river(terrain, trees, stones, geo, anchors)
	var island_budget: int = maxi(0, config.get_int("world.islands", 2))
	for _l: int in range(maxi(0, config.get_int("world.lakes", 3))):
		var with_island: bool = island_budget > 0
		if _carve_lake(terrain, trees, stones, geo, anchors, with_island):
			if with_island:
				island_budget -= 1
	for _m: int in range(maxi(0, config.get_int("world.mountain_ranges", 3))):
		_raise_mountains(terrain, trees, stones, geo, anchors)
	var wall: String = String(config.get_value("world.mountain_wall", ""))
	if not wall.is_empty():
		_raise_wall(terrain, trees, stones, geo, wall, keep_origin)
	_place_deposit_clusters(terrain, trees, stones, seed_value, keep_origin)
	return {"terrain": terrain, "trees": trees, "stones": stones}


## Carves an ocean: islands, an archipelago, one continent or a coast. The ground around the keep is
## always land, and the sea is pulled back until the keep's landmass is big enough to live on.
func _apply_sea(
	terrain: PackedByteArray, trees: Dictionary, stones: Dictionary, seed_value: int,
	shape: String, level: float, keep_origin: Vector2i
) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value ^ 0x5EA
	var frequency: float = 0.1 if shape == "archipelago" else 0.055
	var offset := Vector2(rng.randf_range(0.0, 500.0), rng.randf_range(0.0, 500.0))
	var coast_dir := Vector2.from_angle(rng.randf() * TAU)
	var land := PackedFloat32Array()
	land.resize(size.x * size.y)
	for y: int in range(size.y):
		for x: int in range(size.x):
			var p := Vector2(x, y)
			var value: float = BiomeMap._noise(p.x * frequency + offset.x, p.y * frequency + offset.y, seed_value ^ 0x51) * 0.65 \
				+ BiomeMap._noise(p.x * frequency * 2.3 + offset.y, p.y * frequency * 2.3 + offset.x, seed_value ^ 0x52) * 0.35
			var centre_distance: float = (p - Vector2(size) * 0.5).length() / (float(size.x) * 0.5)
			match shape:
				"continental":
					value = value * 0.55 + (1.0 - clampf(centre_distance * 1.15, 0.0, 1.0)) * 0.75
				"coast":
					var across: float = (p - Vector2(size) * 0.5).dot(coast_dir) / (float(size.x) * 0.5)
					value = value * 0.55 + (0.5 - across) * 0.75
			var keep_distance: float = p.distance_to(Vector2(keep_origin))
			value += clampf((26.0 - keep_distance) / 10.0, 0.0, 1.0) * 2.0
			land[y * size.x + x] = value
	var threshold: float = 0.35 + level * 0.5
	var minimum_land: int = int(float(size.x * size.y) * 0.16)
	for _pass: int in range(14):
		var reached: int = _land_reach(land, threshold, keep_origin)
		if reached >= minimum_land:
			break
		threshold -= 0.03
	for y: int in range(size.y):
		for x: int in range(size.x):
			if land[y * size.x + x] < threshold:
				_set_cell(terrain, trees, stones, Vector2i(x, y), GameEnums.Terrain.WATER)


## Mountain walls with gaps: "ring" closes a valley round the keep, "pass" draws two cross-map walls
## either side of it. Each wall has a few gaps (the passes) so the land is never cut in two.
func _raise_wall(
	terrain: PackedByteArray, trees: Dictionary, stones: Dictionary,
	geo: RandomNumberGenerator, shape: String, keep_origin: Vector2i
) -> void:
	var gap_angles: Array[float] = [geo.randf() * TAU]
	gap_angles.append(gap_angles[0] + PI * geo.randf_range(0.75, 1.25))
	if shape == "ring":
		gap_angles.append(gap_angles[0] + PI * geo.randf_range(0.3, 0.6))
	var phase: float = geo.randf() * TAU
	var vertical: bool = geo.randf() < 0.5
	# Passes: `world.pass_count` gaps per wall, `world.pass_width` cells either side of each centre.
	var pass_count: int = maxi(1, config.get_int("world.pass_count", 1))
	var pass_half: float = config.get_float("world.pass_width", 5.0)
	var gap_centres: Array = []
	for _side: int in range(2):
		var centres: Array[float] = []
		var base: float = geo.randf()
		for k: int in range(pass_count):
			centres.append(fposmod(base + float(k) / float(pass_count) + geo.randf_range(-0.06, 0.06), 1.0) * float(size.y - 24) + 12.0)
		gap_centres.append(centres)
	for y: int in range(size.y):
		for x: int in range(size.x):
			var cell := Vector2i(x, y)
			var offset: Vector2 = Vector2(cell - keep_origin)
			var on_wall: bool = false
			var in_gap: bool = false
			if shape == "ring":
				var radius: float = 36.0 + 2.5 * sin(offset.angle() * 3.0 + phase)
				on_wall = absf(offset.length() - radius) <= 2.2
				for angle: float in gap_angles:
					if absf(angle_difference(offset.angle(), angle)) * radius < 4.5:
						in_gap = true
			else:
				var along: float = float(y) if vertical else float(x)
				var across: float = float(x - keep_origin.x) if vertical else float(y - keep_origin.y)
				var bend: float = 2.0 * sin(along * 0.12 + phase)
				for side: float in [-1.0, 1.0]:
					if absf(across - side * 30.0 - bend) <= 2.2:
						on_wall = true
						for gap_centre: float in (gap_centres[0] if side < 0.0 else gap_centres[1]) as Array:
							if absf(along - gap_centre) < pass_half:
								in_gap = true
			if on_wall and not in_gap:
				_set_cell(terrain, trees, stones, cell, GameEnums.Terrain.MOUNTAIN)


## Cells of land (value at or over the threshold) joined to the keep.
func _land_reach(land: PackedFloat32Array, threshold: float, start: Vector2i) -> int:
	var seen := PackedByteArray()
	seen.resize(size.x * size.y)
	var queue: Array[Vector2i] = [start]
	seen[_index(start)] = 1
	var count: int = 0
	var head: int = 0
	while head < queue.size():
		var cell: Vector2i = queue[head]
		head += 1
		count += 1
		for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var next: Vector2i = cell + step
			if _inside(next) and seen[_index(next)] == 0 and land[_index(next)] >= threshold:
				seen[_index(next)] = 1
				queue.append(next)
	return count


## Outcrops of stone, iron ore and gold, each a small cluster of deposits.
## Mines may only be built beside the matching kind. Own random stream, so the
## rest of the map for a seed is unchanged.
func _place_deposit_clusters(
	terrain: PackedByteArray, trees: Dictionary, stones: Dictionary, seed_value: int, keep_origin: Vector2i
) -> void:
	var ore := RandomNumberGenerator.new()
	ore.seed = seed_value ^ 0x0BE5
	var plan: Array = [
		["stone", config.get_int("world.stone_clusters", 7), 300, 10, 36],
		["iron", config.get_int("world.iron_clusters", 3), 300, 14, 46],
		["gold", config.get_int("world.gold_clusters", 2), 300, 16, 56],
	]
	for entry: Array in plan:
		var placed_clusters: int = 0
		var attempts: int = 0
		while placed_clusters < int(entry[1]) and attempts < 400:
			attempts += 1
			var centre := Vector2i(ore.randi_range(6, size.x - 7), ore.randi_range(6, size.y - 7))
			var away: float = Vector2(centre - keep_origin).length()
			# The first outcrop of each kind lies within an early expedition's reach.
			var far_limit: float = minf(float(entry[4]), 26.0) if placed_clusters == 0 else float(entry[4])
			if away < float(entry[3]) or away > far_limit:
				continue
			var nodes: int = 0
			var wanted: int = ore.randi_range(4, 7)
			for _n: int in range(wanted * 4):
				var cell: Vector2i = centre + Vector2i(ore.randi_range(-2, 2), ore.randi_range(-2, 2))
				if not _inside(cell) or terrain[_index(cell)] != GameEnums.Terrain.GRASS:
					continue
				var key: String = _key(cell)
				if stones.has(key):
					continue
				trees.erase(key)
				terrain[_index(cell)] = GameEnums.Terrain.STONE
				stones[key] = ResourceNode.create_deposit(cell, String(entry[0]), int(entry[2]))
				nodes += 1
				if nodes >= wanted:
					break
			if nodes >= 3:
				placed_clusters += 1
				# Open ground around the outcrop so the formation reads clearly.
				for oy: int in range(-4, 5):
					for ox: int in range(-4, 5):
						var around: Vector2i = centre + Vector2i(ox, oy)
						if _inside(around) and not stones.has(_key(around)) and trees.has(_key(around)) and Vector2(ox, oy).length() <= 3.6:
							trees.erase(_key(around))
							if terrain[_index(around)] == GameEnums.Terrain.FOREST:
								terrain[_index(around)] = GameEnums.Terrain.GRASS


## Rivers already carved: with `world.river_spacing` set they run parallel, that many cells apart.
var _river_laterals: Array[float] = []
var _river_axis: int = -1


## A winding river from one map edge to the opposite one. Short fords stay
## walkable so the land is never cut in two.
func _carve_river(
	terrain: PackedByteArray, trees: Dictionary, stones: Dictionary,
	geo: RandomNumberGenerator, anchors: Array[Vector2i]
) -> void:
	for _attempt: int in range(24):
		var vertical: bool = geo.randf() < 0.5
		var spacing: float = config.get_float("world.river_spacing", 0.0)
		if spacing > 0.0 and _river_axis >= 0:
			vertical = _river_axis == 1
		var length: int = size.y if vertical else size.x
		var span: int = size.x if vertical else size.y
		var lateral: float = geo.randf_range(14.0, float(span) - 14.0)
		if spacing > 0.0:
			var spread: bool = true
			for taken: float in _river_laterals:
				if absf(taken - lateral) < spacing:
					spread = false
			if not spread:
				continue
		var amplitude: float = geo.randf_range(5.0, 11.0)
		var frequency: float = geo.randf_range(0.04, 0.085)
		var phase: float = geo.randf() * TAU
		var path: Array[Vector2i] = []
		var clear: bool = true
		for step: int in range(length):
			var offset: float = lateral + amplitude * sin(float(step) * frequency + phase) + 3.0 * sin(float(step) * frequency * 2.7 + phase * 1.7)
			var cell: Vector2i = Vector2i(int(round(offset)), step) if vertical else Vector2i(step, int(round(offset)))
			path.append(cell)
			for anchor: Vector2i in anchors:
				if Vector2(cell).distance_to(Vector2(anchor)) < 17.0:
					clear = false
		if not clear:
			continue
		var ford_period: int = maxi(8, config.get_int("world.ford_period", 38))
		var ford_width: int = maxi(1, config.get_int("world.ford_width", 4))
		var ford_offset: int = geo.randi_range(0, ford_period - 8)
		for step: int in range(path.size()):
			if (step + ford_offset) % ford_period < ford_width:
				continue
			var width: int = 2 + int(step / 9) % 2
			for w: int in range(-width / 2, width / 2 + 1):
				var cell: Vector2i = path[step] + (Vector2i(w, 0) if vertical else Vector2i(0, w))
				_set_cell(terrain, trees, stones, cell, GameEnums.Terrain.WATER)
		_river_laterals.append(lateral)
		_river_axis = 1 if vertical else 0
		return


## An irregular lake, optionally with a wooded island in the middle. Returns
## false when no spot clear of the start area was found.
func _carve_lake(
	terrain: PackedByteArray, trees: Dictionary, stones: Dictionary,
	geo: RandomNumberGenerator, anchors: Array[Vector2i], with_island: bool
) -> bool:
	for _attempt: int in range(30):
		var radius: float = geo.randf_range(8.0, 12.0) if with_island else geo.randf_range(4.5, 8.0)
		var centre := Vector2(
			geo.randf_range(radius + 6.0, float(size.x) - radius - 6.0),
			geo.randf_range(radius + 6.0, float(size.y) - radius - 6.0)
		)
		var clear: bool = true
		for anchor: Vector2i in anchors:
			if centre.distance_to(Vector2(anchor)) < radius + 20.0:
				clear = false
		if not clear:
			continue
		var phase: float = geo.randf() * TAU
		var reach: int = int(radius * 1.5) + 2
		for y: int in range(int(centre.y) - reach, int(centre.y) + reach + 1):
			for x: int in range(int(centre.x) - reach, int(centre.x) + reach + 1):
				var cell := Vector2i(x, y)
				if not _inside(cell):
					continue
				var offset: Vector2 = Vector2(cell) - centre
				var angle: float = offset.angle()
				var edge: float = radius * (1.0 + 0.22 * sin(angle * 3.0 + phase) + 0.12 * sin(angle * 5.0 + phase * 2.3))
				if offset.length() <= edge:
					_set_cell(terrain, trees, stones, cell, GameEnums.Terrain.WATER)
		if with_island:
			var island_radius: float = radius * 0.34
			for y: int in range(int(centre.y) - int(island_radius) - 2, int(centre.y) + int(island_radius) + 3):
				for x: int in range(int(centre.x) - int(island_radius) - 2, int(centre.x) + int(island_radius) + 3):
					var cell := Vector2i(x, y)
					if not _inside(cell):
						continue
					var d: float = Vector2(cell).distance_to(centre + Vector2(1.0, -1.0))
					var wobble: float = island_radius * (1.0 + 0.2 * sin(Vector2(cell - Vector2i(centre)).angle() * 4.0 + phase))
					if d <= wobble:
						_set_cell(terrain, trees, stones, cell, GameEnums.Terrain.GRASS)
						if d < wobble * 0.7 and geo.randf() < 0.35:
							terrain[_index(cell)] = GameEnums.Terrain.FOREST
							trees[_key(cell)] = ResourceNode.create_tree(cell, maxi(1, config.get_int("world.tree_wood", 30)))
		return true
	return false


## A mountain range: a ridge of impassable peaks with rocky foothills around it.
func _raise_mountains(
	terrain: PackedByteArray, trees: Dictionary, stones: Dictionary,
	geo: RandomNumberGenerator, anchors: Array[Vector2i]
) -> void:
	for _attempt: int in range(24):
		var start := Vector2(geo.randf_range(10.0, float(size.x) - 10.0), geo.randf_range(10.0, float(size.y) - 10.0))
		var heading: float = geo.randf() * TAU
		var points: Array[Vector2] = []
		var position: Vector2 = start
		var clear: bool = true
		for _i: int in range(geo.randi_range(14, 26)):
			points.append(position)
			heading += geo.randf_range(-0.35, 0.35)
			position += Vector2.from_angle(heading) * 1.8
			position = Vector2(clampf(position.x, 4.0, float(size.x) - 5.0), clampf(position.y, 4.0, float(size.y) - 5.0))
		for point: Vector2 in points:
			for anchor: Vector2i in anchors:
				if point.distance_to(Vector2(anchor)) < 24.0:
					clear = false
		if not clear:
			continue
		for point: Vector2 in points:
			var radius: float = geo.randf_range(1.6, 3.0)
			var reach: int = int(radius) + 3
			for y: int in range(int(point.y) - reach, int(point.y) + reach + 1):
				for x: int in range(int(point.x) - reach, int(point.x) + reach + 1):
					var cell := Vector2i(x, y)
					if not _inside(cell):
						continue
					var distance: float = Vector2(cell).distance_to(point)
					var current: int = terrain[_index(cell)]
					if current == GameEnums.Terrain.WATER:
						continue
					if distance <= radius:
						_set_cell(terrain, trees, stones, cell, GameEnums.Terrain.MOUNTAIN)
					elif distance <= radius + 2.0 and current == GameEnums.Terrain.GRASS:
						terrain[_index(cell)] = GameEnums.Terrain.HILLS
		return


func _set_cell(
	terrain: PackedByteArray, trees: Dictionary, stones: Dictionary, cell: Vector2i, kind: int
) -> void:
	if not _inside(cell):
		return
	terrain[_index(cell)] = kind
	var key: String = _key(cell)
	trees.erase(key)
	stones.erase(key)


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
