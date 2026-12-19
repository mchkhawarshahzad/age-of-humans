class_name ProjectileSystem
extends RefCounted

## Arrows shot by towers and archers. They fly to their target and deal damage
## when they arrive, so a fast target can be missed by the time they land.

const SPEED: float = 380.0
const HIT_DISTANCE: float = 12.0
const MAX_AGE: float = 3.0

var military_system: MilitarySystem = null
var population_manager: PopulationManager = null
var arrows: Array[Dictionary] = []
var _next_id: int = 1


signal arrow_fired

## Where the latest arrow was loosed.
var last_shot_position: Vector2 = Vector2.INF


func setup(military: MilitarySystem, population: PopulationManager) -> void:
	military_system = military
	population_manager = population
	military.projectiles = self


func reset() -> void:
	arrows.clear()


## target_kind is "enemy", "villager" or "building".
func fire(from_position: Vector2, target_kind: String, target_id: int, damage: float, shooter_id: int = -1) -> void:
	var target: Vector2 = _target_position(target_kind, target_id, from_position)
	arrows.append({
		"id": _next_id, "from": from_position, "pos": from_position, "target": target,
		"kind": target_kind, "target_id": target_id, "damage": damage, "shooter": shooter_id, "age": 0.0,
		"total": maxf(1.0, from_position.distance_to(target)),
	})
	_next_id += 1
	last_shot_position = from_position
	arrow_fired.emit()


func on_simulation_tick(step: float) -> void:
	if arrows.is_empty():
		return
	var remaining: Array[Dictionary] = []
	for arrow: Dictionary in arrows:
		arrow["age"] = float(arrow["age"]) + step
		var target: Vector2 = _target_position(String(arrow["kind"]), int(arrow["target_id"]), arrow["target"])
		arrow["target"] = target
		var position: Vector2 = arrow["pos"]
		var to_target: Vector2 = target - position
		var move: float = SPEED * step
		if to_target.length() <= move + HIT_DISTANCE:
			_hit(arrow)
			continue
		arrow["pos"] = position + to_target.normalized() * move
		if float(arrow["age"]) < MAX_AGE:
			remaining.append(arrow)
	arrows = remaining


func _hit(arrow: Dictionary) -> void:
	var target_id: int = int(arrow["target_id"])
	if String(arrow["kind"]) == "enemy":
		military_system.damage_enemy(target_id, float(arrow["damage"]), int(arrow.get("shooter", -1)))
	elif String(arrow["kind"]) == "building":
		military_system.arrow_hits_building(target_id, float(arrow["damage"]))
	elif population_manager.has_villager(target_id):
		military_system.damage_villager(target_id, float(arrow["damage"]))


func _target_position(kind: String, target_id: int, fallback: Vector2) -> Vector2:
	if kind == "enemy":
		var raider: Raider = military_system.get_enemy(target_id)
		return raider.position if raider != null else fallback
	if kind == "building":
		var instance: BuildingInstance = military_system.building_manager.get_instance(target_id)
		return military_system.building_centre(instance) if instance != null else fallback
	var node: Villager = population_manager.get_villager_node(target_id)
	return node.global_position if node != null else fallback
