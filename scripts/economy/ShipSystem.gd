class_name ShipSystem
extends RefCounted

## Harbour life. A finished Dock holds up to three ships. Fishing boats raise the
## dock's catch; a trade cog sails to far markets and brings back gold.
## Ships take time to build, are saved with the game and vanish with their dock.

signal ship_launched(dock_id: int, kind: String)
signal cog_returned(dock_id: int, gold: int)

const DOCK: String = "dock"
const MAX_SHIPS: int = 3
const FISHING_BOAT: String = "fishing_boat"
const TRADE_COG: String = "trade_cog"
const TYPES: Dictionary = {
	FISHING_BOAT: {"name": "Fishing boat", "costs": {"wood": 40}, "seconds": 20.0, "model": "Boat", "length": 2.4,
		"info": "Adds 35% to the dock's catch."},
	TRADE_COG: {"name": "Trade cog", "costs": {"wood": 90, "gold": 30}, "seconds": 40.0, "model": "BoatWSail", "length": 3.4,
		"info": "Sails to far ports and returns with gold. Needs a Market."},
	TRANSPORT: {"name": "Transport", "costs": {"wood": 100}, "seconds": 30.0, "model": "BoatWSail", "length": 4.0,
		"info": "Ferries up to 8 villagers across water: order them to a far shore."},
	WAR_GALLEY: {"name": "War galley", "costs": {"wood": 120, "iron": 25}, "seconds": 50.0, "model": "Viking_boat", "length": 4.2,
		"info": "Fires on raiders near the shore. Click it, then right-click open water to sail."},
}
const WAR_GALLEY: String = "war_galley"
const TRANSPORT: String = "transport"
const TRANSPORT_CAPACITY: int = 8
const NEEDS_SHIPYARD: Array[String] = ["war_galley", "transport"]
const SPEED: float = 70.0  # world pixels per second
const GALLEY_RANGE: float = 300.0
const GALLEY_DAMAGE: float = 9.0
const GALLEY_COOLDOWN: float = 2.5
const VISITOR_CHANCE: float = 0.05
const VISITOR_GOLD: int = 20
const PIRATE_HEALTH: float = 60.0
const PIRATE_SPEED: float = 28.0
const PIRATE_CREW: int = 3
const PIRATE_BOUNTY: int = 30
const PIRATE_FIRST_DAY: int = 25
const PIRATE_CHANCE: float = 0.07
const PIRATE_RANGE: float = 190.0
const PIRATE_DAMAGE: float = 7.0
const PIRATE_COOLDOWN: float = 3.0
const SHIP_HEALTH: Dictionary = {"transport": 60.0, "fishing_boat": 40.0, "trade_cog": 60.0, "war_galley": 90.0}
const FISHING_BONUS: float = 0.35
const VOYAGE_DAYS: int = 4
const VOYAGE_GOLD: int = 45
const SEA_REACH_CELLS: int = 8

var building_manager: BuildingManager = null
var resource_manager: ResourceManager = null
var world_manager: WorldManager = null
var research: ResearchSystem = null
var military: MilitarySystem = null
var projectiles: ProjectileSystem = null
## Every selected ship (x = dock id, y = index); the first one is the primary, `selected`.
var selection: Array[Vector2i] = []
## The primary selected ship: x = dock id, y = index (-1 when none). Setting it selects just that ship.
var selected: Vector2i = Vector2i(-1, -1):
	get:
		return selection[0] if not selection.is_empty() else Vector2i(-1, -1)
	set(value):
		selection.clear()
		if value.x >= 0:
			selection.append(value)
## "dock:index" -> last position drawn by the view (so orders start from where a ship is).
var seen_positions: Dictionary = {}
var _cooldowns: Dictionary = {}
## Pirate ships sailing for a dock: {"id", "pos": Vector2, "hp": float, "dock": int}
var pirates: Array[Dictionary] = []
var population_manager: PopulationManager = null
## Active ferry jobs: {"ship": Dictionary, "dock": int, "ids": Array, "dest": Vector2, "land": Vector2,
## "state": "gather"|"sail"|"return", "clock": float}
var ferries: Array[Dictionary] = []
var rival_probe: Callable = Callable()
var naval := NavalAi.new()
var _water_astar: AStarGrid2D = null
var _pirate_serial: int = 0
var _rng := RandomNumberGenerator.new()

## dock id -> Array of {"kind": String, "away": int}  (away = days left at sea)
var ships: Dictionary = {}
## dock id -> {"kind": String, "left": float}
var building: Dictionary = {}
var _routes: Dictionary = {}
var _serial: int = 0


func setup(buildings: BuildingManager, resources: ResourceManager, world: WorldManager) -> void:
	building_manager = buildings
	resource_manager = resources
	world_manager = world
	naval.setup(self)


