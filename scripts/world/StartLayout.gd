class_name StartLayout
extends RefCounted
## Where rival lords are asked to settle, and how fair each start is.
## Layouts: CORNERS (map corners, the usual), RING (lords spaced evenly on a circle round the
## player's keep, so everyone is the same distance from you) and RANDOM (seeded).

const CORNERS: int = 0
const RING: int = 1
const RANDOM: int = 2
const NAMES: Array[String] = ["corners", "ring", "random"]

const WOOD_REACH: float = 20.0
const ORE_REACH: float = 30.0
const FARM_REACH: float = 20.0


## Unsnapped target points (world units) for `lords` rivals. `keep` is the player's keep.
static func targets(bounds: Rect2, keep: Vector2, lords: int, layout: int, edge: float, seed_value: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var centre: Vector2 = bounds.position + bounds.size * 0.5
	match layout:
		RING:
			var radius: float = minf(bounds.size.x, bounds.size.y) * (0.5 - edge)
			var count: int = maxi(1, lords)
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_value * 104729 + 7
			var start: float = rng.randf() * TAU
			for k: int in range(count):
				var angle: float = start + TAU * float(k) / float(count + (1 if count == 1 else 0))
				out.append(_inside(bounds, keep + Vector2.from_angle(angle) * radius, 0.02))
		RANDOM:
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_value * 7919 + 13
			var tries: int = 0
			var gap: float = minf(bounds.size.x, bounds.size.y) * 0.3
			while out.size() < maxi(1, lords) and tries < 200:
				tries += 1
				var point := Vector2(
					bounds.position.x + bounds.size.x * rng.randf_range(edge, 1.0 - edge),
					bounds.position.y + bounds.size.y * rng.randf_range(edge, 1.0 - edge))
				var ok: bool = point.distance_to(keep) >= gap
				for taken: Vector2 in out:
					if point.distance_to(taken) < gap * 0.8:
						ok = false
				if ok:
					out.append(point)
		_:
			for fx: float in [edge, 1.0 - edge]:
				for fy: float in [edge, 1.0 - edge]:
					out.append(bounds.position + bounds.size * Vector2(fx, fy))
	return out


static func _inside(bounds: Rect2, point: Vector2, edge: float) -> Vector2:
	var low: Vector2 = bounds.position + bounds.size * edge
	var high: Vector2 = bounds.position + bounds.size * (1.0 - edge)
	return Vector2(clampf(point.x, low.x, high.x), clampf(point.y, low.y, high.y))


## How rich the ground around a cell is: trees, ore and farmland within reach. Higher is better.
static func score(size: Vector2i, terrain: PackedByteArray, trees: Dictionary, stones: Dictionary, cell: Vector2i) -> float:
	var total: float = 0.0
	for key: Variant in trees.keys():
		var tree: ResourceNode = trees[key] as ResourceNode
		if tree != null and Vector2(tree.cell - cell).length() <= WOOD_REACH:
			total += 1.0
	for key: Variant in stones.keys():
		var deposit: ResourceNode = stones[key] as ResourceNode
		if deposit != null and Vector2(deposit.cell - cell).length() <= ORE_REACH:
			total += 3.0
	var reach: int = int(FARM_REACH)
	for y: int in range(maxi(0, cell.y - reach), mini(size.y, cell.y + reach + 1)):
		for x: int in range(maxi(0, cell.x - reach), mini(size.x, cell.x + reach + 1)):
			if int(terrain[y * size.x + x]) == GameEnums.Terrain.FERTILE and Vector2(Vector2i(x, y) - cell).length() <= FARM_REACH:
				total += 0.25
	return total


## Largest difference between a start's richness and the player's, as a share of the player's.
static func worst_gap(scores: Array[float]) -> float:
	if scores.size() < 2 or scores[0] <= 0.0:
		return 0.0
	var gap: float = 0.0
	for i: int in range(1, scores.size()):
		gap = maxf(gap, absf(scores[i] - scores[0]) / scores[0])
	return gap


## Worst start's richness divided by the best (1.0 = identical, lower = lopsided).
static func balance(scores: Array[float]) -> float:
	if scores.is_empty():
		return 1.0
	var low: float = scores[0]
	var high: float = scores[0]
	for value: float in scores:
		low = minf(low, value)
		high = maxf(high, value)
	return 1.0 if high <= 0.0 else low / high
