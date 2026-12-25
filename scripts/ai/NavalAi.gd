class_name NavalAi
extends RefCounted

## A warship fired (world position).
signal shot_fired(position)
## Enemy fleets. A rival lord that has built a shipyard sends ships against the player's harbour:
## they pick the least defended dock (and remember the ones that sank them), sail to a firing
## position, bombard ships and coastal buildings, then land marines from transports. A fleet that
## is losing pulls out to sea. Fleets are made of `ShipSystem.pirates` entries so the existing
## drawing, galley fire and saving work for them; the entries just carry extra keys.

const KINDS: Dictionary = {
	"sloop": {"name": "Raider sloop", "hp": 50.0, "speed": 44.0, "range": 170.0, "damage": 6.0, "cooldown": 2.4, "cost": 2.0, "scale": 0.85, "stand": 150.0},
	"galley": {"name": "Raider galley", "hp": 110.0, "speed": 32.0, "range": 300.0, "damage": 9.0, "cooldown": 2.5, "cost": 4.0, "scale": 1.25, "stand": 240.0},
	"transport": {"name": "Raider transport", "hp": 70.0, "speed": 30.0, "range": 0.0, "damage": 0.0, "cooldown": 99.0, "cost": 3.0, "scale": 1.05, "stand": 0.0},
}
const MARINES_PER_TRANSPORT: int = 6
const START_DISTANCE: float = 520.0
const BOMBARD_SECONDS: float = 38.0
const TOWER_RANGE: float = 330.0
const TOWER_DAMAGE: float = 4.0
const TOWER_COOLDOWN: float = 2.5
const COASTAL_REACH: float = 14.0 * 32.0
## Minimum points a lord must spend to send anything at all.
const MIN_POINTS: float = 2.0

var ships: ShipSystem = null
var fleets: Array[Dictionary] = []
## Dock id -> how badly the last fleet sent there fared (decays daily).
var heat: Dictionary = {}
var sunk: int = 0
var launched: int = 0
var landed_marines: int = 0
var _serial: int = 0
var _towers_cd: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func setup(system: ShipSystem) -> void:
	ships = system
	reset()


func reset() -> void:
	fleets.clear()
	heat.clear()
	sunk = 0
	launched = 0
	landed_marines = 0
	_serial = 0
	_towers_cd.clear()
	_rng.seed = 91


static func kind_cost(kind: String) -> float:
	return float((KINDS[kind] as Dictionary)["cost"])


func has_target() -> bool:
	return not _docks().is_empty()


func _docks() -> Array[int]:
	var docks: Array[int] = []
	if ships == null:
		return docks
	for key: Variant in ships.ships.keys():
		var id: int = int(key)
		if ships.is_dock(id):
			var route: Dictionary = ships.route_for(id)
			if not route.is_empty() and not (route["berth"] as Array).is_empty():
				docks.append(id)
	return docks


func active_count() -> int:
	return fleets.size()


## What a lord with `points` strength can afford: transports first if there is enough for marines.
func compose(points: float, level: int, personality: Dictionary) -> Array[String]:
	var kinds: Array[String] = []
	var left: float = points
	var want_transport: bool = points >= 7.0 and level >= 1
	if want_transport:
		kinds.append("transport")
		left -= kind_cost("transport")
	var galley_bias: float = 0.35 + 0.1 * float(level) + (0.2 if float(personality.get("navy", 1.0)) > 1.5 else 0.0)
	var guard: int = 0
	while left >= kind_cost("sloop") and guard < 12:
		guard += 1
		var pick: String = "galley" if (left >= kind_cost("galley") and _rng.randf() < galley_bias) else "sloop"
		kinds.append(pick)
		left -= kind_cost(pick)
		if want_transport and kinds.size() >= 6:
			break
	if want_transport and level >= 4 and left >= kind_cost("transport"):
		kinds.append("transport")
	return kinds


## Picks the dock a lord of this skill goes for: the softest (towers, galleys) minus what it remembers.
func choose_dock(level: int) -> int:
	var docks: Array[int] = _docks()
	if docks.is_empty():
		return -1
	var best: int = docks[0]
	var best_score: float = INF
	var recon: float = float(AiProfile.level(level)["recon"])
	for dock: int in docks:
		var score: float = _guard_value(dock) + float(heat.get(dock, 0.0)) * 6.0
		score += _rng.randf_range(-1.0, 1.0) * 6.0 * (1.0 - recon)
		if score < best_score:
			best_score = score
			best = dock
	return best