func reset() -> void:
	ferries.clear()
	_water_astar = null
	pirates.clear()
	naval.reset()
	selected = Vector2i(-1, -1)
	seen_positions.clear()
	_cooldowns.clear()
	ships.clear()
	building.clear()
	_routes.clear()


func is_dock(building_id: int) -> bool:
	var instance: BuildingInstance = building_manager.get_instance(building_id)
	return instance != null and instance.definition_id == DOCK and instance.is_complete()


func ships_at(dock_id: int) -> Array:
	return ships.get(dock_id, [])


func count_at(dock_id: int) -> int:
	return ships_at(dock_id).size() + (1 if building.has(dock_id) else 0)


func count_of(dock_id: int, kind: String) -> int:
	var total: int = 0
	for ship: Dictionary in ships_at(dock_id):
		if String(ship["kind"]) == kind:
			total += 1
	return total


## Extra catch fraction for a workplace building (only docks have any).
func yield_bonus(building_id: int) -> float:
	var boats: int = 0
	for ship: Dictionary in ships_at(building_id):
		if String(ship["kind"]) == FISHING_BOAT and not bool(ship.get("ordered", false)):
			boats += 1
	return FISHING_BONUS * float(boats)


func has_shipyard() -> bool:
	for instance: BuildingInstance in building_manager.get_all():
		if instance.definition_id == "shipyard" and instance.is_complete():
			return true
	return false


func has_market() -> bool:
	for instance: BuildingInstance in building_manager.get_all():
		if instance.definition_id == "market" and instance.is_complete():
			return true
	return false


## Returns {"ok", "reason"}. Pays up front and starts a build.
func order(dock_id: int, kind: String) -> Dictionary:
	if not TYPES.has(kind):
		return {"ok": false, "reason": Tx.t("Unknown ship.")}
	if not is_dock(dock_id):
		return {"ok": false, "reason": Tx.t("Ships are built at a finished dock.")}
	if NEEDS_SHIPYARD.has(kind) and not has_shipyard():
		return {"ok": false, "reason": Tx.t("Build a Shipyard first.")}
	if building.has(dock_id):
		return {"ok": false, "reason": Tx.t("The shipwrights are already busy at this dock.")}
	if count_at(dock_id) >= MAX_SHIPS:
		return {"ok": false, "reason": Tx.t("This dock has room for %d ships.") % MAX_SHIPS}
	var costs: Dictionary = TYPES[kind]["costs"]
	if not resource_manager.can_afford(costs):
		return {"ok": false, "reason": resource_manager.shortfall_text(costs)}
	_serial += 1
	for resource_id: Variant in costs.keys():
		resource_manager.debit(String(resource_id), int(costs[resource_id]), "ship:%d:%d:%d" % [dock_id, _serial, Time.get_ticks_usec()], "ship")
	building[dock_id] = {"kind": kind, "left": float(TYPES[kind]["seconds"])}
	return {"ok": true, "reason": ""}


func progress(dock_id: int) -> float:
	if not building.has(dock_id):
		return 0.0
	var entry: Dictionary = building[dock_id]
	var total: float = float(TYPES[String(entry["kind"])]["seconds"])
	return clampf(1.0 - float(entry["left"]) / total, 0.0, 1.0)


func on_simulation_tick(step: float) -> void:
	_move_and_fire(step)
	for dock_id: Variant in building.keys():
		if not is_dock(int(dock_id)):
			continue
		var entry: Dictionary = building[dock_id]
		entry["left"] = float(entry["left"]) - step
		if float(entry["left"]) <= 0.0:
			var list: Array = ships.get(dock_id, [])
			list.append({"kind": String(entry["kind"]), "away": 0})
			ships[dock_id] = list
			building.erase(dock_id)
			EventBus.notify(Tx.t("A %s was launched.") % Tx.t(String(TYPES[String(entry["kind"])]["name"])).to_lower(), GameEnums.NotificationKind.SUCCESS)
			ship_launched.emit(int(dock_id), String(entry["kind"]))


func on_day_passed(day: int, _season_id: String, _year: int) -> void:
	if day >= 15 and has_market() and _rng.randf() < VISITOR_CHANCE:
		for dock_key: Variant in ships.keys():
			if is_dock(int(dock_key)):
				var gift: int = VISITOR_GOLD
				if resource_manager.credit("gold", gift, "visitor:%d:%d" % [day, Time.get_ticks_usec()], "foreign traders"):
					EventBus.notify(Tx.t("Foreign merchants put in at your harbour and buy your goods: +%d gold.") % gift, GameEnums.NotificationKind.SUCCESS)
				break
	naval.on_day()
	# Pirates are independent of the rival lords, whose fleets come from their own strength.
	if day >= PIRATE_FIRST_DAY and pirates.is_empty() and _rng.randf() < PIRATE_CHANCE:
		var fleet: int = clampi(1 + (day - PIRATE_FIRST_DAY) / 30, 1, 4)
		for i: int in range(fleet):
			launch_pirates(-1, float(i) * 90.0)
	for dock_id: Variant in ships.keys().duplicate():
		if not is_dock(int(dock_id)):
			ships.erase(dock_id)
			building.erase(dock_id)
			_routes.erase(dock_id)
			continue
		for ship: Dictionary in ships[dock_id]:
			if String(ship["kind"]) != TRADE_COG or bool(ship.get("ordered", false)):
				continue
			if int(ship["away"]) > 0:
				ship["away"] = int(ship["away"]) - 1
				if int(ship["away"]) == 0:
					_return_cog(int(dock_id))
			elif has_market():
				ship["away"] = VOYAGE_DAYS


