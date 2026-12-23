class_name RaidSystem
extends RefCounted

## Scheduled enemy raid waves. The first raid comes after a grace period; later
## raids arrive at a steady interval and grow with the wave number and the size
## of the settlement. A warning is shown the day before. Raiders that reach the
## keep unopposed pillage the stores; repelling a whole wave pays a bounty.

var config: ConfigRepository = null
var military_system: MilitarySystem = null
var population_manager: PopulationManager = null
var resource_manager: ResourceManager = null
var enabled: bool = true
var first_raid_day: int = 30
var interval_days: int = 14
var base_size: int = 2
var growth_per_wave: int = 1
var villagers_per_extra_raider: int = 6
var max_size: int = 16
var warning_days: int = 1
var bounty_per_wave: int = 20

var wolves_enabled: bool = true
var wolves_min_day: int = 20
var wolves_chance: float = 0.12
var wolves_min_size: int = 2
var wolves_max_size: int = 4

## 0 easy, 1 normal, 2 hard: scales raid size and the bounty.
const DIFFICULTY_NAMES: Array[String] = ["Easy", "Normal", "Hard"]
const SIZE_FACTOR: Array[float] = [0.75, 1.0, 1.5]
const BOUNTY_FACTOR: Array[float] = [1.25, 1.0, 0.8]
var difficulty: int = 1
## Skill level (AiProfile): how well the raiders scout, choose a side, counter your army, retreat and regroup.
var ai_level: int = 2
var planner := AttackPlanner.new()
var commander := AttackCommander.new()
## The plan made when scouts looked the settlement over; the wave follows it the next day.
var _pending: Dictionary = {}
var _scout_id: int = -1
var last_plan: String = ""
## Waves are led by a different kind of warlord each time.
const WAVE_STYLES: Array[String] = ["aggressive", "tactical", "opportunist", "balanced", "siege_master", "expansionist", "defensive"]
var wave: int = 0
var next_raid_day: int = 30
var _days: int = 0
var _active_ids: Array[int] = []
var _pillage_notice_cooldown: int = 0


func setup(
	game_config: ConfigRepository,
	military: MilitarySystem,
	population: PopulationManager,
	resources: ResourceManager
) -> void:
	config = game_config
	military_system = military
	population_manager = population
	resource_manager = resources
	enabled = config.get_bool("raids.enabled", true)
	first_raid_day = config.get_int("raids.first_raid_day", 30)
	interval_days = maxi(1, config.get_int("raids.interval_days", 14))
	base_size = config.get_int("raids.base_size", 2)
	growth_per_wave = config.get_int("raids.growth_per_wave", 1)
	villagers_per_extra_raider = maxi(1, config.get_int("raids.villagers_per_extra_raider", 6))
	max_size = config.get_int("raids.max_size", 16)
	warning_days = config.get_int("raids.warning_days", 1)
	bounty_per_wave = config.get_int("raids.bounty_per_wave", 20)
	wolves_enabled = config.get_bool("wolves.enabled", true)
	wolves_min_day = config.get_int("wolves.min_day", 20)
	wolves_chance = clampf(config.get_float("wolves.winter_chance", 0.12), 0.0, 1.0)
	wolves_min_size = maxi(1, config.get_int("wolves.min_size", 2))
	wolves_max_size = maxi(wolves_min_size, config.get_int("wolves.max_size", 4))
	military_system.enemy_killed.connect(_on_enemy_killed)
	military_system.keep_pillaged.connect(_on_pillaged)
	commander.setup(military_system, planner)
	commander.keep_survivors = true
	commander.group_retreated.connect(func(_sector: int, sent: int, left: int) -> void:
		EventBus.notify(Tx.t("The raiders fall back (%d of %d left) and may return from another side.") % [left, sent], GameEnums.NotificationKind.SUCCESS))
	reset()


func set_difficulty(value: int) -> void:
	difficulty = clampi(value, 0, DIFFICULTY_NAMES.size() - 1)
	set_ai_level(AiProfile.level_for_legacy(difficulty))


func set_ai_level(value: int) -> void:
	ai_level = clampi(value, 0, AiProfile.level_count() - 1)
	planner.set_profile(ai_level, String(planner.personality["id"]))