## How well a harbour is guarded: towers, war galleys at home.
func _guard_value(dock: int) -> float:
	var route: Dictionary = ships.route_for(dock)
	var spot: Vector2 = (route["berth"] as Array)[0] if not route.is_empty() and not (route["berth"] as Array).is_empty() else Vector2.ZERO
	var value: float = 3.0 * float(ships.count_of(dock, ShipSystem.WAR_GALLEY))
	for instance: BuildingInstance in ships.building_manager.get_all():
		if instance.is_complete() and (instance.definition_id == "tower" or instance.definition_id == "guard_post"):
			if ships.military.building_centre(instance).distance_to(spot) <= TOWER_RANGE:
				value += 4.0
	return value


## Sends a fleet. Returns the points actually spent (0 when nothing could sail).
func launch(lord: int, level: int, personality: Dictionary, points: float) -> float:
	if points < MIN_POINTS:
		return 0.0
	var dock: int = choose_dock(level)
	if dock < 0:
		return 0.0
	var kinds: Array[String] = compose(points, level, personality)
	if kinds.is_empty():
		return 0.0
	var route: Dictionary = ships.route_for(dock)
	var dir: Vector2 = route["dir"] as Vector2
	var side := Vector2(-dir.y, dir.x)
	_serial += 1
	var fleet: Dictionary = {"id": _serial, "lord": lord, "level": level, "dock": dock, "state": "sail", "timer": 0.0,
		"start": kinds.size(), "retreat": float(AiProfile.level(level)["retreat"]) + 0.25, "marines": MARINES_PER_TRANSPORT + (level / 3),
		"points": 0.0, "personality": String(personality.get("id", "balanced"))}
	var spent: float = 0.0
	var index: int = 0
	for kind: String in kinds:
		var data: Dictionary = KINDS[kind]
		ships._pirate_serial += 1
		var lateral: float = (float(index) - float(kinds.size() - 1) * 0.5) * 70.0
		var at: Vector2 = (route["sea"] as Vector2) + dir * (START_DISTANCE + float(index % 2) * 60.0) + side * lateral
		ships.pirates.append({"id": ships._pirate_serial, "pos": at, "hp": float(data["hp"]), "dock": dock, "kind": kind, "fleet": _serial, "max": float(data["hp"]), "lane": lateral})
		spent += float(data["cost"])
		index += 1
	fleet["points"] = spent
	fleets.append(fleet)
	launched += 1
	EventBus.notify(Tx.t("Enemy ships (%d) are sailing for your harbour!") % kinds.size(), GameEnums.NotificationKind.ERROR)
	return spent


## A treaty: this lord's fleets sail home.
func recall_lord(lord: int) -> void:
	for fleet: Dictionary in fleets:
		if int(fleet["lord"]) == lord:
			fleet["state"] = "retreat"


func on_day() -> void:
	for key: Variant in heat.keys():
		heat[key] = float(heat[key]) * 0.93


func _ships_of(fleet_id: int) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for pirate: Dictionary in ships.pirates:
		if int(pirate.get("fleet", 0)) == fleet_id:
			list.append(pirate)
	return list


## One simulated step for every fleet; ShipSystem calls this before it moves the old pirates.
func tick(step: float) -> void:
	for fleet: Dictionary in fleets.duplicate():
		var members: Array[Dictionary] = _ships_of(int(fleet["id"]))
		if members.is_empty():
			_end(fleet, false)
			continue
		if not ships.is_dock(int(fleet["dock"])):
			# The harbour is gone: pick another or go home.
			var other: int = choose_dock(int(fleet["level"]))
			if other < 0:
				fleet["state"] = "retreat"
			else:
				fleet["dock"] = other
		var route: Dictionary = ships.route_for(int(fleet["dock"]))
		if route.is_empty() or (route["berth"] as Array).is_empty():
			fleet["state"] = "retreat"
		fleet["timer"] = float(fleet["timer"]) + step
		_towers_shoot(members, step)
		_check_retreat(fleet, members)
		match String(fleet["state"]):
			"sail":
				var arrived: int = 0
				for ship: Dictionary in members:
					if _sail_to(ship, _stand_point(ship, route), step):
						arrived += 1
				if arrived >= maxi(1, members.size() * 3 / 4):
					fleet["state"] = "bombard"
					fleet["timer"] = 0.0
			"bombard":
				for ship: Dictionary in members:
					_sail_to(ship, _stand_point(ship, route), step)
					_fire(ship, step)
				var has_transport: bool = false
				for ship: Dictionary in members:
					has_transport = has_transport or String(ship["kind"]) == "transport"
				if float(fleet["timer"]) >= BOMBARD_SECONDS and has_transport:
					fleet["state"] = "land"
				elif float(fleet["timer"]) >= BOMBARD_SECONDS * 2.0:
					fleet["state"] = "retreat"
			"land":
				for ship: Dictionary in members:
					if String(ship["kind"]) == "transport":
						var berth: Vector2 = (route["berth"] as Array)[0]
						if _sail_to(ship, berth, step, 40.0):
							_unload(fleet, ship, berth)
					else:
						_sail_to(ship, _stand_point(ship, route), step)
						_fire(ship, step)
				if _count_kind(members, "transport") == 0:
					fleet["state"] = "bombard"
					fleet["timer"] = BOMBARD_SECONDS * 1.4
			"retreat":
				for ship: Dictionary in members:
					var home: Vector2 = (route["sea"] as Vector2) + (route["dir"] as Vector2) * (START_DISTANCE + 80.0) if not route.is_empty() else ship["pos"]
					if _sail_to(ship, home, step, 30.0):
						ships.pirates.erase(ship)
				if _ships_of(int(fleet["id"])).is_empty():
					_end(fleet, true)


