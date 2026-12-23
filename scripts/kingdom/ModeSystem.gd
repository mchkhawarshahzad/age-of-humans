class_name ModeSystem
extends RefCounted
## Game modes beyond the plain skirmish. A mode picks the opponents and the rules for winning;
## the rest of the game (raids, rival lords, fleets) runs as usual. Checked once a day.
##
##  custom      Custom Skirmish: opponent, lords, skill, personality, map and resources are all yours.
##  survival    Survive SURVIVE_DAYS days of ever-larger raids.
##  conquest    Destroy every rival stronghold (two lords).
##  koth        King of the Hill: hold the marked hill with your soldiers for HOLD_DAYS days while
##              the rival lords keep sending warbands to take it.
##  fortress    Fortress Defense: rich start, early frequent waves; repel FORTRESS_WAVES.
##  economic    Economic Victory: no enemies; reach the population, gold and trade targets.
##  naval       Naval Conquest: rival fleets raid your harbour; sink NAVAL_SINK enemy ships.
##  free        Free Building: sandbox, no enemies, no defeat.

const CUSTOM: String = "custom"
const SURVIVAL: String = "survival"
const CONQUEST: String = "conquest"
const KOTH: String = "koth"
const FORTRESS: String = "fortress"
const ECONOMIC: String = "economic"
const NAVAL: String = "naval"
const FREE: String = "free"
const IDS: Array[String] = [CUSTOM, SURVIVAL, CONQUEST, KOTH, FORTRESS, ECONOMIC, NAVAL, FREE]

const DEFS: Dictionary = {
	"custom": {"label": "Custom Skirmish", "desc": "Choose the opponent, number of lords, skill, personality, map and starting resources yourself."},
	"survival": {"label": "Survival", "desc": "Endless, growing raids. Hold out for 60 days.", "days": 60},
	"conquest": {"label": "Conquest", "desc": "Two rival lords. Destroy both strongholds."},
	"koth": {"label": "King of the Hill", "desc": "Hold the marked hill with your soldiers for 15 days; rival warbands keep coming for it.", "days": 15},
	"fortress": {"label": "Fortress Defense", "desc": "A rich start, early frequent waves. Repel 12 waves.", "waves": 12},
	"economic": {"label": "Economic Victory", "desc": "No enemies. Reach 50 villagers, 400 gold and a working market.", "population": 50, "gold": 400},
	"naval": {"label": "Naval Conquest", "desc": "Rival fleets raid your harbour. Build docks and war galleys and sink 10 enemy ships.", "sink": 10},
	"free": {"label": "Free Building", "desc": "A sandbox: no enemies, no defeat, plenty of resources."},
}
const HILL_RADIUS: float = 220.0
const HILL_MIN_SOLDIERS: int = 3

var mode: String = CUSTOM
var days_in_mode: int = 0
## Consecutive-ish days the player held the hill (a contested day takes one back).
var held: int = 0
var hill: Vector2 = Vector2(INF, INF)
var best_hold: int = 0
var _defaults: Dictionary = {}

var raid_system: RaidSystem = null
var ending_system: EndingSystem = null
var military_system: MilitarySystem = null
var population_manager: PopulationManager = null
var resource_manager: ResourceManager = null
var building_manager: BuildingManager = null
var ship_system: ShipSystem = null


func setup(raids: RaidSystem, ending: EndingSystem, military: MilitarySystem, population: PopulationManager, resources: ResourceManager, buildings: BuildingManager, ships: ShipSystem) -> void:
	raid_system = raids
	ending_system = ending
	military_system = military
	population_manager = population
	resource_manager = resources
	building_manager = buildings
	ship_system = ships
	_defaults = {"first": raids.first_raid_day, "interval": raids.interval_days, "waves": ending.victory_waves, "population": ending.victory_population}


## Back to a normal game: the rule changes of the last mode are undone.
func reset() -> void:
	if not _defaults.is_empty():
		raid_system.first_raid_day = int(_defaults["first"])
		raid_system.interval_days = int(_defaults["interval"])
		ending_system.victory_waves = int(_defaults["waves"])
		ending_system.victory_population = int(_defaults["population"])
	if military_system != null:
		military_system.hill = Vector2(INF, INF)
	mode = CUSTOM
	days_in_mode = 0
	held = 0
	best_hold = 0
	hill = Vector2(INF, INF)


static func label_of(id: String) -> String:
	return String((DEFS.get(id, DEFS["custom"]) as Dictionary)["label"])


static func description_of(id: String) -> String:
	return String((DEFS.get(id, DEFS["custom"]) as Dictionary)["desc"])


## The rule changes for `id`, applied right after the new map exists. `hill_site` is where the
## hill stands (chosen by the session from the map).
func begin(id: String, hill_site: Vector2 = Vector2(INF, INF)) -> void:
	reset()
	mode = id if DEFS.has(id) else CUSTOM
	match mode:
		SURVIVAL:
			ending_system.rival_mode = true  # only the clock decides victory
			raid_system.first_raid_day = 6
			raid_system.interval_days = 7
			raid_system.next_raid_day = 6
		FORTRESS:
			raid_system.first_raid_day = 5
			raid_system.interval_days = 6
			raid_system.next_raid_day = 5
			ending_system.victory_waves = int(DEFS["fortress"]["waves"])
			ending_system.victory_population = 1
		KOTH:
			ending_system.rival_mode = true
			hill = hill_site
			military_system.hill = hill_site
		ECONOMIC:
			ending_system.rival_mode = true
		NAVAL:
			ending_system.rival_mode = true
		FREE:
			ending_system.rival_mode = true
			ending_system.dismissed = true


