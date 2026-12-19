class_name RivalLord
extends RefCounted
## A computer-controlled rival lord (Stronghold-style skirmish opponent).
## The rival keeps a fortress far across the map. Its (abstract) economy grows
## each day; every few days it turns that strength into an army that marches on
## your keep. Destroy the fortress with your soldiers to win.

const FORT_RANGE_FROM_KEEP: float = 1900.0
const ATTACK_INTERVAL_DAYS: Array[int] = [14, 11, 8]
const INCOME_PER_DAY: Array[float] = [0.6, 0.9, 1.3]
const MAX_ARMY: int = 20
## A new lord has only its household guard; armies come from barracks and levies.
const START_STRENGTH: float = 0.0
## Extra days before the first attack (on top of the attack interval).
const FIRST_ATTACK_DELAY: int = 14
## An army smaller than this stays home and waits for more men.
const MIN_ARMY: int = 3
## Every few days the rival probes with a small scouting party.
const SCOUT_EVERY_DAYS: int = 5
## Daily repairs: the fortress heals 3% of its health unless besieged.
const DAILY_REPAIR_FRACTION: float = 0.03

var military_system: MilitarySystem = null
var ending_system: EndingSystem = null
var active: bool = false
## True once a fortress was founded this game (stays true after it falls).
var started: bool = false
var fort_id: int = -1
var fort_position: Vector2 = Vector2.ZERO
var strength: float = 0.0
var days: int = 0
var next_attack_day: int = 0
var attacks_launched: int = 0
var border_raids: int = 0
## What this lord has explored: its own land plus everything its units have walked
## past. It cannot march on the keep until its scouts have found it.
var intel: FogOfWar = FogOfWar.new()
var knows_keep: bool = false
var scouted_picks: int = 0
var field_ids: Array[int] = []
## The latest attack army, so the lord can pull it back when it is losing.
var army_ids: Array[int] = []
var army_start: int = 0
var retreating: bool = false
const RETREAT_FRACTION: float = 0.34
const RETREAT_MIN_ARMY: int = 4
## Scouts sent out to explore (a subset of field_ids).
var scout_ids: Array[int] = []
## Days a lord waits for scouts before sending its army out to search anyway.
const SEARCH_PATIENCE_DAYS: int = 20
const SIGHT_FORT: int = 14
## At most this many scouts are out at once; once the keep is found they go home.
const MAX_SCOUTS: int = 2
## No scouts leave before this day: a new game starts quietly.
const FIRST_SCOUT_DAY: int = 4
const SIGHT_UNIT: int = 8
const SIGHT_SITE: int = 6
var difficulty: int = 1
## Which of the council's lords this is (0..2); picks name and personality.
var index: int = 0
## True when this lord is the only opponent (messages stay name-less).
var lone: bool = true
## Called with this lord when its stronghold falls; the council decides victory.
var fallen_callback: Callable = Callable()
## The lord's working economy and buildings (peasants, stockpile, build order).
var base := RivalBase.new()
## Soldiers the fortress's own guards add every day, with or without barracks.
const LEVY_PER_DAY: float = 0.0

const NAMES: Array[String] = ["Lord Aldric", "Lady Maren", "Lord Corvin"]
## Personalities: attack rhythm, army size, scouting and repair multipliers.
## Aldric is a warlord (frequent big attacks), Maren a raider (many small
## probes), Corvin a turtle (rare, huge armies, fast repairs).
const PERSONALITIES: Array[Dictionary] = [
	{"label": "warlord", "interval": 0.85, "army": 1.15, "scout": 1.0, "repair": 1.0, "towers": 2, "barracks": 3, "sally": 0.5},
	{"label": "raider", "interval": 0.9, "army": 0.8, "scout": 0.5, "repair": 1.0, "towers": 1, "barracks": 2, "sally": 0.4},
	{"label": "turtle", "interval": 1.3, "army": 1.5, "scout": 2.0, "repair": 2.0, "towers": 5, "barracks": 2, "sally": 1.3},
]
## Every 25 days the lord's troops get tougher (best 3 tiers: +20% health each).
const TIER_DAYS: int = 25
const MAX_TIER: int = 3