func _return_cog(dock_id: int) -> void:
	var gold: int = VOYAGE_GOLD
	if research != null:
		gold = int(round(float(gold) * (1.0 + research.bonus("trade_sell"))))
	if resource_manager.credit("gold", gold, "voyage:%d:%d" % [dock_id, Time.get_ticks_usec()], "trade voyage"):
		EventBus.notify(Tx.t("A trade cog returned with %d gold.") % gold, GameEnums.NotificationKind.SUCCESS)
		cog_returned.emit(dock_id, gold)


## World-pixel points for drawing: {"berth": [Vector2...], "sea": Vector2, "dir": Vector2}.
## Berths line up on water beside the dock; the sea point lies open water out from it.
func route_for(dock_id: int) -> Dictionary:
	if _routes.has(dock_id):
		return _routes[dock_id]
	var instance: BuildingInstance = building_manager.get_instance(dock_id)
	if instance == null:
		return {}
	var definition: BuildingDefinition = building_manager.get_definition(instance.definition_id)
	var size: Vector2i = instance.get_footprint(definition)
	var grid: GridManager = world_manager.grid
	var shore := Vector2i(-1, -1)
	var direction := Vector2i.ZERO
	for y: int in range(instance.origin.y, instance.origin.y + size.y):
		for x: int in range(instance.origin.x, instance.origin.x + size.x):
			for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var cell := Vector2i(x, y) + step
				if shore.x < 0 and grid.is_inside(cell) and _is_water(cell):
					shore = cell
					direction = step
	var route: Dictionary = {"berth": [], "sea": Vector2.ZERO, "dir": Vector2(direction)}
	if shore.x < 0:
		_routes[dock_id] = route
		return route
	var side := Vector2i(direction.y, direction.x)
	var used: Array[Vector2i] = []
	var offsets: Array[int] = [0, 2, -2, 4, -4, 6, -6]
	for i: int in range(MAX_SHIPS):
		var cell: Vector2i = shore + direction
		for k: int in offsets:
			var candidate: Vector2i = shore + direction + side * k
			if grid.is_inside(candidate) and _is_water(candidate) and not used.has(candidate):
				cell = candidate
				break
		used.append(cell)
		(route["berth"] as Array).append(grid.cell_to_world(cell))
	var far: Vector2i = shore
	for i: int in range(1, SEA_REACH_CELLS):
		var next: Vector2i = shore + direction * i
		if grid.is_inside(next) and _is_water(next):
			far = next
		else:
			break
	route["sea"] = grid.cell_to_world(far)
	_routes[dock_id] = route
	return route


func _is_water(cell: Vector2i) -> bool:
	return world_manager.get_terrain_id(cell) == "water"


func serialize() -> Dictionary:
	var out_ships: Dictionary = {}
	for dock_id: Variant in ships.keys():
		var saved: Array = []
		for ship: Dictionary in ships[dock_id]:
			var copy: Dictionary = {"kind": ship["kind"], "away": ship["away"]}
			if ship.has("hp"):
				copy["hp"] = ship["hp"]
			if bool(ship.get("ordered", false)):
				copy["ordered"] = true
				var pos: Vector2 = ship["pos"]
				copy["pos"] = [pos.x, pos.y]
				if ship.has("goal"):
					var goal: Vector2 = ship["goal"]
					copy["goal"] = [goal.x, goal.y]
			saved.append(copy)
		out_ships[str(dock_id)] = saved
	var out_building: Dictionary = {}
	for dock_id: Variant in building.keys():
		out_building[str(dock_id)] = (building[dock_id] as Dictionary).duplicate()
	var out_pirates: Array = []
	for pirate: Dictionary in pirates:
		var at: Vector2 = pirate["pos"]
		var saved_pirate: Dictionary = {"id": pirate["id"], "x": at.x, "y": at.y, "hp": pirate["hp"], "dock": pirate["dock"]}
		if pirate.has("fleet"):
			saved_pirate["kind"] = pirate["kind"]
			saved_pirate["fleet"] = pirate["fleet"]
			saved_pirate["max"] = pirate.get("max", pirate["hp"])
			saved_pirate["lane"] = pirate.get("lane", 0.0)
		out_pirates.append(saved_pirate)
	return {"ships": out_ships, "building": out_building, "pirates": out_pirates, "naval": naval.serialize()}


