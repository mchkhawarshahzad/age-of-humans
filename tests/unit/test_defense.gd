class_name TestDefense
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Castle towers, gates and wall damage")
	session.start_new_game(5151)
	var buildings: BuildingManager = session.building_manager
	var military: MilitarySystem = session.military_system
	var defense: DefenseSystem = session.defense_system
	var resources: ResourceManager = session.resource_manager

	var tower_def: BuildingDefinition = buildings.get_definition("tower")
	var gate_def: BuildingDefinition = buildings.get_definition("gate")
	a.check(tower_def != null and tower_def.buildable and tower_def.attack_damage > 0.0, "the watch tower is buildable and shoots")
	a.check(gate_def != null and gate_def.buildable and gate_def.passable, "the gate is buildable and passable")
	a.check(gate_def.max_health < buildings.get_definition("wall").max_health, "a gate is weaker than a wall")

	var tower_cell: Vector2i = _find_free_cell(session, "tower", Vector2i(0, 0))
	a.check(tower_cell.x >= 0, "found land for a tower")
	if tower_cell.x < 0:
		return
	var tower: BuildingInstance = buildings.add_building("tower", tower_cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
	a.check(tower != null, "a completed tower exists")
	if tower == null:
		return
	a.approx(tower.health, tower_def.max_health, 0.01, "new buildings start at full health")

	# Towers shoot raiders in range and ignore distant ones.
	var centre: Vector2 = defense.tower_position(tower, tower_def)
	var near_id: int = military.spawn_raider(centre + Vector2(120, 0))
	var far_id: int = military.spawn_raider(centre + Vector2(tower_def.attack_range + 400.0, 0))
	var near_health: float = military.get_enemy(near_id).health
	var far_health: float = military.get_enemy(far_id).health
	defense.on_simulation_tick(0.1)
	a.check(military.get_enemy(near_id) == null or military.get_enemy(near_id).health < near_health, "the tower hits a raider in range")
	if military.get_enemy(far_id) != null:
		a.approx(military.get_enemy(far_id).health, far_health, 0.001, "distant raiders are left alone")
	military.clear()

	# Walls and gates block raiders; open ground does not.
	var wall_cell: Vector2i = _find_free_cell(session, "wall", tower_cell + Vector2i(6, 0))
	var wall: BuildingInstance = buildings.add_building("wall", wall_cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
	a.check(wall != null, "a wall segment exists")
	var gate_cell: Vector2i = _find_free_cell(session, "gate", wall_cell + Vector2i(0, 6))
	var gate: BuildingInstance = buildings.add_building("gate", gate_cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
	a.check(gate != null, "a gate exists")
	if wall == null or gate == null:
		return
	a.check(buildings.is_blocking_at(wall_cell) == wall, "raiders are blocked by a wall")
	a.check(buildings.is_blocking_at(gate_cell) == gate, "raiders are blocked by a gate")
	a.check(buildings.is_blocking_at(wall_cell + Vector2i(0, -3)) == null, "open ground does not block")
	a.check(session.navigation.is_walkable_cell(gate_cell), "villagers can walk through the gate")
	a.check(not session.navigation.is_walkable_cell(wall_cell), "villagers cannot walk through a wall")

	# Damage, breaching and repair.
	military.damage_building(wall.id, 40.0)
	a.approx(wall.health, buildings.get_definition("wall").max_health - 40.0, 0.01, "raiders damage walls")
	var cost: int = defense.repair_cost(wall)
	a.check(cost > 0, "a damaged wall costs stone to repair")
	resources.credit("stone", 50, "test:repair_stone")
	var repaired: Dictionary = defense.repair(wall.id)
	a.check(bool(repaired.get("ok", false)), "repairs succeed with stone")
	a.approx(wall.health, buildings.get_definition("wall").max_health, 0.01, "repairs restore full health")
	var gate_id: int = gate.id
	military.damage_building(gate_id, 9999.0)
	a.check(buildings.get_instance(gate_id) == null, "a broken gate is destroyed")
	a.check(buildings.is_blocking_at(gate_cell) == null, "a destroyed gate no longer blocks")


func _find_free_cell(session: GameSession, definition_id: String, hint: Vector2i) -> Vector2i:
	var center: Vector2i = session.config.get_vector2i("world.spawn_origin", Vector2i(59, 65)) + hint
	for radius: int in range(2, 40):
		for y: int in range(center.y - radius, center.y + radius + 1):
			for x: int in range(center.x - radius, center.x + radius + 1):
				var cell := Vector2i(x, y)
				var check: Dictionary = session.building_manager.validate_placement(definition_id, cell, 0)
				if bool(check.get("ok", false)) and not session.world_manager.has_tree(cell):
					return cell
	return Vector2i(-1, -1)