func setup(military: MilitarySystem, ending: EndingSystem) -> void:
	military_system = military
	ending_system = ending
	military_system.enemy_killed.connect(_on_enemy_killed)
	base.military_system = military
	base.sally_started.connect(func() -> void:
		EventBus.notify(("Rival defenders sally out of the gate!" if lone else lord_name() + "'s defenders sally out of the gate!"), GameEnums.NotificationKind.ERROR))
	base.expanded.connect(func(_level: int) -> void:
		EventBus.notify((lord_name() + " is expanding its settlement."), GameEnums.NotificationKind.WARNING))


## Callable(position) -> bool telling whether a building fits at a world position.
func set_site_check(check: Callable) -> void:
	base.site_check = check


## Callable(cell, solid) that blocks or frees a navigation cell for walls.
func set_block_callback(callback: Callable) -> void:
	base.block_callback = callback


func reset() -> void:
	active = false
	started = false
	fort_id = -1
	strength = 0.0
	days = 0
	next_attack_day = 0
	attacks_launched = 0
	knows_keep = false
	field_ids.clear()
	army_ids.clear()
	army_start = 0
	retreating = false
	scout_ids.clear()
	intel.render = false
	intel.reset()
	base.reset()


## Founds the rival fortress at `position`. Returns false when it could not be placed.
func start(position: Vector2, level: int, lord_index: int = 0, only_lord: bool = true) -> bool:
	reset()
	index = clampi(lord_index, 0, NAMES.size() - 1)
	lone = only_lord
	difficulty = clampi(level, 0, ATTACK_INTERVAL_DAYS.size() - 1)
	fort_position = position
	fort_id = military_system.spawn_fort(position)
	if fort_id < 0:
		return false
	active = true
	started = true
	strength = START_STRENGTH
	next_attack_day = attack_interval() + FIRST_ATTACK_DELAY
	ending_system.rival_mode = true
	_explore()
	return true


func lord_name() -> String:
	return NAMES[index]


func profile() -> Dictionary:
	return PERSONALITIES[index]


## Days between attacks for this lord's personality (never under 5).
func attack_interval() -> int:
	return maxi(5, int(round(float(ATTACK_INTERVAL_DAYS[difficulty]) * float(profile()["interval"]))))


func tier() -> int:
	return mini(MAX_TIER, days / TIER_DAYS)


func _toughen(ids: Array[int]) -> void:
	var factor: float = 1.0 + 0.2 * float(tier())
	if factor <= 1.0:
		return
	for id: int in ids:
		var unit: Raider = military_system.get_enemy(id)
		if unit != null:
			unit.max_health *= factor
			unit.health = unit.max_health


var _tick_clock: float = 0.0


## Real-time upkeep: once a second the defenders react to your soldiers.
func on_tick(step: float) -> void:
	if not active or not fort_alive():
		return
	_tick_clock += step
	if _tick_clock < 1.0:
		return
	base.update_rebuild(_tick_clock, fort_position)
	_explore()
	base.update_posture(fort_position, _tick_clock, float(profile()["sally"]), tier())
	_tick_clock = 0.0


## The lord's own eyes: fortress, buildings, peasants, garrison and units in the field.
func _explore() -> void:
	if intel.size != military_system.grid.size:
		intel.setup(military_system.grid.size, military_system.grid.cell_size)
		intel.render = false
	var sources: Array = [[fort_position, SIGHT_FORT]]
	for entry: Dictionary in base.structures:
		sources.append([Vector2(float(entry["x"]), float(entry["y"])), SIGHT_SITE])
	for id: int in base.crew:
		var unit: Raider = military_system.get_enemy(id)
		if unit != null:
			sources.append([unit.position, SIGHT_UNIT])
	var alive: Array[int] = []
	for id: int in field_ids:
		var unit: Raider = military_system.get_enemy(id)
		if unit != null:
			alive.append(id)
			sources.append([unit.position, SIGHT_UNIT])
	field_ids = alive
	_review_army()
	intel.update(sources)
	check_keep_known()
	_steer_scouts()


## Men who march away are gone from the barracks (they are not free to replace).
func _spend_soldiers(count: int) -> void:
	strength = maxf(0.0, strength - float(count))
	base.soldiers = maxi(0, base.soldiers - count)


func check_keep_known() -> void:
	if not knows_keep and intel.is_explored_at(military_system.get_keep_position()):
		knows_keep = true