func restore(state: Dictionary) -> void:
	reset()
	var raw_ships: Variant = state.get("ships", {})
	if typeof(raw_ships) == TYPE_DICTIONARY:
		for key: Variant in (raw_ships as Dictionary).keys():
			var list: Array = []
			for entry: Variant in (raw_ships as Dictionary)[key]:
				if typeof(entry) == TYPE_DICTIONARY and TYPES.has(String((entry as Dictionary).get("kind", ""))):
					var restored: Dictionary = {"kind": String(entry["kind"]), "away": maxi(0, int(entry.get("away", 0)))}
					if entry.has("hp"):
						restored["hp"] = float(entry["hp"])
					if bool(entry.get("ordered", false)) and typeof(entry.get("pos")) == TYPE_ARRAY and (entry["pos"] as Array).size() >= 2:
						restored["ordered"] = true
						restored["pos"] = Vector2(float(entry["pos"][0]), float(entry["pos"][1]))
						if typeof(entry.get("goal")) == TYPE_ARRAY and (entry["goal"] as Array).size() >= 2:
							restored["goal"] = Vector2(float(entry["goal"][0]), float(entry["goal"][1]))
					list.append(restored)
			if not list.is_empty():
				ships[int(key)] = list
				for restored_ship: Dictionary in list:
					if restored_ship.has("goal") and restored_ship.has("pos") and world_manager != null:
						restored_ship["route"] = water_path(restored_ship["pos"], restored_ship["goal"])
	var raw_pirates: Variant = state.get("pirates", [])
	if typeof(raw_pirates) == TYPE_ARRAY:
		for entry: Variant in raw_pirates:
			if typeof(entry) == TYPE_DICTIONARY:
				_pirate_serial = maxi(_pirate_serial, int((entry as Dictionary).get("id", 0)))
				var revived: Dictionary = {"id": int(entry.get("id", 0)), "pos": Vector2(float(entry.get("x", 0.0)), float(entry.get("y", 0.0))), "hp": float(entry.get("hp", PIRATE_HEALTH)), "dock": int(entry.get("dock", -1))}
				if (entry as Dictionary).has("fleet") and NavalAi.KINDS.has(String(entry.get("kind", ""))):
					revived["kind"] = String(entry["kind"])
					revived["fleet"] = int(entry["fleet"])
					revived["max"] = float(entry.get("max", revived["hp"]))
					revived["lane"] = float(entry.get("lane", 0.0))
				pirates.append(revived)
	if typeof(state.get("naval", null)) == TYPE_DICTIONARY:
		naval.restore(state["naval"] as Dictionary)
	var raw_building: Variant = state.get("building", {})
	if typeof(raw_building) == TYPE_DICTIONARY:
		for key: Variant in (raw_building as Dictionary).keys():
			var entry: Variant = (raw_building as Dictionary)[key]
			if typeof(entry) == TYPE_DICTIONARY and TYPES.has(String((entry as Dictionary).get("kind", ""))):
				building[int(key)] = {"kind": String(entry["kind"]), "left": float(entry.get("left", 1.0))}


# --- commands -------------------------------------------------------------------

func ship_at_index(dock_id: int, index: int) -> Dictionary:
	var list: Array = ships_at(dock_id)
	if index < 0 or index >= list.size():
		return {}
	return list[index]


## Where a ship is in world pixels: ordered ships by the simulation, others where the view drew them
## (falling back to their berth).
func position_of(dock_id: int, index: int) -> Vector2:
	var ship: Dictionary = ship_at_index(dock_id, index)
	if ship.is_empty():
		return Vector2.INF
	if ship.has("pos"):
		return ship["pos"]
	var key: String = "%d:%d" % [dock_id, index]
	if seen_positions.has(key):
		return seen_positions[key]
	var berths: Array = route_for(dock_id).get("berth", [])
	return berths[mini(index, berths.size() - 1)] if not berths.is_empty() else Vector2.INF


## The ship (dock x, index y) whose hull is within `radius` of a world point, or (-1, -1).
func ship_near(world_position: Vector2, radius: float) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_distance: float = radius
	for dock_key: Variant in ships.keys():
		var list: Array = ships[dock_key]
		for index: int in range(list.size()):
			if int((list[index] as Dictionary)["away"]) > 0:
				continue
			var d: float = position_of(int(dock_key), index).distance_to(world_position)
			if d <= best_distance:
				best_distance = d
				best = Vector2i(int(dock_key), index)
	return best


func select(dock_id: int, index: int, additive: bool = false) -> void:
	var ship := Vector2i(dock_id, index)
	if ship_at_index(dock_id, index).is_empty():
		if not additive:
			selection.clear()
		return
	if additive:
		# Shift-click adds a ship, or takes it out again when it is already picked.
		if selection.has(ship):
			selection.erase(ship)
		else:
			selection.append(ship)
	else:
		selection = [ship]


