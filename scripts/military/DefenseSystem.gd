class_name DefenseSystem
extends RefCounted

## Towers shoot raiders in range; damaged defences can be repaired with stone.

signal shot_fired(from_position, to_position)

const REPAIR_STONE_PER_10_HP: int = 1

var building_manager: BuildingManager = null
var military_system: MilitarySystem = null
var resource_manager: ResourceManager = null
var grid: GridManager = null
var config: ConfigRepository = null
var projectiles: ProjectileSystem = null
var research: ResearchSystem = null
var max_level: int = 3
var health_per_level: float = 0.6
var damage_per_level: float = 0.35
var range_per_level: float = 0.1
var levels: Dictionary = {"wall": 1, "gate": 1, "tower": 1}
var _cooldowns: Dictionary = {}


func setup(
	buildings: BuildingManager,
	military: MilitarySystem,
	resources: ResourceManager,
	world_grid: GridManager,
	game_config: ConfigRepository
) -> void:
	building_manager = buildings
	military_system = military
	resource_manager = resources
	grid = world_grid
	config = game_config
	max_level = maxi(1, config.get_int("defense.max_level", 3))
	health_per_level = config.get_float("defense.health_per_level", 0.6)
	damage_per_level = config.get_float("defense.damage_per_level", 0.35)
	range_per_level = config.get_float("defense.range_per_level", 0.1)
	building_manager.health_per_level = health_per_level
	building_manager.level_lookup = Callable(self, "level_of")


func reset() -> void:
	_cooldowns.clear()
	levels = {"wall": 1, "gate": 1, "tower": 1}


func level_of(definition_id: String) -> int:
	return int(levels.get(definition_id, 1))


func damage_of(definition: BuildingDefinition) -> float:
	var bonus: float = research.bonus("ranged_damage") if research != null else 0.0
	return definition.attack_damage * (1.0 + damage_per_level * float(level_of(definition.id) - 1)) * (1.0 + bonus)


func range_of(definition: BuildingDefinition) -> float:
	return definition.attack_range * (1.0 + range_per_level * float(level_of(definition.id) - 1))


## Resources for the next level of a defence type, or {} at the top level.
func upgrade_cost(definition_id: String) -> Dictionary:
	var level: int = level_of(definition_id)
	if level >= max_level:
		return {}
	var table: Variant = config.get_value("defense.upgrades.%s" % definition_id, [])
	if typeof(table) != TYPE_ARRAY or (table as Array).size() < level:
		return {}
	var entry: Variant = (table as Array)[level - 1]
	return (entry as Dictionary).duplicate() if typeof(entry) == TYPE_DICTIONARY else {}


## Upgrades every wall, gate or tower at once. Returns {"ok", "reason"}.
func upgrade(definition_id: String) -> Dictionary:
	if not levels.has(definition_id):
		return {"ok": false, "reason": "That cannot be upgraded."}
	var cost: Dictionary = upgrade_cost(definition_id)
	if cost.is_empty():
		return {"ok": false, "reason": "Already at the highest level."}
	var transaction := ResourceTransaction.create("upgrade:%s:%d" % [definition_id, Time.get_ticks_usec()], "Upgrade " + definition_id)
	for resource_id: Variant in cost.keys():
		transaction.add_debit(String(resource_id), int(cost[resource_id]))
	if not resource_manager.can_afford(cost):
		return {"ok": false, "reason": "Not enough resources for the upgrade."}
	if not bool(resource_manager.try_apply(transaction).get("ok", false)):
		return {"ok": false, "reason": "Not enough resources for the upgrade."}
	var old_max: float = building_manager.max_health_of(definition_id)
	levels[definition_id] = level_of(definition_id) + 1
	var new_max: float = building_manager.max_health_of(definition_id)
	for instance: BuildingInstance in building_manager.get_all():
		if instance.definition_id == definition_id:
			instance.health = clampf(instance.health / maxf(1.0, old_max) * new_max, 1.0, new_max)
	building_manager._refresh_view()
	return {"ok": true, "reason": ""}


func serialize() -> Dictionary:
	return {"levels": levels.duplicate()}


func restore(state: Dictionary) -> void:
	reset()
	var saved: Variant = state.get("levels", {})
	if typeof(saved) == TYPE_DICTIONARY:
		for key: Variant in (saved as Dictionary).keys():
			if levels.has(String(key)):
				levels[String(key)] = clampi(int((saved as Dictionary)[key]), 1, max_level)
	for instance: BuildingInstance in building_manager.get_all():
		instance.health = minf(instance.health, building_manager.max_health_of(instance.definition_id))


