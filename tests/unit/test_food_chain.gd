class_name TestFoodChain
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Farms and the food chain")
	session.start_new_game(5151)
	var resources: ResourceManager = session.resource_manager

	# Definitions.
	var farm: BuildingDefinition = session.building_manager.get_definition("farm")
	var mill: BuildingDefinition = session.building_manager.get_definition("mill")
	a.check(farm != null and farm.buildable, "wheat farm can be built")
	a.check(mill != null and mill.buildable, "flour mill can be built")
	a.equal(BuildCategories.tab_for(farm.category), "economy", "farm appears on the Economy tab")
	var farm_chain: WorkplaceDefinition = session.workplace_system.get_definition("farm_wheat")
	var mill_chain: WorkplaceDefinition = session.workplace_system.get_definition("mill_flour")
	a.check(farm_chain != null and farm_chain.is_valid(), "wheat farm chain is valid")
	a.check(mill_chain != null and mill_chain.is_valid(), "mill chain is valid")
	a.equal(farm_chain.season_modifier, "agriculture", "farms follow the agriculture season")
	a.equal(farm_chain.output_id, "wheat", "farms grow wheat")
	a.equal(mill_chain.output_id, "flour", "mills make flour")
	a.check(mill_chain.inputs.has("wheat"), "mills consume wheat")
	var seasons: Array[SeasonDefinition] = DefinitionRepository.load_seasons()
	a.approx(float(seasons[3].modifiers["agriculture"]), 0.0, 0.0001, "winter stops farming")

	# Rations.
	var snapshot: Dictionary = resources.get_snapshot()
	var base_rations: int = resources.get_ration_total()
	a.equal(base_rations, int(snapshot["food"]) + int(snapshot["bread"]) * 3, "rations count food plus bread")
	session.hud._update_top_bar()
	a.check(
		String(session.hud.top_labels["food"].text).ends_with(str(base_rations)),
		"Food label shows total rations"
	)

	# Farm and mill production.
	var farm_cell: Vector2i = _find_free_cell(session, "farm")
	a.check(farm_cell.x >= 0, "found farm land")
	if farm_cell.x < 0:
		return
	var farm_site: BuildingInstance = session.building_manager.add_building(
		"farm", farm_cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0
	)
	a.check(farm_site != null, "completed farm exists")
	if farm_site == null:
		return
	session.workplace_system._register_building(farm_site)
	a.check(
		not session.workplace_system.get_workplace(farm_site.id).is_empty(),
		"completed farm registers as a workplace"
	)
	var villagers: Array[Villager] = session.population_manager.get_all_nodes()
	var farmer_id: int = villagers[0].data.id
	a.check(
		bool(session.workplace_system.assign(farm_site.id, farmer_id).get("ok", false)),
		"a villager can farm"
	)
	a.equal(
		session.population_manager.get_villager_data(farmer_id).profession_id,
		"farmer",
		"farm workers become farmers"
	)
	var wheat_before: int = resources.get_quantity("wheat")
	session.workplace_system.on_simulation_tick(12.0, 0.0, 8.0)
	a.equal(resources.get_quantity("wheat"), wheat_before + 6, "a farm cycle grows six wheat")

	var mill_cell: Vector2i = _find_free_cell(session, "mill")
	a.check(mill_cell.x >= 0, "found mill land")
	if mill_cell.x < 0:
		return
	var mill_site: BuildingInstance = session.building_manager.add_building(
		"mill", mill_cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0
	)
	a.check(mill_site != null, "completed mill exists")
	if mill_site == null:
		return
	session.workplace_system._register_building(mill_site)
	var miller_id: int = villagers[1].data.id
	a.check(
		bool(session.workplace_system.assign(mill_site.id, miller_id).get("ok", false)),
		"a villager can mill"
	)
	# Stop the farm so only the mill changes the wheat total in this tick.
	session.workplace_system.unassign(farmer_id)
	var flour_before: int = resources.get_quantity("flour")
	var wheat_mid: int = resources.get_quantity("wheat")
	session.workplace_system.on_simulation_tick(12.0, 0.0, 8.0)
	a.equal(resources.get_quantity("flour"), flour_before + 4, "two mill cycles make four flour")
	a.equal(resources.get_quantity("wheat"), wheat_mid - 4, "the mill consumed four wheat")

	# A bakery without flour must wait, not complete empty cycles.
	var bakery_cell: Vector2i = _find_free_cell(session, "bakery")
	if bakery_cell.x >= 0:
		var bakery: BuildingInstance = session.building_manager.add_building(
			"bakery", bakery_cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0
		)
		if bakery != null:
			session.workplace_system._register_building(bakery)
			session.workplace_system.unassign(miller_id)
			session.workplace_system.assign(bakery.id, miller_id)
			var bread_before: int = resources.get_quantity("bread")
			resources.debit("flour", resources.get_quantity("flour"), "test:clear_flour")
			session.workplace_system.on_simulation_tick(12.0, 0.0, 8.0)
			var info: Dictionary = session.workplace_system.get_workplace_info(bakery.id)
			a.check(
				PackedStringArray(info.get("waiting_for", [])).has("flour"),
				"a bakery without flour reports it is waiting for flour"
			)
			a.equal(resources.get_quantity("bread"), bread_before, "no bread is made without flour")
			a.equal(
				String(session.workplace_system.get_stop_reason(bakery.id).get("kind", "")),
				"missing",
				"the stop reason names missing ingredients"
			)
			session.workplace_system.unassign(miller_id)
			a.equal(
				String(session.workplace_system.get_stop_reason(bakery.id).get("kind", "")),
				"no_worker",
				"an unstaffed workplace reports no worker"
			)
			var staffed: int = session.workplace_system.auto_staff()
			a.check(staffed >= 1, "auto-staff puts an idle villager into an empty workplace")
			a.check(
				String(session.workplace_system.get_stop_reason(bakery.id).get("kind", "")) != "no_worker",
				"the staffed workplace no longer lacks a worker"
			)

	# Eating: bread first, then food.
	resources.debit("food", resources.get_quantity("food"), "test:clear_food")
	resources.credit("bread", 3, "test:add_bread")
	a.equal(resources.get_ration_total(), resources.get_quantity("bread") * 3, "only bread remains")
	var previous_rate: float = session.subsistence_system.set_food_rate(1.0)
	var bread_start: int = resources.get_quantity("bread")
	session.subsistence_system.on_day_passed(1, "spring", 1)
	a.equal(resources.get_quantity("bread"), bread_start - 2, "five rations eat two loaves")
	var bread_after: int = resources.get_quantity("bread")
	session.subsistence_system.on_day_passed(1, "spring", 1)
	a.equal(resources.get_quantity("bread"), bread_after, "a day is only eaten once")
	session.subsistence_system.set_food_rate(previous_rate)

	# Objectives.
	var objectives: ObjectiveManager = session.hud.objective_manager
	var ids: PackedStringArray = PackedStringArray()
	for entry: Dictionary in objectives.get_snapshot():
		ids.append(String(entry["id"]))
	a.check(ids.has("build_farm") and ids.has("build_mill"), "farm and mill objectives are listed")
	var farm_done: bool = false
	for entry: Dictionary in objectives.get_snapshot():
		if String(entry["id"]) == "build_farm":
			farm_done = bool(entry["complete"])
	a.check(farm_done, "building a farm completes its objective")
	var ration_objective: Dictionary = {
		"id": "r", "kind": ObjectiveManager.Kind.RESOURCE_AMOUNT, "target_id": "rations", "target": 1
	}
	a.equal(
		objectives.get_progress(ration_objective),
		resources.get_ration_total(),
		"the food objective counts rations"
	)
	session.selection_controller.clear_selection()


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
