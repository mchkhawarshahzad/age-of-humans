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
	"quarry": {"wood": 20}, "well": {"wood": 10, "stone": 20}, "barracks": {"wood": 40, "stone": 30}, "tower": {"wood": 20, "stone": 50}, "siege": {"wood": 60, "stone": 25},
}
## Days a construction crew needs.
const BUILD_DAYS: Dictionary = {"house": 2, "woodcutter": 2, "farm": 2, "quarry": 3, "well": 2, "barracks": 4, "tower": 4, "siege": 5}
## Which resource a production building yields, per peasant per day.
const YIELD: Dictionary = {"woodcutter": ["wood", 4.0], "quarry": ["stone", 3.0], "farm": ["food", 4.0]}
const SLOTS_PER_BUILDING: int = 2
## Same rules as the player: a soldier is a villager trained at a barracks for 10 wood in
## 10 seconds (a barracks holds 5); a villager costs 50 food and 8 seconds at the keep;
## the keep houses 2 and a house 4.
const SOLDIER_COST: Dictionary = {"wood": 10.0}
const SOLDIER_SECONDS: float = 10.0
const VILLAGER_SECONDS: float = 8.0
const SECONDS_PER_DAY: float = 8.0
const SOLDIERS_PER_BARRACKS: int = 5
## The lord never drafts the last of its workers, nor trains soldiers while food is short.
const MIN_WORKERS: int = 5
## A scout is a villager too; the lord keeps at least this many at home.
const MIN_SCOUT_WORKERS: int = 3
const DRAFT_FOOD_RESERVE: float = 20.0
const PEASANT_FOOD: float = 50.0
const BASE_HOUSING: int = 2
const HOUSING_PER_HOUSE: int = 4
const MAX_STRUCTURES: int = 32
## Each expansion of the settlement lifts the caps below.
const MAX_EXPANSIONS: int = 3
const EXPAND_STRUCTURES: int = 8
const EXPAND_HOUSES: int = 4
const EXPAND_COST: Dictionary = {"wood": 100.0, "stone": 40.0}
## Seconds of one builder's work that finish one construction step.
const BUILD_STEP_SECONDS: float = 8.0
## Days a site may sit without builders before it advances on its own.
const UNATTENDED_DAYS: int = 2
const BUILDERS_PER_SITE: int = 2
## Palisade: a square ring this many cells from the fortress, with one gate
## on the side facing the player's keep and a tower in every corner.
const WALL_HALF: int = 10
## Buildings that spill out beyond the palisade, and how far (square distance from the keep).
const OUTLYING: Array[String] = ["farm", "woodcutter"]
## A rival with a well waters its fields: farms yield this much more.
const WELL_FARM_BONUS: float = 0.2
const OUTSIDE_NEAR: float = 380.0
const OUTSIDE_FAR: float = 560.0
const WALL_COSTS: Dictionary = {"wall": {"wood": 5, "stone": 2}, "gate": {"wood": 40, "stone": 12}}
const WALL_BUILD_DAYS: Dictionary = {"wall": 1, "gate": 2}
## Buildings stay inside the wall.
const INNER_RADIUS: float = 250.0
const MAX_HOUSES: int = 10
## Siege workshop: one weapon every few days, rams first, catapults after.
const SIEGE_DAYS_PER_WEAPON: float = 7.0
const SIEGE_COSTS: Dictionary = {"ram": {"wood": 40.0, "stone": 5.0}, "catapult": {"wood": 50.0, "stone": 25.0}}
const SIEGE_STOCK_MAX: int = 4
## First day a lord starts a siege workshop.
const SIEGE_FROM_DAY: int = 22
## Garrison: defenders guard the gate, archers stand on towers and walls.
const ARCHER_COST: Dictionary = {"wood": 8.0, "food": 4.0}
const DEFENDER_COST: Dictionary = {"wood": 8.0, "food": 6.0, "stone": 2.0}
## Defence tactics: how near your soldiers must come to count as a threat,
## how long a sally lasts, and the pause before the next one (seconds).
const THREAT_RADIUS: float = 480.0
const SALLY_SECONDS: float = 40.0
const SALLY_COOLDOWN: float = 75.0
const MAX_SALLY_EXTRAS: int = 6
const MAX_ARCHERS: int = 14
const MAX_DEFENDERS: int = 8

## Emitted when the defenders sally out of the gate.
signal sally_started
signal expanded(level: int)

var military_system: MilitarySystem = null
## Supplied by the session: Callable(world_position: Vector2) -> bool, true when a building fits there.
var site_check: Callable = Callable()
## Supplied by the session: Callable(cell: Vector2i, solid: bool) blocks or frees a navigation cell.
var block_callback: Callable = Callable()
## Planned wall pieces, each {kind, x, y, cells, id, left, total, blocked, skip}.
var wall_plan: Array[Dictionary] = []
## The lord's civilization plan (data/civilizations): economy bias, wall and tower ratios.
var civ_plan: Dictionary = {}
var stock: Dictionary = {"wood": 60.0, "stone": 20.0, "food": 40.0}
var workers: int = 4
## Each: {"id": enemy id, "type": String, "x": float, "y": float, "left": int, "total": int}
var structures: Array[Dictionary] = []
var trained_total: int = 0
## Trained men waiting for orders (spent when an army marches).
var soldiers: int = 0
var _villager_progress: float = 0.0
## Garrison units: {unit: enemy id, role: "archer"/"defender", slot: int, piece: wall piece id or -1, x, y}
var garrison: Array[Dictionary] = []
## Visible peasants (enemy ids of kind "peasant"): they build, gather and carry.
var crew: Array[int] = []
## Destroyed buildings waiting for peasants to rebuild them: {seq, type, x, y}.
var ruins: Array[Dictionary] = []
var ruin_seq: int = 0
var rebuilt_total: int = 0
## How many times the settlement has been enlarged (0..MAX_EXPANSIONS).
var expansion: int = 0
var peasant_built: int = 0
## Seconds of peasant work to raise a destroyed building again (wall piece keys are 100000 + plan index).
const REBUILD_SECONDS: float = 8.0
const WALL_KEY: int = 100000
var _rebuild_progress: Dictionary = {}
const MAX_VISIBLE_PEASANTS: int = 14
## Seconds left of the current sally (0 = gate closed) and until the next one may start.
var sally_left: float = 0.0
var sally_cooldown: float = 0.0
var sallies: int = 0
## True while your soldiers are near and the defenders block the choke point.
var blocking: bool = false
## Finished siege weapons waiting at the fortress ("ram" / "catapult").
var siege_ready: Array[String] = []
var siege_built_total: int = 0
var _siege_progress: float = 0.0
var built_total: int = 0
var _training_progress: float = 0.0
var _failed_sites: int = 0


func reset() -> void:
	# The same starting purse and people as the player (5 villagers, 100 wood, 50 stone, 196 food).
	stock = {"wood": 100.0, "stone": 50.0, "food": 196.0}
	workers = 5
	structures.clear()
	wall_plan.clear()
	garrison.clear()
	crew.clear()
	ruins.clear()
	ruin_seq = 0
	rebuilt_total = 0
	expansion = 0
	peasant_built = 0
	_rebuild_progress.clear()
	sally_left = 0.0
	sally_cooldown = 0.0
	sallies = 0
	blocking = false
	siege_ready.clear()
	siege_built_total = 0
	_siege_progress = 0.0
	trained_total = 0
	soldiers = 0
	_villager_progress = 0.0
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
	if include_building:
		for ruin: Dictionary in ruins:
			if String(ruin["type"]) == type:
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
		if type == "farm" and count_of("well") > 0:
			rate *= 1.0 + WELL_FARM_BONUS
		income[resource] = float(staff[resource]) * rate
	# Foragers yield less than real woodcutters.
	var idle: int = maxi(0, workers - count_of("woodcutter") * SLOTS_PER_BUILDING - count_of("farm") * SLOTS_PER_BUILDING - count_of("quarry") * SLOTS_PER_BUILDING)
	income["wood"] = float(income["wood"]) - float(idle) * 2.5
	return income


