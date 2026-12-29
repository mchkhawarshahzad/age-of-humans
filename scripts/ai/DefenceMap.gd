class_name DefenceMap
extends RefCounted
## What an attacker can learn about your settlement: how strongly each of the eight compass
## sectors around the keep is held, what is exposed to a raid, and what army you field.
## Sector 0 faces +x (east); sectors run clockwise on screen (y grows downward).

const SECTORS: int = 8
const WEIGHTS: Dictionary = {
	"tower": 4.0, "guard_post": 2.5, "platform": 1.5, "wall": 1.0, "gate": 1.5, "moat": 0.5, "barracks": 1.0,
	"archery_range": 1.0, "stable": 1.0, "armory": 0.5,
}
const ECONOMY: Array[String] = ["farm", "woodcutter", "granary", "storage", "warehouse", "mill", "bakery", "market", "quarry", "iron_mine", "gold_mine", "orchard", "pasture", "sheep_pen"]
const SOLDIER_WEIGHT: float = 2.0
const ARCHER_WEIGHT: float = 2.5

var keep: Vector2 = Vector2.ZERO
var defence: Array[float] = []
var economy: Array[float] = []
var soldiers: int = 0
var archers: int = 0
var towers: int = 0
var walls: int = 0
var workers: int = 0
var cavalry: int = 0
var siege: int = 0


static func sector_of(point: Vector2, centre: Vector2) -> int:
	var angle: float = fposmod((point - centre).angle(), TAU)
	return int(round(angle / (TAU / float(SECTORS)))) % SECTORS


static func angle_of(sector: int) -> float:
	return float(sector) * TAU / float(SECTORS)


## Reads the live game.
static func assess(military: MilitarySystem) -> DefenceMap:
	var map := DefenceMap.new()
	map.keep = military.get_keep_position()
	for index: int in range(SECTORS):
		map.defence.append(0.0)
		map.economy.append(0.0)
	for instance: BuildingInstance in military.building_manager.get_all():
		if not instance.is_complete() or instance.definition_id == "keep":
			continue
		var centre: Vector2 = military.building_centre(instance)
		var sector: int = sector_of(centre, map.keep)
		var weight: float = float(WEIGHTS.get(instance.definition_id, 0.0))
		if weight > 0.0:
			map.defence[sector] += weight
			if instance.definition_id == "tower":
				map.towers += 1
			elif instance.definition_id == "wall" or instance.definition_id == "gate":
				map.walls += 1
		elif ECONOMY.has(instance.definition_id):
			map.economy[sector] += 1.0
	for id: int in military.get_soldier_ids():
		var node: Villager = military.population_manager.get_villager_node(id)
		if node == null:
			continue
		var power: float = ARCHER_WEIGHT if military.is_archer(id) else SOLDIER_WEIGHT
		map.soldiers += 1
		if military.is_archer(id):
			map.archers += 1
		# Soldiers can move: most of their weight counts everywhere, the rest where they stand.
		for sector: int in range(SECTORS):
			map.defence[sector] += power * 0.4 / float(SECTORS)
		map.defence[sector_of(node.global_position, map.keep)] += power * 0.6
	map.cavalry = military.cavalry.size()
	map.siege = military.siege.size()
	map.workers = military.population_manager.get_population_count() - map.soldiers
	return map


## One number for "how hard is this place to take": soldiers, towers and walls.
func total() -> float:
	var sum: float = 0.0
	for value: float in defence:
		sum += value
	return sum


func weakest(count: int = 1) -> Array[int]:
	var order: Array[int] = []
	for index: int in range(SECTORS):
		order.append(index)
	order.sort_custom(func(a: int, b: int) -> bool: return defence[a] < defence[b] or (defence[a] == defence[b] and a < b))
	return order.slice(0, count)


func archer_share() -> float:
	return float(archers) / float(maxi(1, soldiers))


func fortification() -> float:
	return float(towers) * 4.0 + float(walls)


func to_dictionary() -> Dictionary:
	return {"defence": defence.duplicate(), "economy": economy.duplicate(), "soldiers": soldiers, "archers": archers, "towers": towers, "walls": walls, "cavalry": cavalry, "siege": siege}