## Scouts head for the nearest unexplored ground, leaning toward where the keep
## probably is. Once the keep is found they stop exploring and probe it.
func _steer_scouts() -> void:
	var alive: Array[int] = []
	for id: int in scout_ids:
		var unit: Raider = military_system.get_enemy(id)
		if unit == null:
			continue
		alive.append(id)
		if knows_keep:
			# The keep is found: report home instead of staying to fight alone.
			var home_gate: Vector2 = base.exit_point(fort_position)
			if unit.position.distance_to(home_gate) < 90.0:
				military_system.discard_enemy(id)
				alive.erase(id)
				continue
			unit.scout_goal = home_gate
			continue
		var goal: Vector2 = unit.scout_goal
		if not is_finite(goal.x) or unit.position.distance_to(goal) < 70.0 or intel.is_explored_at(goal):
			unit.scout_goal = pick_frontier(unit.position)
	scout_ids = alive


## An unexplored, walkable spot for a scout at `from`: near the scout, far from home,
## and biased toward the player's side of the map.
func pick_frontier(from: Vector2) -> Vector2:
	var keep: Vector2 = military_system.get_keep_position()
	var bounds: Rect2 = military_system.grid.world_bounds()
	var best := keep
	var best_score: float = INF
	for i: int in range(48):
		var angle: float = float(i) * 2.399963 + float(scouted_picks) * 0.7
		var reach: float = 260.0 + 70.0 * float(i % 12)
		var spot: Vector2 = from + Vector2.from_angle(angle) * reach
		spot = Vector2(clampf(spot.x, bounds.position.x + 64.0, bounds.end.x - 64.0), clampf(spot.y, bounds.position.y + 64.0, bounds.end.y - 64.0))
		if intel.is_explored_at(spot) or not military_system.is_passable(spot):
			continue
		var score: float = spot.distance_to(keep) + 0.35 * spot.distance_to(from)
		if score < best_score:
			best_score = score
			best = spot
	scouted_picks += 1
	return best


func _scouts_alive() -> int:
	var total: int = 0
	for id: int in scout_ids:
		if military_system.get_enemy(id) != null:
			total += 1
	return total


func _scouts_out() -> bool:
	for id: int in field_ids:
		if military_system.get_enemy(id) != null:
			return true
	return false


func fort_alive() -> bool:
	return active and military_system.enemies.has(fort_id)


func days_until_attack() -> int:
	return maxi(0, next_attack_day - days)


## Number of fighters the next attack would contain.
func planned_army() -> int:
	return clampi(int(strength * minf(1.0, float(profile()["army"]))), 0, MAX_ARMY)


func on_day_passed(_day: Variant = 0, _season: Variant = "", _year: Variant = 0) -> void:
	if not active or not fort_alive():
		return
	days += 1
	strength += LEVY_PER_DAY
	strength += float(base.on_day(days, fort_position, index, int(profile()["towers"]), int(profile()["barracks"]), INCOME_PER_DAY[difficulty], tier()))
	repair_fort()
	if days >= next_attack_day:
		if knows_keep or days >= next_attack_day + SEARCH_PATIENCE_DAYS:
			if planned_army() >= MIN_ARMY or (days >= next_attack_day + SEARCH_PATIENCE_DAYS and planned_army() >= 1):
				launch_attack()
		elif not _scouts_out():
			send_scouts()
	elif days % maxi(2, int(round(float(SCOUT_EVERY_DAYS) * float(profile()["scout"])))) == 0 and days < next_attack_day - 1 \
			and days >= FIRST_SCOUT_DAY and not knows_keep and _scouts_alive() < MAX_SCOUTS:
		send_scouts()


## Health of the fortress as 0..1 (0 when it is gone).
func fort_health_ratio() -> float:
	var fort: Raider = military_system.get_enemy(fort_id) if fort_id >= 0 else null
	return clampf(fort.health / maxf(1.0, fort.max_health), 0.0, 1.0) if fort != null else 0.0


## Daily repair, skipped while player soldiers stand near the walls.
func repair_fort() -> void:
	var fort: Raider = military_system.get_enemy(fort_id)
	if fort == null or fort.health >= fort.max_health:
		return
	if military_system.soldier_near(fort.position, 400.0):
		return
	fort.health = minf(fort.max_health, fort.health + fort.max_health * DAILY_REPAIR_FRACTION * float(profile()["repair"]))
	fort.queue_redraw()


