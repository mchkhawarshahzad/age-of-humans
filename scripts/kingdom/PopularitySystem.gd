class_name PopularitySystem
extends RefCounted

## Stronghold-style popularity. Food variety, rations, taxes, housing and the
## season push a daily target; popularity drifts towards it. High popularity
## attracts settlers, very low popularity makes villagers leave. Taxes pay
## gold per villager each day.

const RATION_NAMES: Array[String] = ["None", "Half", "Normal", "Double"]
const RATION_FACTORS: Array[float] = [0.0, 0.5, 1.0, 2.0]
const RATION_EFFECTS: Array[float] = [-12.0, -4.0, 0.0, 5.0]
const TAX_NAMES: Array[String] = ["None", "Low", "Normal", "High", "Extreme"]
const TAX_GOLD: Array[float] = [0.0, 0.25, 0.5, 1.0, 1.5]
const TAX_EFFECTS: Array[float] = [6.0, 2.0, -2.0, -7.0, -14.0]
const VARIETY_RESOURCES: Array[String] = ["bread", "meat", "fish", "apples", "food"]
const SEASON_EFFECTS: Dictionary = {"spring": 1.0, "summer": 1.0, "autumn": 0.0, "winter": -3.0}
const MAX_DAILY_DRIFT: float = 3.0
const LEAVE_BELOW: float = 25.0
const WELCOME_ABOVE: float = 60.0

signal changed

var popularity: float = 50.0
var ration_level: int = 2
var tax_level: int = 0
var breakdown: Dictionary = {}
var population_manager: PopulationManager = null
var building_manager: BuildingManager = null
var research: ResearchSystem = null
var resource_manager: ResourceManager = null
var subsistence_system: SubsistenceSystem = null
var weather_system: WeatherSystem = null
var _tax_carry: float = 0.0
var _mood_band: int = 1


func setup(
	population: PopulationManager,
	buildings: BuildingManager,
	resources: ResourceManager,
	subsistence: SubsistenceSystem
) -> void:
	population_manager = population
	building_manager = buildings
	resource_manager = resources
	subsistence_system = subsistence
	_apply_ration_factor()


func reset() -> void:
	popularity = 50.0
	ration_level = 2
	tax_level = 0
	breakdown = {}
	_tax_carry = 0.0
	_mood_band = 1
	if subsistence_system != null:
		subsistence_system.stopped_foods.clear()
	_apply_ration_factor()
	changed.emit()


func set_ration_level(level: int) -> void:
	ration_level = clampi(level, 0, RATION_NAMES.size() - 1)
	_apply_ration_factor()
	breakdown = compute_breakdown()
	changed.emit()


func is_food_enabled(resource_id: String) -> bool:
	return subsistence_system == null or subsistence_system.is_eating(resource_id)


func set_food_enabled(resource_id: String, enabled: bool) -> void:
	if subsistence_system != null:
		subsistence_system.set_eating(resource_id, enabled)
	breakdown = compute_breakdown()
	changed.emit()


func set_tax_level(level: int) -> void:
	tax_level = clampi(level, 0, TAX_NAMES.size() - 1)
	breakdown = compute_breakdown()
	changed.emit()


func get_target() -> float:
	var target: float = 50.0
	for value: Variant in compute_breakdown().values():
		target += float(value)
	return clampf(target, 0.0, 100.0)


## Each entry is a signed contribution to the popularity target.
func compute_breakdown(season_id: String = "") -> Dictionary:
	var result: Dictionary = {}
	var kinds: int = 0
	if resource_manager != null:
		for resource_id: String in VARIETY_RESOURCES:
			if resource_manager.get_quantity(resource_id) > 0 and is_food_enabled(resource_id):
				kinds += 1
	result["variety"] = float(clampi(kinds - 1, 0, 3)) * 3.0
	result["rations"] = RATION_EFFECTS[ration_level]
	result["taxes"] = TAX_EFFECTS[tax_level]
	var free_beds: int = 0
	if population_manager != null and building_manager != null:
		free_beds = (
			building_manager.get_total_housing_capacity() - population_manager.get_population_count()
		)
	result["housing"] = 2.0 if free_beds >= 0 else maxf(-10.0, float(free_beds) * 2.0)
	var hungry: bool = subsistence_system != null and subsistence_system.shortage_today
	result["hunger"] = -10.0 if hungry else 0.0
	result["amenities"] = _amenity_bonus()
	result["decorations"] = decoration_bonus()
	result["fear"] = -float(fear_points())
	result["season"] = float(SEASON_EFFECTS.get(season_id, 0.0))
	result["weather"] = weather_system.get_mood() if weather_system != null else 0.0
	return result


## Taverns (+3) and chapels (+4) cheer people up, up to +12 in all.
func _amenity_bonus() -> float:
	if building_manager == null:
		return 0.0
	var total: float = 0.0
	for instance: BuildingInstance in building_manager.get_all():
		if not instance.is_complete():
			continue
		if instance.definition_id == "tavern":
			total += 3.0
		elif instance.definition_id == "chapel":
			total += 4.0
	return minf(total, 12.0) + (research.bonus("popularity") if research != null else 0.0)


## Popularity each cheerful decoration adds (capped at DECORATION_CAP in all).
const DECORATION_POPULARITY: Dictionary = {
	"maypole": 3.0, "flower_bed": 1.0, "rose_garden": 4.0, "wayside_shrine": 2.0,
	"wooden_cross": 1.0, "lily_pond": 2.0, "heraldic_banners": 1.0,
}
const DECORATION_CAP: float = 12.0
## Fear each instrument of justice spreads: every point costs 1 popularity and speeds work by
## FEAR_WORK_BONUS (capped at FEAR_CAP points).
const FEAR_POINTS: Dictionary = {
	"burning_stake": 2, "pillory": 1, "stocks": 1, "gallows": 3, "whipping_post": 1,
	"iron_cages": 2, "dungeon": 3,
}
const FEAR_CAP: int = 10
const FEAR_WORK_BONUS: float = 0.02


