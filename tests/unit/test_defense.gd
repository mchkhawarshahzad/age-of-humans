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
	a.check(session.projectile_system.arrows.size() > 0, "the tower looses a visible arrow")
	for i: int in range(40):
		session.projectile_system.on_simulation_tick(0.1)
	a.check(military.get_enemy(near_id) == null or military.get_enemy(near_id).health < near_health, "the tower hits a raider in range")
	if military.get_enemy(far_id) != null:
		a.approx(military.get_enemy(far_id).health, far_health, 0.001, "distant raiders are left alone")
	military.clear()

	# Walls and gates block raiders; open ground does not.
	var wall_cell: Vector2i = _find_free_cell(session, "wall", tower_cell + Vector2i(6, 0))
	var wall: BuildingInstance = buildings.add_building("wall", wall_cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
	a.check(wall != null, "a wall segment exists")
	var gate_cell: Vector2i = _find_free_cell(session, "gate", wall_cell - session.config.get_vector2i("world.spawn_origin", Vector2i(59, 65)) + Vector2i(0, 6))
	var gate: BuildingInstance = buildings.add_building("gate", gate_cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
	a.check(gate != null, "a gate exists")
	if wall == null or gate == null:
		return
	a.check(buildings.is_blocking_at(wall_cell) == wall, "raiders are blocked by a wall")
	a.check(buildings.is_blocking_at(gate_cell) == gate, "raiders are blocked by a gate")
	a.check(buildings.is_blocking_at(wall_cell + Vector2i(0, -3)) == null, "open ground does not block")
	a.check(not session.navigation.astar.is_point_solid(gate_cell), "villagers can walk through the gate")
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

	_walls_gates_upgrades(a, session)
	_storage_rules(a, session)
	_archer_checks(a, session)


func _walls_gates_upgrades(a: TestAssertions, session: GameSession) -> void:
	a.section("Wall rows, gate conversion and upgrades")
	session.start_new_game(6262)
	var buildings: BuildingManager = session.building_manager
	var defense: DefenseSystem = session.defense_system
	var resources: ResourceManager = session.resource_manager
	var placement: PlacementManager = session.placement_manager
	a.equal(defense.max_level_of("gate"), 4, "gates have four levels")
	a.equal(defense.max_level_of("wall"), 3, "walls have three levels")
	defense.levels["gate"] = 3
	a.check(not defense.upgrade_cost("gate").is_empty(), "the third gate upgrade has a price")
	defense.levels["gate"] = 4
	a.check(defense.upgrade_cost("gate").is_empty(), "level 4 is the top gate level")
	defense.levels["gate"] = 1
	var gate_heights: Array[float] = []
	for gate_level: int in range(1, 5):
		var gate_model: Dictionary = Models3D.build_building("gate", Vector2i(4, 1), gate_level)
		var gate_mesh: MeshInstance3D = (gate_model["root"] as Node3D).get_child(0) as MeshInstance3D
		gate_heights.append(gate_mesh.mesh.get_aabb().size.y)
		(gate_model["root"] as Node3D).free()
	a.check(gate_heights[2] > gate_heights[1] and gate_heights[3] > gate_heights[2], "stone gatehouses stand taller than wooden gates")
	resources.credit("wood", 10, "test:wall_wood")
	resources.credit("stone", 110, "test:wall_stone")
	resources.credit("iron", 15, "test:wall_iron")

	# A dragged line places a whole row of walls.
	var start: Vector2i = _find_free_run(session, 6)
	a.check(start.x >= 0, "found open ground for a wall row")
	if start.x < 0:
		return
	a.check(placement.begin("wall"), "wall placement starts")
	var grid: GridManager = session.grid
	placement.begin_line(grid.cell_to_world(start))
	placement.update_line(grid.cell_to_world(start + Vector2i(5, 1)))
	a.equal(placement.line_cells.size(), 6, "the drag covers six cells along one axis")
	var result: Dictionary = placement.commit_line([])
	a.equal(int(result.get("placed", 0)), 6, "six wall segments are placed")
	for i: int in range(6):
		var piece: BuildingInstance = buildings.get_at_cell(start + Vector2i(i, 0))
		a.check(piece != null and piece.definition_id == "wall", "wall segment %d exists" % i)
		if piece != null:
			buildings.complete_building(piece.id)

	# A wall converts into one four-tile gate that opens and closes by itself.
	resources.credit("wood", mini(100, resources.get_space("wood")), "test:gate_wood")
	resources.credit("stone", mini(24, resources.get_space("stone")), "test:gate_stone")
	a.check(resources.get_quantity("wood") >= 100, "enough wood for a gate (storage permitting)")
	var second: BuildingInstance = buildings.get_at_cell(start + Vector2i(1, 0))
	var converted: Dictionary = defense.convert_to_gates(second.id, true)
	a.check(bool(converted.get("ok", false)), "a wall converts into a gate " + String(converted.get("reason", "")))
	var gate_a: BuildingInstance = buildings.get_at_cell(start + Vector2i(1, 0))
	a.check(gate_a != null and gate_a.definition_id == "gate" and gate_a.is_complete(), "the wall became a gate")
	a.check(buildings.get_at_cell(start + Vector2i(4, 0)) == gate_a, "the gate is four tiles wide")
	a.check(buildings.get_at_cell(start + Vector2i(5, 0)).definition_id == "wall", "walls beyond the gate stay walls")
	a.check(not session.navigation.astar.is_point_solid(start + Vector2i(1, 0)), "the gate is walkable by default")
	defense.set_gate_mode(gate_a.id, DefenseSystem.GATE_CLOSED)
	defense.update_gates(0.1)
	a.check(session.navigation.astar.is_point_solid(start + Vector2i(2, 0)), "a gate held closed blocks walking")
	a.check(not gate_a.gate_open, "a closed gate is shut")
	defense.set_gate_mode(gate_a.id, DefenseSystem.GATE_OPEN)
	defense.update_gates(0.1)
	a.check(gate_a.gate_open and not session.navigation.astar.is_point_solid(start + Vector2i(2, 0)), "a gate held open lets people through")
	session.military_system.spawn_raider(Vector2(10, 10))
	defense.update_gates(0.1)
	a.check(not gate_a.gate_open and session.navigation.astar.is_point_solid(start + Vector2i(2, 0)), "raiders shut even an open gate")
	session.military_system.clear()
	defense.set_gate_mode(gate_a.id, DefenseSystem.GATE_AUTO)
	defense.update_gates(0.1)
	a.check(not session.navigation.astar.is_point_solid(start + Vector2i(2, 0)), "an automatic gate is walkable once raiders are gone")
	var gate_body: StaticBody2D = buildings._obstacles.get(gate_a.id, null) as StaticBody2D
	if gate_body != null:
		a.equal(gate_body.collision_layer, 0, "an unsealed gate has no physical body in the way")
		defense.set_gate_mode(gate_a.id, DefenseSystem.GATE_CLOSED)
		defense.update_gates(0.1)
		a.equal(gate_body.collision_layer, 2, "a closed gate is a physical barrier")
		defense.set_gate_mode(gate_a.id, DefenseSystem.GATE_AUTO)
		defense.update_gates(0.1)
	var gate_state: Dictionary = gate_a.serialize()
	a.equal(int(gate_state["gate_mode"]), DefenseSystem.GATE_AUTO, "gate mode is saved")

	resources.credit("stone", mini(110, resources.get_space("stone")), "test:upgrade_stone")
	resources.credit("wood", mini(40, resources.get_space("wood")), "test:upgrade_wood")
	# Upgrades apply to every piece of a kind at once.
	var wall: BuildingInstance = buildings.get_at_cell(start)
	var health_before: float = wall.health
	a.equal(defense.level_of("wall"), 1, "walls start at level one")
	var upgraded: Dictionary = defense.upgrade("wall")
	a.check(bool(upgraded.get("ok", false)), "the wall upgrade succeeds")
	a.equal(defense.level_of("wall"), 2, "walls are now level two")
	a.check(wall.health > health_before, "every wall gains health")
	a.check(buildings.get_at_cell(start + Vector2i(5, 0)).health > health_before, "distant walls upgrade too")
	a.check(defense.upgrade_cost("wall").size() > 0, "a level-three upgrade is available")
	defense.upgrade("wall")
	a.check(defense.upgrade_cost("wall").is_empty(), "no upgrade beyond the top level")
	var saved: Dictionary = defense.serialize()
	defense.reset()
	a.equal(defense.level_of("wall"), 1, "reset returns to level one")
	defense.restore(saved)
	a.equal(defense.level_of("wall"), 3, "levels survive a save")
	defense.reset()


func _storage_rules(a: TestAssertions, session: GameSession) -> void:
	a.section("Where workers store goods")
	session.start_new_game(7373)
	var hauling: HaulingSystem = session.hauling_system
	var buildings: BuildingManager = session.building_manager
	var keep: BuildingInstance = null
	for instance: BuildingInstance in buildings.get_all():
		if instance.definition_id == "keep":
			keep = instance
	var origin: Vector2 = session.grid.cell_to_world(keep.origin)
	a.equal(hauling.find_storage("wood", origin).definition_id, "keep", "with no lodge or storehouse, wood goes to the keep")
	a.equal(hauling.find_storage("stone", origin).definition_id, "keep", "stone goes to the keep by default")
	var barn_cell: Vector2i = _find_free_cell(session, "storage", Vector2i(8, 0))
	var barn: BuildingInstance = buildings.add_building("storage", barn_cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
	a.equal(hauling.find_storage("stone", origin).id, barn.id, "stone and iron go to a storehouse once one exists")
	a.equal(hauling.find_storage("wood", origin).id, barn.id, "wood goes to the storehouse when there is no woodcutter")
	var cutter_cell: Vector2i = _find_free_cell(session, "woodcutter", Vector2i(-8, 0))
	var cutter: BuildingInstance = buildings.add_building("woodcutter", cutter_cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
	a.equal(hauling.find_storage("wood", origin).id, cutter.id, "wood goes to the nearest woodcutter's lodge")
	a.equal(hauling.find_storage("iron", origin).id, barn.id, "iron still goes to the storehouse")


func _find_free_run(session: GameSession, length: int) -> Vector2i:
	var center: Vector2i = session.config.get_vector2i("world.spawn_origin", Vector2i(59, 65))
	for radius: int in range(4, 30):
		for y: int in range(center.y - radius, center.y + radius + 1):
			for x: int in range(center.x - radius, center.x + radius + 1):
				var ok: bool = true
				for i: int in range(length):
					var cell := Vector2i(x + i, y)
					if not bool(session.building_manager.validate_placement("wall", cell, 0).get("ok", false)):
						ok = false
						break
				if ok:
					return Vector2i(x, y)
	return Vector2i(-1, -1)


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


func _archer_checks(a: TestAssertions, session: GameSession) -> void:
	a.section("Archers and arrows")
	var military: MilitarySystem = session.military_system
	a.check(military.has_method("train") and military.has_method("is_archer"), "archer API exists")
	a.check(session.projectile_system != null, "projectile system exists")
