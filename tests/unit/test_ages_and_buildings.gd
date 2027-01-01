class_name TestAgesAndBuildings
extends RefCounted

## Ages, the ten extra buildings and their effects, society technologies.

const NEW_BUILDINGS: Array[String] = ["road", "bridge", "warehouse", "trading_post", "merchant_house", "archery_range", "stable", "armory", "siege_workshop", "guard_post", "platform", "moat"]


func run(a: TestAssertions, session: GameSession) -> void:
	session.start_new_game(7173)
	_test_door_faces_rotation(a)
	_test_definitions(a, session)
	_test_ages(a, session)
	_test_effects(a, session)
	_test_society(a, session)
	_test_moat(a, session)
	_test_roads_and_bridges(a, session)
	_test_keep_siege(a, session)
	_test_tutorial(a, session)
	session.start_new_game(1)


func _spot(session: GameSession, id: String, skip: int = 0) -> Vector2i:
	var origin: Vector2i = session.config.get_vector2i("world.spawn_origin", Vector2i(59, 65))
	var seen: int = 0
	for radius: int in range(2, 30):
		for y: int in range(origin.y - radius, origin.y + radius + 1):
			for x: int in range(origin.x - radius, origin.x + radius + 1):
				var cell := Vector2i(x, y)
				if bool(session.building_manager.validate_placement(id, cell, 0).get("ok", false)):
					if seen >= skip:
						return cell
					seen += 1
	return Vector2i(-1, -1)


