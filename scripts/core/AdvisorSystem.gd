class_name AdvisorSystem
extends Node

## A Stronghold-style advisor: once per settlement it points out the next sensible
## step (storage, homes, food, taverns, defences) as a notification.

var building_manager: BuildingManager = null
var resource_manager: ResourceManager = null
var popularity_system: PopularitySystem = null
var population_manager: PopulationManager = null
var raid_system: RaidSystem = null
var said: Dictionary = {}
var _season_id: String = ""


func setup(
	buildings: BuildingManager, resources: ResourceManager,
	popularity: PopularitySystem, raids: RaidSystem, population: PopulationManager
) -> void:
	building_manager = buildings
	resource_manager = resources
	popularity_system = popularity
	population_manager = population
	raid_system = raids


func reset() -> void:
	said.clear()


## Returns the advice id raised today ("" when none), for tests.
func on_day_passed(day: int, season: Variant = null, _year: Variant = null) -> String:
	_season_id = String(season) if season != null else _season_id
	for entry: Array in _rules(day):
		var id: String = String(entry[0])
		if said.has(id) or not bool(entry[1]):
			continue
		said[id] = true
		EventBus.notify(_prefix() + String(entry[2]), GameEnums.NotificationKind.INFO)
		return id
	return ""


var _loc: LocalizationRepository = null


func _ensure_loc() -> void:
	if _loc != null:
		return
	_loc = LocalizationRepository.new()
	_loc.setup(
		GameSettings.preferences.get_locale(GameSettings.get_string("localization.locale", "en")),
		GameSettings.get_string("localization.fallback_locale", "en")
	)


func _say(key: String, fallback: String) -> String:
	_ensure_loc()
	return _loc.translate("advisor." + key, fallback)


func _prefix() -> String:
	_ensure_loc()
	return _loc.translate("advisor.prefix", "Advisor") + ": "


func _food_buildings() -> int:
	var total: int = 0
	for id: String in ["farm", "hunting_lodge", "fishing_hut", "orchard", "sheep_pen", "cattle_pasture"]:
		total += _count(id)
	return total


func _count(definition_id: String) -> int:
	var total: int = 0
	for instance: BuildingInstance in building_manager.get_all():
		if instance.definition_id == definition_id and instance.is_complete():
			total += 1
	return total


func _rules(day: int) -> Array:
	var people: int = population_manager.get_population_count()
	var food: int = resource_manager.get_ration_total()
	return [
		["storage", day >= 2 and _count("granary") + _count("storage") == 0,
			_say("storage", "Build a Granary or Storage near the keep so workers have somewhere to carry goods.")],
		["farms", day >= 3 and _food_buildings() == 0,
			_say("farms", "No one is producing food yet. Build a Farm, Hunting Lodge or Fishing Hut, then a Mill and Bakery.")],
		["winter", _season_id == "autumn" and food < people * 20,
			_say("winter", "Winter is coming and farms will stop. Stockpile food and build Fishing Huts or Hunting Lodges, which work all year.")],
		["full", day >= 8 and (resource_manager.get_space("wood") == 0 or resource_manager.get_space("stone") == 0),
			_say("full", "Your stores are full. Build another Storage or Granary, or workers will have nowhere to put goods.")],
		["homes", day >= 4 and people >= 6 and _count("house") < 2,
			_say("homes", "My lord, your people sleep rough. Build more Houses to attract settlers.")],
		["food_low", day >= 6 and food < 40,
			_say("food_low", "Food stocks are low. Staff a farm, hunter or bakery before the people starve.")],
		["tavern", day >= 20 and people >= 12 and _count("tavern") == 0 and popularity_system.popularity < 60.0,
			_say("tavern", "The people are restless. A Tavern or Chapel will raise their spirits.")],
		["unrest", day >= 10 and popularity_system.popularity < 30.0,
			_say("unrest", "Popularity is dangerously low. Lower taxes, raise rations or build amenities.")],
		["defence", day >= 40 and _count("barracks") == 0,
			_say("defence", "Raiders will come soon. Build a Barracks, train soldiers and raise walls.")],
		["towers", day >= 55 and _count("barracks") > 0 and raid_system.days_until_raid() > 0,
			_say("towers", "Strengthen the keep with towers and gates before the first raid.")],
	]