## The next building the lord wants, following the build order. "" when none.
## `towers` and `barracks` are personality caps.
func next_build(day: int, towers: int, barracks: int) -> String:
	var wants: Array[String] = wanted_builds(day, towers, barracks)
	return wants[0] if not wants.is_empty() else ""


## Every building the lord would like right now, most urgent first.
## Technology costs are paid from the lord's stockpile; gold (which lords do not mine) is paid in food.
func can_pay_tech(cost: Dictionary) -> bool:
	for resource: Variant in cost.keys():
		var kind: String = "food" if String(resource) == "gold" else String(resource)
		if float(stock.get(kind, 0.0)) < float(cost[resource]) + 80.0:
			return false
	return true


func pay_tech(cost: Dictionary) -> void:
	for resource: Variant in cost.keys():
		var kind: String = "food" if String(resource) == "gold" else String(resource)
		stock[kind] = maxf(0.0, float(stock.get(kind, 0.0)) - float(cost[resource]))


## What each civilization's economy leans on, as extra buildings it wants early (`economy` in the data).
const ECONOMY_BIAS: Dictionary = {
	"farming": [["farm", 3], ["woodcutter", 2]],
	"timber": [["woodcutter", 3], ["barracks", 2]],
	"trade": [["farm", 2], ["woodcutter", 2], ["quarry", 2]],
	"masonry": [["quarry", 2], ["tower", 2], ["farm", 2]],
}


func wanted_builds(day: int, towers: int, barracks: int) -> Array[String]:
	var wants: Array[String] = []
	if structures.size() >= max_structures():
		return wants
	var houses: int = count_of("house", true)
	var capacity: int = BASE_HOUSING + HOUSING_PER_HOUSE * houses
	if workers + 2 >= capacity and houses < max_houses():
		wants.append("house")
	# Keep food ahead of the mouths (peasants eat half a ration, soldiers are paid in food).
	var food_wanted: float = float(workers) * 0.5 + 4.0 + 6.0 * float(count_of("barracks", true))
	if count_of("farm", true) >= 1 and count_of("farm", true) < 10 and float(daily_income()["food"]) < food_wanted:
		wants.append("farm")
	if count_of("quarry", true) >= 1 and count_of("quarry", true) < 4 and float(stock["stone"]) < 40.0 and day >= 15:
		wants.append("quarry")
	var order: Array = [
		["woodcutter", 1], ["farm", 1], ["quarry", 1], ["woodcutter", 2],
		["barracks", 1], ["farm", 2], ["well", 1], ["tower", 1], ["quarry", 2], ["woodcutter", 3], ["farm", 3],
	]
	for step: Array in order:
		if count_of(String(step[0]), true) < int(step[1]):
			wants.append(String(step[0]))
	for bias: Array in ECONOMY_BIAS.get(String(civ_plan.get("economy", "")), []):
		if day >= 6 and count_of(String(bias[0]), true) < int(bias[1]):
			wants.append(String(bias[0]))
	if count_of("barracks", true) < barracks and day >= 12:
		wants.append("barracks")
	if day >= SIEGE_FROM_DAY and count_of("barracks") >= 2 and count_of("siege", true) < 1:
		wants.append("siege")
	if count_of("tower", true) < towers:
		wants.append("tower")
	if count_of("woodcutter", true) < 4:
		wants.append("woodcutter")
	return wants


# --- Daily simulation ------------------------------------------------------


## One day passes. `profile_towers` / `profile_barracks` are personality caps,
## `rate` the training rate multiplier from the difficulty. Returns soldiers trained.
func on_day(day: int, anchor: Vector2, lord_index: int, profile_towers: int, profile_barracks: int, rate: float, tier: int = 0) -> int:
	_prune()
	_progress_construction()
	var income: Dictionary = daily_income()
	for resource: Variant in income.keys():
		stock[resource] = float(stock[resource]) + float(income[resource])
	# Everyone eats half a ration a day; hunger stops growth, not the lord.
	var mouths: float = float(workers) * 0.5
	stock["food"] = maxf(0.0, float(stock["food"]) - mouths)
	_grow_population()
	_check_expansion()
	_start_construction(day, anchor, lord_index, profile_towers, profile_barracks)
	_build_walls(day, anchor)
	_produce_siege()
	_upgrade_towers(tier)
	_staff_garrison(anchor, tier)
	_staff_peasants(anchor)
	return _train_soldiers(rate)


func max_structures() -> int:
	return MAX_STRUCTURES + EXPAND_STRUCTURES * expansion


func max_houses() -> int:
	return MAX_HOUSES + EXPAND_HOUSES * expansion


## A crowded, wealthy settlement clears more ground: higher caps for houses and buildings.
func _check_expansion() -> void:
	if expansion >= MAX_EXPANSIONS or structures.size() < max_structures() - 4:
		return
	if workers < 8 + 4 * expansion:
		return
	if float(stock["wood"]) < float(EXPAND_COST["wood"]) + 50.0 or float(stock["stone"]) < float(EXPAND_COST["stone"]) + 20.0:
		return
	for resource: Variant in EXPAND_COST.keys():
		stock[String(resource)] = float(stock[String(resource)]) - float(EXPAND_COST[resource])
	expansion += 1
	expanded.emit(expansion)


## Finished workshops turn wood and stone into rams and catapults.
func _produce_siege() -> void:
	var workshops: int = count_of("siege")
	if workshops <= 0 or siege_ready.size() >= SIEGE_STOCK_MAX:
		return
	_siege_progress += float(workshops) / SIEGE_DAYS_PER_WEAPON
	if _siege_progress < 1.0:
		return
	var kind: String = "ram" if siege_built_total % 2 == 0 else "catapult"
	var costs: Dictionary = SIEGE_COSTS[kind]
	for resource: Variant in costs.keys():
		if float(stock[String(resource)]) < float(costs[resource]):
			_siege_progress = 1.0
			return
	for resource: Variant in costs.keys():
		stock[String(resource)] = float(stock[String(resource)]) - float(costs[resource])
	_siege_progress -= 1.0
	siege_ready.append(kind)
	siege_built_total += 1


## Up to `limit` waiting siege weapons leave with the army.
func take_siege(limit: int) -> Array[String]:
	var taken: Array[String] = []
	while taken.size() < limit and not siege_ready.is_empty():
		taken.append(siege_ready.pop_front())
	return taken


## Towers grow stronger as the lord's troops advance in tier.
func _upgrade_towers(tier: int) -> void:
	var power: float = 1.0 + 0.15 * float(tier)
	var ids: Array[int] = []
	for entry: Dictionary in structures:
		if String(entry["type"]) == "tower":
			ids.append(int(entry["id"]))
	for piece: Dictionary in wall_plan:
		if String(piece["kind"]) == "tower" and int(piece["id"]) >= 0:
			ids.append(int(piece["id"]))
	for id: int in ids:
		var tower: Raider = military_system.get_enemy(id)
		if tower != null:
			tower.power = power


