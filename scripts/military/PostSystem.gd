class_name PostSystem
extends Node

## Soldiers stationed on the defences. Archers man the tops of towers (two each) and single wall
## pieces; any soldier can guard a gate (two each). Posted soldiers stand in plain sight on the
## wall walk, shoot raiders in reach and keep their place until stood down or given another order.

signal posts_changed(building_id)

const CAPACITY: Dictionary = {"tower": 2, "gate": 2, "wall": 1, "platform": 3}
## Height of the wall walk in 3D units (matches where rival defenders stand).
const HEIGHT: Dictionary = {"tower": 6.6, "gate": 3.3, "wall": 3.3, "platform": 3.6}
const ARCHER_POSTS: Array[String] = ["tower", "wall", "platform"]
const ARRIVE_TIMEOUT: float = 30.0
const ENTER_DISTANCE: float = 30.0
## Height gives archers on a tower extra reach.
const TOWER_REACH_BONUS: float = 1.15
const GATE_GUARD_REACH: float = 64.0

var building_manager: BuildingManager = null
var population_manager: PopulationManager = null
var military_system: MilitarySystem = null
var hauling_system: HaulingSystem = null
var garrison_system: GarrisonSystem = null
var projectiles: ProjectileSystem = null
var research: ResearchSystem = null
var grid: GridManager = null

var posted: Dictionary = {}  # building_id -> Array[int] soldier ids
var where: Dictionary = {}  # soldier id -> building_id
var heading: Dictionary = {}  # soldier id -> {"building": int, "waited": float}
var _cooldowns: Dictionary = {}


func setup(
	buildings: BuildingManager, population: PopulationManager, military: MilitarySystem,
	hauling: HaulingSystem, world_grid: GridManager
) -> void:
	building_manager = buildings
	population_manager = population
	military_system = military
	hauling_system = hauling
	grid = world_grid
	building_manager.building_removed.connect(_on_building_removed)
	military_system.post_system = self


func reset() -> void:
	posted.clear()
	where.clear()
	heading.clear()
	_cooldowns.clear()


# --- queries -----------------------------------------------------------------

func capacity_of(building_id: int) -> int:
	var instance: BuildingInstance = building_manager.get_instance(building_id)
	if instance == null or not instance.is_complete():
		return 0
	return int(CAPACITY.get(instance.definition_id, 0))


func count_at(building_id: int) -> int:
	return (posted.get(building_id, []) as Array).size()


func _incoming(building_id: int) -> int:
	var n: int = 0
	for entry: Variant in heading.values():
		if int((entry as Dictionary)["building"]) == building_id:
			n += 1
	return n


func free_slots(building_id: int) -> int:
	return capacity_of(building_id) - count_at(building_id) - _incoming(building_id)


func is_posted(soldier_id: int) -> bool:
	return where.has(soldier_id) or heading.has(soldier_id)


## 3D height above the ground a posted soldier stands at (0 when not on a post).
func height_of(soldier_id: int) -> float:
	if not where.has(soldier_id):
		return 0.0
	var instance: BuildingInstance = building_manager.get_instance(int(where[soldier_id]))
	return float(HEIGHT.get(instance.definition_id, 0.0)) if instance != null else 0.0


func accepts(definition_id: String, soldier_id: int) -> bool:
	if not CAPACITY.has(definition_id):
		return false
	return not ARCHER_POSTS.has(definition_id) or military_system.is_archer(soldier_id)


func total_posted() -> int:
	return where.size()


# --- orders ------------------------------------------------------------------

## Sends the nearest free soldiers to a post. Returns how many set off.
func man(building_id: int, count: int = 1) -> int:
	var instance: BuildingInstance = building_manager.get_instance(building_id)
	if instance == null or capacity_of(building_id) <= 0:
		return 0
	var centre: Vector2 = _centre_of(instance)
	var candidates: Array = []
	for id: int in military_system.get_soldier_ids():
		if is_posted(id) or not accepts(instance.definition_id, id):
			continue
		if garrison_system != null and garrison_system.is_garrisoned(id):
			continue
		var node: Villager = population_manager.get_villager_node(id)
		if node == null:
			continue
		candidates.append([node.global_position.distance_to(centre), id])
	candidates.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var sent: int = 0
	for entry: Array in candidates:
		if sent >= count or free_slots(building_id) <= 0:
			break
		var id: int = int(entry[1])
		heading[id] = {"building": building_id, "waited": 0.0}
		military_system.orders.erase(id)
		population_manager.start_walking_task(id, VillagerTask.move(id, _door(instance)), true)
		sent += 1
	if sent > 0:
		posts_changed.emit(building_id)
	return sent


