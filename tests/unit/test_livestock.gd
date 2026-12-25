class_name TestLivestock
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Sheep, orchards, gold and mixed rations")
	session.start_new_game(5151)
	_fishing_checks(a, session)
	var resources: ResourceManager = session.resource_manager
	a.equal(ResourceManager.RATION_VALUES.get("meat", 0), 2, "meat is worth two rations")
	a.equal(ResourceManager.RATION_VALUES.get("apples", 0), 1, "apples are worth one ration")
	var base: int = resources.get_ration_total()
	resources.credit("meat", 5, "test:meat")
	resources.credit("apples", 4, "test:apples")
	a.equal(resources.get_ration_total(), base + 14, "meat and apples count as rations")

	for id: String in ["sheep_pen", "orchard", "gold_mine", "pasture", "fishing_hut", "hunting_lodge"]:
		var definition: BuildingDefinition = session.building_manager.get_definition(id)
		a.check(definition != null and definition.buildable, "%s can be built" % id)

	var villagers: Array[Villager] = session.population_manager.get_all_nodes()
	if villagers.size() < 2:
		a.check(false, "enough villagers for the livestock test")
		return
	var specs: Array = [
		["sheep_pen", "shepherd", "meat", villagers[0].data.id],
		["orchard", "orchardist", "apples", villagers[1].data.id],
	]
	for spec: Array in specs:
		var cell: Vector2i = _find_free_cell(session, String(spec[0]))
		a.check(cell.x >= 0, "found land for %s" % spec[0])
		if cell.x < 0:
			continue
		var site: BuildingInstance = session.building_manager.add_building(
			String(spec[0]), cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0
		)
		a.check(site != null, "%s completed" % spec[0])
		if site == null:
			continue
		session.workplace_system._register_building(site)
		a.check(
			bool(session.workplace_system.assign(site.id, int(spec[3])).get("ok", false)),
			"a villager works at the %s" % spec[0]
		)
		a.equal(
			session.population_manager.get_villager_data(int(spec[3])).profession_id,
			String(spec[1]),
			"%s workers become %s" % [spec[0], spec[1]]
		)
		var before: int = resources.get_quantity(String(spec[2]))
		session.workplace_system.on_simulation_tick(12.0, 0.0, 8.0)
		a.check(resources.get_quantity(String(spec[2])) > before, "%s produces %s" % [spec[0], spec[2]])

	# Gold mine registers as a workplace that outputs gold.
	var gold_cell: Vector2i = _find_free_cell(session, "gold_mine")
	a.check(gold_cell.x >= 0, "found land for a gold mine")
	if gold_cell.x >= 0:
		var mine: BuildingInstance = session.building_manager.add_building(
			"gold_mine", gold_cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0
		)
		if mine != null:
			session.workplace_system._register_building(mine)
			var info: Dictionary = session.workplace_system.get_workplace_info(mine.id)
			a.equal(String(info.get("output_id", "")), "gold", "gold mine outputs gold")
			a.equal(String(info.get("profession_id", "")), "gold_miner", "gold mine needs gold miners")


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


func _fishing_checks(a: TestAssertions, session: GameSession) -> void:
	a.section("Fishing")
	var buildings: BuildingManager = session.building_manager
	var definition: BuildingDefinition = buildings.get_definition("fishing_hut")
	a.check(definition != null and definition.requires_shore, "the fishing hut needs a shore")
	var keep: Vector2i = session.config.get_vector2i("world.keep_origin", Vector2i(62, 62))
	var inland: Dictionary = buildings.validate_placement("fishing_hut", keep + Vector2i(6, 6), 0)
	a.check(not bool(inland.get("ok", true)) or String(inland.get("reason_code", "")) == "shore", "a hut away from water is refused")
	a.equal(ResourceManager.RATION_VALUES.get("fish", 0), 2, "fish is worth two rations")
	var found: bool = false
	for y: int in range(buildings.grid.size.y - 2):
		for x: int in range(buildings.grid.size.x - 2):
			if bool(buildings.validate_placement("fishing_hut", Vector2i(x, y), 0).get("ok", false)):
				found = true
				break
		if found:
			break
	a.check(found, "the map has a shore where a fishing hut can stand (lake or river)")