func select_many(ships_to_pick: Array, additive: bool = false) -> void:
	if not additive:
		selection.clear()
	for ship: Variant in ships_to_pick:
		if not selection.has(ship as Vector2i) and not ship_at_index((ship as Vector2i).x, (ship as Vector2i).y).is_empty():
			selection.append(ship as Vector2i)


func is_selected(dock_id: int, index: int) -> bool:
	return selection.has(Vector2i(dock_id, index))


func has_selection() -> bool:
	for ship: Vector2i in selection:
		if not ship_at_index(ship.x, ship.y).is_empty():
			return true
	return false


## Ships (in port or at sea, not away on a voyage) whose hull lies inside a world rectangle.
func ships_in_rect(rect: Rect2) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for dock_key: Variant in ships.keys():
		var list: Array = ships[dock_key]
		for index: int in range(list.size()):
			if int((list[index] as Dictionary)["away"]) > 0:
				continue
			if rect.has_point(position_of(int(dock_key), index)):
				found.append(Vector2i(int(dock_key), index))
	return found


## Every ship of the same kind as the given one inside a world rectangle (double-click).
func same_kind_in_rect(ship: Vector2i, rect: Rect2) -> Array[Vector2i]:
	var kind: String = String(ship_at_index(ship.x, ship.y).get("kind", ""))
	var found: Array[Vector2i] = []
	for candidate: Vector2i in ships_in_rect(rect):
		if String(ship_at_index(candidate.x, candidate.y).get("kind", "")) == kind:
			found.append(candidate)
	return found


## Sends every selected ship to open water around `target`, each to its own spot so the fleet does not pile up
## on one point. Returns {"ok", "reason", "moved"}.
func order_move_selected(target: Vector2) -> Dictionary:
	var moved: int = 0
	var last_reason: String = Tx.t("No ship is selected.")
	var grid: GridManager = world_manager.grid
	var count: int = selection.size()
	for i: int in range(count):
		var ship: Vector2i = selection[i]
		var spot: Vector2 = target
		if count > 1:
			# A ring of spots (or a single file for a big fleet) around the click, nearest free water wins.
			var angle: float = TAU * float(i) / float(count)
			var radius: float = 26.0 + 10.0 * float(count)
			spot = target + (Vector2.from_angle(angle) * radius if i > 0 else Vector2.ZERO)
			if not grid.is_inside(grid.world_to_cell(spot)) or not _is_water(grid.world_to_cell(spot)):
				spot = target
		var result: Dictionary = order_move(ship.x, ship.y, spot)
		if bool(result["ok"]):
			moved += 1
		else:
			last_reason = String(result["reason"])
	return {"ok": moved > 0, "reason": "" if moved > 0 else last_reason, "moved": moved}


## Sends a ship to open water. Returns {"ok", "reason"}.
func order_move(dock_id: int, index: int, target: Vector2) -> Dictionary:
	var ship: Dictionary = ship_at_index(dock_id, index)
	if ship.is_empty():
		return {"ok": false, "reason": Tx.t("No such ship.")}
	if int(ship["away"]) > 0:
		return {"ok": false, "reason": Tx.t("That ship is on a voyage.")}
	var grid: GridManager = world_manager.grid
	var cell: Vector2i = grid.world_to_cell(target)
	if not grid.is_inside(cell) or not _is_water(cell):
		return {"ok": false, "reason": Tx.t("Ships can only sail on open water.")}
	if not ship.has("pos"):
		ship["pos"] = position_of(dock_id, index)
	var route: Array[Vector2] = water_path(ship["pos"], grid.cell_to_world(cell))
	if route.is_empty():
		return {"ok": false, "reason": Tx.t("There is no sea route there.")}
	ship["route"] = route
	ship["goal"] = grid.cell_to_world(cell)
	ship["ordered"] = true
	EventBus.destination_marked.emit(ship["goal"], "sail", {})
	return {"ok": true, "reason": ""}


## Waypoints (world pixels) over open water between two points, or [] if the water does not connect.
func water_path(from_world: Vector2, to_world: Vector2) -> Array[Vector2]:
	var result: Array[Vector2] = []
	var grid: GridManager = world_manager.grid
	if _water_astar == null:
		_water_astar = AStarGrid2D.new()
		_water_astar.region = Rect2i(Vector2i.ZERO, grid.size)
		_water_astar.cell_size = Vector2(grid.cell_size, grid.cell_size)
		_water_astar.offset = Vector2(grid.cell_size * 0.5, grid.cell_size * 0.5)
		_water_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		_water_astar.update()
		for y: int in range(grid.size.y):
			for x: int in range(grid.size.x):
				if not _is_water(Vector2i(x, y)):
					_water_astar.set_point_solid(Vector2i(x, y), true)
	var start: Vector2i = _nearest_water(grid.world_to_cell(from_world))
	var goal: Vector2i = grid.world_to_cell(to_world)
	if start.x < 0 or not grid.is_inside(goal) or not _is_water(goal):
		return result
	for point: Vector2 in _water_astar.get_point_path(start, goal, false):
		result.append(point)
	if result.size() > 1:
		result.remove_at(0)
	return result