## Soldiers fill every free post of the given kind ("tower", "wall" or "gate"), nearest first.
func man_all(definition_id: String) -> int:
	var sent: int = 0
	for instance: BuildingInstance in building_manager.get_all():
		if instance.definition_id == definition_id and instance.is_complete():
			sent += man(instance.id, free_slots(instance.id))
	return sent


## Stands soldiers down (everyone when count < 0). Returns how many left their post.
func stand_down(building_id: int, count: int = -1) -> int:
	var left: int = 0
	var ids: Array = (posted.get(building_id, []) as Array).duplicate()
	for id: Variant in heading.keys():
		if int((heading[id] as Dictionary)["building"]) == building_id:
			ids.append(id)
	for id: Variant in ids:
		if count >= 0 and left >= count:
			break
		_release(int(id))
		left += 1
	if left > 0:
		posts_changed.emit(building_id)
	return left


## The soldiers posted in a building (for selecting the garrison).
func posted_in(building_id: int) -> Array[int]:
	var result: Array[int] = []
	for id: Variant in posted.get(building_id, []) as Array:
		result.append(int(id))
	return result


## A posted soldier given an order of their own (move, attack) leaves the post by the door first.
func release_soldier(soldier_id: int) -> bool:
	if not is_posted(soldier_id) and not heading.has(soldier_id):
		return false
	var building_id: int = int(where.get(soldier_id, -1))
	_release(soldier_id)
	posts_changed.emit(building_id)
	return true


func _release(soldier_id: int) -> void:
	heading.erase(soldier_id)
	var building_id: int = int(where.get(soldier_id, -1))
	where.erase(soldier_id)
	if posted.has(building_id):
		(posted[building_id] as Array).erase(soldier_id)
		if (posted[building_id] as Array).is_empty():
			posted.erase(building_id)
	var node: Villager = population_manager.get_villager_node(soldier_id)
	var data: VillagerData = population_manager.get_villager_data(soldier_id)
	var instance: BuildingInstance = building_manager.get_instance(building_id) if building_id >= 0 else null
	if node != null and data != null and instance != null:
		var door: Vector2 = _door(instance)
		node.global_position = door
		data.position = door
	if data != null and data.activity != GameEnums.Activity.GARRISONED:
		data.activity = GameEnums.Activity.IDLE


func _enter(soldier_id: int, building_id: int) -> void:
	heading.erase(soldier_id)
	var node: Villager = population_manager.get_villager_node(soldier_id)
	var data: VillagerData = population_manager.get_villager_data(soldier_id)
	var instance: BuildingInstance = building_manager.get_instance(building_id)
	if node == null or data == null or instance == null:
		return
	if not posted.has(building_id):
		posted[building_id] = []
	var slot: int = (posted[building_id] as Array).size()
	(posted[building_id] as Array).append(soldier_id)
	where[soldier_id] = building_id
	population_manager.cancel_tasks([soldier_id])
	data.activity = GameEnums.Activity.IDLE
	var spot: Vector2 = post_position(instance, slot)
	node.global_position = spot
	data.position = spot
	posts_changed.emit(building_id)


## Where the soldier in a slot stands: spread along the building so two guards do not overlap.
func post_position(instance: BuildingInstance, slot: int) -> Vector2:
	var centre: Vector2 = _centre_of(instance)
	var definition: BuildingDefinition = building_manager.get_definition(instance.definition_id)
	var cells: Vector2i = instance.get_footprint(definition)
	var spread: float = grid.cell_size * 0.28 * float(maxi(cells.x, cells.y)) * 0.5
	var offset: float = (float(slot) - 0.5) * 2.0 * spread if CAPACITY.get(instance.definition_id, 1) > 1 else 0.0
	return centre + Vector2(offset, 0.0)


func _door(instance: BuildingInstance) -> Vector2:
	return hauling_system.door_position(instance) if hauling_system != null else _centre_of(instance)


func _centre_of(instance: BuildingInstance) -> Vector2:
	var definition: BuildingDefinition = building_manager.get_definition(instance.definition_id)
	var cells: Vector2i = instance.get_footprint(definition)
	return grid.cell_to_world_top_left(instance.origin) + Vector2(cells) * grid.cell_size * 0.5


