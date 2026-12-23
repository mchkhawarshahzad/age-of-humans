class_name AttackCommander
extends RefCounted
## Runs the attack groups of one commander (a rival lord or the raid system): sends each group to
## its staging point, releases all groups together, pulls a group back when it is losing and,
## on the higher skill levels, regroups and attacks again from another side.
##
## A group is {ids, start, sector, stage, origin, state, focus, release, until, tries}.
## States: "stage" (marching to the staging point), "assault", "retreat", "regroup".

signal group_ended(sector: int, sent: int, left: int)
signal group_retreated(sector: int, sent: int, left: int)

const STAGE_TIMEOUT: float = 70.0
const REGROUP_SECONDS: float = 40.0
const MAX_TRIES: int = 2
const MIN_RETREAT_ARMY: int = 4
const LEADER_LOSS_HIT: float = 0.2

var military: MilitarySystem = null
var planner: AttackPlanner = null
var groups: Array[Dictionary] = []
## If true, survivors of a retreat wait to regroup instead of being dismissed.
var keep_survivors: bool = false
## Callable(unit: Raider) -> void, called for each unit that walks home and is dismissed.
var on_home: Callable = Callable()
var _think_clock: float = 0.0
var last_event: String = ""


func setup(military_system: MilitarySystem, attack_planner: AttackPlanner) -> void:
	military = military_system
	planner = attack_planner


func reset() -> void:
	groups.clear()
	_think_clock = 0.0
	last_event = ""


func is_active() -> bool:
	return not groups.is_empty()


func all_ids() -> Array[int]:
	var ids: Array[int] = []
	for group: Dictionary in groups:
		ids.append_array(group["ids"] as Array[int])
	return ids


func alive_count() -> int:
	return all_ids().size()


func started_count() -> int:
	var total: int = 0
	for group: Dictionary in groups:
		total += int(group["start"])
	return total


func any_retreating() -> bool:
	for group: Dictionary in groups:
		if String(group["state"]) == "retreat" or String(group["state"]) == "regroup":
			return true
	return false


## Sends the planned groups out from `origin`. `tier_toughen` is called with the new ids (rival
## troop tiers). Returns the spawned ids.
func launch(plan: Dictionary, origin: Vector2, toughen: Callable = Callable()) -> Array[int]:
	var spawned: Array[int] = []
	var slowest: float = 999.0
	var farthest: float = 0.0
	var made: Array[Dictionary] = []
	var index: int = 0
	for entry: Dictionary in plan["groups"]:
		var ids: Array[int] = []
		var roles: Dictionary = entry["roles"] as Dictionary
		var ring: float = 0.0
		var group_origin: Vector2 = entry.get("origin", origin) as Vector2
		for role: Variant in roles.keys():
			for _unit: int in range(int(roles[role])):
				var angle: float = float(index) * 0.5 + ring
				index += 1
				var at: Vector2 = group_origin + Vector2.from_angle(angle) * (70.0 + float(index % 4) * 12.0)
				var id: int = military.spawn_role(at, String(role))
				if id > 0:
					ids.append(id)
					slowest = minf(slowest, float(UnitRoles.stats(String(role))["speed"]))
		if ids.is_empty():
			continue
		var stage: Vector2 = entry["stage"] as Vector2
		stage = _passable_near(stage, group_origin)
		farthest = maxf(farthest, group_origin.distance_to(stage))
		made.append({"ids": ids, "start": ids.size(), "sector": int(entry["sector"]), "stage": stage, "origin": group_origin,
				"state": "stage", "focus": String(entry["focus"]), "release": 0.0, "until": 0.0, "tries": 0, "leader": _pick_leader(ids)})
		spawned.append_array(ids)
	# Everyone waits at their staging point until the slowest group could have arrived.
	var travel: float = farthest / maxf(20.0, slowest) + 4.0
	var release_at: float = military.clock + minf(travel, STAGE_TIMEOUT) if made.size() > 1 else military.clock
	for group: Dictionary in made:
		group["release"] = release_at
		_send_to_stage(group)
		groups.append(group)
	if toughen.is_valid():
		toughen.call(spawned)
	return spawned