func _nearest_water(cell: Vector2i) -> Vector2i:
	var grid: GridManager = world_manager.grid
	for radius: int in range(0, 4):
		for y: int in range(-radius, radius + 1):
			for x: int in range(-radius, radius + 1):
				var candidate := cell + Vector2i(x, y)
				if grid.is_inside(candidate) and _is_water(candidate):
					return candidate
	return Vector2i(-1, -1)


## Sends an ordered ship back to its berth and its normal duty.
func recall(dock_id: int, index: int) -> bool:
	var ship: Dictionary = ship_at_index(dock_id, index)
	if ship.is_empty() or not bool(ship.get("ordered", false)):
		return false
	ship.erase("ordered")
	ship.erase("goal")
	ship.erase("route")
	ship.erase("pos")
	return true


## A pirate ship appears at sea off a random dock and heads for it. Returns false with no dock.
func launch_pirates(dock_id: int = -1, extra_distance: float = 0.0) -> bool:
	var docks: Array[int] = []
	for key: Variant in ships.keys():
		if is_dock(int(key)):
			docks.append(int(key))
	if dock_id < 0 and not docks.is_empty():
		dock_id = docks[_rng.randi() % docks.size()]
	if dock_id < 0 or not is_dock(dock_id):
		return false
	var route: Dictionary = route_for(dock_id)
	if route.is_empty() or (route["berth"] as Array).is_empty():
		return false
	var start: Vector2 = (route["sea"] as Vector2) + Vector2(route["dir"]) * (520.0 + extra_distance)
	_pirate_serial += 1
	pirates.append({"id": _pirate_serial, "pos": start, "hp": PIRATE_HEALTH, "dock": dock_id})
	var lords_now: int = int(rival_probe.call()) if rival_probe.is_valid() else 0
	EventBus.notify(Tx.t("A rival lord's raiding ships close on the harbour! Man your war galleys.") if lords_now > 0 else Tx.t("Pirate sails on the horizon! Man your war galleys."), GameEnums.NotificationKind.ERROR)
	return true


func _move_pirates(step: float) -> void:
	for pirate: Dictionary in pirates.duplicate():
		# War galleys in range shoot it.
		for dock_key: Variant in ships.keys():
			var list: Array = ships[dock_key]
			for index: int in range(list.size()):
				if String((list[index] as Dictionary)["kind"]) != WAR_GALLEY or int((list[index] as Dictionary)["away"]) > 0:
					continue
				var key: String = "p%d:%d:%d" % [int(dock_key), index, int(pirate["id"])]
				var cooldown: float = maxf(0.0, float(_cooldowns.get(key, 0.0)) - step)
				_cooldowns[key] = cooldown
				if cooldown <= 0.0 and position_of(int(dock_key), index).distance_to(pirate["pos"]) <= GALLEY_RANGE:
					_cooldowns[key] = GALLEY_COOLDOWN
					pirate["hp"] = float(pirate["hp"]) - GALLEY_DAMAGE * (1.0 + (research.bonus("ranged_damage") if research != null else 0.0))
		if pirate.has("fleet"):
			# An enemy fleet: its own AI moves and fires it; here it only sinks.
			if float(pirate["hp"]) <= 0.0:
				pirates.erase(pirate)
				naval.sunk += 1
				if resource_manager.credit("gold", 15, "naval_sunk:%d:%d" % [int(pirate["id"]), Time.get_ticks_usec()], "enemy ship bounty"):
					EventBus.notify(Tx.t("An enemy ship is sunk! +15 gold."), GameEnums.NotificationKind.SUCCESS)
			continue
		_pirate_fire(pirate, step)
		if float(pirate["hp"]) <= 0.0:
			pirates.erase(pirate)
			if resource_manager.credit("gold", PIRATE_BOUNTY, "pirate:%d:%d" % [int(pirate["id"]), Time.get_ticks_usec()], "pirate bounty"):
				EventBus.notify(Tx.t("The pirate ship is sunk! +%d gold.") % PIRATE_BOUNTY, GameEnums.NotificationKind.SUCCESS)
			continue
		var route: Dictionary = route_for(int(pirate["dock"]))
		if route.is_empty() or not is_dock(int(pirate["dock"])):
			pirates.erase(pirate)
			continue
		var landing: Vector2 = (route["berth"] as Array)[0]
		var here: Vector2 = pirate["pos"]
		var to_dock: Vector2 = landing - here
		if to_dock.length() <= 40.0:
			pirates.erase(pirate)
			if military != null:
				military.spawn_raid_from(landing, PIRATE_CREW, to_dock.angle() + PI)
			EventBus.notify(Tx.t("Pirates have landed at the dock!"), GameEnums.NotificationKind.ERROR)
		else:
			pirate["pos"] = here + to_dock.normalized() * minf(PIRATE_SPEED * step, to_dock.length())


