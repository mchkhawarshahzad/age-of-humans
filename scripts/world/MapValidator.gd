class_name MapValidator
extends RefCounted
## Checks a freshly generated map before the match starts: the keep must stand on a big enough
## landmass with timber, ore, farmland and open building ground within reach. A map that fails is
## regenerated from a derived seed (see WorldManager), so no one starts on an unusable map.

const MIN_LAND: int = 1500
const MIN_TREES: int = 25
const MIN_BUILDABLE: int = 250
const MIN_FARMLAND: int = 12
const TREE_REACH: float = 34.0
const ORE_REACH: float = 58.0
const BUILD_REACH: float = 20.0
const FARM_REACH: float = 34.0


## Returns {"ok": bool, "problems": Array[String], "land": int}.
static func check(size: Vector2i, terrain: PackedByteArray, trees: Dictionary, stones: Dictionary, keep: Vector2i) -> Dictionary:
	var problems: Array[String] = []
	var reach := PackedByteArray()
	reach.resize(size.x * size.y)
	var queue: Array[Vector2i] = []
	if keep.x >= 0 and keep.y >= 0 and keep.x < size.x and keep.y < size.y:
		queue.append(keep)
		reach[keep.y * size.x + keep.x] = 1
	var head: int = 0
	var buildable: int = 0
	var farmland: int = 0
	while head < queue.size():
		var cell: Vector2i = queue[head]
		head += 1
		var value: int = int(terrain[cell.y * size.x + cell.x])
		var away: float = Vector2(cell - keep).length()
		if away <= BUILD_REACH and (value == GameEnums.Terrain.GRASS or value == GameEnums.Terrain.FERTILE):
			buildable += 1
		if away <= FARM_REACH and value == GameEnums.Terrain.FERTILE:
			farmland += 1
		for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var next: Vector2i = cell + step
			if next.x < 0 or next.y < 0 or next.x >= size.x or next.y >= size.y:
				continue
			if reach[next.y * size.x + next.x] == 1:
				continue
			var kind: int = int(terrain[next.y * size.x + next.x])
			# Trees and ore are reached from the ground beside them, so they count as open here.
			if kind == GameEnums.Terrain.WATER or kind == GameEnums.Terrain.MOUNTAIN:
				continue
			reach[next.y * size.x + next.x] = 1
			if kind != GameEnums.Terrain.STONE:
				queue.append(next)
	var land: int = queue.size()
	if land < MIN_LAND:
		problems.append("the keep's landmass is only %d cells" % land)
	var wood: int = 0
	for key: Variant in trees.keys():
		var tree: ResourceNode = trees[key] as ResourceNode
		if tree != null and _reached(reach, size, tree.cell) and Vector2(tree.cell - keep).length() <= TREE_REACH:
			wood += 1
	if wood < MIN_TREES:
		problems.append("only %d reachable trees near the keep" % wood)
	var ores: Dictionary = {}
	for key: Variant in stones.keys():
		var deposit: ResourceNode = stones[key] as ResourceNode
		if deposit != null and _reached(reach, size, deposit.cell) and Vector2(deposit.cell - keep).length() <= ORE_REACH:
			ores[deposit.resource_id] = int(ores.get(deposit.resource_id, 0)) + 1
	for ore: String in ["stone", "iron"]:
		if int(ores.get(ore, 0)) < 1:
			problems.append("no reachable %s" % ore)
	if buildable < MIN_BUILDABLE:
		problems.append("only %d open building cells near the keep" % buildable)
	if farmland < MIN_FARMLAND:
		problems.append("only %d farmland cells near the keep" % farmland)
	return {"ok": problems.is_empty(), "problems": problems, "land": land}


## Which cells can be walked to from `start` over open ground (water and mountains block; trees and
## ore count as open, they are reached from beside). 1 = reachable.
static func land_reach(size: Vector2i, terrain: PackedByteArray, start: Vector2i) -> PackedByteArray:
	var reach := PackedByteArray()
	reach.resize(size.x * size.y)
	if start.x < 0 or start.y < 0 or start.x >= size.x or start.y >= size.y:
		return reach
	var queue: Array[Vector2i] = [start]
	reach[start.y * size.x + start.x] = 1
	var head: int = 0
	while head < queue.size():
		var cell: Vector2i = queue[head]
		head += 1
		for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var next: Vector2i = cell + step
			if next.x < 0 or next.y < 0 or next.x >= size.x or next.y >= size.y or reach[next.y * size.x + next.x] == 1:
				continue
			var kind: int = int(terrain[next.y * size.x + next.x])
			if kind == GameEnums.Terrain.WATER or kind == GameEnums.Terrain.MOUNTAIN or kind == GameEnums.Terrain.STONE:
				continue
			reach[next.y * size.x + next.x] = 1
			queue.append(next)
	return reach


## A cell is reached when it, or a neighbour, was walked to (ore and trees sit beside open ground).
static func _reached(reach: PackedByteArray, size: Vector2i, cell: Vector2i) -> bool:
	for step: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var next: Vector2i = cell + step
		if next.x >= 0 and next.y >= 0 and next.x < size.x and next.y < size.y and reach[next.y * size.x + next.x] == 1:
			return true
	return false