func _grow_population() -> void:
	# The keep trains one villager at a time: VILLAGER_SECONDS each, so a day allows
	# SECONDS_PER_DAY / VILLAGER_SECONDS of them (one, with a little to spare).
	_villager_progress += SECONDS_PER_DAY / VILLAGER_SECONDS
	while _villager_progress >= 1.0:
		_villager_progress -= 1.0
		if workers < housing() and float(stock["food"]) >= PEASANT_FOOD:
			stock["food"] = float(stock["food"]) - PEASANT_FOOD
			workers += 1
		else:
			_villager_progress = minf(_villager_progress, 1.0)
			break


## Soldiers waiting in barracks (they join the lord's strength); `soldiers` is that count.
## Each finished barracks trains one man at a time for SOLDIER_SECONDS, paid in wood,
## and he is taken from the working population.
func _train_soldiers(_rate: float) -> int:
	var barracks: int = count_of("barracks")
	if barracks <= 0:
		return 0
	_training_progress += float(barracks) * SECONDS_PER_DAY / SOLDIER_SECONDS
	var trained: int = 0
	while _training_progress >= 1.0:
		var blocked: bool = workers <= MIN_WORKERS or float(stock["food"]) < DRAFT_FOOD_RESERVE or soldiers + trained >= barracks * SOLDIERS_PER_BARRACKS
		for resource: Variant in SOLDIER_COST.keys():
			if float(stock[String(resource)]) < float(SOLDIER_COST[resource]):
				blocked = true
		if blocked:
			_training_progress = minf(_training_progress, float(barracks))
			break
		for resource: Variant in SOLDIER_COST.keys():
			stock[String(resource)] = float(stock[String(resource)]) - float(SOLDIER_COST[resource])
		_training_progress -= 1.0
		workers -= 1
		trained += 1
	soldiers += trained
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
	var wants: Array[String] = wanted_builds(day, profile_towers, profile_barracks)
	if wants.is_empty() or not can_afford(wants[0]):
		return
	# If the most urgent building has no room, try the next ones.
	var type: String = ""
	var spot := Vector2(INF, INF)
	for candidate: String in wants:
		if not can_afford(candidate):
			continue
		spot = pick_site(candidate, anchor, lord_index)
		if is_finite(spot.x):
			type = candidate
			break
	if type.is_empty():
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
	var all: Array[Dictionary] = structures.duplicate()
	all.append_array(wall_plan)
	for entry: Dictionary in all:
		if int(entry.get("id", -1)) < 0 or int(entry.get("left", 0)) <= 0:
			continue
		# Builders drive construction; a site nobody tends still creeps forward.
		entry["idle"] = int(entry.get("idle", 0)) + 1
		if int(entry["idle"]) >= UNATTENDED_DAYS:
			_advance_site(entry)


## One construction step: a day of slow progress or BUILD_STEP_SECONDS of a builder's work.
func _advance_site(entry: Dictionary) -> void:
	entry["idle"] = 0
	entry["work"] = 0.0
	entry["left"] = maxi(0, int(entry["left"]) - 1)
	var raider: Raider = military_system.get_enemy(int(entry["id"]))
	if raider == null:
		return
	var done: float = 1.0 - float(entry["left"]) / float(maxi(1, int(entry["total"])))
	raider.build_progress = done
	# Construction restores health in proportion, never past the maximum.
	raider.health = minf(raider.max_health, raider.health + raider.max_health * 0.9 / float(maxi(1, int(entry["total"]))))
	raider.queue_redraw()


## Peasants standing at a site add their work to it.
func _update_building(seconds: float) -> void:
	var worked: Dictionary = {}
	for id: int in crew:
		var unit: Raider = military_system.get_enemy(id)
		if unit != null and unit.job == "build" and unit.working:
			worked[unit.repair_target] = int(worked.get(unit.repair_target, 0)) + 1
	if worked.is_empty():
		return
	var all: Array[Dictionary] = structures.duplicate()
	all.append_array(wall_plan)
	for entry: Dictionary in all:
		var id: int = int(entry.get("id", -1))
		if not worked.has(id) or int(entry.get("left", 0)) <= 0:
			continue
		entry["work"] = float(entry.get("work", 0.0)) + seconds * float(worked[id])
		if float(entry["work"]) >= BUILD_STEP_SECONDS:
			_advance_site(entry)
			if int(entry["left"]) <= 0:
				peasant_built += 1


## Drops entries whose building was destroyed.
func _prune() -> void:
	var kept: Array[Dictionary] = []
	for entry: Dictionary in structures:
		if military_system.enemies.has(int(entry["id"])):
			kept.append(entry)
	structures = kept
	_prune_garrison()
	for piece: Dictionary in wall_plan:
		if int(piece["id"]) >= 0 and not military_system.enemies.has(int(piece["id"])):
			_release_piece(piece)


## Called when an enemy dies; returns the structure type it was, or "".
func lose(enemy_id: int) -> String:
	for piece: Dictionary in wall_plan:
		if int(piece["id"]) == enemy_id:
			var kind: String = String(piece["kind"])
			_release_piece(piece)
			return kind
	for i: int in range(structures.size()):
		if int(structures[i]["id"]) == enemy_id:
			var type: String = String(structures[i]["type"])
			ruin_seq += 1
			ruins.append({"seq": ruin_seq, "type": type, "x": float(structures[i]["x"]), "y": float(structures[i]["y"])})
			structures.remove_at(i)
			return type
	return ""


func has_structure(enemy_id: int) -> bool:
	for piece: Dictionary in wall_plan:
		if int(piece["id"]) == enemy_id:
			return true
	for entry: Dictionary in structures:
		if int(entry["id"]) == enemy_id:
			return true
	return false


## Removes every building (the lord's stronghold fell).
func dismantle() -> void:
	for member: Dictionary in garrison:
		military_system.discard_enemy(int(member["unit"]))
	garrison.clear()
	for peasant_id: int in crew:
		military_system.discard_enemy(peasant_id)
	crew.clear()
	ruins.clear()
	for entry: Dictionary in structures:
		military_system.discard_enemy(int(entry["id"]))
	structures.clear()
	for piece: Dictionary in wall_plan:
		if int(piece["id"]) >= 0:
			military_system.discard_enemy(int(piece["id"]))
		_release_piece(piece)
	wall_plan.clear()


# --- Placement -------------------------------------------------------------


## Spiral of sites around the fort; towers go on the outer ring.
func pick_site(type: String, anchor: Vector2, lord_index: int) -> Vector2:
	var size: float = float(Raider.STRUCTURE_SIZE.get(type, 56.0))
	var base_index: int = structures.size() + _failed_sites
	# Farms and woodcutters beyond the first of each work the land outside the palisade.
	if OUTLYING.has(type) and count_of(type, true) >= 1:
		for attempt: int in range(120):
			var k2: int = base_index + attempt
			var angle2: float = float(k2) * 2.399963 + float(lord_index) * 1.3
			var reach: float = OUTSIDE_NEAR + (OUTSIDE_FAR - OUTSIDE_NEAR) * sqrt(fposmod(float(k2) * 0.381966, 1.0))
			var dir2: Vector2 = Vector2.from_angle(angle2)
			# Scale so the point sits `reach` away in the square-ring (Chebyshev) sense.
			var spot2: Vector2 = anchor + dir2 * (reach / maxf(absf(dir2.x), absf(dir2.y)))
			if _site_free(spot2, size, anchor):
				return spot2
	for attempt: int in range(200):
		var k: int = base_index + attempt
		var angle: float = float(k) * 2.399963 + float(lord_index) * 1.3
		# First try inside the palisade; when the land there is full (water,
		# cliffs) spill out to a wider ring.
		var outer: float = INNER_RADIUS if attempt < 80 else 680.0
		var radius: float = 110.0 + (outer - 110.0) * sqrt(fposmod(float(k) * 0.381966, 1.0))
		if type == "tower":
			radius = 190.0 + float(attempt % 3) * 25.0
		var spot: Vector2 = anchor + Vector2.from_angle(angle) * radius
		if _site_free(spot, size, anchor):
			return spot
	_failed_sites += 6
	return Vector2(INF, INF)