## One or two raiders that probe the defences (more on harder levels).
func send_scouts() -> Array[int]:
	# A scout is a villager sent out to look around: he leaves the working population.
	if base.workers <= RivalBase.MIN_SCOUT_WORKERS:
		return []
	base.workers -= 1
	var toward_keep: Vector2 = (military_system.get_keep_position() - fort_position).normalized()
	var spawned: Array[int] = military_system.spawn_raid_from(base.exit_point(fort_position), 1, toward_keep.angle(), 0)
	_toughen(spawned)
	field_ids.append_array(spawned)
	scout_ids.append_array(spawned)
	EventBus.notify("Rival scouts have been seen approaching." if lone else "%s's scouts have been seen approaching." % lord_name(), GameEnums.NotificationKind.WARNING)
	return spawned


## Archers in an attack of `count`: none at first, a quarter later, and half
## in every third attack (the rival's elite assaults).
func archers_for_attack(count: int) -> int:
	if attacks_launched < 1:
		return 0
	return count / 2 if attacks_launched % 3 == 2 else count / 4


## Sends an army from the fortress toward the player's keep. Returns the ids.
func launch_attack() -> Array[int]:
	var count: int = planned_army()
	if count <= 0:
		return []
	var archers: int = archers_for_attack(count)
	var toward_keep: Vector2 = (military_system.get_keep_position() - fort_position).normalized()
	var spawned: Array[int] = military_system.spawn_raid_from(base.exit_point(fort_position), count, toward_keep.angle(), archers)
	_toughen(spawned)
	field_ids.append_array(spawned)
	army_ids = spawned.duplicate()
	army_start = spawned.size()
	retreating = false
	var siege: Array[int] = _launch_siege(toward_keep.angle())
	attacks_launched += 1
	_spend_soldiers(count)
	next_attack_day = days + attack_interval()
	if not siege.is_empty():
		EventBus.notify("%s siege weapons roll out with the army!" % ("Rival" if lone else lord_name() + "'s"), GameEnums.NotificationKind.ERROR)
	EventBus.notify(("The rival lord sends an army of %d against you!" if lone else lord_name() + " sends an army of %d against you!") % spawned.size(), GameEnums.NotificationKind.ERROR)
	return spawned


## A sensible lord does not feed a beaten army to your walls: when fewer than a third of
## the attackers are left, the survivors fall back to the fortress and rejoin the barracks.
func _review_army() -> void:
	if army_ids.is_empty():
		return
	var alive: Array[int] = []
	for id: int in army_ids:
		if military_system.get_enemy(id) != null:
			alive.append(id)
	army_ids = alive
	if alive.is_empty():
		retreating = false
		return
	if not retreating:
		if army_start >= RETREAT_MIN_ARMY and float(alive.size()) <= float(army_start) * RETREAT_FRACTION:
			retreating = true
			for id: int in alive:
				military_system.get_enemy(id).scout_goal = fort_position
			EventBus.notify("%s's battered army falls back!" % ("The rival" if lone else lord_name()), GameEnums.NotificationKind.SUCCESS)
		return
	for id: int in alive:
		var unit: Raider = military_system.get_enemy(id)
		if unit.position.distance_to(fort_position) < 70.0:
			military_system.dismiss_enemy(id)
			base.soldiers += 1
			strength += 1.0
			army_ids.erase(id)
	if army_ids.is_empty():
		retreating = false


## Ids of this lord's finished farms and woodcutters standing outside its palisade.
func outlying_ids() -> Array[int]:
	var ids: Array[int] = []
	if not active:
		return ids
	for entry: Dictionary in base.structures:
		if RivalBase.OUTLYING.has(String(entry["type"])) and int(entry["id"]) >= 0 and int(entry["left"]) <= 0 \
				and base.is_outside_walls(Vector2(float(entry["x"]), float(entry["y"])), fort_position):
			ids.append(int(entry["id"]))
	return ids


## A small party that sets out to burn `targets` (another lord's outlying buildings).
func launch_border_raid(targets: Array[int], victim_name: String) -> Array[int]:
	var count: int = mini(clampi(2 + tier() + int(strength / 6.0), 2, 6), int(strength))
	if count < 2:
		return []
	var anchor: Vector2 = military_system.get_enemy(targets[0]).position if military_system.get_enemy(targets[0]) != null else fort_position
	var spawned: Array[int] = military_system.spawn_raid_from(base.exit_point(fort_position), count, (anchor - fort_position).angle(), 0)
	_toughen(spawned)
	for id: int in spawned:
		var unit: Raider = military_system.get_enemy(id)
		if unit != null:
			unit.strike_ids = targets.duplicate()
			unit.strike_from = fort_position
	_spend_soldiers(count)
	border_raids += 1
	EventBus.notify("%s's raiders are burning %s's outlying farms!" % [lord_name(), victim_name], GameEnums.NotificationKind.WARNING)
	return spawned


