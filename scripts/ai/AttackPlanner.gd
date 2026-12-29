class_name AttackPlanner
extends RefCounted
## Turns "what do I know about the player" into an attack: which sides to hit, with what troops, and
## whether to go yet. A planner belongs to one lord (or the raid system) and remembers how its
## earlier attacks went, so it stops feeding armies into a side that has proven too strong.

const STAGE_RADIUS: float = 760.0
const HEAT_DECAY: float = 0.93
const PATIENCE_DAYS: int = 12

## 0..SECTORS-1: how badly attacks from this side went (decays daily).
var heat: Array[float] = []
## Last attacks: {"sector", "sent", "left", "day"}.
var history: Array[Dictionary] = []
var level: int = 2
var personality: Dictionary = AiProfile.personality("balanced")


func _init() -> void:
	reset()


func reset() -> void:
	heat = []
	for _index: int in range(DefenceMap.SECTORS):
		heat.append(0.0)
	history = []


func set_profile(level_index: int, personality_id: String) -> void:
	level = clampi(level_index, 0, AiProfile.level_count() - 1)
	personality = AiProfile.personality(personality_id)


func skill() -> Dictionary:
	return AiProfile.level(level)


func on_day() -> void:
	for index: int in range(heat.size()):
		heat[index] *= HEAT_DECAY


## An attack ended: `sent` went out, `left` came back or are alive. Heavy losses make that side "hot".
func record(sector: int, sent: int, left: int, day: int) -> void:
	if sent <= 0:
		return
	var lost: float = clampf(1.0 - float(left) / float(sent), 0.0, 1.0)
	heat[clampi(sector, 0, heat.size() - 1)] += 1.5 * lost if lost >= 0.5 else -0.3 * (1.0 - lost)
	heat[sector] = maxf(0.0, heat[sector])
	history.append({"sector": sector, "sent": sent, "left": left, "day": day})
	if history.size() > 12:
		history = history.slice(history.size() - 12)


## How much strength an army needs before it is worth sending, from the player's defence.
func required_power(map: DefenceMap, minimum: float) -> float:
	var estimate: float = map.total() * 0.35 + map.fortification() * 0.2
	return maxf(minimum, estimate * float(skill()["ratio"]) * float(personality["aggression"]))


## True when an army of `power` should set off now (or has waited long enough).
func ready(power: float, map: DefenceMap, minimum: float, days_waiting: int, distracted: bool = false) -> bool:
	if power < minimum:
		return false
	var needed: float = required_power(map, minimum)
	if distracted and String(personality["id"]) == "opportunist":
		needed = maxf(minimum, needed * 0.6)
	return power >= needed or days_waiting >= PATIENCE_DAYS


## Sectors to attack, best first. A lord that scouts badly sees a blurred picture of the defences.
func choose_sectors(map: DefenceMap, origin: Vector2, count: int, rng: RandomNumberGenerator) -> Array[int]:
	var recon: float = float(skill()["recon"])
	var scores: Array[float] = []
	var spread: float = maxf(1.0, map.total() / float(DefenceMap.SECTORS))
	for sector: int in range(DefenceMap.SECTORS):
		var seen: float = map.defence[sector] + heat[sector] * (spread + 2.0) * 1.5
		seen += rng.randf_range(-1.0, 1.0) * spread * (1.0 - recon) * 2.0
		# A road that is a bit shorter is a bit better; opportunists also like soft economic targets.
		var angle_to_origin: float = absf(angle_difference(DefenceMap.angle_of(sector), (origin - map.keep).angle()))
		seen += angle_to_origin / PI * spread * 0.25
		if String(personality["focus"]) == "economy":
			seen -= map.economy[sector] * 0.4
		scores.append(seen)
	var order: Array[int] = []
	for sector: int in range(DefenceMap.SECTORS):
		order.append(sector)
	order.sort_custom(func(a: int, b: int) -> bool: return scores[a] < scores[b] or (scores[a] == scores[b] and a < b))
	var picked: Array[int] = [order[0]]
	for candidate: int in order:
		if picked.size() >= count:
			break
		if picked.has(candidate):
			continue
		# A flank is at least two sectors (90 degrees) from the others.
		var apart: bool = true
		for other: int in picked:
			var gap: int = absi(candidate - other)
			if mini(gap, DefenceMap.SECTORS - gap) < 2:
				apart = false
		if apart:
			picked.append(candidate)
	return picked