## The formation an army stands in while it waits: wedges for hard hitters, squares for cautious lords.
func formation_style() -> String:
	if planner == null:
		return ArmyFormation.LINE
	match String(planner.personality["id"]):
		"aggressive", "opportunist", "expansionist":
			return ArmyFormation.WEDGE
		"defensive", "siege_master":
			return ArmyFormation.BOX
	return ArmyFormation.LINE


func _send_to_stage(group: Dictionary) -> void:
	group["state"] = "stage"
	group["until"] = military.clock + STAGE_TIMEOUT
	var members: Array[int] = []
	var roles: Array[String] = []
	for id: int in group["ids"]:
		var present: Raider = military.get_enemy(id)
		if present != null:
			members.append(id)
			roles.append(present.role if present.role != "" else UnitRoles.default_role(present.kind))
	var places: Array[Vector2] = ArmyFormation.offsets(roles, formation_style())
	var facing: float = (military.get_keep_position() - (group["stage"] as Vector2)).angle() + PI * 0.5
	for n: int in range(members.size()):
		var unit: Raider = military.get_enemy(members[n])
		unit.scout_goal = Vector2(INF, INF)
		unit.approach = (group["stage"] as Vector2) + places[n].rotated(facing)
		unit.hold_until = float(group["release"])
		unit.focus = String(group["focus"])
	for id: int in group["ids"]:
		var unit: Raider = military.get_enemy(id)
		if unit == null:
			continue
		unit.scout_goal = Vector2(INF, INF)
		if not is_finite(unit.approach.x):
			unit.approach = group["stage"] as Vector2
		unit.hold_until = float(group["release"])
		unit.focus = String(group["focus"])


## The sturdiest unit leads. Its fall shakes the whole group; better-led (higher level) armies hold firmer.
func _pick_leader(ids: Array[int], discipline_applies: bool = true) -> int:
	var best: int = -1
	var best_health: float = -1.0
	var discipline: float = 0.9 + 0.06 * float(planner.level) if planner != null else 1.0
	for id: int in ids:
		var unit: Raider = military.get_enemy(id)
		if unit == null:
			continue
		if discipline_applies:
			unit.resolve *= discipline
		if unit.max_health > best_health:
			best_health = unit.max_health
			best = id
	return best


func _check_leader(group: Dictionary) -> void:
	var leader: int = int(group.get("leader", -1))
	if leader < 0 or military.get_enemy(leader) != null:
		return
	var ids: Array[int] = group["ids"]
	_prune(group)
	group["leader"] = _pick_leader(group["ids"] as Array[int], false) if not (group["ids"] as Array[int]).is_empty() else -1
	for id: int in group["ids"]:
		var unit: Raider = military.get_enemy(id)
		if unit != null:
			unit.morale = maxf(0.0, unit.morale - LEADER_LOSS_HIT / maxf(0.3, unit.resolve))
	last_event = "leader_lost"
	if ids.is_empty():
		return


## A staging point on walkable ground: step toward `origin` until one is found.
func passable_near(point: Vector2, origin: Vector2) -> Vector2:
	return _passable_near(point, origin)


func _passable_near(point: Vector2, origin: Vector2) -> Vector2:
	var bounds: Rect2 = military.grid.world_bounds()
	var candidate := Vector2(clampf(point.x, bounds.position.x + 48.0, bounds.end.x - 48.0), clampf(point.y, bounds.position.y + 48.0, bounds.end.y - 48.0))
	for _step: int in range(10):
		if military.is_passable(candidate):
			return candidate
		candidate = candidate.lerp(origin, 0.12)
	return candidate


func _prune(group: Dictionary) -> void:
	var alive: Array[int] = []
	for id: int in group["ids"]:
		if military.get_enemy(id) != null:
			alive.append(id)
	group["ids"] = alive