## A pirate ship shoots the nearest of your ships within range; a ship with no health left sinks.
func _pirate_fire(pirate: Dictionary, step: float) -> void:
	var key: String = "pf%d" % int(pirate["id"])
	var cooldown: float = maxf(0.0, float(_cooldowns.get(key, 0.0)) - step)
	_cooldowns[key] = cooldown
	if cooldown > 0.0:
		return
	var best := Vector2i(-1, -1)
	var best_distance: float = PIRATE_RANGE
	for dock_key: Variant in ships.keys():
		var list: Array = ships[dock_key]
		for index: int in range(list.size()):
			if int((list[index] as Dictionary)["away"]) > 0:
				continue
			var d: float = position_of(int(dock_key), index).distance_to(pirate["pos"])
			if d <= best_distance:
				best_distance = d
				best = Vector2i(int(dock_key), index)
	if best.x < 0:
		return
	_cooldowns[key] = PIRATE_COOLDOWN
	var ship: Dictionary = ship_at_index(best.x, best.y)
	ship["hp"] = health_of(ship) - PIRATE_DAMAGE
	if float(ship["hp"]) <= 0.0:
		var name: String = String(TYPES[String(ship["kind"])]["name"]).to_lower()
		(ships[best.x] as Array).remove_at(best.y)
		if selected == best:
			selected = Vector2i(-1, -1)
		seen_positions.clear()
		EventBus.notify(Tx.t("A %s was sunk by pirates!") % Tx.t(name).to_lower(), GameEnums.NotificationKind.ERROR)


func health_of(ship: Dictionary) -> float:
	return float(ship.get("hp", SHIP_HEALTH.get(String(ship["kind"]), 40.0)))


func _move_and_fire(step: float) -> void:
	_run_ferries(step)
	naval.tick(step)
	_move_pirates(step)
	for dock_key: Variant in ships.keys():
		var dock_id: int = int(dock_key)
		var list: Array = ships[dock_key]
		for index: int in range(list.size()):
			var ship: Dictionary = list[index]
			if bool(ship.get("ordered", false)) and ship.has("goal"):
				var here: Vector2 = ship["pos"]
				var goal: Vector2 = ship["goal"]
				var legs: Array = ship.get("route", [])
				if not legs.is_empty():
					goal = legs[0]
					if here.distance_to(goal) <= SPEED * step:
						legs.remove_at(0)
						if legs.is_empty():
							goal = ship["goal"]
				var to_goal: Vector2 = goal - here
				if to_goal.length() <= SPEED * step:
					ship["pos"] = goal
					if (ship.get("route", []) as Array).is_empty():
						ship.erase("goal")
						ship.erase("route")
				else:
					ship["pos"] = here + to_goal.normalized() * SPEED * step
			if String(ship["kind"]) != WAR_GALLEY or military == null or int(ship["away"]) > 0:
				continue
			var key: String = "%d:%d" % [dock_id, index]
			var cooldown: float = maxf(0.0, float(_cooldowns.get(key, 0.0)) - step)
			_cooldowns[key] = cooldown
			if cooldown > 0.0:
				continue
			var at: Vector2 = position_of(dock_id, index)
			if at.x == INF:
				continue
			var target_id: int = military.get_enemy_at(at, GALLEY_RANGE)
			if target_id < 0:
				continue
			_cooldowns[key] = GALLEY_COOLDOWN
			var damage: float = GALLEY_DAMAGE * (1.0 + (research.bonus("ranged_damage") if research != null else 0.0))
			if projectiles != null:
				projectiles.fire(at, "enemy", target_id, damage)
			else:
				military.damage_enemy(target_id, damage)


# --- ferries ------------------------------------------------------------------