## Weights for each unlocked role: the personality's taste, bent toward whatever beats your army.
func role_weights(map: DefenceMap, available: Array[String]) -> Dictionary:
	var counter: float = float(skill()["counter"])
	var taste: Dictionary = personality["weights"] as Dictionary
	var weights: Dictionary = {}
	for role: String in available:
		weights[role] = float(taste.get(role, 0.3))
	var archer_share: float = map.archer_share()
	var spear_share: float = 1.0 - archer_share
	if map.soldiers >= 3:
		if archer_share >= 0.35:
			_scale(weights, UnitRoles.LIGHT_CAVALRY, 1.0 + 2.5 * counter)
			_scale(weights, UnitRoles.HEAVY_CAVALRY, 1.0 + 2.0 * counter)
			_scale(weights, UnitRoles.SHIELD, 1.0 + 1.5 * counter)
			_scale(weights, UnitRoles.HEAVY, 1.0 + 1.0 * counter)
		if spear_share >= 0.6:
			_scale(weights, UnitRoles.ARCHER, 1.0 + 1.5 * counter)
			_scale(weights, UnitRoles.CROSSBOW, 1.0 + 1.5 * counter)
			_scale(weights, UnitRoles.SWORDSMAN, 1.0 + 0.8 * counter)
			_scale(weights, UnitRoles.LIGHT_CAVALRY, 1.0 - 0.7 * counter)
			_scale(weights, UnitRoles.HEAVY_CAVALRY, 1.0 - 0.7 * counter)
	else:
		# Barely defended: fast raiders and cheap men are enough.
		_scale(weights, UnitRoles.LIGHT_CAVALRY, 1.0 + 1.5 * counter)
		_scale(weights, UnitRoles.MILITIA, 1.0 + 0.5 * counter)
	if map.cavalry >= 2:
		# Horsemen on the other side: braced spears and shields stop a charge, our own riders do not.
		_scale(weights, UnitRoles.SPEARMAN, 1.0 + 2.0 * counter)
		_scale(weights, UnitRoles.SHIELD, 1.0 + 1.0 * counter)
		_scale(weights, UnitRoles.LIGHT_CAVALRY, 1.0 - 0.5 * counter)
	if map.siege >= 1:
		# Rams and catapults are slow and fragile up close: fast riders and archers cut them down.
		_scale(weights, UnitRoles.LIGHT_CAVALRY, 1.0 + 2.0 * counter)
		_scale(weights, UnitRoles.ARCHER, 1.0 + 1.0 * counter)
	if map.fortification() >= 12.0:
		_scale(weights, UnitRoles.HEAVY, 1.0 + 1.5 * counter)
		_scale(weights, UnitRoles.SHIELD, 1.0 + 1.0 * counter)
		_scale(weights, UnitRoles.CROSSBOW, 1.0 - 0.4 * counter)
		_scale(weights, UnitRoles.LIGHT_CAVALRY, 1.0 - 0.5 * counter)
	return weights


func _scale(weights: Dictionary, role: String, factor: float) -> void:
	if weights.has(role):
		weights[role] = maxf(0.02, float(weights[role]) * maxf(0.05, factor))


## Spends `budget` strength points on troops. Returns {role: count}.
func compose(budget: float, map: DefenceMap, available: Array[String], rng: RandomNumberGenerator, by_count: bool = false) -> Dictionary:
	var weights: Dictionary = role_weights(map, available)
	var counts: Dictionary = {}
	var remaining: float = budget
	var guard: int = 0
	while remaining >= 1.0 and guard < 200:
		guard += 1
		var total: float = 0.0
		var options: Array[String] = []
		for role: String in available:
			if (1.0 if by_count else UnitRoles.cost_of(role)) <= remaining + 0.001:
				options.append(role)
				total += float(weights.get(role, 0.1))
		if options.is_empty() or total <= 0.0:
			break
		var pick: float = rng.randf() * total
		for role: String in options:
			pick -= float(weights.get(role, 0.1))
			if pick <= 0.0:
				counts[role] = int(counts.get(role, 0)) + 1
				remaining -= 1.0 if by_count else UnitRoles.cost_of(role)
				break
	return counts