## Called every simulated second: the groups march, retreat and regroup.
func on_tick(step: float) -> void:
	commander.on_tick(step, _days)
	_prune_clock += step
	if _prune_clock >= 2.0:
		_prune_clock = 0.0
		_prune_active()


var _prune_clock: float = 0.0


func reset() -> void:
	wave = 0
	_days = 0
	next_raid_day = first_raid_day
	_active_ids.clear()
	_pillage_notice_cooldown = 0
	_pending = {}
	_scout_id = -1
	last_plan = ""
	planner.reset()
	commander.reset()


## Size of the next wave.
func planned_size() -> int:
	return size_for(wave)


## Size of the wave when `waves_so_far` waves have already come.
func size_for(waves_so_far: int) -> int:
	var villagers: int = population_manager.get_population_count() if population_manager != null else 0
	var size: int = base_size + waves_so_far * growth_per_wave + villagers / villagers_per_extra_raider
	# The skill level adds to the legacy difficulty factor only where it differs from it.
	var level_factor: float = float(AiProfile.level(ai_level)["raid_size"]) / float(AiProfile.level(AiProfile.level_for_legacy(difficulty))["raid_size"])
	var cap: int = max_size + maxi(0, ai_level - 2) * 4
	return clampi(int(round(float(size) * SIZE_FACTOR[difficulty] * level_factor)), 1, cap)


func days_until_raid() -> int:
	return maxi(0, next_raid_day - _days)


func on_day_passed(_day: int, season_id: String, _year: int) -> void:
	if not enabled:
		return
	_days += 1
	_maybe_wolf_pack(season_id)
	_pillage_notice_cooldown = maxi(0, _pillage_notice_cooldown - 1)
	if _days == next_raid_day - warning_days and warning_days > 0:
		var defenders: int = military_system.get_soldier_ids().size()
		var hint: String = "" if defenders > 0 else Tx.t(" Raiders kill villagers and loot the keep. Build a barracks, train soldiers and raise walls and towers!")
		# Their scouts look the settlement over; the wave is planned from what they saw.
		_pending = make_plan(wave + 1)
		last_plan = String(_pending.get("reason", ""))
		_send_scout()
		EventBus.notify(
			Tx.t("Scouts report a raiding party approaching from the %s (wave %d).%s") % [_compass_of(_pending), wave + 1, hint],
			GameEnums.NotificationKind.WARNING
		)
	if _days >= next_raid_day:
		launch_wave()


## Hungry wolf packs come down from the hills on winter days.
func _maybe_wolf_pack(season_id: String) -> void:
	if not wolves_enabled or season_id != "winter" or _days < wolves_min_day:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = _days * 7919 + wave * 131
	if rng.randf() > wolves_chance:
		return
	var count: int = rng.randi_range(wolves_min_size, wolves_max_size)
	var pack: Array[int] = military_system.spawn_wolves(count, rng.randf() * TAU)
	if not pack.is_empty():
		EventBus.notify(
			Tx.t("Wolves are prowling near the settlement (%d)! Keep your villagers close.") % pack.size(),
			GameEnums.NotificationKind.WARNING
		)


const COMPASS: Array[String] = ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]


func _compass_of(plan: Dictionary) -> String:
	var groups: Array = plan.get("groups", []) as Array
	if groups.is_empty():
		return Tx.t("unknown side")
	var names: Array[String] = []
	for group: Dictionary in groups:
		names.append(Tx.compass(COMPASS[int(group["sector"]) % COMPASS.size()]))
	return Tx.t(" and ").join(names)


## The troops a wave can field: early waves are rabble, later ones bring what a warband could afford.
func available_roles(wave_number: int) -> Array[String]:
	var roles: Array[String] = UnitRoles.available(maxi(_days, 30), wave_number / 5, 1 + wave_number / 4)
	if wave_number < 3:
		return roles.filter(func(role: String) -> bool: return role == UnitRoles.MILITIA or role == UnitRoles.SPEARMAN)
	if ai_level < 2:
		return roles.filter(func(role: String) -> bool: return role == UnitRoles.MILITIA or role == UnitRoles.ARCHER or role == UnitRoles.SPEARMAN)
	return roles


