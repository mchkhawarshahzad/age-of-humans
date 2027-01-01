class_name RivalLord
extends RefCounted
## A computer-controlled rival lord (Stronghold-style skirmish opponent).
## The rival keeps a fortress far across the map. Its (abstract) economy grows
## each day; every few days it turns that strength into an army that marches on
## your keep. Destroy the fortress with your soldiers to win.

const FORT_RANGE_FROM_KEEP: float = 1900.0
const ATTACK_INTERVAL_DAYS: Array[int] = [14, 11, 8]
## Base income points a day; the skill level and personality scale it.
const INCOME_BASE: float = 0.9
## Strength points one attack may spend at most (about MAX_ARMY average soldiers).
const MAX_POINTS: float = 32.0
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
## `() -> int`: how many soldiers the player fields (set by the council); empty = assume parity.
var player_soldiers_probe: Callable = Callable()
var next_attack_day: int = 0
## Naval war: set by the council; called with (lord index, skill level, personality, points) and
## returns the points spent (0 when no fleet could sail).
var naval_launch: Callable = Callable()
## Set by the council: returns true while a treaty forbids this lord to attack you.
var peace_probe: Callable = Callable()
## Called with (lord index, weariness) when an army of this lord was beaten.
var loss_callback: Callable = Callable()
var shipyard: bool = false
## A forward camp: raiders gather and set out from it, and it sends out a trickle of reinforcements.
var camp_id: int = -1
var camp_pos: Vector2 = Vector2.ZERO
var camp_until: int = 0
var camp_next_day: int = 0
var camps_built: int = 0
var camp_reinforced: int = 0
const CAMP_FIRST_DAY: int = 22
const CAMP_DAYS: int = 10
const CAMP_COST: float = 4.0
const CAMP_MIN_STRENGTH: float = 8.0
const CAMP_REINFORCE_EVERY: int = 2
const CAMP_MAX_REINFORCEMENTS: int = 6
const CAMP_PERSONALITIES: Array[String] = ["aggressive", "expansionist", "tactical", "siege_master", "opportunist"]
var fleet_next_day: int = 0
var fleets_sent: int = 0
const FLEET_FIRST_DAY: int = 18
const YARD_WOOD: float = 60.0
const YARD_STONE: float = 20.0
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
## Skill level (AiProfile.LEVEL_NAMES) and personality id: how it thinks and what it likes.
var ai_level: int = 2
var personality_id: String = "balanced"
## Picks sides, troops and timing from what it knows of your defences, and remembers the outcome.
var planner := AttackPlanner.new()
## Runs the attack groups once they are out (staging, retreat, regroup).
var commander := AttackCommander.new()
## Seconds-based decision text of the last attack, for the status panel.
var last_plan: String = ""
## Which of the council's lords this is (0..2); picks name and personality.
var index: int = 0
## True when this lord is the only opponent (messages stay name-less).
var lone: bool = true
## Called with this lord when its stronghold falls; the council decides victory.
var fallen_callback: Callable = Callable()
## The lord's working economy and buildings (peasants, stockpile, build order).
var base := RivalBase.new()
## This lord's civilization (look, bonus and way of playing) and its research. Both follow the same
## rules as the player's: technologies take in-game days, and civilization stages follow the lord's days.
var civ: String = ""
var research := ResearchSystem.new()


func _init() -> void:
	research.time_based = false
## Soldiers the fortress's own guards add every day, with or without barracks.
const LEVY_PER_DAY: float = 0.0

const NAMES: Array[String] = ["Lord Aldric", "Lady Maren", "Lord Corvin"]
## Every 25 days the lord's troops get tougher (best 3 tiers: +20% health each).
const TIER_DAYS: int = 25
const MAX_TIER: int = 3