func _count_kind(members: Array[Dictionary], kind: String) -> int:
	var count: int = 0
	for ship: Dictionary in members:
		if String(ship["kind"]) == kind and ships.pirates.has(ship):
			count += 1
	return count


func _stand_point(ship: Dictionary, route: Dictionary) -> Vector2:
	var data: Dictionary = KINDS[String(ship["kind"])]
	var landing: Vector2 = (route["berth"] as Array)[0]
	var dir: Vector2 = route["dir"] as Vector2
	var side := Vector2(-dir.y, dir.x)
	return landing + dir * float(data["stand"]) + side * float(ship.get("lane", 0.0)) * 0.5


## Moves a ship toward `goal`; true once it is there.
func _sail_to(ship: Dictionary, goal: Vector2, step: float, within: float = 24.0) -> bool:
	var here: Vector2 = ship["pos"]
	var gap: Vector2 = goal - here
	if gap.length() <= within:
		return true
	var speed: float = float((KINDS[String(ship["kind"])] as Dictionary)["speed"])
	ship["pos"] = here + gap.normalized() * minf(speed * step, gap.length())
	return false


## Warships shoot your ships first, then the nearest building on the shore.
func _fire(ship: Dictionary, step: float) -> void:
	var data: Dictionary = KINDS[String(ship["kind"])]
	if float(data["damage"]) <= 0.0:
		return
	var key: String = "nf%d" % int(ship["id"])
	var cooldown: float = maxf(0.0, float(_towers_cd.get(key, 0.0)) - step)
	_towers_cd[key] = cooldown
	if cooldown > 0.0:
		return
	var at: Vector2 = ship["pos"]
	var reach: float = float(data["range"])
	# Your ships.
	var best := Vector2i(-1, -1)
	var best_distance: float = reach
	for dock_key: Variant in ships.ships.keys():
		var list: Array = ships.ships[dock_key]
		for index: int in range(list.size()):
			if int((list[index] as Dictionary)["away"]) > 0:
				continue
			var distance: float = ships.position_of(int(dock_key), index).distance_to(at)
			if distance <= best_distance:
				best_distance = distance
				best = Vector2i(int(dock_key), index)
	if best.x >= 0:
		_towers_cd[key] = float(data["cooldown"])
		shot_fired.emit(at)
		var target: Dictionary = ships.ship_at_index(best.x, best.y)
		target["hp"] = ships.health_of(target) - float(data["damage"])
		if float(target["hp"]) <= 0.0:
			(ships.ships[best.x] as Array).remove_at(best.y)
			ships.seen_positions.clear()
			if ships.selected == best:
				ships.selected = Vector2i(-1, -1)
			EventBus.notify(Tx.t("One of your ships was sunk by the enemy fleet!"), GameEnums.NotificationKind.ERROR)
		return
	# The shore.
	var mark: BuildingInstance = null
	var mark_distance: float = reach
	for instance: BuildingInstance in ships.building_manager.get_all():
		if not instance.is_complete() or instance.definition_id == "keep":
			continue
		var distance: float = ships.military.building_centre(instance).distance_to(at)
		var bonus: float = 0.0 if instance.definition_id != "dock" else 50.0
		if distance - bonus <= mark_distance:
			mark_distance = distance - bonus
			mark = instance
	if mark != null:
		_towers_cd[key] = float(data["cooldown"])
		shot_fired.emit(at)
		ships.military.damage_building(mark.id, float(data["damage"]) * 2.5)


