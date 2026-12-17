class_name RivalBase
extends RefCounted
## The working economy of one rival lord, modelled on Stronghold and Age of
## Empires skirmish AIs. The lord keeps a stockpile (wood, stone, food), a
## population of peasants, and follows a build order: houses and woodcutters
## first, then farms and a quarry, then a barracks and towers. Peasants staff
## the production buildings, the barracks turns wood and food into soldiers,
## and every building is a real target on the map: burn the barracks and no
## more soldiers appear, burn the farms and the lord starves.

## Resource costs (match the player's building costs in data/buildings).
const COSTS: Dictionary = {
	"house": {"wood": 25, "stone": 5}, "woodcutter": {"wood": 20}, "farm": {"wood": 20},
	"quarry": {"wood": 20}, "barracks": {"wood": 40, "stone": 30}, "tower": {"wood": 20, "stone": 50},
}
## Days a construction crew needs.
const BUILD_DAYS: Dictionary = {"house": 2, "woodcutter": 2, "farm": 2, "quarry": 3, "barracks": 4, "tower": 4}
## Which resource a production building yields, per peasant per day.
const YIELD: Dictionary = {"woodcutter": ["wood", 4.0], "quarry": ["stone", 3.0], "farm": ["food", 4.0]}
const SLOTS_PER_BUILDING: int = 2
const SOLDIER_COST: Dictionary = {"wood": 8.0, "food": 6.0}
const PEASANT_FOOD: float = 10.0
const BASE_HOUSING: int = 4
const HOUSING_PER_HOUSE: int = 4
const MAX_STRUCTURES: int = 30
const MAX_HOUSES: int = 10

var military_system: MilitarySystem = null
## Supplied by the session: Callable(world_position: Vector2) -> bool, true when a building fits there.
var site_check: Callable = Callable()
var stock: Dictionary = {"wood": 60.0, "stone": 20.0, "food": 40.0}
var workers: int = 4
## Each: {"id": enemy id, "type": String, "x": float, "y": float, "left": int, "total": int}
var structures: Array[Dictionary] = []
var trained_total: int = 0
var built_total: int = 0
var _training_progress: float = 0.0
var _failed_sites: int = 0


func reset() -> void:
	stock = {"wood": 60.0, "stone": 20.0, "food": 40.0}
	workers = 4
	structures.clear()
	trained_total = 0
	built_total = 0
	_training_progress = 0.0
	_failed_sites = 0


# --- Queries ---------------------------------------------------------------


## Buildings of a type; unfinished ones only count when include_building is true.
func count_of(type: String, include_building: bool = false) -> int:
	var total: int = 0
	for entry: Dictionary in structures:
		if String(entry["type"]) == type and (include_building or int(entry["left"]) <= 0):
			total += 1
	return total


func housing() -> int:
	return BASE_HOUSING + HOUSING_PER_HOUSE * count_of("house")


func can_afford(type: String) -> bool:
	var costs: Dictionary = COSTS[type]
	for resource: Variant in costs.keys():
		if float(stock.get(String(resource), 0.0)) < float(costs[resource]):
			return false
	return true


## Peasants working each resource: filled building by building, wood first.
func staffing() -> Dictionary:
	var free: int = workers
	var result: Dictionary = {"wood": 0, "stone": 0, "food": 0}
	for type: String in ["woodcutter", "farm", "quarry"]:
		var resource: String = String((YIELD[type] as Array)[0])
		var seats: int = count_of(type) * SLOTS_PER_BUILDING
		var take: int = mini(free, seats)
		result[resource] = take
		free -= take
	# Idle peasants forage wood by the fort.
	result["wood"] = int(result["wood"]) + free
	return result


func daily_income() -> Dictionary:
	var staff: Dictionary = staffing()
	var income: Dictionary = {"wood": 0.0, "stone": 0.0, "food": 0.0}
	for type: String in YIELD.keys():
		var pair: Array = YIELD[type]
		var resource: String = String(pair[0])
		var rate: float = float(pair[1])
		income[resource] = float(staff[resource]) * rate
	# Foragers yield less than real woodcutters.
	var idle: int = maxi(0, workers - count_of("woodcutter") * SLOTS_PER_BUILDING - count_of("farm") * SLOTS_PER_BUILDING - count_of("quarry") * SLOTS_PER_BUILDING)
	income["wood"] = float(income["wood"]) - float(idle) * 2.5
	return income