func setup(military: MilitarySystem, ending: EndingSystem) -> void:
	research.setup(null)
	research.age_check = Callable(self, "stage")
	research.afford = Callable(base, "can_pay_tech")
	research.charge = Callable(base, "pay_tech")
	military_system = military
	ending_system = ending
	military_system.enemy_killed.connect(_on_enemy_killed)
	base.military_system = military
	commander.setup(military, planner)
	commander.on_home = Callable(self, "_unit_home")
	commander.group_retreated.connect(func(_sector: int, sent: int, left: int) -> void:
		EventBus.notify(Tx.t("%s: the battered army falls back (%d of %d left)!") % [_who(), left, sent], GameEnums.NotificationKind.SUCCESS))
	commander.group_ended.connect(func(_sector: int, sent: int, left: int) -> void:
		if sent >= 3 and loss_callback.is_valid():
			loss_callback.call(index, clampf(1.0 - float(left) / float(sent), 0.0, 1.0) * 1.6))
	base.sally_started.connect(func() -> void:
		EventBus.notify(Tx.t("%s: defenders sally out of the gate!") % _who(), GameEnums.NotificationKind.ERROR))
	base.expanded.connect(func(_level: int) -> void:
		EventBus.notify(Tx.t("%s is expanding its settlement.") % lord_name(), GameEnums.NotificationKind.WARNING))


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
	shipyard = false
	camp_id = -1
	camps_built = 0
	camp_reinforced = 0
	camp_next_day = 0
	fleet_next_day = 0
	fleets_sent = 0
	attacks_launched = 0
	knows_keep = false
	field_ids.clear()
	army_ids.clear()
	army_start = 0
	retreating = false
	last_plan = ""
	planner.reset()
	commander.reset()
	scout_ids.clear()
	intel.render = false
	intel.reset()
	base.reset()
	research.reset()


## Founds the rival fortress at `position`. Returns false when it could not be placed.
func start(position: Vector2, level: int, lord_index: int = 0, only_lord: bool = true, skill_level: int = -1, personality: String = "") -> bool:
	reset()
	index = clampi(lord_index, 0, NAMES.size() - 1)
	lone = only_lord
	difficulty = clampi(level, 0, ATTACK_INTERVAL_DAYS.size() - 1)
	ai_level = skill_level if skill_level >= 0 else AiProfile.level_for_legacy(difficulty)
	ai_level = clampi(ai_level, 0, AiProfile.level_count() - 1)
	personality_id = personality if personality != "" else AiProfile.default_for_slot(index)
	planner.set_profile(ai_level, personality_id)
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
	return AiProfile.personality(personality_id)


func set_personality(id: String) -> void:
	personality_id = id
	planner.set_profile(ai_level, id)


func skill() -> Dictionary:
	return AiProfile.level(ai_level)


func personality_label() -> String:
	return String(profile()["label"])


## Used by the commander when a retreating soldier walks back into the fortress.
func _unit_home(unit: Raider) -> void:
	base.soldiers += 1
	strength += UnitRoles.cost_of(unit.role if unit.role != "" else UnitRoles.default_role(unit.kind))


## Days between attacks for this lord's personality (never under 5).
func attack_interval() -> int:
	# An aggressive civilization strikes more often, a cautious one waits longer.
	var pace: float = float(civ_plan().get("aggression", 1.0))
	return maxi(5, int(round(11.0 * float(skill()["interval"]) * float(profile()["interval"]) / maxf(0.5, pace))))


func tier() -> int:
		return mini(MAX_TIER, days / TIER_DAYS)


## The architecture stage of this lord's buildings (0..4): the same stage ladder as the player's ages.
func stage() -> int:
	return Civilizations.stage_for_day(days)


func civ_plan() -> Dictionary:
	return Civilizations.ai_plan(civ)


## Picks the next technology from the civilization's research order (then any that is open) and
## starts it when it can be paid; called once a day.
func _research_day() -> void:
	research.on_day_passed(days, "", 0)
	if research.current_id != "":
		return
	var order: Array = civ_plan().get("research_order", []) as Array
	var candidates: Array[String] = []
	for id: Variant in order:
		candidates.append(String(id))
	for tech: Dictionary in research.technologies:
		candidates.append(String(tech["id"]))
	# Research waits until the lord has a working base, so it never starves construction.
	if days < 12 or base.structures.size() < 6:
		return
	# Utility choice: score every technology that could start now by the lord's current pressures
	# (outmatched, hungry, raided, or at peace) with the civilization's plan as a bonus.
	var open_techs: Array = []
	for tech: Dictionary in research.technologies:
		if research.can_start(String(tech["id"]))["ok"]:
			open_techs.append(tech)
	if open_techs.is_empty():
		return
	var mine: int = army_ids.size() + field_ids.size()
	var theirs: int = int(player_soldiers_probe.call()) if player_soldiers_probe.is_valid() else mine
	var pressure: Dictionary = UtilityAi.pressures(mine, theirs, 6.0, false, days_until_attack() <= 2)
	var pick: String = UtilityAi.best(open_techs, func(tech: Dictionary) -> float:
		return UtilityAi.tech_score(tech, pressure, order.find(String(tech["id"]))))
	if pick != "":
		research.start(pick)


