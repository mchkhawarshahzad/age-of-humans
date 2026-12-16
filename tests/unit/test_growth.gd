class_name TestGrowth
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Villager training, immigration and idle finder")
	session.start_new_game(4242)
	var growth: GrowthSystem = session.growth_system
	var population: PopulationManager = session.population_manager
	var resources: ResourceManager = session.resource_manager
	a.check(growth != null, "session owns a growth system")

	var idle: Array[int] = population.get_idle_ids()
	a.check(idle.size() >= 1, "new villagers start idle")

	# The starting population already fills the keep, so training is blocked.
	resources.credit("food", 200, "test:food")
	a.check(growth.get_free_housing() <= 0, "starting keep has no free beds")
	a.check(not bool(growth.can_train().get("ok", true)), "no housing, no training")
	var before: int = population.get_population_count()
	a.check(not bool(growth.train_villager().get("ok", true)), "training refused without housing")
	a.equal(population.get_population_count(), before, "population unchanged after refusal")

	# Add finished houses.
	for i: int in range(2):
		var cell: Vector2i = _find_free_cell(session, "house")
		if cell.x < 0:
			a.check(false, "found land for a house")
			return
		session.building_manager.add_building(
			"house", cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0
		)
	a.check(growth.get_free_housing() > 0, "houses free up beds")

	var food_before: int = resources.get_quantity("food")
	var result: Dictionary = growth.train_villager()
	a.check(bool(result.get("ok", false)), "villager trained with housing and food")
	a.equal(population.get_population_count(), before + 1, "population grew by one")
	a.equal(resources.get_quantity("food"), food_before - growth.train_food_cost, "training costs food")

	# Not enough food.
	var food_now: int = resources.get_quantity("food")
	if food_now > 0:
		resources.debit("food", food_now, "test:drain")
	a.check(not bool(growth.can_train().get("ok", true)), "no food, no training")

	# Bread alone pays for a villager (the top bar counts every ration).
	for stock: String in ["bread", "meat", "fish", "apples"]:
		var held: int = resources.get_quantity(stock)
		if held > 0:
			resources.debit(stock, held, "test:clear_" + stock)
	resources.credit("bread", 20, "test:bread")
	a.check(bool(growth.can_train().get("ok", false)), "bread alone allows training")
	var rations_before: int = resources.get_ration_total()
	a.check(bool(growth.train_villager().get("ok", false)), "villager trained from bread")
	a.equal(rations_before - resources.get_ration_total() >= growth.train_food_cost, true, "training spends at least its cost in rations")
	var leftover: int = resources.get_quantity("bread")
	if leftover > 0:
		resources.debit("bread", leftover, "test:clear_bread2")

	# Immigration needs free beds and plenty of rations.
	resources.credit("food", 250, "test:feast")
	var extra: Vector2i = _find_free_cell(session, "house")
	if extra.x >= 0:
		session.building_manager.add_building(
			"house", extra, 0, GameEnums.BuildingState.COMPLETE, false, 1.0
		)
	if session.popularity_system != null:
		session.popularity_system.popularity = 60.0
	var count: int = population.get_population_count()
	growth.auto_immigration = false
	for d: int in range(growth.immigration_interval_days):
		growth.on_day_passed(d, "spring", 1)
	a.equal(population.get_population_count(), count, "no settlers arrive uninvited by default")
	growth.auto_immigration = true
	for d: int in range(growth.immigration_interval_days):
		growth.on_day_passed(d, "spring", 1)
	a.equal(population.get_population_count(), count + 1, "a settler arrives when fed and housed")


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