## Plans wave `wave_number` against the defences as they are now: which sides, which troops.
func make_plan(wave_number: int) -> Dictionary:
	var map: DefenceMap = DefenceMap.assess(military_system)
	var style: String = WAVE_STYLES[(wave_number * 5 + _days / 9) % WAVE_STYLES.size()]
	planner.set_profile(ai_level, style)
	var count: int = size_for(wave_number - 1)
	var plan: Dictionary = planner.plan(map, map.keep, float(count), available_roles(wave_number), _days * 131 + wave_number * 17, true)
	var bounds: Rect2 = military_system.grid.world_bounds()
	for group: Dictionary in plan["groups"]:
		var edge: Vector2 = map.keep + Vector2.from_angle(float(group["angle"])) * MilitarySystem.RAID_DISTANCE
		group["origin"] = Vector2(clampf(edge.x, bounds.position.x + 32.0, bounds.end.x - 32.0), clampf(edge.y, bounds.position.y + 32.0, bounds.end.y - 32.0))
	plan["style"] = style
	return plan


## One fast rider shows up at the edge of sight the day before; it plays no part in the fight.
func _send_scout() -> void:
	if _scout_id > 0:
		military_system.discard_enemy(_scout_id)
	_scout_id = -1
	var groups: Array = _pending.get("groups", []) as Array
	if groups.is_empty() or ai_level < 1:
		return
	var group: Dictionary = groups[0]
	var spot: Vector2 = group["stage"] as Vector2
	_scout_id = military_system.spawn_role(group["origin"] as Vector2, UnitRoles.LIGHT_CAVALRY)
	var scout: Raider = military_system.get_enemy(_scout_id)
	if scout != null:
		scout.scout_goal = spot


func launch_wave() -> Array[int]:
	wave += 1
	if _scout_id > 0:
		military_system.discard_enemy(_scout_id)
		_scout_id = -1
	var plan: Dictionary = _pending if not _pending.is_empty() else make_plan(wave)
	_pending = {}
	var spawned: Array[int] = commander.launch(plan, military_system.get_keep_position())
	var siege: Array[int] = _siege_for(plan)
	spawned.append_array(siege)
	for spawn_id: int in spawned:
		if not _active_ids.has(spawn_id):
			_active_ids.append(spawn_id)
	last_plan = String(plan.get("reason", ""))
	_wave_open = true
	next_raid_day = _days + interval_days
	if not spawned.is_empty() and military_system.get_enemy(spawned[0]) != null:
		military_system.enemies_spotted.emit("raiders", military_system.get_enemy(spawned[0]).position)
	var groups: int = (plan["groups"] as Array).size()
	var extra: String = "" if groups < 2 else Tx.t(" in %d groups") % groups
	EventBus.notify(
		Tx.t("Wave %d: %d raiders attack the settlement%s from the %s!") % [wave, spawned.size(), extra, _compass_of(plan)],
		GameEnums.NotificationKind.ERROR
	)
	return spawned


## From wave 6 a warband bring a ram when you have walls and towers (and a catapult later).
func _siege_for(plan: Dictionary) -> Array[int]:
	var ids: Array[int] = []
	if wave < 6 or ai_level < 2 or (plan["groups"] as Array).is_empty():
		return ids
	var map: DefenceMap = DefenceMap.assess(military_system)
	if map.fortification() < 6.0:
		return ids
	var group: Dictionary = (plan["groups"] as Array)[0]
	var kinds: Array[String] = ["ram"]
	if wave >= 10:
		kinds.append("catapult")
	if wave >= 14 and ai_level >= 4:
		kinds.append("ram")
	for index: int in range(kinds.size()):
		var at: Vector2 = (group["origin"] as Vector2) + Vector2.from_angle(float(group["angle"]) + 0.3 * float(index + 1)) * 110.0
		var id: int = military_system.spawn_raider(at, -1, -1.0, kinds[index])
		if id > 0:
			ids.append(id)
	return ids


## Gold for repelling a wave; every fifth wave pays double.
func bounty_for_wave(wave_number: int) -> int:
	var base: float = float(bounty_per_wave * wave_number) * BOUNTY_FACTOR[difficulty]
	return int(round(base * (2.0 if wave_number % 5 == 0 else 1.0)))


var _wave_open: bool = false