func _toughen(ids: Array[int]) -> void:
	var factor: float = 1.0 + 0.2 * float(tier()) + 0.03 * float(research.completed.size())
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
	commander.on_tick(step, days)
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
func _spend_soldiers(count: int, points: float = -1.0) -> void:
	strength = maxf(0.0, strength - (float(count) if points < 0.0 else points))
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
	_research_day()
	base.civ_plan = civ_plan()
	var wanted_towers: int = int(round(float(profile()["towers"]) * float(civ_plan().get("tower_ratio", 1.0))))
	strength += float(base.on_day(days, fort_position, index, wanted_towers, int(profile()["barracks"]), INCOME_BASE * float(skill()["economy"]) * float(profile()["economy"]), tier()))
	repair_fort()
	planner.on_day()
	_maybe_send_fleet()
	_camp_day()
	if days >= next_attack_day:
		if knows_keep or days >= next_attack_day + SEARCH_PATIENCE_DAYS:
			if _worth_attacking():
				launch_attack()
		elif not _scouts_out():
			send_scouts()
	elif days % maxi(2, int(round(float(SCOUT_EVERY_DAYS) * float(profile()["scout"])))) == 0 and days < next_attack_day - 1 \
			and days >= FIRST_SCOUT_DAY and not knows_keep and _scouts_alive() < MAX_SCOUTS:
		send_scouts()


## Builds a shipyard (from its own stock) and sends a fleet against your harbour now and then.
## How messages name this lord: "The rival" in a single-rival game.
func _who() -> String:
	return Tx.t("The rival") if lone else lord_name()


func camp_alive() -> bool:
	return camp_id >= 0 and military_system.get_enemy(camp_id) != null


## Sets up, feeds and packs up the forward camp.
func _camp_day() -> void:
	if camp_id >= 0 and not camp_alive():
		camp_id = -1
	if camp_alive():
		if days >= camp_until or at_peace():
			military_system.dismiss_enemy(camp_id)
			camp_id = -1
			camp_next_day = days + 8
			EventBus.notify(Tx.t("%s breaks up its camp.") % _who(), GameEnums.NotificationKind.INFO)
			return
		if days % CAMP_REINFORCE_EVERY == 0 and camp_reinforced < CAMP_MAX_REINFORCEMENTS * (camps_built):
			_reinforce_from_camp()
		return
	if ai_level < 2 or days < CAMP_FIRST_DAY or days < camp_next_day or strength < CAMP_MIN_STRENGTH or at_peace() or not knows_keep:
		return
	if not (CAMP_PERSONALITIES.has(personality_id) or ai_level >= 4):
		return
	_build_camp()


func _build_camp() -> bool:
	var map: DefenceMap = DefenceMap.assess(military_system)
	var rng := RandomNumberGenerator.new()
	rng.seed = days * 977 + index * 31
	var sectors: Array[int] = planner.choose_sectors(map, fort_position, 1, rng)
	if sectors.is_empty():
		return false
	var wanted: Vector2 = map.keep + Vector2.from_angle(DefenceMap.angle_of(sectors[0])) * AttackPlanner.STAGE_RADIUS * 1.3
	var site: Vector2 = commander.passable_near(wanted, fort_position)
	var id: int = military_system.spawn_structure("camp", site)
	if id < 0:
		return false
	camp_id = id
	camp_pos = site
	camp_until = days + CAMP_DAYS
	camps_built += 1
	if military_system.fog != null:
		military_system.fog.mark_explored(site, 9)
	camp_next_day = days + CAMP_DAYS + 12
	strength = maxf(0.0, strength - CAMP_COST)
	camp_reinforced = (camps_built - 1) * CAMP_MAX_REINFORCEMENTS
	var direction: String = ""
	var offset: Vector2 = site - map.keep
	if absf(offset.x) > absf(offset.y):
		direction = Tx.compass("east" if offset.x > 0.0 else "west")
	else:
		direction = Tx.compass("south" if offset.y > 0.0 else "north")
	EventBus.notify(Tx.t("%s pitches a camp to the %s of your keep. Destroy it before it fills with soldiers!") % [_who(), direction], GameEnums.NotificationKind.WARNING)
	return true