func _site_free(spot: Vector2, size: float, anchor: Vector2) -> bool:
	if spot.distance_to(anchor) < 120.0:
		return false
	# Keep the way in from the gate open.
	var gate: Dictionary = gate_piece()
	if not gate.is_empty() and spot.distance_to(Vector2(float(gate["x"]), float(gate["y"]))) < 110.0 + size * 0.5:
		return false
	for entry: Dictionary in structures:
		var other: float = float(Raider.STRUCTURE_SIZE.get(String(entry["type"]), 56.0))
		if spot.distance_to(Vector2(float(entry["x"]), float(entry["y"]))) < (size + other) * 0.5 + 14.0:
			return false
	if site_check.is_valid():
		for corner: Vector2 in [Vector2.ZERO, Vector2(size, 0.0) * 0.5, Vector2(-size, 0.0) * 0.5, Vector2(0.0, size) * 0.5, Vector2(0.0, -size) * 0.5]:
			if not bool(site_check.call(spot + corner)):
				return false
	return true


# --- Walls and gates -------------------------------------------------------


func walls_total() -> int:
	return wall_plan.size()


## Wall pieces currently standing (finished or being built).
func walls_standing() -> int:
	var total: int = 0
	for piece: Dictionary in wall_plan:
		if int(piece["id"]) >= 0:
			total += 1
	return total


func gate_standing() -> bool:
	for piece: Dictionary in wall_plan:
		if String(piece["kind"]).begins_with("gate") and int(piece["id"]) >= 0:
			return true
	return false


## Lays out the ring around `anchor` (the fortress), gate towards `toward`.
func plan_walls(anchor: Vector2, toward: Vector2) -> void:
	wall_plan.clear()
	var grid: GridManager = military_system.grid
	if grid == null:
		return
	var centre: Vector2i = grid.world_to_cell(anchor)
	var half: int = WALL_HALF
	var offset: Vector2 = toward - anchor
	var gate_side: String = ("right" if offset.x > 0.0 else "left") if absf(offset.x) >= absf(offset.y) else ("bottom" if offset.y > 0.0 else "top")
	var pieces: Array[Dictionary] = []
	for side: String in ["top", "bottom"]:
		var row: int = -half if side == "top" else half
		for sx: int in range(-half, half, 2):
			var kind: String = "gate" if side == gate_side and sx == 0 else "wall"
			pieces.append(_piece(kind, grid, [centre + Vector2i(sx, row), centre + Vector2i(sx + 1, row)]))
	for side: String in ["left", "right"]:
		var column: int = -half if side == "left" else half
		for sy: int in range(-half + 1, half + 1, 2):
			var kind: String = "gatev" if side == gate_side and sy == -1 else "wallv"
			pieces.append(_piece(kind, grid, [centre + Vector2i(column, sy), centre + Vector2i(column, sy + 1)]))
	for corner_x: int in [-half, half]:
		for corner_y: int in [-half, half]:
			pieces.append(_piece("tower", grid, [centre + Vector2i(corner_x, corner_y)]))
	# Gatehouse towers stand either side of the gate.
	for flank: int in [-3, 3]:
		match gate_side:
			"top": pieces.append(_piece("tower", grid, [centre + Vector2i(flank, -half)]))
			"bottom": pieces.append(_piece("tower", grid, [centre + Vector2i(flank, half)]))
			"left": pieces.append(_piece("tower", grid, [centre + Vector2i(-half, flank)]))
			_: pieces.append(_piece("tower", grid, [centre + Vector2i(half, flank)]))
	pieces.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return Vector2(float(a["x"]), float(a["y"])).distance_to(toward) < Vector2(float(b["x"]), float(b["y"])).distance_to(toward))
	wall_plan = pieces


func _piece(kind: String, grid: GridManager, cells: Array) -> Dictionary:
	var sum := Vector2.ZERO
	var list: Array = []
	for cell: Vector2i in cells:
		sum += grid.cell_to_world(cell)
		list.append([cell.x, cell.y])
	var centre: Vector2 = sum / float(cells.size())
	return {"kind": kind, "x": centre.x, "y": centre.y, "cells": list, "id": -1, "left": 0, "total": 1, "blocked": [], "skip": false, "built": false}


func _piece_cost(kind: String) -> Dictionary:
	if kind == "tower":
		return COSTS["tower"]
	return WALL_COSTS["gate" if kind.begins_with("gate") else "wall"]


func _piece_days(kind: String) -> int:
	if kind == "tower":
		return int(BUILD_DAYS["tower"])
	return int(WALL_BUILD_DAYS["gate" if kind.begins_with("gate") else "wall"])


func _afford_cost(costs: Dictionary) -> bool:
	for resource: Variant in costs.keys():
		if float(stock.get(String(resource), 0.0)) < float(costs[resource]):
			return false
	return true


## Builds (and rebuilds) wall pieces in the plan, nearest the enemy first.
func _build_walls(day: int, anchor: Vector2) -> void:
	if day < 8 or count_of("woodcutter", true) < 1 or count_of("farm", true) < 1 or count_of("barracks", true) < 1:
		return
	if wall_plan.is_empty():
		plan_walls(anchor, military_system.get_keep_position())
		if wall_plan.is_empty():
			return
	var limit: int = int(round(float(2 * (1 + workers / 4)) * float(civ_plan.get("wall_ratio", 1.0))))
	var started: int = 0
	for piece: Dictionary in wall_plan:
		if started >= limit:
			break
		# Pieces that stood before and were destroyed wait for peasants to rebuild them.
		if int(piece["id"]) >= 0 or bool(piece["skip"]) or bool(piece["built"]):
			continue
		var kind: String = String(piece["kind"])
		var costs: Dictionary = _piece_cost(kind)
		if not _afford_cost(costs):
			break
		# Keep some stone back for houses, barracks and towers.
		if kind != "tower" and float(stock["stone"]) - float(costs.get("stone", 0)) < 35.0:
			break
		if military_system.soldier_near(Vector2(float(piece["x"]), float(piece["y"])), 260.0):
			continue
		if _raise_piece(piece):
			started += 1


