class_name BuildingUpgrades
extends RefCounted
## Age-driven building tiers (data/buildings/upgrades.json). Buildings listed there are upgraded in
## place whenever the settlement reaches a tier's age: same owner, position, rotation, workers,
## stock, queues and rally point, only sturdier and rebuilt in better materials. The tier is a pure
## function of the current age, so saves need nothing extra and old saves simply catch up.

const PATH: String = "res://data/buildings/upgrades.json"

var tiers: Array[Dictionary] = []
var buildings: Array[String] = []


static func load_default() -> BuildingUpgrades:
	var upgrades := BuildingUpgrades.new()
	if not FileAccess.file_exists(PATH):
		return upgrades
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return upgrades
	for entry: Variant in (parsed as Dictionary).get("tiers", []):
		if typeof(entry) == TYPE_DICTIONARY:
			upgrades.tiers.append(entry as Dictionary)
	upgrades.tiers.sort_custom(func(first: Dictionary, second: Dictionary) -> bool: return int(first["age"]) < int(second["age"]))
	for id: Variant in (parsed as Dictionary).get("buildings", []):
		upgrades.buildings.append(String(id))
	return upgrades


func applies_to(definition_id: String) -> bool:
	return buildings.has(definition_id)


## Index of the best tier reached at `age` (0 = the original, wooden building).
func tier_at(definition_id: String, age: int) -> int:
	if not applies_to(definition_id):
		return 0
	var best: int = 0
	for index: int in range(tiers.size()):
		if int(tiers[index]["age"]) <= age:
			best = index
	return best


func tier_info(tier: int) -> Dictionary:
	return tiers[clampi(tier, 0, tiers.size() - 1)] if not tiers.is_empty() else {}


func health_multiplier(definition_id: String, age: int) -> float:
	return float(tier_info(tier_at(definition_id, age)).get("health", 1.0))


func label_at(definition_id: String, age: int) -> String:
	return String(tier_info(tier_at(definition_id, age)).get("label", ""))