## Called for a group move order. If the destination cannot be walked to but a free transport
## exists, the group boards it at its dock and is carried across. Returns true if it took over.
func try_ferry(ids: Array, destination: Vector2) -> bool:
	if population_manager == null or ids.is_empty():
		return false
	var nav: NavigationService = population_manager.navigation
	var first: Villager = population_manager.get_villager_node(int(ids[0]))
	if first == null:
		return false
	var grid: GridManager = world_manager.grid
	var land_cell: Vector2i = nav.get_nearest_walkable_cell(grid.world_to_cell(destination))
	if land_cell.x < 0:
		return false
	var path: PackedVector2Array = nav.find_path(first.global_position, destination)
	if not path.is_empty() and grid.world_to_cell(path[path.size() - 1]) == land_cell:
		return false  # reachable on foot
	# A free transport, nearest to the group.
	var best: Dictionary = {}
	var best_dock: int = -1
	var best_distance: float = INF
	for dock_key: Variant in ships.keys():
		for ship: Dictionary in ships[dock_key]:
			if String(ship["kind"]) != TRANSPORT or int(ship["away"]) > 0 or bool(ship.get("ordered", false)) or _is_ferrying(ship):
				continue
			var dock_at: Vector2 = _dock_door(int(dock_key))
			var d: float = dock_at.distance_to(first.global_position)
			if d < best_distance:
				best_distance = d
				best = ship
				best_dock = int(dock_key)
	if best.is_empty():
		return false
	# Where the boat should put in: the water cell next to the landing that the boat can reach.
	var index: int = (ships[best_dock] as Array).find(best)
	var from_pos: Vector2 = position_of(best_dock, index)
	var landing_water := Vector2i(-1, -1)
	var landing_distance: float = INF
	for radius: int in range(1, 9):
		for y: int in range(-radius, radius + 1):
			for x: int in range(-radius, radius + 1):
				var cell := land_cell + Vector2i(x, y)
				if grid.is_inside(cell) and _is_water(cell):
					var d2: float = float(x * x + y * y)
					if d2 < landing_distance:
						landing_distance = d2
						landing_water = cell
		if landing_water.x >= 0:
			break
	if landing_water.x < 0 or water_path(from_pos, grid.cell_to_world(landing_water)).is_empty():
		return false
	var crew: Array = ids.slice(0, TRANSPORT_CAPACITY)
	ferries.append({"ship": best, "dock": best_dock, "ids": crew, "dest": destination, "land": grid.cell_to_world(land_cell),
		"water": grid.cell_to_world(landing_water), "state": "gather", "clock": 0.0})
	population_manager.command_move(crew, _dock_door(best_dock), true)
	EventBus.notify(Tx.t("%d villager(s) head for the dock to be ferried across.") % crew.size(), GameEnums.NotificationKind.INFO)
	return true


func _is_ferrying(ship: Dictionary) -> bool:
	for job: Dictionary in ferries:
		if job["ship"] == ship:
			return true
	return false


func _dock_door(dock_id: int) -> Vector2:
	var instance: BuildingInstance = building_manager.get_instance(dock_id)
	if instance == null:
		return Vector2.INF
	return world_manager.grid.cell_to_world(instance.origin + Vector2i(1, 1))


func _run_ferries(step: float) -> void:
	for job: Dictionary in ferries.duplicate():
		var ship: Dictionary = job["ship"]
		var dock_id: int = int(job["dock"])
		var index: int = (ships.get(dock_id, []) as Array).find(ship)
		if index < 0 or not is_dock(dock_id):
			_abort_ferry(job)
			continue
		job["clock"] = float(job["clock"]) + step
		var at: Vector2 = position_of(dock_id, index)
		match String(job["state"]):
			"gather":
				var near: Array = []
				for id: Variant in job["ids"]:
					var node: Villager = population_manager.get_villager_node(int(id))
					if node != null and node.global_position.distance_to(_dock_door(dock_id)) < 80.0:
						near.append(id)
				if near.size() == (job["ids"] as Array).size() or float(job["clock"]) > 40.0:
					if near.is_empty():
						_abort_ferry(job)
						continue
					job["ids"] = near
					var result: Dictionary = order_move(dock_id, index, job["water"])
					if not bool(result["ok"]):
						_abort_ferry(job)
						continue
					job["state"] = "sail"
			"sail":
				_carry(job, at)
				if not bool(ship.get("ordered", false)) or not ship.has("goal"):
					for k: int in range((job["ids"] as Array).size()):
						var id: int = int(job["ids"][k])
						var node: Villager = population_manager.get_villager_node(id)
						if node != null:
							node.global_position = (job["land"] as Vector2) + Vector2(float(k % 3) - 1.0, float(k / 3)) * 14.0
					population_manager.command_move(job["ids"], job["dest"], true)
					EventBus.notify(Tx.t("The ferry has landed."), GameEnums.NotificationKind.SUCCESS)
					recall(dock_id, index)
					ferries.erase(job)


## Boarded villagers ride along with the boat.
func _carry(job: Dictionary, ship_position: Vector2) -> void:
	for k: int in range((job["ids"] as Array).size()):
		var node: Villager = population_manager.get_villager_node(int(job["ids"][k]))
		if node != null:
			node.set_path(PackedVector2Array())
			node.global_position = ship_position + Vector2(float(k % 3) - 1.0, float(k / 3) - 0.5) * 10.0


func _abort_ferry(job: Dictionary) -> void:
	ferries.erase(job)
	for id: Variant in job["ids"]:
		var node: Villager = population_manager.get_villager_node(int(id))
		if node != null:
			node.global_position = population_manager.navigation.get_nearest_walkable_world(node.global_position)
	EventBus.notify(Tx.t("The ferry could not complete its crossing."), GameEnums.NotificationKind.WARNING)