## Puts a wall piece on the map as a new site (cost paid now). False if it cannot be placed.
func _raise_piece(piece: Dictionary) -> bool:
	var kind: String = String(piece["kind"])
	var costs: Dictionary = _piece_cost(kind)
	var spot := Vector2(float(piece["x"]), float(piece["y"]))
	var blocked: Array = []
	for pair: Variant in piece["cells"]:
		var cell := Vector2i(int((pair as Array)[0]), int((pair as Array)[1]))
		if kind != "tower" and site_check.is_valid() and not bool(site_check.call(military_system.grid.cell_to_world(cell))):
			continue
		blocked.append([cell.x, cell.y])
	if blocked.is_empty() or (kind == "tower" and site_check.is_valid() and not bool(site_check.call(spot))):
		piece["skip"] = true
		return false
	var id: int = military_system.spawn_structure(kind, spot)
	if id < 0:
		return false
	for resource: Variant in costs.keys():
		stock[String(resource)] = float(stock[String(resource)]) - float(costs[resource])
	piece["id"] = id
	piece["built"] = true
	piece["total"] = _piece_days(kind)
	piece["left"] = int(piece["total"])
	piece["blocked"] = blocked
	var raider: Raider = military_system.get_enemy(id)
	if raider != null:
		raider.build_progress = 0.0
		raider.health = raider.max_health * 0.1
	if kind != "tower":
		for pair: Variant in blocked:
			_set_blocked(Vector2i(int((pair as Array)[0]), int((pair as Array)[1])), true)
	return true


func _set_blocked(cell: Vector2i, solid: bool) -> void:
	if block_callback.is_valid():
		block_callback.call(cell, solid)


## A wall piece is gone: free its cells so the way is open.
func _release_piece(piece: Dictionary) -> void:
	_drop_wall_units(int(piece["id"]))
	for pair: Variant in piece["blocked"]:
		_set_blocked(Vector2i(int((pair as Array)[0]), int((pair as Array)[1])), false)
	piece["blocked"] = []
	piece["id"] = -1
	piece["left"] = 0


# --- Garrison --------------------------------------------------------------


func archers_count() -> int:
	return _role_count("archer")


func defenders_count() -> int:
	return _role_count("defender")


func _role_count(role: String) -> int:
	var total: int = 0
	for entry: Dictionary in garrison:
		if String(entry["role"]) == role:
			total += 1
	return total


func archer_cap() -> int:
	return mini(MAX_ARCHERS, 2 + 3 * count_of("barracks"))


func defender_cap() -> int:
	return mini(MAX_DEFENDERS, 2 + 2 * count_of("barracks"))


## Archer posts: two on every finished tower, one on every fourth wall piece.
func archer_posts() -> Array[Dictionary]:
	var posts: Array[Dictionary] = []
	for index: int in range(wall_plan.size()):
		var piece: Dictionary = wall_plan[index]
		if int(piece["id"]) < 0 or int(piece["left"]) > 0:
			continue
		var kind: String = String(piece["kind"])
		var base_pos := Vector2(float(piece["x"]), float(piece["y"]))
		if kind == "tower":
			for slot: int in range(2):
				posts.append({"tower": true, "piece": int(piece["id"]), "slot": slot, "pos": base_pos + Vector2(float(slot) * 14.0 - 7.0, 0.0)})
		elif index % 4 == 0:
			posts.append({"piece": int(piece["id"]), "slot": 0, "pos": base_pos})
	return posts


## Defender posts: two rows behind the gate, or a ring round the fortress without one.
func defender_posts(anchor: Vector2) -> Array[Vector2]:
	var posts: Array[Vector2] = []
	var gate: Dictionary = {}
	for piece: Dictionary in wall_plan:
		if String(piece["kind"]).begins_with("gate") and int(piece["id"]) >= 0:
			gate = piece
			break
	if gate.is_empty():
		for i: int in range(MAX_DEFENDERS):
			posts.append(anchor + Vector2.from_angle(float(i) * TAU / float(MAX_DEFENDERS)) * 100.0)
		return posts
	var gate_pos := Vector2(float(gate["x"]), float(gate["y"]))
	var inward: Vector2 = (anchor - gate_pos).normalized()
	var lateral: Vector2 = inward.orthogonal()
	for row: int in range(1, 3):
		for column: Array in [[-1.5], [-0.5], [0.5], [1.5]]:
			posts.append(gate_pos + inward * 44.0 * float(row) + lateral * 30.0 * float(column[0]))
	return posts


func _afford_unit(costs: Dictionary) -> bool:
	for resource: Variant in costs.keys():
		if float(stock.get(String(resource), 0.0)) < float(costs[resource]):
			return false
	return true


func _pay(costs: Dictionary) -> void:
	for resource: Variant in costs.keys():
		stock[String(resource)] = float(stock[String(resource)]) - float(costs[resource])


## Barracks drill a few garrison troops a day (one per barracks), filling empty posts.
func _staff_garrison(anchor: Vector2, tier: int) -> void:
	var recruiters: int = count_of("barracks")
	if recruiters <= 0:
		return
	var archer_slots: Array[Dictionary] = archer_posts()
	var defender_slots: Array[Vector2] = defender_posts(anchor)
	for _n: int in range(recruiters):
		var want_archer: bool = archers_count() < archer_cap() and (archers_count() <= defenders_count() * 2 or defenders_count() >= defender_cap())
		if want_archer:
			if not _recruit_archer(archer_slots, tier):
				_recruit_defender(defender_slots, tier)
		elif not _recruit_defender(defender_slots, tier):
			_recruit_archer(archer_slots, tier)


func _recruit_archer(posts: Array[Dictionary], tier: int) -> bool:
	if archers_count() >= archer_cap() or not _afford_unit(ARCHER_COST):
		return false
	for post: Dictionary in posts:
		var taken: bool = false
		for entry: Dictionary in garrison:
			if String(entry["role"]) == "archer" and int(entry["piece"]) == int(post["piece"]) and int(entry["slot"]) == int(post["slot"]):
				taken = true
		if taken:
			continue
		var pos: Vector2 = post["pos"]
		var id: int = military_system.spawn_raider(pos, -1, -1.0, "wall_archer")
		if id < 0:
			return false
		_pay(ARCHER_COST)
		var unit: Raider = military_system.get_enemy(id)
		unit.on_wall = true
		unit.perch = 6.6 if bool(post.get("tower", false)) else 3.3
		_toughen_unit(unit, tier)
		garrison.append({"unit": id, "role": "archer", "slot": int(post["slot"]), "piece": int(post["piece"]), "x": pos.x, "y": pos.y})
		return true
	return false


func _recruit_defender(posts: Array[Vector2], tier: int) -> bool:
	if defenders_count() >= defender_cap() or not _afford_unit(DEFENDER_COST):
		return false
	for slot: int in range(posts.size()):
		var taken: bool = false
		for entry: Dictionary in garrison:
			if String(entry["role"]) == "defender" and int(entry["slot"]) == slot:
				taken = true
		if taken:
			continue
		var id: int = military_system.spawn_raider(posts[slot], -1, -1.0, "defender")
		if id < 0:
			return false
		_pay(DEFENDER_COST)
		_toughen_unit(military_system.get_enemy(id), tier)
		garrison.append({"unit": id, "role": "defender", "slot": slot, "piece": -1, "x": posts[slot].x, "y": posts[slot].y})
		return true
	return false


func _toughen_unit(unit: Raider, tier: int) -> void:
	if unit != null and tier > 0:
		unit.max_health *= 1.0 + 0.2 * float(tier)
		unit.health = unit.max_health


## Drops garrison entries whose unit died, so the post is staffed again.
func _prune_garrison() -> void:
	var kept: Array[Dictionary] = []
	for entry: Dictionary in garrison:
		if military_system.enemies.has(int(entry["unit"])):
			kept.append(entry)
	garrison = kept


