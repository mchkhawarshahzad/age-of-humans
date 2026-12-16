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
	return ["merchant_gift", "stone_cache", "driftwood", "thieves", "wanderer", "storm", "bumper_harvest", "fever", "caravan", "fire", "blight"]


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
		"blight":
			var wheat: int = resource_manager.get_quantity("wheat")
			var spoiled: int = wheat / 4
			if wheat >= 20 and resource_manager.debit("wheat", spoiled, source):
				text = "Blight strikes the granaries: %d wheat spoils." % spoiled
		"fire":
			if _fire() > 0:
				text = "Fire! A building went up in flames and is badly damaged. Press Z to repair."
		"caravan":
			var sold: Dictionary = _caravan_trade(source)
			if not sold.is_empty():
				text = "A caravan buys %d %s for %d gold." % [int(sold["amount"]), String(sold["resource"]), int(sold["gold"])]
		"fever":
			var sick: int = _fever()
			if sick > 0:
				text = "A fever spreads: %d villager(s) fall ill." % sick
		"storm":
			var hit: int = _storm_damage()
			if hit > 0:
				text = "A storm battered the village: %d building(s) damaged. Press Z to repair." % hit
		"bumper_harvest":
			var apples: int = rng.randi_range(20, 45)
			if resource_manager.credit("apples", apples, source):
				text = "A bumper harvest of fruit: +%d apples." % apples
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


## A caravan buys surplus wood, stone or iron (stock above 150) at 2 gold a
## unit, taking up to 100. Returns {} when there is no surplus to sell.
func _caravan_trade(source: String) -> Dictionary:
	var best: String = ""
	var best_amount: int = 0
	for resource_id: String in ["wood", "stone", "iron"]:
		var surplus: int = resource_manager.get_quantity(resource_id) - 150
		if surplus > best_amount:
			best = resource_id
			best_amount = surplus
	if best.is_empty():
		return {}
	var amount: int = mini(best_amount, 100)
	var gold: int = amount * 2
	if not resource_manager.debit(best, amount, source):
		return {}
	resource_manager.credit("gold", gold, source + ":gold")
	return {"resource": best, "amount": amount, "gold": gold}


## Sets one random production or housing building to 40% health.
func _fire() -> int:
	var burnable: Array[BuildingInstance] = []
	for instance: BuildingInstance in building_manager.get_all():
		if not instance.is_complete() or instance.definition_id == "keep":
			continue
		if ["wall", "gate", "tower"].has(instance.definition_id):
			continue
		burnable.append(instance)
	if burnable.is_empty():
		return 0
	var target: BuildingInstance = burnable[rng.randi() % burnable.size()]
	var max_health: float = building_manager.max_health_of(target.definition_id)
	target.health = minf(target.health, maxf(1.0, max_health * 0.4))
	return 1


## Lowers the health of up to three random villagers by 25.
func _fever() -> int:
	var ids: Array[int] = []
	for node: Villager in population_manager.get_all_nodes():
		if node.data != null:
			ids.append(node.data.id)
	var sick: int = 0
	while sick < 3 and not ids.is_empty():
		var index: int = rng.randi() % ids.size()
		var data: VillagerData = population_manager.get_villager_data(ids[index])
		ids.remove_at(index)
		if data != null:
			data.health = maxf(10.0, data.health - 25.0)
			sick += 1
	return sick


## Knocks a quarter off up to three random finished buildings (not the keep).
func _storm_damage() -> int:
	var candidates: Array[BuildingInstance] = []
	for instance: BuildingInstance in building_manager.get_all():
		if instance.is_complete() and instance.definition_id != "keep":
			candidates.append(instance)
	var hit: int = 0
	while hit < 3 and not candidates.is_empty():
		var index: int = rng.randi() % candidates.size()
		var target: BuildingInstance = candidates[index]
		candidates.remove_at(index)
		var max_health: float = building_manager.max_health_of(target.definition_id)
		target.health = maxf(1.0, target.health - max_health * 0.25)
		hit += 1
	return hit


func serialize() -> Dictionary:
	return {"last_event_day": _last_event_day}


func restore(state: Dictionary) -> void:
	_last_event_day = int(state.get("last_event_day", -100))


func _keep_world_position() -> Vector2:
	for instance: BuildingInstance in building_manager.get_all():
		if instance.definition_id == "keep" or instance.definition_id == "town_center":
			return building_manager.grid.cell_to_world_top_left(instance.origin) + Vector2(48, 48)
	return Vector2.ZERO
