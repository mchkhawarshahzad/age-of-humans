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
var levels: Dictionary = {"wall": 1, "gate": 1, "tower": 1, "road": 1}
var _cooldowns: Dictionary = {}
var garrison_system: GarrisonSystem = null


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
	_gate_solid.clear()
	_gate_linger.clear()
	levels = {"wall": 1, "gate": 1, "tower": 1, "road": 1}
	_sync_road_level()


func level_of(definition_id: String) -> int:
	return int(levels.get(definition_id, 1))


func damage_of(definition: BuildingDefinition) -> float:
	var bonus: float = research.bonus("ranged_damage") if research != null else 0.0
	return definition.attack_damage * (1.0 + damage_per_level * float(level_of(definition.id) - 1)) * (1.0 + bonus) * _workshop_factor(0.2)


func range_of(definition: BuildingDefinition) -> float:
	return definition.attack_range * (1.0 + range_per_level * float(level_of(definition.id) - 1)) * _workshop_factor(0.1)


## Siege workshops mount bolt throwers on towers: a share more damage or reach each, up to two.
func _workshop_factor(share: float) -> float:
	return 1.0 + share * float(mini(building_manager.complete_count("siege_workshop"), 2))


## Highest level of a defence type (gates have four, walls and towers three).
func max_level_of(definition_id: String) -> int:
	return maxi(1, int(config.get_value("defense.max_levels.%s" % definition_id, max_level)))


## Resources for the next level of a defence type, or {} at the top level.
func upgrade_cost(definition_id: String) -> Dictionary:
	var level: int = level_of(definition_id)
	if level >= max_level_of(definition_id):
		return {}
	var table: Variant = config.get_value("defense.upgrades.%s" % definition_id, [])
	if typeof(table) != TYPE_ARRAY or (table as Array).size() < level:
		return {}
	var entry: Variant = (table as Array)[level - 1]
	return (entry as Dictionary).duplicate() if typeof(entry) == TYPE_DICTIONARY else {}


## Upgrades every wall, gate or tower at once. Returns {"ok", "reason"}.
func upgrade(definition_id: String) -> Dictionary:
	if not levels.has(definition_id):
		return {"ok": false, "reason": Tx.t("That cannot be upgraded.")}
	var cost: Dictionary = upgrade_cost(definition_id)
	if cost.is_empty():
		return {"ok": false, "reason": Tx.t("Already at the highest level.")}
	var transaction := ResourceTransaction.create("upgrade:%s:%d" % [definition_id, Time.get_ticks_usec()], "Upgrade " + definition_id)
	for resource_id: Variant in cost.keys():
		transaction.add_debit(String(resource_id), int(cost[resource_id]))
	if not resource_manager.can_afford(cost):
		return {"ok": false, "reason": resource_manager.shortfall_text(cost, "Not enough resources for the upgrade")}
	if not bool(resource_manager.try_apply(transaction).get("ok", false)):
		return {"ok": false, "reason": resource_manager.shortfall_text(cost, "Not enough resources for the upgrade")}
	var old_max: float = building_manager.max_health_of(definition_id)
	levels[definition_id] = level_of(definition_id) + 1
	_sync_road_level()
	var new_max: float = building_manager.max_health_of(definition_id)
	for instance: BuildingInstance in building_manager.get_all():
		if instance.definition_id == definition_id:
			building_manager.rescale_health(instance, old_max, new_max)
	building_manager._refresh_view()
	return {"ok": true, "reason": ""}


## Better-made roads are faster: the world's walking speed on roads follows the road level.
func _sync_road_level() -> void:
	if building_manager != null and building_manager.world_manager != null:
		building_manager.world_manager.road_level = level_of("road")


func serialize() -> Dictionary:
	return {"levels": levels.duplicate()}


func restore(state: Dictionary) -> void:
	reset()
	var saved: Variant = state.get("levels", {})
	if typeof(saved) == TYPE_DICTIONARY:
		for key: Variant in (saved as Dictionary).keys():
			if levels.has(String(key)):
				levels[String(key)] = clampi(int((saved as Dictionary)[key]), 1, max_level_of(String(key)))
	_sync_road_level()
	building_manager.clamp_all_health()


const GATE_LENGTH: int = 4
const GATE_AUTO: int = 0
const GATE_OPEN: int = 1
const GATE_CLOSED: int = 2
const GATE_NEAR_CELLS: float = 1.8
const GATE_LINGER: float = 1.2

var _gate_solid: Dictionary = {}
var _gate_linger: Dictionary = {}