## The next building the lord wants, following the build order. "" when none.
## `towers` and `barracks` are personality caps.
func next_build(day: int, towers: int, barracks: int) -> String:
	if structures.size() >= MAX_STRUCTURES:
		return ""
	var houses: int = count_of("house", true)
	var capacity: int = BASE_HOUSING + HOUSING_PER_HOUSE * houses
	if workers + 2 >= capacity and houses < MAX_HOUSES:
		return "house"
	# Keep food ahead of the mouths (peasants eat half a ration, soldiers are paid in food).
	var food_wanted: float = float(workers) * 0.5 + 4.0 + 6.0 * float(count_of("barracks", true))
	if count_of("farm", true) >= 1 and count_of("farm", true) < 10 and float(daily_income()["food"]) < food_wanted:
		return "farm"
	var order: Array = [
		["woodcutter", 1], ["farm", 1], ["quarry", 1], ["woodcutter", 2],
		["barracks", 1], ["farm", 2], ["tower", 1], ["quarry", 2], ["woodcutter", 3], ["farm", 3],
	]
	for step: Array in order:
		var type: String = String(step[0])
		if count_of(type, true) < int(step[1]):
			return type
	if count_of("barracks", true) < barracks and day >= 12:
		return "barracks"
	if count_of("tower", true) < towers:
		return "tower"
	if count_of("woodcutter", true) < 4:
		return "woodcutter"
	return ""


# --- Daily simulation ------------------------------------------------------


## One day passes. `profile_towers` / `profile_barracks` are personality caps,
## `rate` the training rate multiplier from the difficulty. Returns soldiers trained.
func on_day(day: int, anchor: Vector2, lord_index: int, profile_towers: int, profile_barracks: int, rate: float) -> int:
	_prune()
	_progress_construction()
	var income: Dictionary = daily_income()
	for resource: Variant in income.keys():
		stock[resource] = float(stock[resource]) + float(income[resource])
	# Everyone eats half a ration a day; hunger stops growth, not the lord.
	var mouths: float = float(workers) * 0.5
	stock["food"] = maxf(0.0, float(stock["food"]) - mouths)
	_grow_population()
	_start_construction(day, anchor, lord_index, profile_towers, profile_barracks)
	return _train_soldiers(rate)


func _grow_population() -> void:
	if workers < housing() and float(stock["food"]) >= PEASANT_FOOD * 1.5:
		stock["food"] = float(stock["food"]) - PEASANT_FOOD
		workers += 1


func _train_soldiers(rate: float) -> int:
	var barracks: int = count_of("barracks")
	if barracks <= 0:
		return 0
	_training_progress += float(barracks) * rate
	var trained: int = 0
	while _training_progress >= 1.0:
		var affordable: bool = true
		for resource: Variant in SOLDIER_COST.keys():
			if float(stock[String(resource)]) < float(SOLDIER_COST[resource]):
				affordable = false
		if not affordable:
			_training_progress = minf(_training_progress, 1.0)
			break
		for resource: Variant in SOLDIER_COST.keys():
			stock[String(resource)] = float(stock[String(resource)]) - float(SOLDIER_COST[resource])
		_training_progress -= 1.0
		trained += 1
	trained_total += trained
	return trained


func _start_construction(day: int, anchor: Vector2, lord_index: int, profile_towers: int, profile_barracks: int) -> void:
	# One crew per six peasants (at least one) can build at a time.
	var crews: int = 1 + workers / 6
	var busy: int = 0
	for entry: Dictionary in structures:
		if int(entry["left"]) > 0:
			busy += 1
	if busy >= crews:
		return
	var type: String = next_build(day, profile_towers, profile_barracks)
	if type.is_empty() or not can_afford(type):
		return
	var spot: Vector2 = pick_site(type, anchor, lord_index)
	if not is_finite(spot.x):
		return
	var id: int = military_system.spawn_structure(type, spot)
	if id < 0:
		return
	var costs: Dictionary = COSTS[type]
	for resource: Variant in costs.keys():
		stock[String(resource)] = float(stock[String(resource)]) - float(costs[resource])
	var total: int = int(BUILD_DAYS[type])
	structures.append({"id": id, "type": type, "x": spot.x, "y": spot.y, "left": total, "total": total})
	built_total += 1
	var raider: Raider = military_system.get_enemy(id)
	if raider != null:
		raider.build_progress = 0.0
		raider.health = raider.max_health * 0.1
		raider.queue_redraw()


func _progress_construction() -> void:
	for entry: Dictionary in structures:
		if int(entry["left"]) <= 0:
			continue
		entry["left"] = int(entry["left"]) - 1
		var raider: Raider = military_system.get_enemy(int(entry["id"]))
		if raider == null:
			continue
		var done: float = 1.0 - float(entry["left"]) / float(maxi(1, int(entry["total"])))
		raider.build_progress = done
		# Construction restores health in proportion, never past the maximum.
		raider.health = minf(raider.max_health, raider.health + raider.max_health * 0.9 / float(maxi(1, int(entry["total"]))))
		raider.queue_redraw()


