class_name RandomEventSystem
extends RefCounted
## Occasional good and bad luck, rolled once a day. Events are small so they
## add flavour without deciding a game: a merchant's gift, a stone cache,
## driftwood, thieves, or a wanderer asking to join the settlement.

const MIN_DAYS_BETWEEN: int = 3
const EVENT_CHANCE: float = 0.30

var resource_manager: ResourceManager = null
var population_manager: PopulationManager = null
var building_manager: BuildingManager = null
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _last_event_day: int = -100
var last_event_id: String = ""


func setup(resources: ResourceManager, population: PopulationManager, buildings: BuildingManager) -> void:
	resource_manager = resources
	population_manager = population
	building_manager = buildings


func event_ids() -> Array[String]:
	return ["merchant_gift", "stone_cache", "driftwood", "thieves", "wanderer"]


## Daily hook. Returns the announcement text, or "" when nothing happened.
func on_day_passed(day: int, _season: Variant = "", _year: Variant = 0) -> String:
	if day < 5 or day - _last_event_day < MIN_DAYS_BETWEEN:
		return ""
	if rng.randf() > EVENT_CHANCE:
		return ""
	var ids: Array[String] = event_ids()
	return trigger(ids[rng.randi() % ids.size()], day)


## Forces one event (used by the daily roll and by tests).
func trigger(event_id: String, day: int = 0) -> String:
	var source: String = "event:%s:%d" % [event_id, day]
	var text: String = ""
	match event_id:
		"merchant_gift":
			var gold: int = rng.randi_range(15, 40)
			if resource_manager.credit("gold", gold, source):
				text = "A travelling merchant gifts the village %d gold." % gold
		"stone_cache":
			var stone: int = rng.randi_range(20, 50)
			if resource_manager.credit("stone", stone, source):
				text = "Villagers uncover a cache of %d stone." % stone
		"driftwood":
			var wood: int = rng.randi_range(25, 60)
			if resource_manager.credit("wood", wood, source):
				text = "Driftwood washes ashore: +%d wood." % wood
		"thieves":
			var gold_now: int = resource_manager.get_quantity("gold")
			var stolen: int = mini(gold_now, maxi(0, gold_now / 10))
			if stolen > 0 and resource_manager.debit("gold", stolen, source):
				text = "Thieves slipped into the village and stole %d gold." % stolen
		"wanderer":
			var capacity: int = building_manager.get_total_housing_capacity()
			if population_manager.get_population_count() < capacity:
				var keep_pos: Vector2 = _keep_world_position()
				if population_manager.create_villager(-1, keep_pos) >= 0:
					text = "A wanderer asks to join the settlement and is welcomed."
	if not text.is_empty():
		_last_event_day = day
		last_event_id = event_id
	return text


func _keep_world_position() -> Vector2:
	for instance: BuildingInstance in building_manager.get_all():
		if instance.definition_id == "keep" or instance.definition_id == "town_center":
			return building_manager.grid.cell_to_world_top_left(instance.origin) + Vector2(48, 48)
	return Vector2.ZERO