## Turns the selected wall and its neighbours into one four-tile gate. The window
## may take free grass beside the wall; `include_neighbour` is kept for old callers.
func convert_to_gates(wall_id: int, _include_neighbour: bool = true) -> Dictionary:
	var wall: BuildingInstance = building_manager.get_instance(wall_id)
	if wall == null or wall.definition_id != "wall" or not wall.is_complete():
		return {"ok": false, "reason": Tx.t("Select a finished wall segment.")}
	var axis: int = _wall_axis(wall.origin)
	var step: Vector2i = Vector2i(1, 0) if axis == 0 else Vector2i(0, 1)
	var gate_def: BuildingDefinition = building_manager.get_definition("gate")
	if not resource_manager.can_afford(gate_def.costs):
		return {"ok": false, "reason": resource_manager.shortfall_text(gate_def.costs, "Not enough resources for a gate")}
	# Try the four windows of four cells that contain the selected wall, nearest first.
	for shift: int in [0, 1, 2, 3]:
		var start: Vector2i = wall.origin - step * shift
		var removable: Array[int] = []
		var fits: bool = true
		for k: int in range(GATE_LENGTH):
			var cell: Vector2i = start + step * k
			var occupant: BuildingInstance = building_manager.get_at_cell(cell)
			if occupant == null:
				continue
			if occupant.definition_id == "wall" and occupant.is_complete():
				removable.append(occupant.id)
			else:
				fits = false
				break
		if not fits:
			continue
		var removed: Array[Dictionary] = []
		for id: int in removable:
			var old: BuildingInstance = building_manager.get_instance(id)
			removed.append({"origin": old.origin, "health": old.health})
			building_manager.remove_building(id)
		if not bool(building_manager.validate_placement("gate", start, axis, true).get("ok", false)):
			_restore_walls(removed)
			continue
		var transaction := ResourceTransaction.create("convert_gate:%d:%d" % [wall_id, Time.get_ticks_usec()], "Gate conversion")
		for resource_id: Variant in gate_def.costs.keys():
			transaction.add_debit(String(resource_id), int(gate_def.costs[resource_id]))
		if not bool(resource_manager.try_apply(transaction).get("ok", false)):
			_restore_walls(removed)
			return {"ok": false, "reason": resource_manager.shortfall_text(gate_def.costs)}
		var gate: BuildingInstance = building_manager.add_building(
			"gate", start, axis, GameEnums.BuildingState.COMPLETE, true, 1.0, -1, true
		)
		if gate != null:
			return {"ok": true, "reason": "", "count": 1, "id": gate.id}
		_restore_walls(removed)
	return {"ok": false, "reason": Tx.t("A gate needs four clear tiles in a row along the wall.")}


func _restore_walls(removed: Array[Dictionary]) -> void:
	for entry: Dictionary in removed:
		var back: BuildingInstance = building_manager.add_building(
			"wall", entry["origin"], 0, GameEnums.BuildingState.COMPLETE, true, 1.0
		)
		if back != null:
			back.health = float(entry["health"])


func set_gate_mode(gate_id: int, mode: int) -> bool:
	var gate: BuildingInstance = building_manager.get_instance(gate_id)
	if gate == null or gate.definition_id != "gate":
		return false
	gate.gate_mode = clampi(mode, GATE_AUTO, GATE_CLOSED)
	return true


## Opens, closes and seals gates. Raiders force every gate shut; otherwise an
## automatic gate swings open for nearby villagers and soldiers.
func update_gates(step: float) -> void:
	var enemies_near: bool = military_system.get_enemy_count() > 0
	var villagers: Array[Villager] = military_system.population_manager.get_all_nodes() if military_system.population_manager != null else []
	for instance: BuildingInstance in building_manager.get_all():
		if instance.definition_id != "gate" or not instance.is_complete():
			continue
		var definition: BuildingDefinition = building_manager.get_definition("gate")
		var footprint: Vector2i = instance.get_footprint(definition)
		var want_open: bool = false
		if not enemies_near:
			match instance.gate_mode:
				GATE_OPEN:
					want_open = true
				GATE_AUTO:
					want_open = _friend_near(instance, footprint, villagers)
		if want_open:
			_gate_linger[instance.id] = GATE_LINGER
		elif instance.gate_open and not enemies_near and instance.gate_mode == GATE_AUTO:
			var left: float = float(_gate_linger.get(instance.id, 0.0)) - step
			_gate_linger[instance.id] = left
			want_open = left > 0.0
		instance.gate_open = want_open
		# Only a gate held shut, or shut against raiders, blocks villagers too.
		var solid: bool = instance.gate_mode == GATE_CLOSED or enemies_near
		if bool(_gate_solid.get(instance.id, false)) != solid:
			_gate_solid[instance.id] = solid
			building_manager.navigation.mark_footprint(instance.origin, footprint, solid)
			building_manager.set_obstacle_enabled(instance.id, solid)