func _on_enemy_killed(enemy_id: int) -> void:
	if not _active_ids.has(enemy_id):
		return
	_active_ids.erase(enemy_id)
	_check_wave_over()


## Raiders that fled the map count as repelled too.
func _prune_active() -> void:
	var alive: Array[int] = []
	for id: int in _active_ids:
		if military_system.enemies.has(id):
			alive.append(id)
	if alive.size() != _active_ids.size():
		_active_ids = alive
		_check_wave_over()


func _check_wave_over() -> void:
	if _active_ids.is_empty() and wave > 0 and _wave_open:
		_wave_open = false
		var bounty: int = bounty_for_wave(wave)
		resource_manager.credit("gold", bounty, "raid_bounty:%d:%d" % [wave, Time.get_ticks_usec()])
		EventBus.notify(
			Tx.t("Wave %d repelled! The crown pays a bounty of %d gold.") % [wave, bounty],
			GameEnums.NotificationKind.SUCCESS
		)


func _on_pillaged(resource_id: String, amount: int) -> void:
	if _pillage_notice_cooldown > 0:
		return
	_pillage_notice_cooldown = 2
	EventBus.notify(
		Tx.t("Raiders are looting the keep: %d %s stolen!") % [amount, Tx.k("resource." + resource_id, resource_id).to_lower()],
		GameEnums.NotificationKind.ERROR
	)


func serialize() -> Dictionary:
	return {
		"difficulty": difficulty, "ai_level": ai_level, "wave": wave, "days": _days, "next_raid_day": next_raid_day, "active": _active_ids.duplicate(),
		"open": _wave_open, "planner": planner.serialize(), "commander": commander.serialize(), "scout": _scout_id, "plan": last_plan,
		"pending": _pending_to_save(),
	}


func _pending_to_save() -> Array:
	var saved: Array = []
	for group: Dictionary in _pending.get("groups", []):
		var stage: Vector2 = group["stage"] as Vector2
		var origin: Vector2 = group["origin"] as Vector2
		saved.append({"sector": int(group["sector"]), "angle": float(group["angle"]), "roles": (group["roles"] as Dictionary).duplicate(), "focus": String(group["focus"]),
			"sx": stage.x, "sy": stage.y, "ox": origin.x, "oy": origin.y})
	return saved


func restore(state: Dictionary) -> void:
	var saved_difficulty: int = int(state.get("difficulty", difficulty))
	reset()
	set_difficulty(saved_difficulty)
	set_ai_level(int(state.get("ai_level", ai_level)))
	if typeof(state.get("planner", null)) == TYPE_DICTIONARY:
		planner.restore(state["planner"] as Dictionary)
	last_plan = String(state.get("plan", ""))
	_scout_id = int(state.get("scout", -1))
	if _scout_id > 0 and not military_system.enemies.has(_scout_id):
		_scout_id = -1
	var saved_pending: Variant = state.get("pending", [])
	if typeof(saved_pending) == TYPE_ARRAY and not (saved_pending as Array).is_empty():
		var groups: Array[Dictionary] = []
		for entry: Variant in saved_pending:
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			var item: Dictionary = entry
			groups.append({"sector": int(item.get("sector", 0)), "angle": float(item.get("angle", 0.0)), "roles": (item.get("roles", {}) as Dictionary).duplicate(), "focus": String(item.get("focus", "keep")),
				"stage": Vector2(float(item.get("sx", 0.0)), float(item.get("sy", 0.0))), "origin": Vector2(float(item.get("ox", 0.0)), float(item.get("oy", 0.0))), "delay": 0.0})
		_pending = {"groups": groups, "reason": last_plan}
	wave = int(state.get("wave", 0))
	_days = int(state.get("days", 0))
	next_raid_day = int(state.get("next_raid_day", first_raid_day))
	var raw: Variant = state.get("active", [])
	if typeof(raw) == TYPE_ARRAY:
		for value: Variant in raw:
			if military_system.enemies.has(int(value)):
				_active_ids.append(int(value))
	_wave_open = bool(state.get("open", not _active_ids.is_empty()))
	if typeof(state.get("commander", null)) == TYPE_DICTIONARY:
		commander.restore(state["commander"] as Dictionary)
