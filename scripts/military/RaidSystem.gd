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
	reset()


func set_difficulty(value: int) -> void:
	difficulty = clampi(value, 0, DIFFICULTY_NAMES.size() - 1)


func reset() -> void:
	wave = 0
	_days = 0
	next_raid_day = first_raid_day
	_active_ids.clear()
	_pillage_notice_cooldown = 0


## Size of the next wave.
func planned_size() -> int:
	var villagers: int = population_manager.get_population_count() if population_manager != null else 0
	var size: int = base_size + wave * growth_per_wave + villagers / villagers_per_extra_raider
	return clampi(int(round(float(size) * SIZE_FACTOR[difficulty])), 1, max_size)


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
		var hint: String = "" if defenders > 0 else " Raiders kill villagers and loot the keep. Build a barracks, train soldiers and raise walls and towers!"
		EventBus.notify(
			"Scouts report a raiding party approaching (wave %d).%s" % [wave + 1, hint],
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
			"Wolves are prowling near the settlement (%d)! Keep your villagers close." % pack.size(),
			GameEnums.NotificationKind.WARNING
		)


func launch_wave() -> Array[int]:
	wave += 1
	var count: int = planned_size()
	var direction: float = float((wave * 3 + count) % 8) * TAU / 8.0
	var archers: int = count / 4 if wave >= 3 else 0
	var spawned: Array[int] = military_system.spawn_raid(count, direction, archers)
	for spawn_id: int in spawned:
		if not _active_ids.has(spawn_id):
			_active_ids.append(spawn_id)
	next_raid_day = _days + interval_days
	EventBus.notify(
		"Wave %d: %d raiders attack the settlement!" % [wave, spawned.size()],
		GameEnums.NotificationKind.ERROR
	)
	return spawned


## Gold for repelling a wave; every fifth wave pays double.
func bounty_for_wave(wave_number: int) -> int:
	var base: float = float(bounty_per_wave * wave_number) * BOUNTY_FACTOR[difficulty]
	return int(round(base * (2.0 if wave_number % 5 == 0 else 1.0)))


func _on_enemy_killed(enemy_id: int) -> void:
	if not _active_ids.has(enemy_id):
		return
	_active_ids.erase(enemy_id)
	if _active_ids.is_empty() and wave > 0:
		var bounty: int = bounty_for_wave(wave)
		resource_manager.credit("gold", bounty, "raid_bounty:%d:%d" % [wave, Time.get_ticks_usec()])
		EventBus.notify(
			"Wave %d repelled! The crown pays a bounty of %d gold." % [wave, bounty],
			GameEnums.NotificationKind.SUCCESS
		)


func _on_pillaged(resource_id: String, amount: int) -> void:
	if _pillage_notice_cooldown > 0:
		return
	_pillage_notice_cooldown = 2
	EventBus.notify(
		"Raiders are looting the keep: %d %s stolen!" % [amount, resource_id],
		GameEnums.NotificationKind.ERROR
	)


func serialize() -> Dictionary:
	return {"difficulty": difficulty, "wave": wave, "days": _days, "next_raid_day": next_raid_day, "active": _active_ids.duplicate()}


func restore(state: Dictionary) -> void:
	var saved_difficulty: int = int(state.get("difficulty", difficulty))
	reset()
	set_difficulty(saved_difficulty)
	wave = int(state.get("wave", 0))
	_days = int(state.get("days", 0))
	next_raid_day = int(state.get("next_raid_day", first_raid_day))
	var raw: Variant = state.get("active", [])
	if typeof(raw) == TYPE_ARRAY:
		for value: Variant in raw:
			if military_system.enemies.has(int(value)):
				_active_ids.append(int(value))
