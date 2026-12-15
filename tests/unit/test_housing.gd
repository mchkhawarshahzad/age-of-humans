class_name TestHousing
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Housing capacity and morale")
	var capacity: int = session.building_manager.get_total_housing_capacity()
	a.check(capacity >= 6, "completed keep and house provide at least six beds")
	a.equal(
		int(session.housing_system.get_snapshot()["capacity"]),
		capacity,
		"housing snapshot matches building capacity"
	)
	a.equal(
		int(session.housing_system.get_snapshot()["population"]),
		5,
		"housing snapshot reports five villagers"
	)
	a.equal(
		bool(session.housing_system.get_snapshot()["overcrowded"]),
		false,
		"settlement is not overcrowded after house completion"
	)

	var surplus_delta: float = session.housing_system.calculate_morale_delta_for(6, 5)
	var overcrowded_delta: float = session.housing_system.calculate_morale_delta_for(2, 5)
	a.check(surplus_delta > 0.0, "housing surplus produces a positive morale delta")
	a.check(overcrowded_delta < 0.0, "overcrowding produces a negative morale delta")
	a.approx(overcrowded_delta, -4.5, 0.001, "overcrowding penalty scales with missing beds")

	var villager: Villager = session.population_manager.get_all_nodes()[0]
	var before: float = villager.data.morale
	session.housing_system.apply_morale()
	var after: float = villager.data.morale
	a.check(after >= before, "applying housing morale does not reduce morale when housed")
	a.approx(after - before, surplus_delta, 0.001, "housing morale delta is applied to villagers")

	session.hud._update_top_bar()
	a.check(
		session.hud.top_labels["population"].text.contains("/"),
		"HUD population label includes housing capacity"
	)
	a.check(
		session.hud.top_labels["population"].text.contains(str(capacity)),
		"HUD shows current housing capacity"
	)
	a.equal(
		int(session.get_debug_snapshot()["housing"]["capacity"]),
		capacity,
		"debug snapshot exposes housing capacity"
	)