func _friend_near(gate: BuildingInstance, footprint: Vector2i, villagers: Array[Villager]) -> bool:
	var top_left: Vector2 = grid.cell_to_world_top_left(gate.origin)
	var rect := Rect2(top_left, Vector2(footprint) * grid.cell_size).grow(grid.cell_size * GATE_NEAR_CELLS)
	for node: Villager in villagers:
		if rect.has_point(node.global_position):
			return true
	return false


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
	update_gates(step)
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
		var reach: float = range_of(definition)
		var targets: Array[int] = _targets_in_range(center, reach)
		if targets.is_empty():
			continue
		# Villagers sheltering inside add one extra arrow each, as in classic RTS
		# garrisons; arrows are spread over the nearest enemies.
		var crew: int = garrison_system.count_in(instance.id) if garrison_system != null else 0
		_cooldowns[instance.id] = definition.attack_cooldown
		for arrow_index: int in range(1 + crew):
			var target_id: int = targets[arrow_index % targets.size()]
			var raider: Raider = military_system.get_enemy(target_id)
			if raider == null:
				continue
			shot_fired.emit(center, raider.position)
			if projectiles != null:
				projectiles.fire(center, "enemy", target_id, damage_of(definition))
			else:
				military_system.damage_enemy(target_id, damage_of(definition))


## Enemy ids within `reach` of a point, nearest first.
func _targets_in_range(centre: Vector2, reach: float) -> Array[int]:
	var found: Array = []
	for id: Variant in military_system.enemies.keys():
		var raider: Raider = military_system.enemies[id] as Raider
		if raider == null:
			continue
		var distance: float = raider.position.distance_to(centre)
		if distance <= reach:
			found.append([distance, int(id)])
	found.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var result: Array[int] = []
	for entry: Array in found:
		result.append(int(entry[1]))
	return result


func tower_position(instance: BuildingInstance, definition: BuildingDefinition) -> Vector2:
	var footprint: Vector2i = instance.get_footprint(definition)
	return grid.cell_to_world_top_left(instance.origin) + Vector2(footprint) * grid.cell_size * 0.5


func repair_cost(instance: BuildingInstance) -> int:
	var max_health: float = building_manager.max_health_of(instance.definition_id)
	if instance.health >= max_health:
		return 0
	return maxi(1, int(ceil((max_health - instance.health) / 10.0)) * REPAIR_STONE_PER_10_HP)


## Repairs every damaged finished building, most damaged first, until the
## stone runs out. Returns {"repaired": int, "stone": int, "skipped": int}.
func repair_all(reserve: int = 0) -> Dictionary:
	var damaged: Array[BuildingInstance] = []
	for instance: BuildingInstance in building_manager.get_all():
		if instance.is_complete() and repair_cost(instance) > 0:
			damaged.append(instance)
	damaged.sort_custom(func(a: BuildingInstance, b: BuildingInstance) -> bool: return a.health < b.health)
	var repaired: int = 0
	var spent: int = 0
	var skipped: int = 0
	for instance: BuildingInstance in damaged:
		var cost: int = repair_cost(instance)
		if resource_manager.get_quantity("stone") - cost < reserve:
			skipped += 1
			continue
		if repair(instance.id)["ok"]:
			repaired += 1
			spent += cost
		else:
			skipped += 1
	return {"repaired": repaired, "stone": spent, "skipped": skipped}


## Restores a building to full health for stone. Returns {"ok", "reason"}.
func repair(building_id: int) -> Dictionary:
	var instance: BuildingInstance = building_manager.get_instance(building_id)
	if instance == null or not instance.is_complete():
		return {"ok": false, "reason": Tx.t("Nothing to repair.")}
	var cost: int = repair_cost(instance)
	if cost <= 0:
		return {"ok": false, "reason": Tx.t("Already in good repair.")}
	if not resource_manager.debit("stone", cost, "repair:%d:%d" % [building_id, Time.get_ticks_usec()]):
		return {"ok": false, "reason": Tx.t("Repairs cost %d stone.") % cost}
	instance.health = building_manager.max_health_of(instance.definition_id)
	return {"ok": true, "reason": ""}