func _reinforce_from_camp() -> void:
	var available: Array[String] = UnitRoles.available(days, tier(), base.count_of("barracks"))
	if available.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = days * 1237 + index
	var map: DefenceMap = DefenceMap.assess(military_system)
	var weights: Dictionary = planner.role_weights(map, available)
	var picks: Array[String] = []
	for role: String in available:
		if UnitRoles.cost_of(role) <= strength and float(weights.get(role, 0.0)) > 0.0:
			picks.append(role)
	if picks.is_empty():
		return
	var role: String = picks[rng.randi() % picks.size()]
	var id: int = military_system.spawn_role(camp_pos + Vector2.from_angle(rng.randf() * TAU) * 60.0, role)
	if id > 0:
		strength = maxf(0.0, strength - UnitRoles.cost_of(role))
		camp_reinforced += 1
		field_ids.append(id)
		_toughen([id])


func _maybe_send_fleet() -> void:
	if not naval_launch.is_valid() or days < FLEET_FIRST_DAY or days < fleet_next_day or at_peace():
		return
	var navy: float = float(profile().get("navy", 1.0))
	if not shipyard:
		if float(base.stock.get("wood", 0.0)) < YARD_WOOD or float(base.stock.get("stone", 0.0)) < YARD_STONE:
			return
		base.stock["wood"] = float(base.stock["wood"]) - YARD_WOOD
		base.stock["stone"] = float(base.stock["stone"]) - YARD_STONE
		shipyard = true
	var points: float = minf(strength * 0.6 * minf(navy, 2.0), 18.0)
	var spent: float = float(naval_launch.call(index, ai_level, profile(), points))
	var wait: float = float(attack_interval()) * (1.2 if navy > 1.5 else 2.0)
	if spent > 0.0:
		strength = maxf(0.0, strength - spent)
		fleets_sent += 1
	fleet_next_day = days + maxi(6, int(round(wait / minf(navy, 2.0)))) if spent > 0.0 else days + 3


## Strength points an attack could spend now.
func attack_points() -> float:
	return minf(strength * minf(1.5, float(profile()["army"])), MAX_POINTS)


## The decision to march: enough force for what it has learned of your defences (or it has waited long
## enough), and not while another army of its own is still out (except at Expert and above).
func at_peace() -> bool:
	return peace_probe.is_valid() and bool(peace_probe.call(index))


## A treaty: armies and ships in the field turn for home.
func recall_forces() -> void:
	commander.recall_all()
	next_attack_day = maxi(next_attack_day, days + 3)


func _worth_attacking() -> bool:
	if at_peace():
		return false
	if commander.is_active() and ai_level < 4:
		return false
	var waited: int = days - next_attack_day
	if not knows_keep:
		return waited >= SEARCH_PATIENCE_DAYS and planned_army() >= 1
	var map: DefenceMap = DefenceMap.assess(military_system)
	return planner.ready(attack_points(), map, float(MIN_ARMY), waited, military_system.get_enemy_count() > 0)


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
	EventBus.notify(Tx.t("%s: scouts have been seen approaching.") % _who(), GameEnums.NotificationKind.WARNING)
	return spawned


## Sends an army from the fortress toward the player's keep. The planner picks the side and the
## troops from what the lord knows of your defences. Returns the ids.
func launch_attack() -> Array[int]:
	var points: float = attack_points()
	if points < 1.0:
		return []
	var map: DefenceMap = DefenceMap.assess(military_system)
	var origin: Vector2 = camp_pos if camp_alive() else base.exit_point(fort_position)
	var barracks: int = base.count_of("barracks")
	var available: Array[String] = UnitRoles.available(days, tier(), barracks)
	if ai_level < 2:
		# The gentle levels field the basic troops only.
		available = available.filter(func(role: String) -> bool: return [UnitRoles.MILITIA, UnitRoles.ARCHER, UnitRoles.SPEARMAN].has(role))
	var plan: Dictionary = planner.plan(map, origin, points, available, days * 131 + attacks_launched * 17 + index * 7 + 1)
	var spawned: Array[int] = commander.launch(plan, origin, Callable(self, "_toughen"))
	if spawned.is_empty():
		return []
	last_plan = String(plan["reason"])
	field_ids.append_array(spawned)
	army_ids = commander.all_ids()
	army_start = spawned.size()
	retreating = false
	var toward: float = (military_system.get_keep_position() - fort_position).angle()
	var siege: Array[int] = _launch_siege(toward)
	attacks_launched += 1
	_spend_soldiers(spawned.size(), AttackPlanner.power_of(plan["composition"] as Dictionary))
	next_attack_day = days + attack_interval()
	if not siege.is_empty():
		EventBus.notify(Tx.t("%s: siege weapons roll out with the army!") % _who(), GameEnums.NotificationKind.ERROR)
	var groups: int = (plan["groups"] as Array).size()
	var extra: String = "" if groups < 2 else " in %d groups from different sides" % groups
	EventBus.notify(Tx.t("%s sends an army of %d against you%s!") % [_who(), spawned.size(), extra], GameEnums.NotificationKind.ERROR)
	return spawned