func decoration_bonus() -> float:
	if building_manager == null:
		return 0.0
	var total: float = 0.0
	for id: String in DECORATION_POPULARITY:
		total += float(DECORATION_POPULARITY[id]) * float(building_manager.complete_count(id))
	return minf(total, DECORATION_CAP)


func fear_points() -> int:
	if building_manager == null:
		return 0
	var total: int = 0
	for id: String in FEAR_POINTS:
		total += int(FEAR_POINTS[id]) * building_manager.complete_count(id)
	return mini(total, FEAR_CAP)


## Extra work speed from fear (+2% per point, up to +20%).
func fear_work_bonus() -> float:
	return float(fear_points()) * FEAR_WORK_BONUS


## Set by the session from the settlement rank (+10% per rank above Hamlet).
var tax_multiplier: float = 1.0


func get_tax_gold_per_day() -> float:
	var learning: float = 1.0 + (research.bonus("tax") if research != null else 0.0)
	return tax_multiplier * learning * TAX_GOLD[tax_level] * float(
		population_manager.get_population_count() if population_manager != null else 0
	)


## Merchant houses pay dues: 4 gold a day each, up to three.
func dues_gold_per_day() -> float:
	if building_manager == null:
		return 0.0
	return 4.0 * float(mini(building_manager.complete_count("merchant_house"), 3))


func get_mood_text() -> String:
	if popularity >= 75.0:
		return Tx.t("Cheerful")
	if popularity >= WELCOME_ABOVE:
		return Tx.t("Content")
	if popularity >= 40.0:
		return Tx.t("Uneasy")
	if popularity >= LEAVE_BELOW:
		return Tx.t("Unhappy")
	return Tx.t("Furious")


func on_day_passed(day: int, season_id: String, _year: int) -> void:
	breakdown = compute_breakdown(season_id)
	var target: float = 50.0
	for value: Variant in breakdown.values():
		target += float(value)
	target = clampf(target, 0.0, 100.0)
	popularity = clampf(
		popularity + clampf(target - popularity, -MAX_DAILY_DRIFT, MAX_DAILY_DRIFT), 0.0, 100.0
	)
	_collect_taxes(day)
	_apply_mood_effects(day)
	_announce_mood()
	changed.emit()


func serialize() -> Dictionary:
	return {
		"popularity": popularity,
		"ration_level": ration_level,
		"tax_level": tax_level,
		"tax_carry": _tax_carry,
		"stopped_foods": (subsistence_system.stopped_foods.keys() if subsistence_system != null else []),
	}


func restore(state: Dictionary) -> void:
	popularity = clampf(float(state.get("popularity", 50.0)), 0.0, 100.0)
	ration_level = clampi(int(state.get("ration_level", 2)), 0, RATION_NAMES.size() - 1)
	tax_level = clampi(int(state.get("tax_level", 0)), 0, TAX_NAMES.size() - 1)
	_tax_carry = maxf(0.0, float(state.get("tax_carry", 0.0)))
	_mood_band = _band_of(popularity)
	if subsistence_system != null:
		subsistence_system.stopped_foods.clear()
		var stopped: Variant = state.get("stopped_foods", [])
		if typeof(stopped) == TYPE_ARRAY:
			for value: Variant in stopped:
				subsistence_system.stopped_foods[String(value)] = true
	_apply_ration_factor()
	breakdown = compute_breakdown()
	changed.emit()


func _apply_ration_factor() -> void:
	if subsistence_system != null:
		subsistence_system.ration_factor = RATION_FACTORS[ration_level]


func _collect_taxes(day: int) -> void:
	if resource_manager == null or population_manager == null:
		return
	_tax_carry += get_tax_gold_per_day() + dues_gold_per_day()
	var whole: int = int(floor(_tax_carry))
	if whole <= 0:
		return
	_tax_carry -= float(whole)
	var fit: int = mini(whole, resource_manager.get_space("gold"))
	if fit > 0 and resource_manager.credit(
		"gold", fit, "tax:%d:%d" % [day, Time.get_ticks_usec()], "Taxes"
	):
		EventBus.resource_gained.emit("gold", fit, "Taxes")


func _apply_mood_effects(day: int) -> void:
	if population_manager == null:
		return
	# Furious villagers pack up and leave, one at a time.
	if popularity < LEAVE_BELOW and day % 3 == 0 and population_manager.get_population_count() > 3:
		for id: int in population_manager.get_idle_ids():
			if population_manager.remove_villager(id):
				EventBus.notify(
					Tx.t("A villager left the settlement. Raise popularity!"),
					GameEnums.NotificationKind.WARNING
				)
				return


func _announce_mood() -> void:
	var band: int = _band_of(popularity)
	if band == _mood_band:
		return
	_mood_band = band
	match band:
		0:
			EventBus.notify("Villagers are furious and may leave.", GameEnums.NotificationKind.WARNING)
		2:
			EventBus.notify("Villagers are content. Settlers may arrive.", GameEnums.NotificationKind.SUCCESS)


func _band_of(value: float) -> int:
	if value < LEAVE_BELOW:
		return 0
	if value >= WELCOME_ABOVE:
		return 2
	return 1