## A wall piece fell: archers on it are left standing on the ground.
func _drop_wall_units(piece_id: int) -> void:
	for entry: Dictionary in garrison:
		if int(entry["piece"]) == piece_id:
			entry["piece"] = -1
			var unit: Raider = military_system.get_enemy(int(entry["unit"]))
			if unit != null:
				unit.on_wall = false
				unit.take_damage(unit.max_health * 0.3)


# --- Blocking and sallies --------------------------------------------------


## Your soldiers near the fortress: {count, pos (their centre)}.
func threat(anchor: Vector2) -> Dictionary:
	var count: int = 0
	var sum := Vector2.ZERO
	var population: PopulationManager = military_system.population_manager
	for id: int in military_system.get_soldier_ids():
		var node: Villager = population.get_villager_node(id)
		if node != null and node.global_position.distance_to(anchor) <= THREAT_RADIUS:
			count += 1
			sum += node.global_position
	return {"count": count, "pos": sum / float(count) if count > 0 else anchor}


func gate_piece() -> Dictionary:
	for piece: Dictionary in wall_plan:
		if String(piece["kind"]).begins_with("gate"):
			return piece
	return {}


## Where defenders should stand against a threat at `toward`: the nearest
## breach in the wall, else the gate, else null (Vector2.INF).
func choke_point(toward: Vector2) -> Vector2:
	var best := Vector2(INF, INF)
	var best_distance: float = INF
	for piece: Dictionary in wall_plan:
		if bool(piece["built"]) and int(piece["id"]) < 0 and not bool(piece["skip"]) and String(piece["kind"]) != "tower":
			var spot := Vector2(float(piece["x"]), float(piece["y"]))
			if spot.distance_to(toward) < best_distance:
				best_distance = spot.distance_to(toward)
				best = spot
	if is_finite(best.x):
		return best
	var gate: Dictionary = gate_piece()
	if not gate.is_empty() and int(gate["id"]) >= 0:
		return Vector2(float(gate["x"]), float(gate["y"]))
	return best


## Called about once a second. Defenders form up at the choke point nearest
## the attackers, and sally out of the gate when they can win the fight.
func update_posture(anchor: Vector2, seconds: float, aggression: float, tier: int) -> void:
	sally_cooldown = maxf(0.0, sally_cooldown - seconds)
	var danger: Dictionary = threat(anchor)
	_prune_garrison()
	if sally_left > 0.0:
		sally_left = maxf(0.0, sally_left - seconds)
		if sally_left <= 0.0:
			_close_gate()
	blocking = int(danger["count"]) > 0
	if blocking:
		_form_line(anchor, danger["pos"])
		if sally_left <= 0.0 and sally_cooldown <= 0.0 and defenders_count() >= 2 \
				and float(defenders_count()) >= float(danger["count"]) * aggression:
			start_sally(anchor, tier)
	elif sally_left <= 0.0:
		_return_to_posts(anchor)


func _form_line(anchor: Vector2, toward: Vector2) -> void:
	var choke: Vector2 = choke_point(toward)
	if not is_finite(choke.x):
		return
	var inward: Vector2 = (anchor - choke).normalized()
	var lateral: Vector2 = inward.orthogonal()
	var index: int = 0
	for entry: Dictionary in garrison:
		if String(entry["role"]) != "defender":
			continue
		var unit: Raider = military_system.get_enemy(int(entry["unit"]))
		if unit == null:
			continue
		var row: int = index / 4
		var column: int = index % 4
		unit.home = choke + inward * (38.0 + 34.0 * float(row)) + lateral * 30.0 * (float(column) - 1.5)
		index += 1


func _return_to_posts(anchor: Vector2) -> void:
	var posts: Array[Vector2] = defender_posts(anchor)
	for entry: Dictionary in garrison:
		if String(entry["role"]) != "defender":
			continue
		var unit: Raider = military_system.get_enemy(int(entry["unit"]))
		if unit == null:
			continue
		var slot: int = int(entry["slot"])
		unit.home = posts[slot] if slot < posts.size() else Vector2(float(entry["x"]), float(entry["y"]))


## The gate swings open, defenders (and extra men from the barracks) rush out.
func start_sally(anchor: Vector2, tier: int) -> void:
	sally_left = SALLY_SECONDS
	sally_cooldown = SALLY_COOLDOWN
	sallies += 1
	var gate: Dictionary = gate_piece()
	var exit_pos: Vector2 = anchor
	if not gate.is_empty() and int(gate["id"]) >= 0:
		exit_pos = Vector2(float(gate["x"]), float(gate["y"]))
		var node: Raider = military_system.get_enemy(int(gate["id"]))
		if node != null:
			node.gate_open = true
			node.queue_redraw()
		for pair: Variant in gate["blocked"]:
			_set_blocked(Vector2i(int((pair as Array)[0]), int((pair as Array)[1])), false)
	# Extra men armed from the barracks join the sally.
	var extras: int = 0
	for entry: Dictionary in garrison:
		if int(entry["slot"]) >= 100:
			extras += 1
	var inward: Vector2 = (anchor - exit_pos).normalized()
	var wanted: int = mini(MAX_SALLY_EXTRAS - extras, 2 + tier)
	for i: int in range(maxi(0, wanted)):
		if not _afford_unit(DEFENDER_COST):
			break
		var spot: Vector2 = exit_pos + inward * 50.0 + inward.orthogonal() * 24.0 * float(i - wanted / 2)
		var id: int = military_system.spawn_raider(spot, -1, -1.0, "defender")
		if id < 0:
			break
		_pay(DEFENDER_COST)
		_toughen_unit(military_system.get_enemy(id), tier)
		garrison.append({"unit": id, "role": "defender", "slot": 100 + extras + i, "piece": -1, "x": spot.x, "y": spot.y})
	for entry: Dictionary in garrison:
		if String(entry["role"]) == "defender":
			var unit: Raider = military_system.get_enemy(int(entry["unit"]))
			if unit != null:
				unit.sally = SALLY_SECONDS
	sally_started.emit()


func _close_gate() -> void:
	var gate: Dictionary = gate_piece()
	if gate.is_empty() or int(gate["id"]) < 0:
		return
	var node: Raider = military_system.get_enemy(int(gate["id"]))
	if node != null:
		node.gate_open = false
		node.queue_redraw()
	for pair: Variant in gate["blocked"]:
		_set_blocked(Vector2i(int((pair as Array)[0]), int((pair as Array)[1])), true)


# --- Rebuilding ------------------------------------------------------------


## Destroyed buildings and wall pieces the peasants can rebuild:
## {job: "rebuild", pos, target (ruin seq or WALL_KEY + plan index)}.
func rebuild_jobs() -> Array[Dictionary]:
	var jobs: Array[Dictionary] = []
	for ruin: Dictionary in ruins:
		var spot := Vector2(float(ruin["x"]), float(ruin["y"]))
		if can_afford(String(ruin["type"])) and not military_system.soldier_near(spot, 260.0):
			jobs.append({"job": "rebuild", "pos": spot, "target": int(ruin["seq"])})
	for index: int in range(wall_plan.size()):
		var piece: Dictionary = wall_plan[index]
		if not bool(piece["built"]) or int(piece["id"]) >= 0 or bool(piece["skip"]):
			continue
		var spot := Vector2(float(piece["x"]), float(piece["y"]))
		if _afford_cost(_piece_cost(String(piece["kind"]))) and not military_system.soldier_near(spot, 260.0):
			jobs.append({"job": "rebuild", "pos": spot, "target": WALL_KEY + index})
	return jobs


