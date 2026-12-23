class_name AgeSystem
extends RefCounted

## The five ages of a settlement. The player advances on purpose: each step needs a
## population, certain finished buildings and a number of technologies, and costs
## resources. Reaching an age unlocks buildings and technologies (their `min_age`).

signal age_advanced(index)

const AGES: Array[Dictionary] = [
	{"id": "tribal", "name": "Tribal Age", "population": 0, "buildings": {}, "techs": 0, "cost": {}},
	{"id": "early_settlement", "name": "Early Settlement Age", "population": 12, "buildings": {"house": 3, "storage": 1}, "techs": 0, "cost": {"wood": 60}},
	{"id": "medieval", "name": "Medieval Age", "population": 25, "buildings": {"market": 1, "barracks": 1, "tavern": 1}, "techs": 3, "cost": {"gold": 80, "stone": 60}},
	{"id": "high_medieval", "name": "High Medieval Age", "population": 45, "buildings": {"tech_center": 1, "tower": 2, "wall": 10}, "techs": 8, "cost": {"gold": 150, "stone": 120}},
	{"id": "late_medieval", "name": "Late Medieval Age", "population": 70, "buildings": {"gate": 1, "tower": 4, "chapel": 1}, "techs": 14, "cost": {"gold": 300, "stone": 200, "iron": 50}},
]

var index: int = 0
var building_manager: BuildingManager = null
var population_manager: PopulationManager = null
var research: ResearchSystem = null
var resource_manager: ResourceManager = null
var localization: LocalizationRepository = null


func setup(buildings: BuildingManager, population: PopulationManager, research_system: ResearchSystem, resources: ResourceManager) -> void:
	building_manager = buildings
	population_manager = population
	research = research_system
	resource_manager = resources
	building_manager.age_lookup = Callable(self, "current")
	research.age_check = Callable(self, "current")
	building_manager.tech_lookup = Callable(research, "is_done")


func reset() -> void:
	index = 0


func current() -> int:
	return index


func is_last() -> bool:
	return index >= AGES.size() - 1


func name_of(age_index: int) -> String:
	var age: Dictionary = AGES[clampi(age_index, 0, AGES.size() - 1)]
	var fallback: String = String(age["name"])
	return localization.translate("age.%s" % String(age["id"]), fallback) if localization != null else fallback


func current_name() -> String:
	return name_of(index)


## Rows describing what the next age needs: {"text", "met"}; empty at the last age.
func requirements() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if is_last():
		return rows
	var next_age: Dictionary = AGES[index + 1]
	var people: int = population_manager.get_population_count() if population_manager != null else 0
	var needed_people: int = int(next_age["population"])
	rows.append({"text": Tx.t("%d villagers (%d)") % [needed_people, people], "met": people >= needed_people})
	var buildings: Dictionary = next_age["buildings"]
	for id: Variant in buildings.keys():
		var have: int = building_manager.complete_count(String(id))
		var need: int = int(buildings[id])
		var label: String = Tx.building(String(id), building_manager.get_definition(String(id)).display_name) if building_manager.get_definition(String(id)) != null else String(id)
		rows.append({"text": Tx.t("%d x %s (%d)") % [need, label, have], "met": have >= need})
	var needed_techs: int = int(next_age["techs"])
	if needed_techs > 0:
		var done: int = research.completed.size()
		rows.append({"text": Tx.t("%d technologies (%d)") % [needed_techs, done], "met": done >= needed_techs})
	var cost: Dictionary = next_age["cost"]
	if not cost.is_empty():
		rows.append({"text": Tx.t("Pay %s") % _cost_text(cost), "met": resource_manager.can_afford(cost)})
	return rows


func can_advance() -> bool:
	if is_last():
		return false
	for row: Dictionary in requirements():
		if not bool(row["met"]):
			return false
	return true


func advance() -> Dictionary:
	if is_last():
		return {"ok": false, "reason": Tx.t("You have reached the final age.")}
	if not can_advance():
		return {"ok": false, "reason": Tx.t("The requirements for the next age are not met.")}
	var cost: Dictionary = AGES[index + 1]["cost"]
	if not cost.is_empty():
		var transaction := ResourceTransaction.create("age:%d:%d" % [index + 1, Time.get_ticks_usec()], "Advance to the next age")
		for resource_id: Variant in cost.keys():
			transaction.add_debit(String(resource_id), int(cost[resource_id]))
		if not bool(resource_manager.try_apply(transaction).get("ok", false)):
			return {"ok": false, "reason": Tx.t("Not enough resources.")}
	index += 1
	age_advanced.emit(index)
	return {"ok": true, "reason": ""}


func serialize() -> Dictionary:
	return {"age": index}


func restore(state: Dictionary) -> void:
	index = clampi(int(state.get("age", 0)), 0, AGES.size() - 1)


static func _cost_text(cost: Dictionary) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for resource_id: Variant in cost.keys():
		parts.append("%d %s" % [int(cost[resource_id]), Tx.k("resource." + String(resource_id), String(resource_id)).to_lower()])
	return ", ".join(parts)