# --- simulation --------------------------------------------------------------

func on_simulation_tick(step: float) -> void:
	for id: Variant in heading.keys():
		var entry: Dictionary = heading[id]
		var instance: BuildingInstance = building_manager.get_instance(int(entry["building"]))
		var node: Villager = population_manager.get_villager_node(int(id))
		if instance == null or node == null or not military_system.is_soldier(int(id)):
			heading.erase(id)
			continue
		entry["waited"] = float(entry["waited"]) + step
		var door: Vector2 = _door(instance)
		if node.global_position.distance_to(door) <= ENTER_DISTANCE or float(entry["waited"]) >= ARRIVE_TIMEOUT:
			_enter(int(id), int(entry["building"]))
			continue
		var data: VillagerData = population_manager.get_villager_data(int(id))
		if data != null and data.activity == GameEnums.Activity.IDLE and node.path.is_empty():
			population_manager.start_walking_task(int(id), VillagerTask.move(int(id), door), true)
	# Soldiers who died, were re-tasked by the player, or whose post fell.
	for building_id: Variant in posted.keys():
		var instance: BuildingInstance = building_manager.get_instance(int(building_id))
		for soldier: Variant in (posted[building_id] as Array).duplicate():
			var data: VillagerData = population_manager.get_villager_data(int(soldier))
			if data == null or not military_system.is_soldier(int(soldier)):
				where.erase(soldier)
				(posted[building_id] as Array).erase(soldier)
			elif instance == null or data.activity == GameEnums.Activity.MOVING:
				_release(int(soldier))
		if posted.has(building_id) and (posted[building_id] as Array).is_empty():
			posted.erase(building_id)
	if military_system.get_enemy_count() > 0:
		_fire(step)


func _fire(step: float) -> void:
	for building_id: Variant in posted.keys():
		var instance: BuildingInstance = building_manager.get_instance(int(building_id))
		if instance == null:
			continue
		for soldier: Variant in posted[building_id] as Array:
			var id: int = int(soldier)
			var cooldown: float = maxf(0.0, float(_cooldowns.get(id, 0.0)) - step)
			_cooldowns[id] = cooldown
			if cooldown > 0.0:
				continue
			var node: Villager = population_manager.get_villager_node(id)
			if node == null:
				continue
			var archer: bool = military_system.is_archer(id)
			var reach: float = MilitarySystem.ARCHER_RANGE if archer else GATE_GUARD_REACH
			if instance.definition_id == "tower" or instance.definition_id == "platform":
				reach *= TOWER_REACH_BONUS
			var target_id: int = military_system._nearest_enemy(node.global_position, reach)
			if target_id < 0:
				continue
			var raider: Raider = military_system.get_enemy(target_id)
			if raider == null:
				continue
			_cooldowns[id] = MilitarySystem.ARCHER_COOLDOWN if archer else MilitarySystem.SOLDIER_COOLDOWN
			var damage: float = MilitarySystem.ARCHER_DAMAGE if archer else MilitarySystem.SOLDIER_DAMAGE
			if archer:
				damage *= military_system.archery_bonus()
			damage *= 1.0 + (research.bonus("ranged_damage") if archer and research != null else (research.bonus("melee_damage") if research != null else 0.0))
			if archer and projectiles != null:
				projectiles.fire(node.global_position, "enemy", target_id, damage, id)
			else:
				military_system.damage_enemy(target_id, damage)


func _on_building_removed(building_id: int) -> void:
	if posted.has(building_id) or _incoming(building_id) > 0:
		stand_down(building_id, -1)


func serialize() -> Dictionary:
	var out: Dictionary = {}
	for building_id: Variant in posted.keys():
		out[str(building_id)] = (posted[building_id] as Array).duplicate()
	return {"posted": out}


func restore(state: Dictionary) -> void:
	reset()
	var saved: Variant = state.get("posted", {})
	if typeof(saved) != TYPE_DICTIONARY:
		return
	for key: Variant in (saved as Dictionary).keys():
		var building_id: int = int(String(key))
		var instance: BuildingInstance = building_manager.get_instance(building_id)
		var ids: Variant = (saved as Dictionary)[key]
		if instance == null or typeof(ids) != TYPE_ARRAY:
			continue
		for value: Variant in ids as Array:
			var id: int = int(value)
			if population_manager.has_villager(id) and military_system.is_soldier(id) and count_at(building_id) < capacity_of(building_id):
				_enter(id, building_id)