## Once a second (more often at higher skill): march, retreat, regroup.
func on_tick(step: float, day: int) -> void:
	if groups.is_empty():
		return
	_think_clock += step
	var reaction: float = float(planner.skill()["reaction"]) if planner != null else 2.0
	if _think_clock < minf(1.0, reaction):
		return
	_think_clock = 0.0
	var remaining: Array[Dictionary] = []
	for group: Dictionary in groups:
		_check_leader(group)
		_prune(group)
		var alive: int = (group["ids"] as Array[int]).size()
		if alive == 0:
			_finish(group, 0, day)
			continue
		match String(group["state"]):
			"stage":
				_maybe_retreat(group, day)
				if String(group["state"]) == "stage" and ((military.clock >= float(group["release"]) and _gathered(group)) or military.clock >= float(group["until"])):
					group["state"] = "assault"
					_release(group)
			"assault":
				_maybe_retreat(group, day)
			"retreat":
				_walk_home(group, day)
			"regroup":
				if military.clock >= float(group["until"]):
					_regroup_attack(group, day)
		if alive > 0 and not (String(group["state"]) == "done"):
			remaining.append(group)
	groups = remaining


func _gathered(group: Dictionary) -> bool:
	var count: int = 0
	var near: int = 0
	for id: int in group["ids"]:
		var unit: Raider = military.get_enemy(id)
		if unit == null:
			continue
		count += 1
		if not is_finite(unit.approach.x) or unit.position.distance_to(unit.approach) <= 110.0:
			near += 1
	return count > 0 and float(near) >= float(count) * 0.7


func _release(group: Dictionary) -> void:
	for id: int in group["ids"]:
		var unit: Raider = military.get_enemy(id)
		if unit != null:
			unit.approach = Vector2(INF, INF)


func _retreat_threshold() -> float:
	var level_value: float = float(planner.skill()["retreat"]) if planner != null else 0.34
	if level_value <= 0.0:
		return 0.0
	return clampf(level_value + float(planner.personality["retreat"]), 0.1, 0.8)


func _maybe_retreat(group: Dictionary, day: int) -> void:
	var threshold: float = _retreat_threshold()
	var alive: int = (group["ids"] as Array[int]).size()
	var start: int = int(group["start"])
	if threshold <= 0.0 or start < MIN_RETREAT_ARMY or float(alive) > float(start) * threshold:
		return
	group["state"] = "retreat"
	for id: int in group["ids"]:
		var unit: Raider = military.get_enemy(id)
		if unit != null:
			unit.approach = Vector2(INF, INF)
			unit.scout_goal = group["origin"] as Vector2
	last_event = "retreat"
	group_retreated.emit(int(group["sector"]), start, alive)
	if planner != null:
		planner.record(int(group["sector"]), start, alive, day)
		group["recorded"] = true


## A treaty was signed: every group turns for home and is dismissed there, never regrouping.
func recall_all() -> int:
	var recalled: int = 0
	for group: Dictionary in groups:
		if String(group["state"]) == "done":
			continue
		group["state"] = "retreat"
		group["recall"] = true
		group["recorded"] = true
		for id: int in group["ids"]:
			var unit: Raider = military.get_enemy(id)
			if unit != null:
				unit.approach = Vector2(INF, INF)
				unit.scout_goal = group["origin"] as Vector2
				recalled += 1
	return recalled


func _walk_home(group: Dictionary, day: int) -> void:
	var origin: Vector2 = group["origin"] as Vector2
	var home: Array[int] = []
	for id: int in group["ids"]:
		var unit: Raider = military.get_enemy(id)
		if unit != null and unit.position.distance_to(origin) < 90.0:
			home.append(id)
	if home.is_empty():
		return
	if keep_survivors and not bool(group.get("recall", false)) and planner != null and bool(planner.skill()["regroup"]) and int(group["tries"]) < MAX_TRIES:
		if (group["ids"] as Array[int]).size() == home.size() or home.size() >= 2:
			# Wait together at the edge of the map, then try again from another side.
			group["state"] = "regroup"
			group["until"] = military.clock + REGROUP_SECONDS
			for id: int in group["ids"]:
				var unit: Raider = military.get_enemy(id)
				if unit != null:
					unit.scout_goal = Vector2(INF, INF)
					unit.approach = unit.position
					unit.hold_until = military.clock + REGROUP_SECONDS
			return
	for id: int in home:
		var unit: Raider = military.get_enemy(id)
		if unit != null and on_home.is_valid():
			on_home.call(unit)
		military.dismiss_enemy(id)
	_prune(group)
	if (group["ids"] as Array[int]).is_empty():
		_finish(group, 0, day, false)


