class_name FestivalSystem
extends RefCounted
## A village festival: spend gold to lift popularity and every villager's
## morale. It can be held again after a cooldown.

const COST_GOLD: int = 40
const COOLDOWN_DAYS: int = 10
const POPULARITY_BONUS: float = 12.0
const MORALE_BONUS: float = 20.0

var resource_manager: ResourceManager = null
var population_manager: PopulationManager = null
var popularity_system: PopularitySystem = null
var last_festival_day: int = -1000


func setup(resources: ResourceManager, population: PopulationManager, popularity: PopularitySystem) -> void:
	resource_manager = resources
	population_manager = population
	popularity_system = popularity


func days_until_ready(day: int) -> int:
	return maxi(0, last_festival_day + COOLDOWN_DAYS - day)


## Returns {"ok": bool, "reason": String}.
func hold(day: int) -> Dictionary:
	var wait: int = days_until_ready(day)
	if wait > 0:
		return {"ok": false, "reason": Tx.t("The villagers are still tired from the last festival (%d days).") % wait}
	if resource_manager.get_quantity("gold") < COST_GOLD:
		return {"ok": false, "reason": Tx.t("A festival costs %d gold.") % COST_GOLD}
	if not resource_manager.debit("gold", COST_GOLD, "festival:%d" % day, "Festival"):
		return {"ok": false, "reason": Tx.t("A festival costs %d gold.") % COST_GOLD}
	popularity_system.popularity = clampf(popularity_system.popularity + POPULARITY_BONUS, 0.0, 100.0)
	population_manager.apply_housing_morale(MORALE_BONUS)
	last_festival_day = day
	popularity_system.changed.emit()
	return {"ok": true, "reason": ""}


func serialize() -> Dictionary:
	return {"last_festival_day": last_festival_day}


func restore(state: Dictionary) -> void:
	last_festival_day = int(state.get("last_festival_day", -1000))
