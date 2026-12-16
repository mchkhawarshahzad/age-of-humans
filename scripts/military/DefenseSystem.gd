class_name DefenseSystem
extends RefCounted

## Towers shoot raiders in range; damaged defences can be repaired with stone.

signal shot_fired(from_position, to_position)

const REPAIR_STONE_PER_10_HP: int = 1

var building_manager: BuildingManager = null
var military_system: MilitarySystem = null
var resource_manager: ResourceManager = null
var grid: GridManager = null
var _cooldowns: Dictionary = {}


func setup(
	buildings: BuildingManager, military: MilitarySystem, resources: ResourceManager, world_grid: GridManager
) -> void:
	building_manager = buildings
	military_system = military
	resource_manager = resources
	grid = world_grid


func reset() -> void:
	_cooldowns.clear()


func on_simulation_tick(step: float) -> void:
	if building_manager == null or military_system == null or step <= 0.0:
		return
	if military_system.get_enemy_count() == 0:
		return
	for instance: BuildingInstance in building_manager.get_all():
		if not instance.is_complete():
			continue
		var definition: BuildingDefinition = building_manager.get_definition(instance.definition_id)
		if definition == null or definition.attack_damage <= 0.0:
			continue
		var cooldown: float = maxf(0.0, float(_cooldowns.get(instance.id, 0.0)) - step)
		_cooldowns[instance.id] = cooldown
		if cooldown > 0.0:
			continue
		var center: Vector2 = tower_position(instance, definition)
		var target_id: int = military_system.get_enemy_at(center, definition.attack_range)
		if target_id < 0:
			continue
		var raider: Raider = military_system.get_enemy(target_id)
		if raider == null:
			continue
		_cooldowns[instance.id] = definition.attack_cooldown
		shot_fired.emit(center, raider.position)
		military_system.damage_enemy(target_id, definition.attack_damage)


func tower_position(instance: BuildingInstance, definition: BuildingDefinition) -> Vector2:
	var footprint: Vector2i = instance.get_footprint(definition)
	return grid.cell_to_world_top_left(instance.origin) + Vector2(footprint) * grid.cell_size * 0.5


func repair_cost(instance: BuildingInstance) -> int:
	var definition: BuildingDefinition = building_manager.get_definition(instance.definition_id)
	if definition == null or instance.health >= definition.max_health:
		return 0
	return maxi(1, int(ceil((definition.max_health - instance.health) / 10.0)) * REPAIR_STONE_PER_10_HP)


## Restores a building to full health for stone. Returns {"ok", "reason"}.
func repair(building_id: int) -> Dictionary:
	var instance: BuildingInstance = building_manager.get_instance(building_id)
	if instance == null or not instance.is_complete():
		return {"ok": false, "reason": "Nothing to repair."}
	var cost: int = repair_cost(instance)
	if cost <= 0:
		return {"ok": false, "reason": "Already in good repair."}
	if not resource_manager.debit("stone", cost, "repair:%d:%d" % [building_id, Time.get_ticks_usec()]):
		return {"ok": false, "reason": "Repairs cost %d stone." % cost}
	var definition: BuildingDefinition = building_manager.get_definition(instance.definition_id)
	instance.health = definition.max_health
	return {"ok": true, "reason": ""}