static func power_of(counts: Dictionary) -> float:
	var sum: float = 0.0
	for role: Variant in counts.keys():
		sum += UnitRoles.cost_of(String(role)) * float(counts[role])
	return sum


static func unit_count(counts: Dictionary) -> int:
	var sum: int = 0
	for role: Variant in counts.keys():
		sum += int(counts[role])
	return sum


## The whole plan. `origin` is where the army starts, `budget` the strength points to spend.
## Returns {"groups": [{"sector", "angle", "stage", "roles", "focus", "delay"}], "reason": String}.
func plan(map: DefenceMap, origin: Vector2, budget: float, available: Array[String], seed_value: int, by_count: bool = false) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var composition: Dictionary = compose(budget, map, available, rng, by_count)
	var total_units: int = unit_count(composition)
	var wanted_groups: int = int(skill()["groups"])
	if total_units < 6:
		wanted_groups = 1
	elif total_units < 10:
		wanted_groups = mini(wanted_groups, 2)
	# Personalities that do not like to split keep one column; flankers always try.
	if wanted_groups > 1 and rng.randf() > 0.35 + float(personality["flank"]) * 0.65:
		wanted_groups = 1
	var sectors: Array[int] = choose_sectors(map, origin, wanted_groups, rng)
	wanted_groups = mini(wanted_groups, sectors.size())
	var groups: Array[Dictionary] = []
	for index: int in range(wanted_groups):
		groups.append({"sector": sectors[index], "roles": {}})
	# Fast units make the flank (and strike the economy); the rest hold the main column.
	for role: Variant in composition.keys():
		var count: int = int(composition[role])
		for _unit: int in range(count):
			var slot: int = 0
			if groups.size() > 1 and UnitRoles.is_cavalry(String(role)):
				slot = 1 + (rng.randi() % (groups.size() - 1))
			elif groups.size() > 1 and not UnitRoles.is_ranged(String(role)) and rng.randf() < 0.35:
				slot = rng.randi() % groups.size()
			var bucket: Dictionary = groups[slot]["roles"] as Dictionary
			bucket[role] = int(bucket.get(role, 0)) + 1
	# Drop empty groups, then give each its approach point and target.
	var final_groups: Array[Dictionary] = []
	for group: Dictionary in groups:
		if unit_count(group["roles"] as Dictionary) == 0:
			continue
		var sector: int = int(group["sector"])
		var angle: float = DefenceMap.angle_of(sector)
		group["angle"] = angle
		group["stage"] = map.keep + Vector2.from_angle(angle) * STAGE_RADIUS
		group["focus"] = _focus_for(group["roles"] as Dictionary, final_groups.is_empty(), map, sector)
		group["delay"] = 0.0
		final_groups.append(group)
	return {"groups": final_groups, "reason": _reason(map, final_groups), "composition": composition}


func _focus_for(roles: Dictionary, main: bool, map: DefenceMap, sector: int) -> String:
	if not bool(skill()["focus"]):
		return "keep"
	var cavalry: int = 0
	for role: Variant in roles.keys():
		if UnitRoles.is_cavalry(String(role)):
			cavalry += int(roles[role])
	if cavalry * 2 >= unit_count(roles) and not main:
		return "economy" if map.economy[sector] >= 2.0 else "workers"
	if main:
		var liked: String = String(personality["focus"])
		return liked if liked != "walls" else "keep"
	return "workers"


func _reason(map: DefenceMap, groups: Array[Dictionary]) -> String:
	if groups.is_empty():
		return "no units"
	var sides: Array[String] = []
	for group: Dictionary in groups:
		sides.append("sector %d (defence %.1f)" % [int(group["sector"]), map.defence[int(group["sector"])]])
	return "attacks %s" % ", ".join(sides)


func serialize() -> Dictionary:
	return {"heat": heat.duplicate(), "history": history.duplicate(true)}


func restore(state: Dictionary) -> void:
	reset()
	var saved_heat: Variant = state.get("heat", [])
	if typeof(saved_heat) == TYPE_ARRAY:
		for index: int in range(mini((saved_heat as Array).size(), heat.size())):
			heat[index] = float((saved_heat as Array)[index])
	var saved_history: Variant = state.get("history", [])
	if typeof(saved_history) == TYPE_ARRAY:
		for entry: Variant in saved_history:
			if typeof(entry) == TYPE_DICTIONARY:
				history.append(entry as Dictionary)