## After a regroup: if enough are left, attack again from the second-weakest side.
func _regroup_attack(group: Dictionary, day: int) -> void:
	var alive: Array[int] = group["ids"]
	if alive.size() < 3:
		for id: int in alive:
			military.dismiss_enemy(id)
		group["ids"] = [] as Array[int]
		return
	group["tries"] = int(group["tries"]) + 1
	var map: DefenceMap = DefenceMap.assess(military)
	var rng := RandomNumberGenerator.new()
	rng.seed = day * 7919 + int(group["start"])
	var sectors: Array[int] = planner.choose_sectors(map, group["origin"] as Vector2, 1, rng)
	if not sectors.is_empty():
		group["sector"] = sectors[0]
	group["start"] = alive.size()
	group["stage"] = _passable_near(map.keep + Vector2.from_angle(DefenceMap.angle_of(int(group["sector"]))) * AttackPlanner.STAGE_RADIUS, group["origin"] as Vector2)
	group["state"] = "stage"
	group["release"] = military.clock + 6.0
	group["recorded"] = false
	_send_to_stage(group)
	last_event = "regroup"


func _finish(group: Dictionary, left: int, day: int, record: bool = true) -> void:
	group["state"] = "done"
	if record and planner != null and not bool(group.get("recorded", false)):
		planner.record(int(group["sector"]), int(group["start"]), left, day)
	group_ended.emit(int(group["sector"]), int(group["start"]), left)


func serialize() -> Dictionary:
	var saved: Array = []
	for group: Dictionary in groups:
		var stage: Vector2 = group["stage"] as Vector2
		var origin: Vector2 = group["origin"] as Vector2
		saved.append({
			"ids": (group["ids"] as Array[int]).duplicate(), "start": int(group["start"]), "sector": int(group["sector"]),
			"sx": stage.x, "sy": stage.y, "ox": origin.x, "oy": origin.y, "state": String(group["state"]), "focus": String(group["focus"]),
			"release": maxf(0.0, float(group["release"]) - military.clock), "until": maxf(0.0, float(group["until"]) - military.clock), "tries": int(group["tries"]), "recall": bool(group.get("recall", false)), "leader": int(group.get("leader", -1)),
		})
	return {"groups": saved}


func restore(state: Dictionary) -> void:
	reset()
	var saved: Variant = state.get("groups", [])
	if typeof(saved) != TYPE_ARRAY:
		return
	for entry_value: Variant in saved:
		if typeof(entry_value) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = entry_value
		var ids: Array[int] = []
		for value: Variant in entry.get("ids", []):
			if military.get_enemy(int(value)) != null:
				ids.append(int(value))
		if ids.is_empty():
			continue
		groups.append({
			"ids": ids, "start": maxi(ids.size(), int(entry.get("start", ids.size()))), "sector": int(entry.get("sector", 0)),
			"stage": Vector2(float(entry.get("sx", 0.0)), float(entry.get("sy", 0.0))), "origin": Vector2(float(entry.get("ox", 0.0)), float(entry.get("oy", 0.0))),
			"state": String(entry.get("state", "assault")), "focus": String(entry.get("focus", "keep")),
			"release": military.clock + float(entry.get("release", 0.0)), "until": military.clock + float(entry.get("until", 0.0)), "tries": int(entry.get("tries", 0)), "recall": bool(entry.get("recall", false)), "leader": int(entry.get("leader", ids[0])),
		})
