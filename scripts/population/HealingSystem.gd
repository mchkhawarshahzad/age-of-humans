class_name HealingSystem
extends RefCounted
## Daily extra recovery for the wounded: a chapel tends every villager and a
## barracks looks after its soldiers. Several buildings of a kind stack up to a cap.

const CHAPEL_HEAL: float = 2.0
const BARRACKS_HEAL: float = 4.0
const MAX_STACK: int = 3
const KEEP_MEND: float = 20.0

var population_manager: PopulationManager = null
var building_manager: BuildingManager = null
var research: ResearchSystem = null


func setup(population: PopulationManager, buildings: BuildingManager) -> void:
	population_manager = population
	building_manager = buildings


## Masons patch up a battered keep: 20 structure points a day while it stands.
func _mend_keep() -> void:
	for instance: BuildingInstance in building_manager.get_all():
		if instance.definition_id == "keep":
			var most: float = building_manager.max_health_of("keep")
			if instance.health > 0.0 and instance.health < most:
				instance.health = minf(most, instance.health + KEEP_MEND)
			return


func count_complete(definition_id: String) -> int:
	var total: int = 0
	for instance: BuildingInstance in building_manager.get_all():
		if instance.definition_id == definition_id and instance.is_complete():
			total += 1
	return mini(total, MAX_STACK)


## Returns how many villagers recovered some health.
func on_day_passed(_day: Variant = 0, _season: Variant = "", _year: Variant = 0) -> int:
	_mend_keep()
	var chapel: float = CHAPEL_HEAL * float(count_complete("chapel")) + (research.bonus("heal") if research != null else 0.0)
	var barracks: float = BARRACKS_HEAL * float(count_complete("barracks"))
	if chapel <= 0.0 and barracks <= 0.0:
		return 0
	var healed: int = 0
	for node: Villager in population_manager.get_all_nodes():
		var data: VillagerData = node.data
		if data == null or data.health >= 100.0:
			continue
		var amount: float = chapel + (barracks if data.profession_id == "soldier" else 0.0)
		if amount > 0.0:
			data.health = minf(100.0, data.health + amount)
			healed += 1
	return healed