## Keeps the compatibility fields in step with the commander (retreating, who is out).
func _review_army() -> void:
	army_ids = commander.all_ids()
	retreating = commander.any_retreating()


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
	EventBus.notify(Tx.t("%s: raiders are burning the outlying farms of %s!") % [lord_name(), victim_name], GameEnums.NotificationKind.WARNING)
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
	if camp_id >= 0 and enemy_id == camp_id:
		camp_id = -1
		camp_next_day = days + 10
		EventBus.notify(Tx.t("%s: the camp was destroyed!") % _who(), GameEnums.NotificationKind.SUCCESS)
		return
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
		EventBus.notify(Tx.t("%s: %s destroyed!") % [owner_name, type] if not lone else Tx.t("A rival %s was destroyed!") % type, GameEnums.NotificationKind.SUCCESS)
		return
	if not active or enemy_id != fort_id:
		return
	active = false
	base.dismantle()
	if fallen_callback.is_valid():
		fallen_callback.call(self)
		return
	EventBus.notify(Tx.t("The rival stronghold has fallen! You have won the skirmish."), GameEnums.NotificationKind.SUCCESS)
	ending_system.declare_victory()


func serialize() -> Dictionary:
	return {
		"active": active, "fort_id": fort_id, "x": fort_position.x, "y": fort_position.y,
		"strength": strength, "days": days, "next_attack_day": next_attack_day,
		"attacks": attacks_launched, "difficulty": difficulty, "index": index, "lone": lone, "started": started,
		"base": base.serialize(), "intel": intel.serialize(), "knows_keep": knows_keep, "scouts": scout_ids.duplicate(), "field": field_ids.duplicate(),
		"army": army_ids.duplicate(), "army_start": army_start, "retreating": retreating,
		"ai_level": ai_level, "yard": shipyard, "camp": camp_id, "cx": camp_pos.x, "cy": camp_pos.y, "camp_until": camp_until, "camp_next": camp_next_day, "camps": camps_built, "camp_men": camp_reinforced, "fleet_next": fleet_next_day, "fleets": fleets_sent, "civ": civ, "research": research.serialize(), "personality": personality_id, "planner": planner.serialize(), "commander": commander.serialize(), "plan": last_plan,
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
	civ = String(state.get("civ", civ))
	if state.has("research"):
		research.restore(state["research"] as Dictionary)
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
	shipyard = bool(state.get("yard", false))
	camp_id = int(state.get("camp", -1))
	camp_pos = Vector2(float(state.get("cx", 0.0)), float(state.get("cy", 0.0)))
	camp_until = int(state.get("camp_until", 0))
	camp_next_day = int(state.get("camp_next", 0))
	camps_built = int(state.get("camps", 0))
	camp_reinforced = int(state.get("camp_men", 0))
	fleet_next_day = int(state.get("fleet_next", 0))
	fleets_sent = int(state.get("fleets", 0))
	ai_level = clampi(int(state.get("ai_level", AiProfile.level_for_legacy(difficulty))), 0, AiProfile.level_count() - 1)
	personality_id = String(state.get("personality", AiProfile.default_for_slot(index)))
	planner.set_profile(ai_level, personality_id)
	if typeof(state.get("planner", null)) == TYPE_DICTIONARY:
		planner.restore(state["planner"] as Dictionary)
	last_plan = String(state.get("plan", ""))
	if typeof(state.get("commander", null)) == TYPE_DICTIONARY:
		commander.restore(state["commander"] as Dictionary)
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