## Rams and catapults that left the workshop go with the attack (at most 1 plus the tier).
func _launch_siege(direction: float) -> Array[int]:
	var ids: Array[int] = []
	var kinds: Array[String] = base.take_siege(1 + tier())
	for i: int in range(kinds.size()):
		var at: Vector2 = base.exit_point(fort_position) + Vector2.from_angle(direction + 0.35 * float(i + 1)) * 120.0
		var id: int = military_system.spawn_raider(at, -1, -1.0, kinds[i])
		if id > 0:
			ids.append(id)
	_toughen(ids)
	return ids


func _on_enemy_killed(enemy_id: int) -> void:
	if active and base.is_peasant(enemy_id):
		base.on_peasant_killed(enemy_id)
		return
	if active and base.has_structure(enemy_id):
		var type: String = base.lose(enemy_id)
		if ["wall", "wallv"].has(type):
			return
		if type == "gatev":
			type = "gate"
		var owner_name: String = "The rival" if lone else lord_name()
		EventBus.notify("%s's %s was destroyed!" % [owner_name, type] if not lone else "A rival %s was destroyed!" % type, GameEnums.NotificationKind.SUCCESS)
		return
	if not active or enemy_id != fort_id:
		return
	active = false
	base.dismantle()
	if fallen_callback.is_valid():
		fallen_callback.call(self)
		return
	EventBus.notify("The rival stronghold has fallen! You have won the skirmish.", GameEnums.NotificationKind.SUCCESS)
	ending_system.declare_victory()


func serialize() -> Dictionary:
	return {
		"active": active, "fort_id": fort_id, "x": fort_position.x, "y": fort_position.y,
		"strength": strength, "days": days, "next_attack_day": next_attack_day,
		"attacks": attacks_launched, "difficulty": difficulty, "index": index, "lone": lone, "started": started,
		"base": base.serialize(), "intel": intel.serialize(), "knows_keep": knows_keep, "scouts": scout_ids.duplicate(), "field": field_ids.duplicate(),
		"army": army_ids.duplicate(), "army_start": army_start, "retreating": retreating,
	}


func restore(state: Dictionary) -> void:
	reset()
	active = bool(state.get("active", false))
	started = active or bool(state.get("started", false))
	fort_id = int(state.get("fort_id", -1))
	fort_position = Vector2(float(state.get("x", 0.0)), float(state.get("y", 0.0)))
	strength = float(state.get("strength", 0.0))
	days = int(state.get("days", 0))
	next_attack_day = int(state.get("next_attack_day", 0))
	attacks_launched = int(state.get("attacks", 0))
	difficulty = clampi(int(state.get("difficulty", 1)), 0, ATTACK_INTERVAL_DAYS.size() - 1)
	index = clampi(int(state.get("index", 0)), 0, NAMES.size() - 1)
	lone = bool(state.get("lone", true))
	knows_keep = bool(state.get("knows_keep", true))
	for key: String in ["scouts", "field"]:
		var saved_ids: Variant = state.get(key, [])
		if typeof(saved_ids) == TYPE_ARRAY:
			for saved_id: Variant in saved_ids:
				(scout_ids if key == "scouts" else field_ids).append(int(saved_id))
	var saved_army: Variant = state.get("army", [])
	if typeof(saved_army) == TYPE_ARRAY:
		for saved_id: Variant in saved_army:
			army_ids.append(int(saved_id))
	army_start = int(state.get("army_start", army_ids.size()))
	retreating = bool(state.get("retreating", false))
	var saved_intel: Variant = state.get("intel", null)
	if typeof(saved_intel) == TYPE_DICTIONARY and military_system != null and military_system.grid != null:
		intel.setup(military_system.grid.size, military_system.grid.cell_size)
		intel.render = false
		intel.restore(saved_intel)
	var saved_base: Variant = state.get("base", {})
	if typeof(saved_base) == TYPE_DICTIONARY:
		base.restore(saved_base)
		base.refresh_nodes()
	if ending_system != null and active:
		ending_system.rival_mode = true
