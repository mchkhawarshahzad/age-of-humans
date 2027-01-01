class_name TestTerrainWeather
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Terrain effects and weather")
	session.start_new_game(9191)
	var world: WorldManager = session.world_manager
	var weather: WeatherSystem = session.weather_system

	var counts: Dictionary = {}
	for value: int in world.terrain:
		counts[value] = int(counts.get(value, 0)) + 1
	a.check(int(counts.get(GameEnums.Terrain.FERTILE, 0)) > 0, "the map has fertile meadows")
	a.check(int(counts.get(GameEnums.Terrain.HILLS, 0)) > 0, "the map has rocky hills")
	a.check(int(counts.get(GameEnums.Terrain.MARSH, 0)) > 0, "the map has marshes")
	a.check(int(counts.get(GameEnums.Terrain.WATER, 0)) > 20, "the map has a river")
	a.check(int(counts.get(GameEnums.Terrain.MOUNTAIN, 0)) > 20, "the map has mountains")
	var keep_cell: Vector2i = session.config.get_vector2i("world.keep_origin", Vector2i(62, 62))
	a.check(world.is_walkable_terrain(keep_cell), "the keep stands on open ground")

	var fertile: TerrainDefinition = _definition(world, "fertile")
	var hills: TerrainDefinition = _definition(world, "hills")
	var marsh: TerrainDefinition = _definition(world, "marsh")
	a.check(fertile != null and fertile.farm_yield > 1.0, "fertile meadows grow more")
	a.check(hills != null and hills.move_factor < 1.0 and hills.mine_yield > 1.0, "hills slow walkers and help mines")
	a.check(marsh != null and marsh.move_factor < hills.move_factor, "marsh is the slowest ground")

	# A farm on fertile ground out-produces one on poor ground.
	var cell: Vector2i = _find_free_cell(session, "farm")
	a.check(cell.x >= 0, "found land for a farm")
	if cell.x < 0:
		return
	var farm: BuildingInstance = session.building_manager.add_building(
		"farm", cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0
	)
	session.workplace_system._register_building(farm)
	var definition: WorkplaceDefinition = session.workplace_system.get_definition("farm_wheat")
	weather.set_state("clear")
	_paint(session, cell, Vector2i(3, 3), GameEnums.Terrain.GRASS)
	a.approx(session.workplace_system.get_environment_rate(farm.id, definition), 1.0, 0.001, "farm on grass runs at normal speed")
	_paint(session, cell, Vector2i(3, 3), GameEnums.Terrain.FERTILE)
	a.approx(session.workplace_system.get_environment_rate(farm.id, definition), 1.3, 0.001, "fertile meadow boosts the farm")
	_paint(session, cell, Vector2i(3, 3), GameEnums.Terrain.HILLS)
	a.approx(session.workplace_system.get_environment_rate(farm.id, definition), 0.6, 0.001, "hills hurt farming")
	_paint(session, cell, Vector2i(3, 3), GameEnums.Terrain.FERTILE)
	weather.set_state("drought")
	a.approx(session.workplace_system.get_environment_rate(farm.id, definition), 0.65, 0.001, "drought halves the harvest")
	weather.set_state("clear")
	_paint(session, cell, Vector2i(3, 3), GameEnums.Terrain.GRASS)
	# A finished well nearby waters the fields: 20 % more, and only within reach.
	var well_cell: Vector2i = _find_free_cell(session, "well")
	if well_cell.x >= 0:
		var base_rate: float = session.workplace_system.get_environment_rate(farm.id, definition)
		var well: BuildingInstance = session.building_manager.add_building("well", cell + Vector2i(4, 0), 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
		if well != null:
			a.approx(session.workplace_system.get_environment_rate(farm.id, definition), base_rate * 1.2, 0.001, "a well within reach raises the farm's yield by 20 %")
			session.building_manager.remove_building(well.id)
			var far_well: BuildingInstance = session.building_manager.add_building("well", cell + Vector2i(8, 0), 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
			if far_well != null:
				a.approx(session.workplace_system.get_environment_rate(farm.id, definition), base_rate, 0.001, "a well farther than two cells away does not water the farm")
				session.building_manager.remove_building(far_well.id)
			a.approx(session.workplace_system.get_environment_rate(farm.id, definition), base_rate, 0.001, "and without the well the yield is back to normal")
	a.check(RivalBase.COSTS.has("well") and RivalBase.BUILD_DAYS.has("well"), "a rival lord knows how to build a well")

	# Many feet wear a path: faster ground, and it is kept in the save.
	var path_cell: Vector2i = cell + Vector2i(-3, 0)
	var path_pos: Vector2 = session.grid.cell_to_world(path_cell)
	var ground_speed: float = world.get_move_factor_at(path_pos)
	for _i: int in range(int(WorldManager.WORN_AT)):
		world.tread(path_pos)
	a.check(world.is_worn(path_cell), "ground that is walked over and over becomes a worn path")
	a.approx(world.get_move_factor_at(path_pos), ground_speed * WorldManager.WORN_FACTOR, 0.001, "and walking on a worn path is a little faster")
	var kept: Array = world._serialize_worn()
	world.footfall.clear()
	for row: Variant in kept:
		world.footfall[Vector2i(int(row[0]), int(row[1]))] = float(row[2])
	a.check(world.is_worn(path_cell), "worn paths survive a save")
	world.footfall.clear()

	# Walking speed and building rules.
	var walk_cell: Vector2i = Vector2i(10, 10)
	var index: int = world.grid.index(walk_cell)
	var original: int = int(world.terrain[index])
	world.terrain[index] = GameEnums.Terrain.HILLS
	a.approx(world.get_move_factor_at(world.grid.cell_to_world(walk_cell)), 0.75, 0.001, "hills slow walkers")
	a.equal(world.get_build_terrain_id(walk_cell), "grass", "hills build like grass")
	world.terrain[index] = GameEnums.Terrain.MARSH
	a.equal(world.get_build_terrain_id(walk_cell), "marsh", "marsh is its own ground")
	world.terrain[index] = original
	var site: Vector2i = _find_free_cell(session, "house")
	var site_index: int = world.grid.index(site)
	var site_original: int = int(world.terrain[site_index])
	world.terrain[site_index] = GameEnums.Terrain.MARSH
	a.check(
		not bool(session.building_manager.validate_placement("house", site, 0).get("ok", true)),
		"houses cannot stand in a marsh"
	)
	world.terrain[site_index] = GameEnums.Terrain.FERTILE
	a.check(
		bool(session.building_manager.validate_placement("house", site, 0).get("ok", false)),
		"fertile meadow is buildable"
	)
	world.terrain[site_index] = site_original

	# Weather.
	weather.set_state("storm")
	a.approx(weather.get_move_factor(), 0.75, 0.001, "storms slow everyone down")
	a.check(weather.get_mood() < 0.0, "storms lower morale")
	a.check(weather.is_precipitating(), "storms precipitate")
	weather.set_state("clear")
	a.check(not weather.is_precipitating(), "clear weather is dry")

	var first := WeatherSystem.new()
	var second := WeatherSystem.new()
	first.reset(777)
	second.reset(777)
	var same: bool = true
	var seen: Dictionary = {}
	for day: int in range(1, 60):
		first.on_day_passed(day, "winter", 1)
		second.on_day_passed(day, "winter", 1)
		seen[first.state_id] = true
		if first.state_id != second.state_id:
			same = false
	a.check(same, "weather is deterministic for a seed")
	a.check(not seen.has("drought") and not seen.has("rain"), "winter has no rain or drought")
	a.check(seen.has("snow"), "winter brings snow")
	var saved: Dictionary = first.serialize()
	second.reset(1)
	second.restore(saved)
	a.equal(second.state_id, first.state_id, "weather survives a save")
	weather.reset(9191)


func _definition(world: WorldManager, id: String) -> TerrainDefinition:
	for definition: TerrainDefinition in world.terrain_definitions:
		if definition.id == id:
			return definition
	return null


func _paint(session: GameSession, origin: Vector2i, size: Vector2i, kind: int) -> void:
	for y: int in range(size.y):
		for x: int in range(size.x):
			var cell := Vector2i(origin.x + x, origin.y + y)
			session.world_manager.terrain[session.world_manager.grid.index(cell)] = kind


func _find_free_cell(session: GameSession, definition_id: String) -> Vector2i:
	var center: Vector2i = session.config.get_vector2i("world.spawn_origin", Vector2i(59, 65))
	for radius: int in range(2, 28):
		for y: int in range(center.y - radius, center.y + radius + 1):
			for x: int in range(center.x - radius, center.x + radius + 1):
				var cell := Vector2i(x, y)
				var ok: bool = bool(
					session.building_manager.validate_placement(definition_id, cell, 0).get("ok", false)
				)
				if ok and not session.world_manager.has_tree(cell):
					return cell
	return Vector2i(-1, -1)