## Turns a wall into a gate (optionally its neighbour along the wall too).
func convert_to_gates(wall_id: int, include_neighbour: bool) -> Dictionary:
	var wall: BuildingInstance = building_manager.get_instance(wall_id)
	if wall == null or wall.definition_id != "wall" or not wall.is_complete():
		return {"ok": false, "reason": "Select a finished wall segment."}
	var targets: Array[BuildingInstance] = [wall]
	var axis: int = _wall_axis(wall.origin)
	if include_neighbour:
		var step: Vector2i = Vector2i(1, 0) if axis == 0 else Vector2i(0, 1)
		var neighbour: BuildingInstance = building_manager.get_at_cell(wall.origin + step)
		if neighbour == null or neighbour.definition_id != "wall" or not neighbour.is_complete():
			neighbour = building_manager.get_at_cell(wall.origin - step)
		if neighbour == null or neighbour.definition_id != "wall" or not neighbour.is_complete():
			return {"ok": false, "reason": "No neighbouring wall segment to convert."}
		targets.append(neighbour)
	var gate_def: BuildingDefinition = building_manager.get_definition("gate")
	var cost: Dictionary = {}
	for resource_id: Variant in gate_def.costs.keys():
		cost[String(resource_id)] = int(gate_def.costs[resource_id]) * targets.size()
	if not resource_manager.can_afford(cost):
		return {"ok": false, "reason": "A gate costs %s." % _cost_text(gate_def.costs)}
	var transaction := ResourceTransaction.create("convert_gate:%d:%d" % [wall_id, Time.get_ticks_usec()], "Gate conversion")
	for resource_id: Variant in cost.keys():
		transaction.add_debit(String(resource_id), int(cost[resource_id]))
	if not bool(resource_manager.try_apply(transaction).get("ok", false)):
		return {"ok": false, "reason": "Not enough resources."}
	var converted: int = 0
	for target: BuildingInstance in targets:
		var origin: Vector2i = target.origin
		building_manager.remove_building(target.id)
		var gate: BuildingInstance = building_manager.add_building(
			"gate", origin, axis, GameEnums.BuildingState.COMPLETE, true, 1.0
		)
		if gate != null:
			converted += 1
	return {"ok": converted > 0, "reason": "" if converted > 0 else "Could not place the gate.", "count": converted}


func _wall_axis(cell: Vector2i) -> int:
	## 0 when the wall runs east-west, 1 when it runs north-south.
	var along_x: bool = _is_line_piece(cell + Vector2i(1, 0)) or _is_line_piece(cell - Vector2i(1, 0))
	var along_y: bool = _is_line_piece(cell + Vector2i(0, 1)) or _is_line_piece(cell - Vector2i(0, 1))
	if along_y and not along_x:
		return 1
	return 0


func _is_line_piece(cell: Vector2i) -> bool:
	var instance: BuildingInstance = building_manager.get_at_cell(cell)
	return instance != null and (instance.definition_id == "wall" or instance.definition_id == "gate" or instance.definition_id == "tower")


func _cost_text(costs: Dictionary) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for resource_id: Variant in costs.keys():
		parts.append("%d %s" % [int(costs[resource_id]), String(resource_id)])
	return ", ".join(parts)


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
		var target_id: int = military_system.get_enemy_at(center, range_of(definition))
		if target_id < 0:
			continue
		var raider: Raider = military_system.get_enemy(target_id)
		if raider == null:
			continue
		_cooldowns[instance.id] = definition.attack_cooldown
		shot_fired.emit(center, raider.position)
		if projectiles != null:
			projectiles.fire(center, "enemy", target_id, damage_of(definition))
		else:
			military_system.damage_enemy(target_id, damage_of(definition))


func tower_position(instance: BuildingInstance, definition: BuildingDefinition) -> Vector2:
	var footprint: Vector2i = instance.get_footprint(definition)
	return grid.cell_to_world_top_left(instance.origin) + Vector2(footprint) * grid.cell_size * 0.5


func repair_cost(instance: BuildingInstance) -> int:
	var max_health: float = building_manager.max_health_of(instance.definition_id)
	if instance.health >= max_health:
		return 0
	return maxi(1, int(ceil((max_health - instance.health) / 10.0)) * REPAIR_STONE_PER_10_HP)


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
	instance.health = building_manager.max_health_of(instance.definition_id)
	return {"ok": true, "reason": ""}
