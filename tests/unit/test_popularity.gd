class_name TestPopularity
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Popularity, rations and taxes")
	session.start_new_game(8181)
	var pop: PopularitySystem = session.popularity_system
	var resources: ResourceManager = session.resource_manager
	var population: PopulationManager = session.population_manager
	a.check(pop != null, "session owns a popularity system")
	a.approx(pop.popularity, 50.0, 0.001, "popularity starts at 50")
	a.equal(pop.ration_level, 2, "rations start normal")
	a.equal(pop.tax_level, 0, "taxes start at none")

	pop.set_ration_level(0)
	a.approx(session.subsistence_system.ration_factor, 0.0, 0.001, "no rations means no eating")
	pop.set_ration_level(3)
	a.approx(session.subsistence_system.ration_factor, 2.0, 0.001, "double rations double the appetite")
	pop.set_ration_level(99)
	a.equal(pop.ration_level, 3, "ration level is clamped")
	pop.set_ration_level(2)

	# Taxes pay gold and cost popularity.
	var base_target: float = pop.get_target()
	pop.set_tax_level(4)
	a.check(pop.get_target() < base_target, "heavy taxes lower the popularity target")
	var gold_before: int = resources.get_quantity("gold")
	var expected: int = int(floor(pop.get_tax_gold_per_day()))
	pop.on_day_passed(1, "spring", 1)
	a.equal(resources.get_quantity("gold"), gold_before + expected, "taxes are collected as gold")
	a.check(expected > 0, "extreme taxes yield gold from five villagers")

	# Popularity drifts slowly.
	pop.popularity = 50.0
	pop.set_ration_level(0)
	var before: float = pop.popularity
	pop.on_day_passed(2, "spring", 1)
	a.check(before - pop.popularity <= PopularitySystem.MAX_DAILY_DRIFT + 0.001, "popularity drifts at most three a day")
	a.check(pop.popularity < before, "hated policies lower popularity")

	# Furious villagers leave.
	pop.set_tax_level(4)
	pop.popularity = 5.0
	var count: int = population.get_population_count()
	pop.on_day_passed(3, "spring", 1)
	a.equal(population.get_population_count(), count - 1, "a furious settlement loses a villager")

	# Settlers need good popularity.
	pop.reset()
	pop.set_tax_level(0)
	for i: int in range(2):
		var cell: Vector2i = _find_free_cell(session)
		if cell.x >= 0:
			session.building_manager.add_building(
				"house", cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0
			)
	resources.credit("food", 500, "test:feast")
	var growth: GrowthSystem = session.growth_system
	growth.reset()
	growth.auto_immigration = true
	pop.popularity = 20.0
	var before_count: int = population.get_population_count()
	for d: int in range(growth.immigration_interval_days + 1):
		growth.on_day_passed(d, "spring", 1)
	a.equal(population.get_population_count(), before_count, "unhappy villagers attract no settlers")
	pop.popularity = 80.0
	growth.reset()
	for d: int in range(1):
		growth.on_day_passed(d, "spring", 1)
	a.equal(population.get_population_count(), before_count + 1, "a cheerful settlement attracts settlers")

	# Saving keeps the policies.
	pop.set_ration_level(1)
	pop.set_tax_level(3)
	var saved: Dictionary = pop.serialize()
	pop.reset()
	pop.restore(saved)
	a.equal(pop.ration_level, 1, "ration level survives a save")
	a.equal(pop.tax_level, 3, "tax level survives a save")
	pop.reset()

	# Foods can be stopped one by one, like a Stronghold granary.
	pop.set_food_enabled("bread", false)
	a.check(not pop.is_food_enabled("bread"), "bread can be stopped")
	a.check(pop.is_food_enabled("meat"), "other foods keep being eaten")
	var saved_foods: Dictionary = pop.serialize()
	pop.reset()
	a.check(pop.is_food_enabled("bread"), "reset resumes every food")
	pop.restore(saved_foods)
	a.check(not pop.is_food_enabled("bread"), "stopped foods survive a save")
	resources.credit("bread", 10, "test:bread_on")
	var bread_before: int = resources.get_quantity("bread")
	var old_rate: float = session.subsistence_system.set_food_rate(5.0)
	session.subsistence_system.on_day_passed(2, "spring", 1)
	session.subsistence_system.set_food_rate(old_rate)
	a.equal(resources.get_quantity("bread"), bread_before, "stopped bread is not eaten")
	pop.set_food_enabled("bread", true)
	pop.reset()
	_amenity_checks(a, session)


func _find_free_cell(session: GameSession) -> Vector2i:
	var center: Vector2i = session.config.get_vector2i("world.spawn_origin", Vector2i(59, 65))
	for radius: int in range(2, 28):
		for y: int in range(center.y - radius, center.y + radius + 1):
			for x: int in range(center.x - radius, center.x + radius + 1):
				var cell := Vector2i(x, y)
				var ok: bool = bool(
					session.building_manager.validate_placement("house", cell, 0).get("ok", false)
				)
				if ok and not session.world_manager.has_tree(cell):
					return cell
	return Vector2i(-1, -1)


func _amenity_checks(a: TestAssertions, session: GameSession) -> void:
	a.section("Taverns and chapels")
	var pop: PopularitySystem = session.popularity_system
	var buildings: BuildingManager = session.building_manager
	a.check(buildings.get_definition("tavern") != null and buildings.get_definition("chapel") != null, "tavern and chapel exist")
	var before: float = float(pop.compute_breakdown().get("amenities", 0.0))
	var placed: Array[String] = []
	var cell := Vector2i(-1, -1)
	for id: String in ["tavern", "chapel"]:
		cell = _free(session, id)
		if cell.x >= 0:
			var built: BuildingInstance = buildings.add_building(id, cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
			if built != null:
				placed.append(id)
	a.equal(placed.size(), 2, "both amenities can be placed")
	a.approx(float(pop.compute_breakdown().get("amenities", 0.0)), before + 7.0, 0.001, "tavern +3 and chapel +4")


func _free(session: GameSession, id: String) -> Vector2i:
	var center: Vector2i = session.config.get_vector2i("world.spawn_origin", Vector2i(59, 65))
	for radius: int in range(3, 30):
		for y: int in range(center.y - radius, center.y + radius + 1):
			for x: int in range(center.x - radius, center.x + radius + 1):
				var cell := Vector2i(x, y)
				if bool(session.building_manager.validate_placement(id, cell, 0).get("ok", false)) and not session.world_manager.has_tree(cell):
					return cell
	return Vector2i(-1, -1)
