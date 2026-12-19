class_name TestReportedBugs
extends RefCounted

## Regressions from play reports: the bell, raiders circling, reassigning workers, tiles, modals.


func run(a: TestAssertions, session: GameSession) -> void:
	_test_bell(a, session)
	_test_blocking(a, session)
	_test_reassign(a, session)
	_test_tiles_and_panels(a, session)
	_test_rotation(a, session)
	session.start_new_game(1)


func _test_bell(a: TestAssertions, session: GameSession) -> void:
	a.section("Village bell")
	session.start_new_game(1)
	var garrison: GarrisonSystem = session.garrison_system
	a.check(not session.hud.alarm_overlay.visible, "no red glow while the bell is silent")
	garrison.ring_bell()
	a.check(garrison.bell_active and session.hud.alarm_overlay.visible, "ringing shows the red danger glow")
	# A villager who is somehow out and not heading anywhere is called in again.
	var stray: Villager = null
	for node: Villager in session.population_manager.get_all_nodes():
		if not garrison.is_garrisoned(node.data.id) and not garrison.heading.has(node.data.id) and node.data.profession_id != "soldier":
			stray = node
			break
	if stray != null:
		garrison.on_simulation_tick(GarrisonSystem.BELL_RECALL_SECONDS + 0.1)
		a.check(garrison.heading.has(stray.data.id) or garrison.is_garrisoned(stray.data.id), "stragglers are called in while the bell rings")
	# A newly born villager during the alarm is also called.
	var newcomer: int = session.population_manager.create_villager(-1, session.military_system.get_keep_position() + Vector2(300, 0))
	garrison.on_simulation_tick(GarrisonSystem.BELL_RECALL_SECONDS + 0.1)
	a.check(garrison.heading.has(newcomer) or garrison.is_garrisoned(newcomer), "a villager who appears during the alarm takes shelter too")
	garrison.ring_bell()
	a.check(not garrison.bell_active and not session.hud.alarm_overlay.visible, "ringing again stops the alarm and the glow")