## Real-time: peasants working at a ruin raise it again after a few seconds.
func update_rebuild(seconds: float, anchor: Vector2 = Vector2(INF, INF)) -> void:
	_update_building(seconds)
	if is_finite(anchor.x):
		_tell_gate(anchor)
	var worked: Dictionary = {}
	for id: int in crew:
		var unit: Raider = military_system.get_enemy(id)
		if unit != null and unit.job == "rebuild" and unit.working:
			worked[unit.repair_target] = int(worked.get(unit.repair_target, 0)) + 1
	for key: Variant in worked.keys():
		_rebuild_progress[key] = float(_rebuild_progress.get(key, 0.0)) + seconds * float(worked[key])
		if float(_rebuild_progress[key]) >= REBUILD_SECONDS and _complete_rebuild(int(key)):
			_rebuild_progress.erase(key)


func _complete_rebuild(key: int) -> bool:
	if key >= WALL_KEY:
		var index: int = key - WALL_KEY
		if index >= wall_plan.size() or int(wall_plan[index]["id"]) >= 0:
			return false
		if not _afford_cost(_piece_cost(String(wall_plan[index]["kind"]))):
			return false
		var ok: bool = _raise_piece(wall_plan[index])
		if ok:
			rebuilt_total += 1
		return ok
	for i: int in range(ruins.size()):
		if int(ruins[i]["seq"]) != key:
			continue
		var type: String = String(ruins[i]["type"])
		if not can_afford(type):
			return false
		var spot := Vector2(float(ruins[i]["x"]), float(ruins[i]["y"]))
		var id: int = military_system.spawn_structure(type, spot)
		if id < 0:
			return false
		var costs: Dictionary = COSTS[type]
		for resource: Variant in costs.keys():
			stock[String(resource)] = float(stock[String(resource)]) - float(costs[resource])
		var total: int = int(BUILD_DAYS[type])
		structures.append({"id": id, "type": type, "x": spot.x, "y": spot.y, "left": maxi(1, total / 2), "total": total})
		var raider: Raider = military_system.get_enemy(id)
		if raider != null:
			raider.build_progress = 0.0
			raider.health = raider.max_health * 0.1
			raider.queue_redraw()
		ruins.remove_at(i)
		rebuilt_total += 1
		return true
	# The ruin is gone (rebuilt already): nothing to do.
	return true


# --- Peasants --------------------------------------------------------------


func is_peasant(enemy_id: int) -> bool:
	return crew.has(enemy_id)


## A peasant was killed: the lord has one worker fewer.
func on_peasant_killed(enemy_id: int) -> void:
	crew.erase(enemy_id)
	workers = maxi(1, workers - 1)


## Where an attack leaves the fortress: just outside the gate when there is one.
func exit_point(anchor: Vector2) -> Vector2:
	var gate: Dictionary = gate_piece()
	if gate.is_empty() or int(gate["id"]) < 0:
		return anchor
	var gate_pos := Vector2(float(gate["x"]), float(gate["y"]))
	return gate_pos + (gate_pos - anchor).normalized() * 70.0


## Keeps up to MAX_VISIBLE_PEASANTS walking peasants on the map and hands out jobs:
## builders to sites under construction, workers to woodcutters, quarries and farms.
func _staff_peasants(anchor: Vector2) -> void:
	var alive: Array[int] = []
	for id: int in crew:
		if military_system.enemies.has(id):
			alive.append(id)
	crew = alive
	var wanted: int = mini(workers, MAX_VISIBLE_PEASANTS + 2 * expansion)
	var spawned: int = 0
	while crew.size() < wanted and spawned < 3:
		var angle: float = float(crew.size() * 7 + built_total) * 2.399963
		var spot: Vector2 = anchor + Vector2.from_angle(angle) * 70.0
		for tries: int in range(8):
			var try_spot: Vector2 = anchor + Vector2.from_angle(angle + float(tries) * 0.8) * (60.0 + 10.0 * float(tries % 3))
			if not site_check.is_valid() or bool(site_check.call(try_spot)):
				spot = try_spot
				break
		var id: int = military_system.spawn_raider(spot, -1, -1.0, "peasant")
		if id < 0:
			break
		crew.append(id)
		spawned += 1
	_assign_jobs(anchor)


## Finished buildings and wall pieces that are damaged: {job: "repair", pos, target}.
func repair_jobs() -> Array[Dictionary]:
	var jobs: Array[Dictionary] = []
	if float(stock["wood"]) < 20.0:
		return jobs
	var candidates: Array[Dictionary] = []
	for entry: Dictionary in structures:
		if int(entry["left"]) <= 0:
			candidates.append(entry)
	for piece: Dictionary in wall_plan:
		if int(piece["id"]) >= 0 and int(piece["left"]) <= 0:
			candidates.append(piece)
	for entry: Dictionary in candidates:
		var id: int = int(entry["id"])
		var node: Raider = military_system.get_enemy(id)
		if node == null or node.health >= node.max_health * 0.98:
			continue
		var spot := Vector2(float(entry["x"]), float(entry["y"]))
		if military_system.soldier_near(spot, 260.0):
			continue
		jobs.append({"job": "repair", "pos": spot, "target": id, "ratio": node.health / maxf(1.0, node.max_health)})
	jobs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["ratio"]) < float(b["ratio"]))
	return jobs


func _assign_jobs(anchor: Vector2) -> void:
	var jobs: Array[Dictionary] = []
	# Restoring what the enemy destroyed comes before raising anything new.
	var rebuilds: Array[Dictionary] = rebuild_jobs()
	for rebuild: Dictionary in rebuilds.slice(0, 6):
		jobs.append(rebuild)
	for entry: Dictionary in structures:
		if int(entry["left"]) > 0:
			jobs.append({"job": "build", "pos": Vector2(float(entry["x"]), float(entry["y"])), "target": int(entry["id"])})
	for piece: Dictionary in wall_plan:
		if int(piece["id"]) >= 0 and int(piece["left"]) > 0:
			jobs.append({"job": "build", "pos": Vector2(float(piece["x"]), float(piece["y"])), "target": int(piece["id"])})
	var repairs: Array[Dictionary] = repair_jobs()
	for repair: Dictionary in repairs.slice(0, 6):
		jobs.append(repair)
	# A second builder joins each house-sized site once mending and rebuilding are covered.
	for entry: Dictionary in structures:
		if int(entry["left"]) > 0 and int(entry["id"]) >= 0:
			for seat: int in range(BUILDERS_PER_SITE - 1):
				jobs.append({"job": "build", "pos": Vector2(float(entry["x"]), float(entry["y"])), "target": int(entry["id"])})
	for entry: Dictionary in structures:
		if int(entry["left"]) > 0 or not YIELD.has(String(entry["type"])):
			continue
		var job: String = String((YIELD[String(entry["type"])] as Array)[0])
		for seat: int in range(SLOTS_PER_BUILDING):
			jobs.append({"job": job, "pos": Vector2(float(entry["x"]), float(entry["y"]))})
	var index: int = 0
	var repairing: int = 0
	for id: int in crew:
		var unit: Raider = military_system.get_enemy(id)
		if unit == null:
			continue
		var new_job: String = "idle"
		var spot: Vector2 = anchor + Vector2.from_angle(float(index) * 1.1) * 70.0
		if index < jobs.size():
			new_job = String(jobs[index]["job"])
			var site: Vector2 = jobs[index]["pos"]
			spot = site + (anchor - site).normalized() * (float(Raider.STRUCTURE_SIZE.get("house", 56.0)) * 0.6)
		if unit.job != new_job:
			unit.carrying = false
			unit.work_timer = 0.0
		unit.job = new_job
		unit.repair_target = int(jobs[index].get("target", -1)) if new_job == "repair" or new_job == "rebuild" or new_job == "build" else -1
		unit.home = spot
		unit.depot = anchor + Vector2(0.0, 60.0) + Vector2.from_angle(float(index)) * 14.0
		if new_job == "repair":
			repairing += 1
		index += 1
	# Mending costs materials: 2 wood per repairing peasant per day.
	stock["wood"] = maxf(0.0, float(stock["wood"]) - 2.0 * float(repairing))