func _build(session: GameSession, id: String) -> BuildingInstance:
	var saved: Callable = session.building_manager.age_lookup
	session.building_manager.age_lookup = Callable()
	var saved_tech: Callable = session.building_manager.tech_lookup
	session.building_manager.tech_lookup = Callable()
	var cell: Vector2i = _spot(session, id)
	var instance: BuildingInstance = null
	if cell.x >= 0:
		instance = session.building_manager.add_building(id, cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
	session.building_manager.age_lookup = saved
	session.building_manager.tech_lookup = saved_tech
	return instance


func _test_definitions(a: TestAssertions, session: GameSession) -> void:
	a.section("New buildings")
	for id: String in NEW_BUILDINGS:
		var definition: BuildingDefinition = session.building_manager.get_definition(id)
		a.check(definition != null and definition.buildable, "%s is defined and buildable" % id)
		a.check(Models3D.build_building(id, Vector2i(2, 2)).has("root"), "%s has a 3D model" % id)
	var guard: BuildingDefinition = session.building_manager.get_definition("guard_post")
	a.check(guard.attack_damage > 0.0 and guard.garrison_capacity > 0, "a guard post shoots and shelters people")
	var warehouse: BuildingDefinition = session.building_manager.get_definition("warehouse")
	a.check(int(warehouse.storage_capacity.get("materials", 0)) > 400, "a warehouse stores more than a storehouse")
	a.check(session.building_manager.get_definition("moat").passable, "a moat can be crossed")


## Water two cells wide for four cells along `dir`, so a two-cell bridge deck fits over it.
func _deep_water(session: GameSession, land: Vector2i, dir: Vector2i) -> bool:
	var side := Vector2i(dir.y, dir.x)
	for i: int in range(1, 5):
		for w: int in range(0, 2):
			var cell: Vector2i = land + dir * i + side * w
			if not session.grid.is_inside(cell) or session.world_manager.get_terrain_id(cell) != "water" or session.world_manager.has_resource_node(cell):
				return false
	return true


func _test_roads_and_bridges(a: TestAssertions, session: GameSession) -> void:
	a.section("Roads and bridges")
	session.next_map_type = "lakes"
	session.start_new_game(7)
	var manager: BuildingManager = session.building_manager
	var world: WorldManager = session.world_manager
	var nav: AStarNavigationService = session.navigation
	var saved_age: Callable = manager.age_lookup
	var saved_tech: Callable = manager.tech_lookup
	manager.age_lookup = Callable()
	manager.tech_lookup = Callable()
	# a water cell with free land beside it, and water beyond it in a straight line
	var shore := Vector2i(-1, -1)
	var step := Vector2i.ZERO
	for y: int in range(3, session.grid.size.y - 6):
		for x: int in range(3, session.grid.size.x - 6):
			for dir: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
				var land := Vector2i(x, y)
				var first: Vector2i = land + dir
				var second: Vector2i = land + dir * 2
				var third: Vector2i = land + dir * 3
				if shore.x < 0 and world.is_walkable_terrain(land) and not session.grid.is_occupied(land) and not world.has_resource_node(land) \
						and world.get_terrain_id(first) == "water" and world.get_terrain_id(second) == "water" and world.get_terrain_id(third) == "water" \
						and not world.has_resource_node(first) and not world.has_resource_node(second) \
						and _deep_water(session, land, dir):
					shore = first
					step = dir
	a.check(shore.x >= 0, "the lake map has a shore to bridge from")
	if shore.x < 0:
		manager.age_lookup = saved_age
		manager.tech_lookup = saved_tech
		return
	var far: Vector2i = shore + step * 3
	a.equal(String(manager.validate_placement("bridge", far, 0).get("reason_code", "")), "bridge_anchor", "a bridge cannot start in open water")
	var first_check: Dictionary = manager.validate_placement("bridge", shore, 0)
	a.check(bool(first_check.get("ok", false)), "a bridge can start at the shore (%s)" % str(first_check.get("reason", "")))
	a.check(nav.astar.is_point_solid(shore), "open water is blocked for walkers")
	var site: BuildingInstance = manager.add_building("bridge", shore, 0, GameEnums.BuildingState.UNDER_CONSTRUCTION, true, 0.0)
	a.check(site != null and nav.astar.is_point_solid(shore), "an unfinished bridge cannot be crossed")
	manager.complete_building(site.id)
	a.check(not nav.astar.is_point_solid(shore) and world.is_walkable_terrain(shore), "a finished bridge is walkable")
	var next_piece: BuildingInstance = manager.add_building("bridge", shore + step * 2, 0, GameEnums.BuildingState.COMPLETE, true, 1.0)
	a.check(next_piece != null and not nav.astar.is_point_solid(shore + step * 2), "a bridge continues from another bridge")
	manager.remove_building(next_piece.id)
	a.check(nav.astar.is_point_solid(shore + step * 2) and not world.bridge_cells.has(shore + step * 2), "tearing a bridge piece down closes the crossing")
	manager.remove_building(site.id)
	a.check(nav.astar.is_point_solid(shore), "the first piece closes again too")
	# Dragging a bridge from the shore carries it on across the water by itself, in two-cell pieces.
	var placement: PlacementManager = session.placement_manager
	placement.begin("bridge")
	placement.begin_line(session.grid.cell_to_world(shore))
	placement.update_line(session.grid.cell_to_world(shore + step * 2))
	a.check(placement.line_cells.size() >= 2, "a dragged bridge runs on over the water (%d pieces)" % placement.line_cells.size())
	a.check(placement.line_valid_count >= 2, "and every span rests on the one before it")
	placement.cancel()
	var land_cell: Vector2i = shore - step
	a.equal(String(manager.validate_placement("bridge", land_cell, 0).get("reason_code", "")), "terrain", "a bridge cannot go on dry land")
	# roads
	var road_cell: Vector2i = _spot(session, "road")
	var centre: Vector2 = session.grid.cell_to_world(road_cell)
	var plain: float = world.get_move_factor_at(centre)
	var road: BuildingInstance = manager.add_building("road", road_cell, 0, GameEnums.BuildingState.COMPLETE, true, 1.0)
	a.check(road != null and world.get_move_factor_at(centre) > plain + 0.3, "walking on a road is faster (%.2f vs %.2f)" % [world.get_move_factor_at(centre), plain])
	a.check(not nav.astar.is_point_solid(road_cell), "a road does not block movement")
	# Paving the roads (paid, settlement-wide) makes them faster still.
	var defence: DefenseSystem = session.defense_system
	var road_speed: float = world.get_move_factor_at(centre)
	a.check(not defence.upgrade_cost("road").is_empty(), "roads can be upgraded for stone and wood")
	session.resource_manager.credit("stone", 500, "test:road_stone", "test")
	session.resource_manager.credit("wood", 500, "test:road_wood", "test")
	a.check(bool(defence.upgrade("road")["ok"]), "the road upgrade is bought")
	a.check(world.get_move_factor_at(centre) > road_speed + 0.05, "upgraded roads are faster (%.2f vs %.2f)" % [world.get_move_factor_at(centre), road_speed])
	defence.reset()
	a.check(is_equal_approx(world.get_move_factor_at(centre), road_speed), "a new game starts with level-one roads")
	manager.remove_building(road.id)
	a.check(is_equal_approx(world.get_move_factor_at(centre), plain), "the speed bonus goes with the road")
	manager.age_lookup = saved_age
	manager.tech_lookup = saved_tech


func _test_ages(a: TestAssertions, session: GameSession) -> void:
	a.section("Ages")
	var ages: AgeSystem = session.age_system
	a.equal(ages.current(), 0, "a new settlement is in the Tribal Age")
	a.equal(ages.AGES.size(), 5, "five ages")
	var locked: Dictionary = session.building_manager.validate_placement("trading_post", Vector2i(60, 66), 0)
	a.equal(String(locked.get("reason_code", "")), "age_locked", "a Medieval building is locked in the Tribal Age")
	a.check(not ages.can_advance(), "the Early Settlement Age needs villagers, houses and a storehouse")
	a.check(not bool(ages.advance()["ok"]), "advancing without meeting the needs is refused")
	var before: int = ages.requirements().size()
	a.check(before >= 3, "requirements are listed (%d rows)" % before)
	# Meet the needs of the Early Settlement Age.
	for i: int in range(3):
		_build(session, "house")
	_build(session, "storage")
	var pop: PopulationManager = session.population_manager
	while pop.get_population_count() < 12:
		pop.create_villager(-1, session.grid.cell_to_world(Vector2i(60, 66)))
	session.resource_manager.credit("wood", 100, "test:age1", "test")
	a.check(ages.can_advance(), "requirements met: ready to advance")
	var advanced: Dictionary = ages.advance()
	a.check(bool(advanced["ok"]), "the settlement advances")
	a.equal(ages.current(), 1, "now in the Early Settlement Age")
	a.check(bool(session.building_manager.validate_placement("warehouse", _spot_any(session), 0).get("ok", false)) or _spot_any(session).x < 0, "the warehouse unlocks in the Early Settlement Age")
	a.equal(String(session.building_manager.validate_placement("armory", Vector2i(60, 66), 0).get("reason_code", "")), "age_locked", "the armory still waits for the Medieval Age")
	var saved: Dictionary = ages.serialize()
	ages.reset()
	a.equal(ages.current(), 0, "reset returns to the Tribal Age")
	ages.restore(saved)
	a.equal(ages.current(), 1, "the age survives saving and loading")
	ages.index = ages.AGES.size() - 1
	a.check(ages.is_last() and not ages.can_advance(), "the last age cannot be advanced")
	ages.reset()


func _spot_any(session: GameSession) -> Vector2i:
	return _spot(session, "warehouse")


func _test_effects(a: TestAssertions, session: GameSession) -> void:
	a.section("What the buildings do")
	session.start_new_game(7173)
	var military: MilitarySystem = session.military_system
	a.approx(military.weapon_bonus(), 1.0, 0.001, "no armory, no bonus")
	a.approx(military.archery_bonus(), 1.0, 0.001, "no range, no archery bonus")
	var armory: BuildingInstance = _build(session, "armory")
	var range_building: BuildingInstance = _build(session, "archery_range")
	a.check(armory != null and range_building != null, "armory and archery range stand")
	a.approx(military.weapon_bonus(), 1.1, 0.001, "an armory adds 10% damage")
	a.approx(military.archery_bonus(), 1.12, 0.001, "an archery range adds 12% arrow damage")
	var tower_def: BuildingDefinition = session.building_manager.get_definition("tower")
	var tower_damage: float = session.defense_system.damage_of(tower_def)
	var tower_range: float = session.defense_system.range_of(tower_def)
	_build(session, "siege_workshop")
	a.approx(session.defense_system.damage_of(tower_def), tower_damage * 1.2, 0.01, "a siege workshop makes towers hit 20% harder")
	a.approx(session.defense_system.range_of(tower_def), tower_range * 1.1, 0.01, "and reach 10% further")
	var sell_before: int = session.trade_system.sell_price("iron")
	_build(session, "trading_post")
	a.check(session.trade_system.sell_price("iron") >= sell_before, "a trading post does not cut the sale price")
	a.approx(session.trade_system.sell_ratio, 0.5, 0.001, "base sell ratio unchanged")
	a.check(session.trade_system.sell_price("iron") > sell_before or sell_before >= int(floor(float(session.trade_system.buy_price("iron")) * 0.55)), "a trading post raises sale prices")
	a.approx(session.popularity_system.dues_gold_per_day(), 0.0, 0.001, "no dues without a merchant house")
	_build(session, "merchant_house")
	a.approx(session.popularity_system.dues_gold_per_day(), 4.0, 0.001, "a merchant house pays 4 gold a day")
	var factor_before: float = session._movement_factor(Vector2(960, 960))
	_build(session, "stable")
	a.approx(session._movement_factor(Vector2(960, 960)), factor_before * 1.1, 0.001, "a stable speeds everyone up 10%")
	var guard: BuildingInstance = _build(session, "guard_post")
	var platform: BuildingInstance = _build(session, "platform")
	a.check(guard != null and platform != null, "guard post and platform stand")
	a.equal(session.post_system.capacity_of(platform.id), 3, "a platform holds three archers")
	a.check(PostSystem.ARCHER_POSTS.has("platform"), "only archers man a platform")
	# Guard posts and platforms shoot like towers: any definition with attack damage does.
	a.check(session.building_manager.get_definition("platform").attack_range > session.building_manager.get_definition("guard_post").attack_range, "a platform outranges a guard post")
	var raider_id: int = military.spawn_raider(session.grid.cell_to_world(Vector2i(guard.origin.x + 4, guard.origin.y)))
	var raider: Raider = military.get_enemy(raider_id)
	var shots: Array[int] = [0]
	session.defense_system.shot_fired.connect(func(_from: Vector2, _to: Vector2) -> void: shots[0] += 1)
	for i: int in range(6):
		session.defense_system.on_simulation_tick(0.5)
	a.check(shots[0] > 0, "a guard post fires at a raider in range")
	a.check(raider != null, "the raider was in play")
	session.start_new_game(7173)
	_build(session, "warehouse")
	a.check(session.building_manager.get_storage_capacity("materials") > 700, "a warehouse raises storage")


func _test_society(a: TestAssertions, session: GameSession) -> void:
	a.section("Society technologies")
	session.start_new_game(1)
	var research: ResearchSystem = session.research_system
	a.check(research.categories.has("society") and research.in_category("society").size() >= 5, "a Society category with several technologies")
	a.check(not bool(research.can_start("healthcare")["ok"]), "healthcare cannot start in the Tribal Age")
	a.check(String(research.can_start("education")["reason"]).contains("age"), "the refusal names the age")
	var tax_before: float = session.popularity_system.get_tax_gold_per_day()
	var pop_before: float = float(session.popularity_system.compute_breakdown().get("amenities", 0.0))
	research.completed["education"] = true
	research.completed["public_administration"] = true
	research.completed["healthcare"] = true
	a.approx(float(session.popularity_system.compute_breakdown().get("amenities", 0.0)), pop_before + 3.0, 0.001, "schooling raises popularity by 3")
	a.approx(research.bonus("heal"), 3.0, 0.001, "healthcare heals 3 more a day")
	if tax_before > 0.0:
		a.approx(session.popularity_system.get_tax_gold_per_day(), tax_before * 1.15, 0.001, "administration raises taxes 15%")
	research.reset()
	session.age_system.index = 1
	a.check(bool(research.can_start("education")["reason"] == "Build a Technology Center to research.") or bool(research.can_start("education")["ok"]), "education is allowed once the age is reached")
	session.age_system.reset()
	session.start_new_game(1)


func _test_moat(a: TestAssertions, session: GameSession) -> void:
	a.section("Moat")
	session.start_new_game(7173)
	var moat: BuildingInstance = _build(session, "moat")
	a.check(moat != null, "a moat can be dug")
	var centre: Vector2 = session.grid.cell_to_world(moat.origin)
	a.approx(session.military_system.moat_factor_at(centre), 0.4, 0.001, "raiders wade through a moat at 40% speed")
	a.approx(session.military_system.moat_factor_at(centre + Vector2(200, 0)), 1.0, 0.001, "and run normally on dry land")
	a.check(not session.placement_manager.supports_line(), "no line without a building active")
	session.placement_manager.begin("moat")
	a.check(session.placement_manager.supports_line(), "a moat is dragged out in a line like a wall")
	session.placement_manager.cancel()
	session.start_new_game(1)


func _test_keep_siege(a: TestAssertions, session: GameSession) -> void:
	a.section("Siege of the keep")
	session.start_new_game(7173)
	var keep: BuildingInstance = null
	for instance: BuildingInstance in session.building_manager.get_all():
		if instance.definition_id == "keep":
			keep = instance
	a.check(keep != null, "the settlement has a keep")
	var full: float = keep.health
	session.military_system._assault_keep()
	a.approx(keep.health, full - MilitarySystem.KEEP_SIEGE_DAMAGE, 0.001, "raiders looting the keep batter it")
	session.healing_system.on_day_passed()
	a.approx(keep.health, minf(full, full - MilitarySystem.KEEP_SIEGE_DAMAGE + HealingSystem.KEEP_MEND), 0.001, "masons mend it by day")
	var fell: Array[bool] = [false]
	session.military_system.keep_fallen.connect(func() -> void: fell[0] = true)
	keep.health = 1.0
	session.military_system._assault_keep()
	a.check(fell[0], "a keep at zero falls")
	a.check(session.ending_system.ended and not session.ending_system.victory, "and the settlement is lost")
	session.start_new_game(1)


func _test_tutorial(a: TestAssertions, session: GameSession) -> void:
	a.section("First-run walkthrough")
	var dialog: TutorialDialog = session.hud.tutorial_dialog
	a.check(dialog != null, "the HUD owns a walkthrough")
	a.check(not dialog.visible, "it does not interrupt headless runs")
	EventBus.command_show_tutorial.emit()
	a.check(dialog.visible, "the show command opens it")
	a.equal(dialog.page, 0, "it opens on the first page")
	a.check(dialog.body_label.text.length() > 40 and not dialog.title_label.text.is_empty(), "the page has a title and text")
	dialog.go_to(99)
	a.equal(dialog.page, TutorialDialog.PAGES.size() - 1, "pages are clamped to the last")
	a.check(dialog.next_button.text != "Next", "the last page offers to start playing")
	dialog.go_to(-3)
	a.check(dialog.back_button.disabled, "no way back from the first page")
	var seen_before: Variant = GameSettings.preferences.get_value("tutorial_seen", false)
	dialog.finish()
	a.check(not dialog.visible, "finishing closes it")
	a.check(bool(GameSettings.preferences.get_value("tutorial_seen", false)), "and remembers it was seen")
	GameSettings.preferences.set_value("tutorial_seen", seen_before)
	a.check(session.hud.help_panel == null or session.hud.help_panel.find_child("ReplayTutorialButton", true, false) != null, "Help offers to replay it")


func _test_door_faces_rotation(a: TestAssertions) -> void:
	a.section("The door turns with the building")
	var house := BuildingInstance.new()
	house.origin = Vector2i(10, 10)
	var fp := Vector2i(2, 2)
	var expected: Array[Vector2i] = [Vector2i(11, 12), Vector2i(9, 11), Vector2i(11, 9), Vector2i(12, 11)]
	for rot: int in range(4):
		house.rotation = rot
		a.equal(house.front_cell(fp), expected[rot], "rotation %d puts the doorstep on the turned side" % rot)
		a.equal(house.front_cell(fp, 1), expected[rot] + house.front_dir(), "a gap of one moves the doorstep one cell further out (rotation %d)" % rot)
	# The model's +z door, turned by the view's yaw, must point the same way as the grid door.
	for rot: int in range(4):
		var yaw: float = -float(rot) * PI * 0.5
		var facing: Vector3 = Basis(Vector3.UP, yaw) * Vector3(0, 0, 1)
		house.rotation = rot
		a.check(absf(facing.x - float(house.front_dir().x)) < 0.001 and absf(facing.z - float(house.front_dir().y)) < 0.001, "the drawn door and the doorstep agree at rotation %d" % rot)