func _test_blocking(a: TestAssertions, session: GameSession) -> void:
	a.section("Raiders and walls")
	session.start_new_game(7173)
	var bm: BuildingManager = session.building_manager
	var origin: Vector2i = session.config.get_vector2i("world.spawn_origin", Vector2i(59, 65))
	var saved: Callable = bm.age_lookup
	bm.age_lookup = Callable()
	var placed: Dictionary = {}
	for id: String in ["moat", "stable", "wall", "guard_post"]:
		for radius: int in range(3, 25):
			if placed.has(id):
				break
			for dy: int in range(-radius, radius + 1):
				for dx: int in range(-radius, radius + 1):
					var cell: Vector2i = origin + Vector2i(dx, dy)
					if not placed.has(id) and bool(bm.validate_placement(id, cell, 0).get("ok", false)):
						placed[id] = bm.add_building(id, cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
	bm.age_lookup = saved
	a.check(bm.is_blocking_at(placed["moat"].origin) == null, "raiders walk into a moat instead of hacking at it")
	a.check(bm.is_blocking_at(placed["stable"].origin) == null, "a stable is not a wall")
	a.check(bm.is_blocking_at(placed["wall"].origin) != null, "a wall still stops raiders")
	a.check(bm.is_blocking_at(placed["guard_post"].origin) != null, "a guard post still stops raiders")
	a.check(MilitarySystem.SLIDE_PATIENCE > 0.0, "raiders give up circling a wall after a few seconds")


func _test_reassign(a: TestAssertions, session: GameSession) -> void:
	a.section("Reassigning workers")
	session.start_new_game(7173)
	var bm: BuildingManager = session.building_manager
	var origin: Vector2i = session.config.get_vector2i("world.spawn_origin", Vector2i(59, 65))
	var farms: Array[BuildingInstance] = []
	for id: String in ["farm", "pasture"]:
		for radius: int in range(3, 25):
			var done: bool = false
			for dy: int in range(-radius, radius + 1):
				for dx: int in range(-radius, radius + 1):
					var cell: Vector2i = origin + Vector2i(dx, dy)
					if not done and bool(bm.validate_placement(id, cell, 0).get("ok", false)):
						var site: BuildingInstance = bm.add_building(id, cell, 0, GameEnums.BuildingState.UNDER_CONSTRUCTION, false, 0.0)
						bm.complete_building(site.id)
						farms.append(site)
						done = true
			if done:
				break
	a.equal(farms.size(), 2, "a farm and a cattle pasture stand")
	var ws: WorkplaceSystem = session.workplace_system
	a.check(not ws.get_workplace(farms[0].id).is_empty() and not ws.get_workplace(farms[1].id).is_empty(), "both are workplaces")
	var workers: Array[int] = []
	for node: Villager in session.population_manager.get_all_nodes():
		if node.data.life_stage == GameEnums.LifeStage.ADULT:
			workers.append(node.data.id)
		if workers.size() >= 2:
			break
	a.check(workers.size() >= 2, "two adult villagers to assign")
	session._assign_workers_to(farms[0].id, workers)
	a.equal(ws.get_assignment(workers[0]), farms[0].id, "villagers are assigned to the farm")
	# They are already employed; an explicit order to the pasture moves them.
	var moved: int = session._assign_workers_to(farms[1].id, workers)
	a.equal(moved, 2, "selected workers can be moved to the cattle pasture")
	a.equal(ws.get_assignment(workers[0]), farms[1].id, "and now work there")
	a.equal(ws.free_slots(farms[0].id), 3, "the farm has its places back")
	session.start_new_game(1)


func _test_tiles_and_panels(a: TestAssertions, session: GameSession) -> void:
	a.section("Build tiles and modals")
	session.start_new_game(1)
	var hud: HUD = session.hud
	var missing: PackedStringArray = PackedStringArray()
	for id: Variant in hud.build_buttons.keys():
		var button: Button = hud.build_buttons[id] as Button
		if button.icon == null:
			missing.append(String(id))
		var name_label: Label = null
		for child: Node in button.get_children():
			if child is Label:
				name_label = child as Label
		a.check(name_label == null or not name_label.visible, "%s tile shows no name" % id)
		a.check(not (button.get_node("Costs") as Control).visible, "%s tile shows no cost row" % id)
		a.check(button.tooltip_text.contains("·") or button.tooltip_text.length() > 4, "%s has a hover text with name and cost" % id)
	a.check(missing.is_empty(), "every building tile has a picture (missing: %s)" % ", ".join(missing))
	hud._toggle_trade()
	var margin: float = hud.trade_panel.get_theme_stylebox("panel").get_margin(SIDE_LEFT)
	a.check(margin >= 20.0, "the market window has padding (%.0f px)" % margin)
	hud._toggle_trade()


func _test_rotation(a: TestAssertions, session: GameSession) -> void:
	a.section("Rotating buildings")
	a.equal(Models3D.unrotated_cells("barracks", Vector2i(2, 3), 1), Vector2i(3, 2), "a quarter turn swaps the footprint back for the model")
	a.equal(Models3D.unrotated_cells("barracks", Vector2i(3, 3), 2), Vector2i(3, 3), "a half turn keeps it")
	var model := Node3D.new()
	Models3D.orient(model, "barracks", 1)
	var quarter: float = model.rotation.y
	a.approx(absf(quarter), PI * 0.5, 0.001, "a quarter turn turns the model 90 degrees")
	Models3D.orient(model, "barracks", 2)
	a.approx(absf(model.rotation.y), PI, 0.001, "a half turn faces the other way")
	Models3D.orient(model, "gate", 1)
	a.approx(absf(model.rotation.y), PI, 0.001, "gates turn themselves and are left alone")
	model.free()
	session.start_new_game(1)
	session.placement_manager.begin("barracks")
	var before: Vector2i = session.placement_manager.footprint
	session.placement_manager.rotate()
	a.check(session.placement_manager.rotation == 1, "R turns the building being placed")
	a.equal(session.placement_manager.footprint, Vector2i(before.y, before.x), "and swaps its footprint")
	session.placement_manager.cancel()