# --- Persistence -----------------------------------------------------------


func serialize() -> Dictionary:
	var list: Array = []
	for entry: Dictionary in structures:
		list.append(entry.duplicate())
	return {
		"wood": float(stock["wood"]), "stone": float(stock["stone"]), "food": float(stock["food"]),
		"workers": workers, "structures": list, "trained": trained_total, "soldiers": soldiers, "built": built_total,
		"progress": _training_progress, "walls": wall_plan.duplicate(true),
		"garrison": garrison.duplicate(true), "crew": crew.duplicate(), "ruins": ruins.duplicate(true), "ruin_seq": ruin_seq, "expansion": expansion, "peasant_built": peasant_built, "sallies": sallies, "siege": siege_ready.duplicate(), "siege_built": siege_built_total, "siege_progress": _siege_progress,
	}


func restore(state: Dictionary) -> void:
	reset()
	for resource: String in ["wood", "stone", "food"]:
		stock[resource] = maxf(0.0, float(state.get(resource, stock[resource])))
	workers = clampi(int(state.get("workers", 4)), 1, 200)
	trained_total = int(state.get("trained", 0))
	soldiers = int(state.get("soldiers", 0))
	built_total = int(state.get("built", 0))
	_training_progress = float(state.get("progress", 0.0))
	ruin_seq = int(state.get("ruin_seq", 0))
	var saved_ruins: Variant = state.get("ruins", [])
	if typeof(saved_ruins) == TYPE_ARRAY:
		for ruin_value: Variant in saved_ruins:
			if typeof(ruin_value) == TYPE_DICTIONARY and COSTS.has(String((ruin_value as Dictionary).get("type", ""))):
				var saved_ruin: Dictionary = ruin_value
				ruins.append({"seq": int(saved_ruin.get("seq", 0)), "type": String(saved_ruin["type"]), "x": float(saved_ruin.get("x", 0.0)), "y": float(saved_ruin.get("y", 0.0))})
	var saved_crew: Variant = state.get("crew", [])
	if typeof(saved_crew) == TYPE_ARRAY:
		for crew_id: Variant in saved_crew:
			crew.append(int(crew_id))
	sallies = int(state.get("sallies", 0))
	expansion = clampi(int(state.get("expansion", 0)), 0, MAX_EXPANSIONS)
	peasant_built = int(state.get("peasant_built", 0))
	siege_built_total = int(state.get("siege_built", 0))
	_siege_progress = float(state.get("siege_progress", 0.0))
	var saved_garrison: Variant = state.get("garrison", [])
	if typeof(saved_garrison) == TYPE_ARRAY:
		for value: Variant in saved_garrison:
			if typeof(value) == TYPE_DICTIONARY and (value as Dictionary).has("unit"):
				var member: Dictionary = (value as Dictionary).duplicate()
				for key: String in ["unit", "slot", "piece"]:
					member[key] = int(member.get(key, -1))
				member["role"] = String(member.get("role", "defender"))
				member["x"] = float(member.get("x", 0.0))
				member["y"] = float(member.get("y", 0.0))
				garrison.append(member)
	var saved_siege: Variant = state.get("siege", [])
	if typeof(saved_siege) == TYPE_ARRAY:
		for kind_value: Variant in saved_siege:
			if ["ram", "catapult"].has(String(kind_value)):
				siege_ready.append(String(kind_value))
	var saved_walls: Variant = state.get("walls", [])
	if typeof(saved_walls) == TYPE_ARRAY:
		for value: Variant in saved_walls:
			if typeof(value) == TYPE_DICTIONARY and (value as Dictionary).has("kind") and (value as Dictionary).has("cells"):
				var piece: Dictionary = (value as Dictionary).duplicate(true)
				for key: String in ["id", "left", "total"]:
					piece[key] = int(piece.get(key, 0))
				piece["skip"] = bool(piece.get("skip", false))
				piece["built"] = bool(piece.get("built", int(piece.get("id", -1)) >= 0))
				piece["blocked"] = piece.get("blocked", []) as Array
				wall_plan.append(piece)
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
	for piece: Dictionary in wall_plan:
		if int(piece["id"]) < 0:
			continue
		var wall_node: Raider = military_system.get_enemy(int(piece["id"]))
		if wall_node != null and int(piece["left"]) > 0:
			wall_node.build_progress = 1.0 - float(piece["left"]) / float(maxi(1, int(piece["total"])))
			wall_node.queue_redraw()
		for pair: Variant in piece["blocked"]:
			_set_blocked(Vector2i(int((pair as Array)[0]), int((pair as Array)[1])), true)
	for entry: Dictionary in structures:
		var raider: Raider = military_system.get_enemy(int(entry["id"]))
		if raider != null and int(entry["left"]) > 0:
			raider.build_progress = 1.0 - float(entry["left"]) / float(maxi(1, int(entry["total"])))
			raider.queue_redraw()


## One-line summary for the status panel.
func summary() -> String:
	return "%d peasants, wood %d, stone %d, food %d; %d buildings (%d barracks, %d towers, %d siege workshops, %d siege weapons ready); %d defenders, %d wall archers, %d peasants at work, %d ruins; wall %d/%d%s" % [
		workers, int(stock["wood"]), int(stock["stone"]), int(stock["food"]),
		structures.size(), count_of("barracks"), count_of("tower"), count_of("siege"), siege_ready.size(), defenders_count(), archers_count(), crew.size(), ruins.size(),
		walls_standing(), walls_total(), ", gate up" if gate_standing() else "",
	]


## True when a position lies outside the palisade square.
func is_outside_walls(point: Vector2, anchor: Vector2) -> bool:
	var offset: Vector2 = point - anchor
	return maxf(absf(offset.x), absf(offset.y)) > float(WALL_HALF) * 32.0


## Peasants learn where the gate is so they can work the land outside the palisade.
func _tell_gate(anchor: Vector2) -> void:
	var inner := Vector2(INF, INF)
	var outer := Vector2(INF, INF)
	var gate: Dictionary = gate_piece()
	if not gate.is_empty() and int(gate["id"]) >= 0:
		var spot := Vector2(float(gate["x"]), float(gate["y"]))
		var out: Vector2 = spot - anchor
		out = Vector2(signf(out.x), 0.0) if absf(out.x) >= absf(out.y) else Vector2(0.0, signf(out.y))
		inner = spot - out * 30.0
		outer = spot + out * 30.0
	var everyone: Array[int] = crew.duplicate()
	for member: Dictionary in garrison:
		if String(member["role"]) == "defender":
			everyone.append(int(member["unit"]))
	for id: int in everyone:
		var unit: Raider = military_system.get_enemy(id)
		if unit != null:
			unit.wall_centre = anchor
			unit.gate_inner = inner
			unit.gate_outer = outer