## Drops entries whose building was destroyed.
func _prune() -> void:
	var kept: Array[Dictionary] = []
	for entry: Dictionary in structures:
		if military_system.enemies.has(int(entry["id"])):
			kept.append(entry)
	structures = kept


## Called when an enemy dies; returns the structure type it was, or "".
func lose(enemy_id: int) -> String:
	for i: int in range(structures.size()):
		if int(structures[i]["id"]) == enemy_id:
			var type: String = String(structures[i]["type"])
			structures.remove_at(i)
			return type
	return ""


func has_structure(enemy_id: int) -> bool:
	for entry: Dictionary in structures:
		if int(entry["id"]) == enemy_id:
			return true
	return false


## Removes every building (the lord's stronghold fell).
func dismantle() -> void:
	for entry: Dictionary in structures:
		military_system.discard_enemy(int(entry["id"]))
	structures.clear()


# --- Placement -------------------------------------------------------------


## Spiral of sites around the fort; towers go on the outer ring.
func pick_site(type: String, anchor: Vector2, lord_index: int) -> Vector2:
	var size: float = float(Raider.STRUCTURE_SIZE.get(type, 56.0))
	var base_index: int = structures.size() + _failed_sites
	for attempt: int in range(60):
		var k: int = base_index + attempt
		var angle: float = float(k) * 2.399963 + float(lord_index) * 1.3
		var radius: float = 140.0 + 48.0 * sqrt(float(k))
		if type == "tower":
			radius = 260.0 + float(attempt % 3) * 40.0
		var spot: Vector2 = anchor + Vector2.from_angle(angle) * minf(radius, 520.0)
		if _site_free(spot, size, anchor):
			return spot
	_failed_sites += 6
	return Vector2(INF, INF)


func _site_free(spot: Vector2, size: float, anchor: Vector2) -> bool:
	if spot.distance_to(anchor) < 120.0:
		return false
	for entry: Dictionary in structures:
		var other: float = float(Raider.STRUCTURE_SIZE.get(String(entry["type"]), 56.0))
		if spot.distance_to(Vector2(float(entry["x"]), float(entry["y"]))) < (size + other) * 0.5 + 24.0:
			return false
	if site_check.is_valid():
		for corner: Vector2 in [Vector2.ZERO, Vector2(size, 0.0) * 0.5, Vector2(-size, 0.0) * 0.5, Vector2(0.0, size) * 0.5, Vector2(0.0, -size) * 0.5]:
			if not bool(site_check.call(spot + corner)):
				return false
	return true


# --- Persistence -----------------------------------------------------------


func serialize() -> Dictionary:
	var list: Array = []
	for entry: Dictionary in structures:
		list.append(entry.duplicate())
	return {
		"wood": float(stock["wood"]), "stone": float(stock["stone"]), "food": float(stock["food"]),
		"workers": workers, "structures": list, "trained": trained_total, "built": built_total,
		"progress": _training_progress,
	}


func restore(state: Dictionary) -> void:
	reset()
	for resource: String in ["wood", "stone", "food"]:
		stock[resource] = maxf(0.0, float(state.get(resource, stock[resource])))
	workers = clampi(int(state.get("workers", 4)), 1, 200)
	trained_total = int(state.get("trained", 0))
	built_total = int(state.get("built", 0))
	_training_progress = float(state.get("progress", 0.0))
	var list: Variant = state.get("structures", [])
	if typeof(list) != TYPE_ARRAY:
		return
	for value: Variant in list:
		if typeof(value) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = value
		var type: String = String(entry.get("type", ""))
		if not COSTS.has(type):
			continue
		structures.append({
			"id": int(entry.get("id", -1)), "type": type, "x": float(entry.get("x", 0.0)), "y": float(entry.get("y", 0.0)),
			"left": int(entry.get("left", 0)), "total": maxi(1, int(entry.get("total", 1))),
		})


## After the military system restored its enemies: re-apply build progress.
func refresh_nodes() -> void:
	_prune()
	for entry: Dictionary in structures:
		var raider: Raider = military_system.get_enemy(int(entry["id"]))
		if raider != null and int(entry["left"]) > 0:
			raider.build_progress = 1.0 - float(entry["left"]) / float(maxi(1, int(entry["total"])))
			raider.queue_redraw()


## One-line summary for the status panel.
func summary() -> String:
	return "%d peasants, wood %d, stone %d, food %d; %d buildings (%d barracks, %d towers)" % [
		workers, int(stock["wood"]), int(stock["stone"]), int(stock["food"]),
		structures.size(), count_of("barracks"), count_of("tower"),
	]