func is_special() -> bool:
	return mode != CUSTOM and mode != CONQUEST


## Soldiers of yours standing on the hill, and enemy fighters there.
func hill_counts() -> Vector2i:
	if not is_finite(hill.x) or military_system == null:
		return Vector2i.ZERO
	var mine: int = 0
	for id: int in military_system.get_soldier_ids():
		var node: Node2D = population_manager.get_villager_node(id)
		if node != null and node.global_position.distance_to(hill) <= HILL_RADIUS:
			mine += 1
	var theirs: int = 0
	for key: Variant in military_system.enemies.keys():
		var raider: Raider = military_system.enemies[key] as Raider
		if raider != null and (raider.kind == "raider" or raider.kind == "raider_archer") and raider.position.distance_to(hill) <= HILL_RADIUS:
			theirs += 1
	return Vector2i(mine, theirs)


func on_day_passed(_day: int = 0, _season: Variant = "", _year: Variant = 0) -> void:
	if mode == CUSTOM or mode == CONQUEST or ending_system == null or ending_system.ended:
		return
	days_in_mode += 1
	match mode:
		SURVIVAL:
			if days_in_mode >= int(DEFS["survival"]["days"]):
				ending_system.declare_victory()
		KOTH:
			var counts: Vector2i = hill_counts()
			if counts.x >= HILL_MIN_SOLDIERS and counts.y == 0:
				held += 1
			elif counts.y > counts.x:
				held = maxi(0, held - 1)
			best_hold = maxi(best_hold, held)
			if held >= int(DEFS["koth"]["days"]):
				ending_system.declare_victory()
		ECONOMIC:
			if _economic_met():
				ending_system.declare_victory()
		NAVAL:
			if ship_system != null and ship_system.naval.sunk >= int(DEFS["naval"]["sink"]):
				ending_system.declare_victory()


func _market_built() -> bool:
	for instance: BuildingInstance in building_manager.get_all():
		if instance.definition_id == "market" and instance.is_complete():
			return true
	return false


func _economic_met() -> bool:
	return population_manager.get_population_count() >= int(DEFS["economic"]["population"]) \
		and resource_manager.get_quantity("gold") >= int(DEFS["economic"]["gold"]) and _market_built()


## Goal lines for the objectives panel.
func goal_lines() -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	match mode:
		SURVIVAL:
			var total: int = int(DEFS["survival"]["days"])
			lines.append({"text": Tx.t("Survive the raids: day %d of %d (wave %d)") % [days_in_mode, total, raid_system.wave], "done": days_in_mode >= total})
		KOTH:
			var counts: Vector2i = hill_counts()
			var total_hold: int = int(DEFS["koth"]["days"])
			lines.append({"text": Tx.t("Hold the hill: %d of %d days (you %d, enemy %d on it)") % [held, total_hold, counts.x, counts.y], "done": held >= total_hold})
			lines.append({"text": Tx.t("Keep %d or more soldiers on the hill and clear the enemy from it") % HILL_MIN_SOLDIERS, "done": counts.x >= HILL_MIN_SOLDIERS and counts.y == 0})
		FORTRESS:
			var goal: int = int(DEFS["fortress"]["waves"])
			lines.append({"text": Tx.t("Repel the waves: %d of %d") % [mini(raid_system.wave, goal), goal], "done": raid_system.wave >= goal})
		ECONOMIC:
			var pop: int = population_manager.get_population_count()
			lines.append({"text": Tx.t("Grow to %d villagers (%d)") % [int(DEFS["economic"]["population"]), pop], "done": pop >= int(DEFS["economic"]["population"])})
			lines.append({"text": Tx.t("Hold %d gold (%d)") % [int(DEFS["economic"]["gold"]), resource_manager.get_quantity("gold")], "done": resource_manager.get_quantity("gold") >= int(DEFS["economic"]["gold"])})
			lines.append({"text": Tx.t("Build a market"), "done": _market_built()})
		NAVAL:
			var sunk: int = ship_system.naval.sunk if ship_system != null else 0
			var need: int = int(DEFS["naval"]["sink"])
			lines.append({"text": Tx.t("Sink enemy ships: %d of %d") % [mini(sunk, need), need], "done": sunk >= need})
			lines.append({"text": Tx.t("Build a dock and war galleys to guard your harbour"), "done": ship_system != null and ship_system.has_shipyard()})
		FREE:
			lines.append({"text": Tx.t("Free building: no enemies, no defeat"), "done": false})
	return lines


func serialize() -> Dictionary:
	return {"mode": mode, "days": days_in_mode, "held": held, "best": best_hold, "hx": hill.x if is_finite(hill.x) else -1.0, "hy": hill.y if is_finite(hill.x) else -1.0}


func restore(state: Dictionary) -> void:
	reset()
	mode = String(state.get("mode", CUSTOM))
	if not DEFS.has(mode):
		mode = CUSTOM
	days_in_mode = int(state.get("days", 0))
	held = int(state.get("held", 0))
	best_hold = int(state.get("best", 0))
	var hx: float = float(state.get("hx", -1.0))
	if mode == KOTH and hx >= 0.0:
		hill = Vector2(hx, float(state.get("hy", 0.0)))
		military_system.hill = hill
	match mode:
		SURVIVAL, ECONOMIC, NAVAL, KOTH:
			ending_system.rival_mode = true
		FREE:
			ending_system.rival_mode = true
			ending_system.dismissed = true
		FORTRESS:
			ending_system.victory_waves = int(DEFS["fortress"]["waves"])
			ending_system.victory_population = 1