## Coastal towers and guard posts fire back; ships that reach 0 hp are sunk.
func _towers_shoot(members: Array[Dictionary], step: float) -> void:
	for instance: BuildingInstance in ships.building_manager.get_all():
		if not instance.is_complete() or (instance.definition_id != "tower" and instance.definition_id != "guard_post"):
			continue
		var key: String = "nt%d" % instance.id
		var cooldown: float = maxf(0.0, float(_towers_cd.get(key, 0.0)) - step)
		_towers_cd[key] = cooldown
		if cooldown > 0.0:
			continue
		var centre: Vector2 = ships.military.building_centre(instance)
		var target: Dictionary = {}
		var nearest: float = TOWER_RANGE
		for ship: Dictionary in members:
			var distance: float = (ship["pos"] as Vector2).distance_to(centre)
			if distance <= nearest and float(ship["hp"]) > 0.0:
				nearest = distance
				target = ship
		if not target.is_empty():
			_towers_cd[key] = TOWER_COOLDOWN
			target["hp"] = float(target["hp"]) - TOWER_DAMAGE * (1.0 + (ships.research.bonus("ranged_damage") if ships.research != null else 0.0))
	for ship: Dictionary in members:
		if float(ship["hp"]) <= 0.0 and ships.pirates.has(ship):
			ships.pirates.erase(ship)
			sunk += 1
			if ships.resource_manager.credit("gold", 15, "naval_sunk:%d:%d" % [int(ship["id"]), Time.get_ticks_usec()], "enemy ship bounty"):
				EventBus.notify(Tx.t("%s sunk! +15 gold.") % String((KINDS[String(ship["kind"])] as Dictionary)["name"]), GameEnums.NotificationKind.SUCCESS)


func _check_retreat(fleet: Dictionary, members: Array[Dictionary]) -> void:
	if String(fleet["state"]) == "retreat" or float(fleet["retreat"]) <= 0.25:
		return
	var alive: int = 0
	for ship: Dictionary in members:
		if float(ship["hp"]) > 0.0:
			alive += 1
	var hp_now: float = 0.0
	var hp_max: float = 0.0
	for ship: Dictionary in members:
		hp_now += maxf(0.0, float(ship["hp"]))
		hp_max += float(ship.get("max", ship["hp"]))
	if int(fleet["start"]) >= 2 and (float(alive) <= float(fleet["start"]) * (float(fleet["retreat"]) - 0.25) + 0.001 or hp_now <= hp_max * float(fleet["retreat"]) * 0.6):
		fleet["state"] = "retreat"
		EventBus.notify(Tx.t("The enemy fleet breaks off and sails away!"), GameEnums.NotificationKind.SUCCESS)


func _unload(fleet: Dictionary, ship: Dictionary, berth: Vector2) -> void:
	ships.pirates.erase(ship)
	var roles: Array[String] = UnitRoles.available(40, int(fleet["level"]) / 2, 1 + int(fleet["level"]) / 2)
	if int(fleet["level"]) < 2:
		roles = roles.filter(func(role: String) -> bool: return role == UnitRoles.MILITIA or role == UnitRoles.ARCHER or role == UnitRoles.SPEARMAN)
	if roles.is_empty():
		roles = [UnitRoles.MILITIA]
	var count: int = int(fleet["marines"])
	var made: int = 0
	for i: int in range(count):
		var role: String = roles[(i + int(fleet["id"])) % roles.size()]
		var id: int = ships.military.spawn_role(berth + Vector2.from_angle(float(i) * 0.9) * 70.0, role)
		if id > 0:
			made += 1
	landed_marines += made
	EventBus.notify(Tx.t("Enemy marines (%d) have landed at your harbour!") % made, GameEnums.NotificationKind.ERROR)


func _end(fleet: Dictionary, escaped: bool) -> void:
	fleets.erase(fleet)
	var dock: int = int(fleet["dock"])
	if not escaped:
		heat[dock] = float(heat.get(dock, 0.0)) + 1.0
		return
	# A fleet that got away remembers how hard the harbour hit it.
	heat[dock] = float(heat.get(dock, 0.0)) + 0.4


func serialize() -> Dictionary:
	return {"fleets": fleets.duplicate(true), "heat": heat.duplicate(), "sunk": sunk, "launched": launched, "marines": landed_marines, "serial": _serial}


func restore(state: Dictionary) -> void:
	reset()
	_serial = int(state.get("serial", 0))
	sunk = int(state.get("sunk", 0))
	launched = int(state.get("launched", 0))
	landed_marines = int(state.get("marines", 0))
	var saved_heat: Variant = state.get("heat", {})
	if typeof(saved_heat) == TYPE_DICTIONARY:
		for key: Variant in (saved_heat as Dictionary).keys():
			heat[int(key)] = float(saved_heat[key])
	var saved: Variant = state.get("fleets", [])
	if typeof(saved) == TYPE_ARRAY:
		for entry: Variant in saved:
			if typeof(entry) == TYPE_DICTIONARY:
				var fleet: Dictionary = (entry as Dictionary).duplicate(true)
				for key: String in ["id", "lord", "level", "dock", "start", "marines"]:
					fleet[key] = int(fleet.get(key, 0))
				for key: String in ["timer", "retreat", "points"]:
					fleet[key] = float(fleet.get(key, 0.0))
				fleet["state"] = String(fleet.get("state", "sail"))
				fleets.append(fleet)
