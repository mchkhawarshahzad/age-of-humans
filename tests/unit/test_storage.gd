class_name TestStorage
extends RefCounted


class FullCounter:
	extends RefCounted
	var groups: Array[String] = []

	func on_full(group: String) -> void:
		groups.append(group)


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Storage capacity")
	session.start_new_game(6161)
	var resources: ResourceManager = session.resource_manager
	var buildings: BuildingManager = session.building_manager

	# Keep provides the base capacity.
	a.equal(buildings.get_storage_capacity("materials"), 300, "keep stores 300 materials")
	a.equal(buildings.get_storage_capacity("food"), 300, "keep stores 300 food")
	a.equal(buildings.get_storage_capacity("goods"), 100, "keep stores 100 goods")
	a.equal(ResourceManager.storage_group_of("flour"), "food", "flour is food storage")
	a.equal(ResourceManager.storage_group_of("gold"), "", "gold is not capacity limited")
	a.equal(resources.get_space("gold"), ResourceManager.UNLIMITED, "gold space is unlimited")

	var start_total: int = resources.get_group_total("materials")
	a.equal(resources.get_space("wood"), 300 - start_total, "space is capacity minus stored")

	# Filling a group blocks further growth and announces it.
	var counter := FullCounter.new()
	EventBus.storage_full.connect(counter.on_full)
	var space: int = resources.get_space("wood")
	a.check(resources.credit("wood", space, "test:fill_materials"), "wood fills to capacity")
	a.equal(resources.get_space("wood"), 0, "no space remains")
	a.check(not resources.credit("wood", 1, "test:overflow"), "a full group rejects wood")
	a.check(not resources.credit("stone", 1, "test:overflow2"), "the whole group is full")
	a.check(counter.groups.has("materials"), "storage_full is announced")
	a.check(resources.credit("gold", 50, "test:gold"), "gold is unaffected")

	# Spending frees room; conversions inside a full group still work.
	a.check(resources.debit("wood", 10, "test:spend"), "spending wood works")
	a.equal(resources.get_space("wood"), 10, "spending frees space")
	var food_space: int = resources.get_space("food")
	a.check(resources.credit("food", food_space, "test:fill_food"), "food group fills")
	var bake := ResourceTransaction.create("test:bake_full")
	bake.add_debit("flour", 2)
	bake.add_credit("bread", 2)
	a.check(bool(resources.try_apply(bake).get("ok", false)), "same-size conversions pass when full")
	var grow := ResourceTransaction.create("test:grow_full")
	grow.add_debit("flour", 1)
	grow.add_credit("bread", 3)
	a.check(not bool(resources.try_apply(grow).get("ok", false)), "growing conversions are rejected")

	# Buildings add capacity only when complete.
	var store_cell: Vector2i = _find_free_cell(session, "storage")
	a.check(store_cell.x >= 0, "found land for a storehouse")
	if store_cell.x < 0:
		return
	var store: BuildingInstance = buildings.add_building(
		"storage", store_cell, 0, GameEnums.BuildingState.UNDER_CONSTRUCTION, false, 0.0
	)
	a.check(store != null, "storehouse site exists")
	if store == null:
		return
	a.equal(buildings.get_storage_capacity("materials"), 300, "an unfinished storehouse adds nothing")
	buildings.complete_building(store.id)
	a.equal(buildings.get_storage_capacity("materials"), 700, "a storehouse adds 400 materials")
	a.equal(buildings.get_storage_capacity("goods"), 250, "a storehouse adds 150 goods")
	a.check(resources.credit("wood", 5, "test:after_storehouse"), "wood fits after the storehouse")

	# Production pauses when full and resumes with a granary.
	var farm_cell: Vector2i = _find_free_cell(session, "farm")
	a.check(farm_cell.x >= 0, "found farm land")
	if farm_cell.x < 0:
		return
	var farm: BuildingInstance = buildings.add_building(
		"farm", farm_cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0
	)
	session.workplace_system._register_building(farm)
	var farmer_id: int = session.population_manager.get_all_nodes()[0].data.id
	a.check(
		bool(session.workplace_system.assign(farm.id, farmer_id).get("ok", false)),
		"a farmer is assigned"
	)
	var wheat_before: int = resources.get_quantity("wheat")
	session.workplace_system.on_simulation_tick(12.0, 0.0, 8.0)
	a.equal(resources.get_quantity("wheat"), wheat_before, "a full granary stops wheat")
	var granary_cell: Vector2i = _find_free_cell(session, "granary")
	a.check(granary_cell.x >= 0, "found land for a granary")
	if granary_cell.x < 0:
		return
	var granary: BuildingInstance = buildings.add_building(
		"granary", granary_cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0
	)
	a.check(granary != null, "granary exists")
	a.equal(buildings.get_storage_capacity("food"), 700, "a granary adds 400 food")
	session.workplace_system.on_simulation_tick(12.0, 0.0, 8.0)
	a.check(resources.get_quantity("wheat") > wheat_before, "wheat resumes with more room")

	# HUD feedback.
	var hud: HUD = session.hud
	hud._update_top_bar()
	a.check(String(hud.top_labels["wood"].tooltip_text).contains("/"), "resource tooltips show capacity")
	a.check(not String(hud.top_labels["gold"].tooltip_text).contains("/"), "gold has no capacity tooltip")
	hud.notification_log.clear()
	hud._storage_warned.clear()
	hud._on_storage_full("food")
	hud._on_storage_full("food")
	a.equal(hud.get_notification_history().size(), 1, "storage warnings are throttled")
	EventBus.storage_full.disconnect(counter.on_full)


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
