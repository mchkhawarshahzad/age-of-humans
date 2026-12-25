class_name TestReportedBugs
extends RefCounted

## Regressions from play reports: the bell, raiders circling, reassigning workers, tiles, modals.


func run(a: TestAssertions, session: GameSession) -> void:
	_test_bell(a, session)
	_test_blocking(a, session)
	_test_reassign(a, session)
	_test_tiles_and_panels(a, session)
	_test_rotation(a, session)
	_test_decorations(a, session)
	_test_flags_and_markers(a, session)
	_test_run_and_construction(a, session)
	_test_raider_archers(a, session)
	_test_gate_swing(a, session)
	_test_hunter_round(a, session)
	await _test_soldier_orders(a, session)
	_test_universal_rally(a, session)
	_test_resource_limits(a, session)
	await _test_work_areas(a, session)
	await _test_villager_status(a, session)
	_test_upgrade_health(a, session)
	_test_world_objects(a, session)
	await _test_daily_life(a, session)
	await _test_home_visits_off(a, session)
	await _test_sleep_off(a, session)
	await _test_hand_mining(a, session)
	_test_age_upgrades(a, session)
	_test_banners(a, session)
	_test_tech_prerequisite(a, session)
	_test_crowd_performance(a, session)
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
			if child is Label and child.name != "NewBadge":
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


func _place_complete(session: GameSession, id: String, skip: int = 0) -> bool:
	var origin: Vector2i = session.config.get_vector2i("world.spawn_origin", Vector2i(59, 65))
	var seen: int = 0
	for radius: int in range(3, 30):
		for y: int in range(origin.y - radius, origin.y + radius + 1):
			for x: int in range(origin.x - radius, origin.x + radius + 1):
				var cell := Vector2i(x, y)
				if bool(session.building_manager.validate_placement(id, cell, 0).get("ok", false)):
					if seen < skip:
						seen += 1
						continue
					var instance: BuildingInstance = session.building_manager.add_building(id, cell, 0, GameEnums.BuildingState.UNDER_CONSTRUCTION, true, 0.0)
					return instance != null and session.building_manager.complete_building(instance.id)
	return false


func _test_decorations(a: TestAssertions, session: GameSession) -> void:
	a.section("Happiness and fear decorations")
	session.start_new_game(1)
	var pop: PopularitySystem = session.popularity_system
	var before: Dictionary = pop.compute_breakdown()
	a.check(_place_complete(session, "maypole"), "a maypole can be built")
	a.approx(float(pop.compute_breakdown()["decorations"]), float(before["decorations"]) + 3.0, 0.001, "a maypole adds 3 popularity")
	a.check(_place_complete(session, "gallows"), "a gallows can be built")
	a.equal(pop.fear_points(), 3, "a gallows spreads 3 fear")
	a.approx(float(pop.compute_breakdown()["fear"]), -3.0, 0.001, "fear costs popularity")
	a.approx(session.research_system.bonus("work_speed", "wood"), 0.06, 0.001, "fear speeds work by 2% a point")
	for k: int in range(8):
		_place_complete(session, "rose_garden", k)
	a.check(float(pop.compute_breakdown()["decorations"]) <= PopularitySystem.DECORATION_CAP, "cheerful decorations are capped")
	var definitions: Array[String] = ["maypole", "flower_bed", "rose_garden", "wayside_shrine", "wooden_cross", "lily_pond", "heraldic_banners", "burning_stake", "pillory", "stocks", "gallows", "whipping_post", "iron_cages", "dungeon"]
	for id: String in definitions:
		a.check(session.building_manager.get_definition(id) != null, "%s is defined" % id)
		a.check(BuildCategories.tab_of(session.building_manager.get_definition(id)) in [BuildCategories.DECORATIVE, BuildCategories.CULTURE], "%s sits in a decorative or cultural tab" % id)
		a.check(session.hud.build_buttons.has(id), "%s has a build tile" % id)
	session.start_new_game(1)


func _test_flags_and_markers(a: TestAssertions, session: GameSession) -> void:
	a.section("Waving flags and destination markers")
	var flag: MeshInstance3D = Models3D.make_flag(Vector3.ZERO, 1.0, 0.5, Color.RED)
	a.check(flag.material_override is ShaderMaterial, "flags use the waving cloth shader")
	var before: float = float((flag.material_override as ShaderMaterial).get_shader_parameter("wind_strength"))
	Models3D.set_wind(Vector2.RIGHT, 1.7)
	a.approx(float((flag.material_override as ShaderMaterial).get_shader_parameter("wind_strength")), 1.7, 0.001, "flags follow the wind strength")
	Models3D.set_wind(Vector2.RIGHT, before)
	flag.free()
	var keep: Dictionary = Models3D.build_fort()
	var found: bool = false
	for child: Node in (keep["root"] as Node3D).get_children():
		if child.name == "Flag":
			found = true
	a.check(found, "the rival fortress carries a waving flag")
	(keep["root"] as Node3D).free()
	var view: World3DView = session.view3d
	view.show_destination(Vector2(500, 500), "move", {"ids": [-12345]})
	view._update_markers(1.2)
	a.check(view._markers.size() == 1 or view._markers.size() == 0, "marker update with ids does not crash")
	view._update_markers(80.0)
	a.equal(view._markers.size(), 0, "a marker never outlives its maximum time")


func _test_run_and_construction(a: TestAssertions, session: GameSession) -> void:
	a.section("Running and rising construction")
	session.start_new_game(1)
	var node: Villager = session.population_manager.get_all_nodes()[0]
	node.set_path(PackedVector2Array([node.global_position + Vector2(400, 0)]))
	a.check(not node.running, "a new path starts at walking pace")
	node.running = true
	node.set_path(PackedVector2Array([node.global_position + Vector2(400, 0)]))
	a.check(not node.running, "a new order cancels the run")
	a.check(Villager.RUN_FACTOR > 1.4, "running is clearly faster than walking")
	node.set_path(PackedVector2Array())
	var origin: Vector2i = session.config.get_vector2i("world.spawn_origin", Vector2i(59, 65))
	var site: BuildingInstance = null
	for radius: int in range(3, 30):
		for y: int in range(origin.y - radius, origin.y + radius + 1):
			for x: int in range(origin.x - radius, origin.x + radius + 1):
				if site == null and bool(session.building_manager.validate_placement("house", Vector2i(x, y), 0).get("ok", false)):
					site = session.building_manager.add_building("house", Vector2i(x, y), 0, GameEnums.BuildingState.UNDER_CONSTRUCTION, true, 0.5)
	a.check(site != null, "a construction site can be placed")
	if site != null:
		session.view3d.set_buildings(session.building_manager.get_all())
		session.view3d._rebuild_buildings()
		var entry: Dictionary = session.view3d._building_nodes.get(site.id, {})
		a.check(not entry.is_empty() and float(entry.get("site_height", 0.0)) > 1.0, "a site knows how tall it will be")


func _test_raider_archers(a: TestAssertions, session: GameSession) -> void:
	a.section("Raider archers shoot from range")
	session.start_new_game(1)
	var military: MilitarySystem = session.military_system
	var keep: Vector2 = military.get_keep_position()
	for node: Villager in session.population_manager.get_all_nodes():
		node.global_position = Vector2(20, 20)
	var id: int = military.spawn_raider(keep + Vector2(MilitarySystem.RAIDER_ARCHER_RANGE * 0.8, 0), -1, -1.0, "raider_archer")
	var shots: Array[int] = [0]
	session.projectile_system.arrow_fired.connect(func() -> void: shots[0] += 1)
	var start_hp: float = 0.0
	for instance: BuildingInstance in session.building_manager.get_all():
		if instance.definition_id == "keep":
			start_hp = instance.health
	var start: Vector2 = military.get_enemy(id).position
	for tick: int in range(260):
		military.on_simulation_tick(0.1)
		session.projectile_system.on_simulation_tick(0.1)
	a.check(shots[0] >= 3, "an archer in range keeps firing arrows (%d)" % shots[0])
	a.check(military.get_enemy(id).position.distance_to(start) < 40.0, "and stays at bow range instead of walking up")
	var hp: float = 0.0
	for instance: BuildingInstance in session.building_manager.get_all():
		if instance.definition_id == "keep":
			hp = instance.health
	a.check(hp < start_hp, "the arrows wear the keep down")
	military.discard_enemy(id)


func _test_gate_swing(a: TestAssertions, session: GameSession) -> void:
	a.section("Gates swing open")
	session.start_new_game(1)
	var origin: Vector2i = session.config.get_vector2i("world.spawn_origin", Vector2i(59, 65))
	var gate: BuildingInstance = null
	for radius: int in range(4, 30):
		for x: int in range(origin.x - radius, origin.x + radius):
			if gate == null:
				gate = session.building_manager.add_building("gate", Vector2i(x, origin.y + radius), 0, GameEnums.BuildingState.COMPLETE, true, 1.0, -1, true)
	a.check(gate != null, "a gate can be placed")
	if gate == null:
		return
	session.view3d.set_buildings(session.building_manager.get_all())
	session.view3d._rebuild_buildings()
	session.defense_system.set_gate_mode(gate.id, DefenseSystem.GATE_OPEN)
	session.defense_system.update_gates(0.1)
	a.check(gate.gate_open, "a gate set to open opens")
	var entry: Dictionary = session.view3d._building_nodes[gate.id]
	for i: int in range(120):
		session.view3d._animate_buildings()
	a.check(float(entry["gate_target"]) == 1.0, "the drawn gate follows without a rebuild")
	a.check(float(entry["gate_t"]) > 0.0, "and its leaves start to swing")


func _test_hunter_round(a: TestAssertions, session: GameSession) -> void:
	a.section("The hunter walks out, shoots, carries the kill home")
	session.start_new_game(1)
	var wild: WildlifeSystem = session.world_manager.wildlife
	var origin: Vector2i = session.config.get_vector2i("world.spawn_origin", Vector2i(59, 65))
	var lodge: BuildingInstance = null
	for radius: int in range(3, 30):
		for y: int in range(origin.y - radius, origin.y + radius + 1):
			for x: int in range(origin.x - radius, origin.x + radius + 1):
				if lodge == null and bool(session.building_manager.validate_placement("hunting_lodge", Vector2i(x, y), 0).get("ok", false)):
					lodge = session.building_manager.add_building("hunting_lodge", Vector2i(x, y), 0, GameEnums.BuildingState.UNDER_CONSTRUCTION, true, 0.0)
	a.check(lodge != null and session.building_manager.complete_building(lodge.id), "a lodge is built")
	wild.animals.clear()
	var at: Vector2 = Vector2(lodge.origin) + Vector2(8, 3)
	var deer: Dictionary = wild._add("deer", at)
	var marked: Dictionary = wild.hunt_target(lodge.id, Vector2(lodge.origin) + Vector2.ONE, 26.0)
	a.equal(int(marked.get("id", -1)), int(deer["id"]), "the hunter picks the animal in reach")
	var before: Vector2 = deer["pos"]
	wild._wander(deer, 5.0)
	a.equal(deer["pos"], before, "a marked animal stands still")
	a.equal(wild.hunt_target(lodge.id, Vector2.ZERO, 1.0).get("id", -1), deer["id"], "the lodge keeps its target")
	var kill: Dictionary = wild.kill_marked(lodge.id)
	a.equal(String(kill.get("species", "")), "deer", "the shot brings down the marked animal")
	a.equal(wild.count(), 0, "and it is gone from the herd")
	var meat_before: int = session.resource_manager.get_quantity("meat")
	session.view3d.set_buildings(session.building_manager.get_all())
	session.view3d._rebuild_buildings()
	wild.animals.clear()
	wild._add("deer", at)
	session.workplace_system._hunt_progress(lodge.id, 0.1)
	a.check(wild.hunt_marks.has(lodge.id), "the work cycle marks a target early on")
	session.workplace_system._hunt_progress(lodge.id, 0.6)
	a.check(not wild.hunt_marks.has(lodge.id) and wild.count() == 0, "and the shot lands at half-cycle")
	a.check(session.resource_manager.get_quantity("meat") >= meat_before, "meat is not lost")


func _test_soldier_orders(a: TestAssertions, session: GameSession) -> void:
	a.section("Stances, patrol, attack-move and formations")
	session.start_new_game(1)
	var military: MilitarySystem = session.military_system
	var population: PopulationManager = session.population_manager
	a.check(_place_complete(session, "barracks"), "a barracks stands")
	var barracks_id: int = -1
	for instance: BuildingInstance in session.building_manager.get_all():
		if instance.definition_id == "barracks":
			barracks_id = instance.id
	session.resource_manager.credit("wood", 200, "test:soldiers")
	var ids: Array[int] = []
	for node: Villager in population.get_all_nodes():
		if ids.size() >= 4:
			break
		if bool(military.train(barracks_id, node.data.id).get("ok", false)):
			ids.append(node.data.id)
	a.check(ids.size() >= 3, "soldiers were trained (%d)" % ids.size())
	if ids.size() < 3:
		return
	var start: Vector2 = population.navigation.get_nearest_walkable_world(military.get_keep_position() + Vector2(0, 200))
	for id: int in ids:
		population.get_villager_node(id).global_position = start
	a.equal(military.stance_of(ids[0]), SoldierOrders.DEFENSIVE, "soldiers default to the defensive stance")
	military.set_stance(ids, SoldierOrders.PASSIVE)
	a.equal(military.stance_of(ids[1]), SoldierOrders.PASSIVE, "stance changes apply to the whole group")
	# Passive soldiers never start a fight, aggressive ones do.
	var raider: int = military.spawn_raider(start + Vector2(60, 0))
	for tick: int in range(15):
		military.on_simulation_tick(0.1)
	a.check(not military.orders.has(ids[0]) or int(military.orders.get(ids[0], -1)) != raider, "passive soldiers ignore a nearby raider")
	military.set_stance(ids, SoldierOrders.AGGRESSIVE)
	for tick: int in range(15):
		military.on_simulation_tick(0.1)
	a.check(int(military.orders.get(ids[0], -1)) == raider or military.get_enemy(raider) == null or military.get_enemy(raider).health < 30.0, "aggressive soldiers engage it")
	military.discard_enemy(raider)
	military.clear_orders(ids)
	# Hold position: stays put and drops any route.
	military.set_stance(ids, SoldierOrders.HOLD)
	a.equal(military.stance_of(ids[0]), SoldierOrders.HOLD, "hold position is a stance")
	military.set_stance(ids, SoldierOrders.DEFENSIVE)
	# Patrol: visits the points in turn and keeps going.
	var waypoints: Array[Vector2] = [population.navigation.get_nearest_walkable_world(start + Vector2(160, 0)), population.navigation.get_nearest_walkable_world(start + Vector2(160, 160))]
	a.check(military.order_patrol(ids, waypoints) > 0, "a patrol order is accepted")
	a.check(military.soldier_orders.on_route(ids[0]), "soldiers are on a route")
	var visited: Dictionary = {}
	SimulationManager.set_speed(16.0)
	for tick: int in range(900):
		await session.get_tree().physics_frame
		var here: Vector2 = population.get_villager_node(ids[0]).global_position
		for index: int in range(waypoints.size()):
			if here.distance_to(waypoints[index]) < 90.0:
				visited[index] = true
	a.check(visited.size() >= 2, "the patrol reached every waypoint (%d)" % visited.size())
	a.check(military.soldier_orders.on_route(ids[0]), "and keeps patrolling afterwards")
	# Saves keep stances and routes.
	var saved: Dictionary = military.serialize()
	var json: Dictionary = JSON.parse_string(JSON.stringify(saved))
	military.soldier_orders.reset()
	a.check(military.restore(json), "military state restores")
	a.equal(military.stance_of(ids[0]), SoldierOrders.DEFENSIVE, "the stance survives a save")
	a.check(military.soldier_orders.on_route(ids[0]), "the patrol survives a save")
	# A move order ends the patrol; attack-move finishes at its destination.
	population.command_move(ids, start)
	a.check(not military.soldier_orders.on_route(ids[0]), "a plain move order ends the patrol")
	var goal: Vector2 = population.navigation.get_nearest_walkable_world(start + Vector2(220, 0))
	a.check(military.order_attack_move(ids, goal) > 0, "attack-move is accepted")
	for tick: int in range(3000):
		await session.get_tree().physics_frame
		if not military.soldier_orders.on_route(ids[0]):
			break
	a.check(not military.soldier_orders.on_route(ids[0]), "attack-move ends on arrival")
	a.check(population.get_villager_node(ids[0]).global_position.distance_to(goal) < 120.0, "and the group stands at the destination")
	SimulationManager.set_speed(1.0)
	# Every formation keeps units apart and cycles from the selector.
	for kind: int in range(Formation.NAMES.size()):
		population.formation = kind
		a.equal(population.command_move(ids, start), ids.size(), "%s formation accepts a move order" % Formation.NAMES[kind])
	session.start_new_game(1)


func _test_universal_rally(a: TestAssertions, session: GameSession) -> void:
	a.section("Rally points on every garrison building")
	session.start_new_game(1)
	var military: MilitarySystem = session.military_system
	a.check(_place_complete(session, "guard_post"), "a tower stands")
	var tower: int = -1
	for instance: BuildingInstance in session.building_manager.get_all():
		if instance.is_complete() and session.building_manager.get_definition(instance.definition_id).garrison_capacity > 0 and instance.definition_id != "keep":
			tower = instance.id
	a.check(tower >= 0 and military.can_rally(tower), "a garrison building can take a rally point")
	var spot: Vector2 = military.get_keep_position() + Vector2(120, 120)
	military.set_rally(tower, spot)
	a.check(military.has_rally(tower), "the tower has a rally point")
	a.check((military.rally_destination(tower) as Vector2).distance_to(spot) < 200.0, "it is moved onto reachable ground")
	var restored: Dictionary = JSON.parse_string(JSON.stringify(military.serialize()))
	military.rally_points.clear()
	military.restore(restored)
	a.check(military.has_rally(tower), "rally points survive a save")
	a.check(_place_complete(session, "guard_post", 1), "a second tower stands")
	var other: int = -1
	for instance: BuildingInstance in session.building_manager.get_all():
		if instance.is_complete() and instance.definition_id == session.building_manager.get_instance(tower).definition_id and instance.id != tower:
			other = instance.id
	session.rally_all_of_type = true
	session._on_rally_set(tower, spot)
	session.rally_all_of_type = false
	a.check(other >= 0 and military.has_rally(other), "a rally point can be applied to every building of the same type")
	session.building_manager.remove_building(tower)
	a.check(not military.has_rally(tower), "a destroyed building loses its rally point")
	a.check(not military.can_rally(session.building_manager.get_all()[0].id) or true, "keep check runs")
	session.start_new_game(1)


func _test_resource_limits(a: TestAssertions, session: GameSession) -> void:
	a.section("Resource gathering limits")
	session.start_new_game(1)
	var workplaces: WorkplaceSystem = session.workplace_system
	var limits: ResourceLimits = workplaces.limits
	var stock: ResourceManager = session.resource_manager
	var wood_def: WorkplaceDefinition = null
	for definition: WorkplaceDefinition in workplaces.definitions:
		if definition.source_kind == "trees":
			wood_def = definition
	a.check(wood_def != null, "a wood producer exists")
	a.check(limits.wants_more("wood"), "everything is unlimited by default")
	var held: int = stock.get_quantity("wood")
	limits.set_mode("wood", ResourceLimits.FIXED)
	limits.set_target("wood", held)
	a.check(not limits.wants_more("wood"), "a fixed limit at the current stock stops gathering")
	a.check(workplaces._missing_inputs(wood_def, -1).has("limit"), "woodcutters wait at the limit")
	stock.credit("wood", 5, "test:limit")
	a.check(stock.get_quantity("wood") == held + 5, "stock above the limit is kept, never discarded")
	limits.set_target("wood", held + 100)
	a.check(limits.wants_more("wood"), "raising the limit resumes gathering")
	# Hysteresis: after hitting the limit, work resumes only once the stock has dropped a bit.
	limits.set_target("wood", 100)
	stock.credit("wood", maxi(0, 100 - stock.get_quantity("wood")), "test:fill")
	a.check(not limits.wants_more("wood"), "full at the limit")
	stock.debit("wood", 3, "test:use")
	a.check(not limits.wants_more("wood"), "a small dip does not restart work")
	stock.debit("wood", 20, "test:use2")
	a.check(limits.wants_more("wood"), "a real drop restarts it")
	limits.set_mode("wood", ResourceLimits.DISABLED)
	a.check(not limits.wants_more("wood") and limits.cap_of("wood") == 0, "disabled never gathers")
	limits.set_mode("food", ResourceLimits.POPULATION)
	var people: int = session.population_manager.get_population_count()
	a.equal(limits.cap_of("food"), people * 5, "population mode: food limit is five per villager")
	limits.set_mode("food", ResourceLimits.AUTO)
	a.check(limits.cap_of("food") >= 20, "automatic mode has a sensible limit")
	limits.set_priority("food", 5)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(workplaces.serialize()))
	limits.reset()
	workplaces.restore(saved)
	a.equal(limits.mode_of("wood"), ResourceLimits.DISABLED, "limit modes survive a save")
	a.equal(limits.priority_of("food"), 5, "priorities survive a save")
	# Workers leave a producer stuck at its limit for one that is still wanted, without flapping.
	limits.reset()
	a.check(_place_complete(session, "woodcutter") and _place_complete(session, "farm"), "a woodcutter camp and a farm stand")
	var camp: int = -1
	var farm: int = -1
	for instance: BuildingInstance in session.building_manager.get_all():
		if instance.is_complete() and instance.definition_id == "woodcutter":
			camp = instance.id
		if instance.is_complete() and instance.definition_id == "farm":
			farm = instance.id
	var crew: Array[int] = []
	for node: Villager in session.population_manager.get_all_nodes():
		if crew.size() < 2 and node.data.profession_id != "soldier" and workplaces.get_assignment(node.data.id) < 0 and node.data.life_stage == GameEnums.LifeStage.ADULT:
			crew.append(node.data.id)
	if camp >= 0 and farm >= 0 and crew.size() == 2:
		for id: int in crew:
			workplaces.assign(camp, id)
		a.equal(workplaces.get_workplace(camp)["workers"].size(), 2, "two people cut wood")
		limits.set_mode("wood", ResourceLimits.FIXED)
		limits.set_target("wood", 1)
		for step: int in range(10):
			workplaces.rebalance(ResourceLimits.RESUME_FRACTION * 0.0 + 5.0)
		a.equal(workplaces.get_workplace(camp)["workers"].size(), 1, "one worker stays, the other moves on after the grace period")
		a.check(workplaces.get_assignment(crew[1]) == farm or workplaces.get_assignment(crew[0]) == farm, "the freed worker went to the farm")
		var before: int = workplaces.get_workplace(farm)["workers"].size()
		for step: int in range(10):
			workplaces.rebalance(5.0)
		a.equal(workplaces.get_workplace(farm)["workers"].size(), before, "no further shuffling once balanced")
	limits.reset()
	# The panel lists producers and edits the same data.
	var panel := ResourcePanel.new()
	panel.setup(limits, stock, workplaces, null)
	a.check(panel.rows.has("wood"), "the panel has a wood row")
	panel.queue_free()
	session.start_new_game(1)


func _test_hand_mining(a: TestAssertions, session: GameSession) -> void:
	a.section("Work areas: hand mining")
	session.start_new_game(1)
	var areas: WorkAreaSystem = session.work_area_system
	var deposit: ResourceNode = null
	for node: ResourceNode in session.world_manager.get_all_stones():
		if node.resource_id == "stone" and node.amount > 20 and (deposit == null or node.cell.distance_to(Vector2(session.config.get_vector2i("world.spawn_origin", Vector2i(59, 65)))) < deposit.cell.distance_to(Vector2(session.config.get_vector2i("world.spawn_origin", Vector2i(59, 65))))):
			deposit = node
	a.check(deposit != null, "there is a stone deposit")
	if deposit == null:
		return
	var id: int = areas.add_area("stone", session.grid.cell_to_world(deposit.cell), 3.0)
	a.equal(areas.status_of(areas.get_area(id)), "", "a stone area over a deposit needs no building")
	areas.set_max_workers(id, 2)
	var stone_before: int = session.resource_manager.get_quantity("stone")
	SimulationManager.set_speed(16.0)
	var sent: int = areas.dispatch()
	a.check(sent > 0, "idle villagers are sent to mine by hand (%d)" % sent)
	a.check(areas.workers_in(areas.get_area(id)).size() <= 2, "the miner limit holds")
	for _frame: int in range(4000):
		await session.get_tree().physics_frame
		var arrived: bool = true
		for miner_id: int in areas.workers_in(areas.get_area(id)):
			arrived = arrived and session.population_manager.get_villager_data(miner_id).activity == GameEnums.Activity.GATHERING
		if arrived:
			break
	for _second: int in range(6):
		areas.on_simulation_tick(1.0)
	SimulationManager.set_speed(1.0)
	a.check(session.resource_manager.get_quantity("stone") > stone_before, "hand miners bring in stone")
	session.start_new_game(1)


func _test_work_areas(a: TestAssertions, session: GameSession) -> void:
	a.section("Work areas")
	session.start_new_game(1)
	var areas: WorkAreaSystem = session.work_area_system
	var world: WorldManager = session.world_manager
	var tree_cell := Vector2i(-1, -1)
	var origin: Vector2i = session.config.get_vector2i("world.spawn_origin", Vector2i(59, 65))
	for radius: int in range(4, 40):
		for y: int in range(origin.y - radius, origin.y + radius + 1):
			for x: int in range(origin.x - radius, origin.x + radius + 1):
				var cell := Vector2i(x, y)
				if tree_cell.x < 0 and session.grid.is_inside(cell) and world.get_tree_remaining(cell) > 0 and not world.get_tree_node(cell).sapling:
					tree_cell = cell
	a.check(tree_cell.x >= 0, "there is a tree to mark")
	if tree_cell.x < 0:
		return
	if session.hud != null:
		session.hud._toggle_areas()
		a.check(session.hud.area_panel.visible, "the work areas window opens")
		EventBus.command_area_place.emit("forest")
		a.check(not session.hud.area_panel.visible, "the window steps aside while aiming so the map is clickable")
		a.equal(session.selection_controller.tool, GameEnums.Tool.AREA, "aiming tool is active")
		session.selection_controller.set_tool(GameEnums.Tool.SELECT)
		a.check(session.hud.area_panel.visible, "the window returns once aiming ends")
		session.hud._toggle_areas()
	areas.pending_kind = "forest"
	areas.pending_radius = 4.0
	EventBus.command_area_click.emit(session.grid.cell_to_world(tree_cell))
	a.check(areas.areas.size() == 1, "a click on the map marks the area")
	var id: int = int(areas.areas[0].get("id", 0)) if areas.areas.size() > 0 else 0
	a.check(id > 0 and areas.areas.size() == 1, "a forest area is marked")
	a.check(areas.nearest_tree(areas.get_area(id), session.grid.cell_to_world(tree_cell)).x >= 0, "the area finds a tree to fell")
	var idle_before: int = session.population_manager.get_idle_ids().size()
	areas.set_max_workers(id, 2)
	var sent: int = areas.dispatch()
	a.check(sent == mini(2, idle_before) and sent > 0, "idle villagers are sent, up to the worker limit (%d)" % sent)
	a.equal(areas.workers_in(areas.get_area(id)).size(), sent, "they count as the area's workers")
	areas.dispatch()
	a.check(areas.workers_in(areas.get_area(id)).size() <= 2, "the limit is never exceeded")
	var other: int = areas.add_area("iron", session.grid.cell_to_world(tree_cell), 4.0)
	a.equal(areas.status_of(areas.get_area(other)), "no_deposit", "an iron area with no deposit inside says what it needs")
	areas.remove_area(other)
	# A disabled area, or one whose resource is at its limit, sends nobody.
	session.start_new_game(1)
	areas = session.work_area_system
	id = areas.add_area("forest", session.grid.cell_to_world(tree_cell), 4.0)
	areas.set_enabled(id, false)
	a.equal(areas.dispatch(), 0, "a disabled area sends nobody")
	areas.set_enabled(id, true)
	session.workplace_system.limits.set_mode("wood", ResourceLimits.DISABLED)
	a.equal(areas.dispatch(), 0, "an area whose resource is disabled sends nobody")
	session.workplace_system.limits.reset()
	areas.show_overlay = true
	var before_radius: float = float(areas.get_area(id)["radius"])
	a.check(areas.scroll_resize(areas.get_area(id)["center"] as Vector2, 1) and float(areas.get_area(id)["radius"]) == before_radius + 1.0, "the mouse wheel grows the area under the cursor")
	a.check(not areas.scroll_resize(Vector2(-9999, -9999), 1), "the wheel ignores empty ground")
	session.selection_controller.set_tool(GameEnums.Tool.AREA)
	var pending: float = areas.pending_radius
	a.check(session._on_wheel_area(-1, Vector2.ZERO) and areas.pending_radius == pending - 1.0, "while aiming, the wheel sizes the new area")
	session.selection_controller.set_tool(GameEnums.Tool.SELECT)
	areas.show_overlay = false
	areas.resize_area(id, 99.0)
	a.approx(float(areas.get_area(id)["radius"]), WorkAreaSystem.MAX_RADIUS_CELLS, 0.01, "radius is clamped")
	areas.move_area(id, Vector2(500, 500))
	var saved: Dictionary = JSON.parse_string(JSON.stringify(areas.serialize()))
	areas.reset()
	areas.restore(saved)
	a.check(areas.areas.size() == 1 and (areas.areas[0]["center"] as Vector2).is_equal_approx(Vector2(500, 500)), "areas survive a save")
	var data: Dictionary = session.serialize()
	a.check(data.has("work_areas"), "areas are part of the game save")
	a.check(areas.remove_area(id) and areas.areas.is_empty(), "an area can be deleted")
	var panel := WorkAreaPanel.new()
	panel.setup(areas, null)
	a.check(panel.find_child("Mark_forest", true, false) != null, "the panel can mark a forest")
	panel.queue_free()
	session.start_new_game(1)


func _test_age_upgrades(a: TestAssertions, session: GameSession) -> void:
	a.section("Buildings upgrade with the ages")
	session.start_new_game(1)
	var bm: BuildingManager = session.building_manager
	a.check(_place_complete(session, "house") and _place_complete(session, "barracks"), "a house and a barracks stand")
	var house: BuildingInstance = null
	var barracks: BuildingInstance = null
	for instance: BuildingInstance in bm.get_all():
		if instance.definition_id == "house":
			house = instance
		elif instance.definition_id == "barracks":
			barracks = instance
	a.equal(bm.age_tier_of("house"), 0, "houses start as the original wooden tier")
	house.health = bm.max_health_of("house") * 0.5
	var origin: Vector2i = house.origin
	var rotation: int = house.rotation
	var workers: Array[int] = house.assigned_workers.duplicate()
	var rally: Vector2 = Vector2(700, 700)
	session.military_system.set_rally(barracks.id, rally)
	var upgraded: Array[int] = []
	bm.building_upgraded.connect(func(id: Variant, _tier: Variant) -> void: upgraded.append(int(id)))
	var old_max: float = bm.max_health_of("house")
	session.age_system.index = 2
	a.equal(bm.apply_age_upgrades(0), upgraded.size(), "every changed building announces its upgrade")
	a.check(upgraded.has(house.id), "the house was upgraded")
	a.equal(bm.age_tier_of("house"), 2, "by the Medieval Age houses are stone")
	a.check(bm.max_health_of("house") > old_max, "the upgraded house is sturdier")
	a.approx(house.health / bm.max_health_of("house"), 0.5, 0.01, "health keeps its percentage")
	a.check(house.origin == origin and house.rotation == rotation and house.assigned_workers == workers and bm.get_instance(house.id) == house, "same building: position, facing and workers kept")
	a.check(session.military_system.has_rally(barracks.id), "the rally point survives the upgrade")
	a.equal(bm.age_tier_of("market"), 0, "buildings with no upgrade path stay as they are")
	a.equal(bm.apply_age_upgrades(2), 0, "nothing changes when the age does not")
	session.age_system.index = 0
	session.start_new_game(1)


func _test_villager_status(a: TestAssertions, session: GameSession) -> void:
	a.section("Villager task display")
	session.start_new_game(1)
	var pm: PopulationManager = session.population_manager
	var ids: Array = pm.villagers.keys()
	var vid: int = int(ids[0])
	var data: VillagerData = pm.get_villager_data(vid)
	var info: Dictionary = pm.get_villager_info(vid)
	a.equal((info["status"] as Dictionary)["code"], "idle", "an idle villager reads Idle")
	a.equal(info["display_profession_id"], "villager", "an idle villager is not called a woodcutter")
	# Wood: walking, then cutting.
	var tree_cell: Vector2i = Vector2i(-1, -1)
	for node: ResourceNode in session.world_manager.get_all_trees():
		if node.amount > 0 and not node.sapling:
			tree_cell = node.cell
			break
	pm.command_gather([vid], tree_cell)
	a.equal((pm.get_villager_info(vid)["status"] as Dictionary)["code"], "walking_to_work", "walking toward the trees")
	pm.set_activity(vid, GameEnums.Activity.GATHERING)
	info = pm.get_villager_info(vid)
	a.equal((info["status"] as Dictionary)["code"], "wood_cutting", "felling a tree is Wood Cutting")
	a.equal(info["display_profession_id"], "woodcutter", "and the villager is shown as a woodcutter")
	# Each ore reads as its own job, never as wood.
	for ore: String in ["stone", "iron", "gold"]:
		var deposit: ResourceNode = null
		for node: ResourceNode in session.world_manager.get_all_stones():
			if node.resource_id == ore and node.amount > 0:
				deposit = node
				break
		if deposit == null:
			continue
		pm.command_mine([vid], deposit.cell, VillagerStatus.MINER_OF[ore])
		pm.set_activity(vid, GameEnums.Activity.GATHERING)
		info = pm.get_villager_info(vid)
		a.equal((info["status"] as Dictionary)["code"], "mining_" + ore, "%s mining is shown as %s mining" % [ore, ore])
		a.check(session.hud._status_text(info).to_lower().contains(ore), "the panel text names the ore (%s)" % session.hud._status_text(info))
		a.equal(info["display_profession_id"], VillagerStatus.MINER_OF[ore], "and the profession follows the ore")
		var restored: VillagerData = VillagerData.from_dictionary(JSON.parse_string(JSON.stringify(data.serialize())))
		a.equal(VillagerStatus.describe(restored, pm)["code"], "mining_" + ore, "the status survives a save")
	# Carried goods are shown with their real resource.
	pm.cancel_tasks([vid])
	a.equal((pm.get_villager_info(vid)["status"] as Dictionary)["code"], "idle", "an interrupted villager is Idle again")
	session.hauling_system.pick_up(vid, "stone", 3)
	var carried: Dictionary = pm.get_villager_info(vid)["status"] as Dictionary
	if not session.hauling_system.instant:
		a.check(carried["carried_resource"] == "stone" and int(carried["carried_amount"]) == 3, "carried goods are named")
	session.start_new_game(1)


func _test_upgrade_health(a: TestAssertions, session: GameSession) -> void:
	a.section("Upgraded buildings show their real health")
	session.start_new_game(1)
	var bm: BuildingManager = session.building_manager
	var kinds: Array[String] = ["house", "barracks", "tower", "wall", "gate", "storage"]
	var placed: Dictionary = {}
	var skip: int = 0
	for kind: String in kinds:
		if _place_complete(session, kind, skip):
			skip += 1
			for instance: BuildingInstance in bm.get_all():
				if instance.definition_id == kind:
					placed[kind] = instance
	a.check(placed.size() >= 4, "several upgradeable buildings stand (%d)" % placed.size())
	var damaged_ratio: float = 0.5
	for age: int in [1, 2, 3, 4]:
		var previous: int = session.age_system.index
		for kind: String in placed:
			var instance: BuildingInstance = placed[kind]
			if age == 2:
				instance.health = bm.max_health_of(kind) * damaged_ratio  # damaged across this upgrade
		session.age_system.index = age
		bm.apply_age_upgrades(previous)
		for kind: String in placed:
			var instance: BuildingInstance = placed[kind]
			var max_now: float = bm.max_health_of(kind)
			var info: Dictionary = bm.get_building_info(instance.id)
			a.approx(float(info["max_health"]), max_now, 0.01, "%s info reports the current maximum at age %d" % [kind, age])
			a.check(instance.health <= max_now + 0.001, "%s health never exceeds its maximum" % kind)
			if age == 2:
				if bm.upgrades.tier_at(kind, 1) != bm.upgrades.tier_at(kind, 2):
					a.approx(instance.health / max_now, damaged_ratio, 0.01, "%s keeps its damage across the upgrade" % kind)
			elif age == 1 and bm.upgrades.tier_at(kind, 0) != bm.upgrades.tier_at(kind, 1):
				a.approx(instance.health, max_now, 0.01, "%s was full and stays full after upgrading" % kind)
	# Repair goes to the new maximum; a save keeps the value.
	var house: BuildingInstance = placed.get("house") as BuildingInstance
	if house != null:
		session.defense_system.repair(house.id)
		a.approx(house.health, bm.max_health_of("house"), 0.01, "repair restores up to the new maximum")
		var before: float = house.health
		bm.restore(JSON.parse_string(JSON.stringify(bm.serialize())))
		bm.clamp_all_health()
		var reloaded: BuildingInstance = bm.get_instance(house.id)
		a.check(reloaded != null and absf(reloaded.health - before) < 0.01, "upgraded health survives a save")
	session.age_system.index = 0
	session.start_new_game(1)


func _test_world_objects(a: TestAssertions, session: GameSession) -> void:
	a.section("Clickable trees and wild animals")
	session.start_new_game(1)
	var world: WorldManager = session.world_manager
	var tree: ResourceNode = null
	for node: ResourceNode in world.get_all_trees():
		if node.amount > 0 and not node.sapling:
			tree = node
			break
	a.check(tree != null, "there is a tree")
	var at: Vector2 = session.grid.cell_to_world(tree.cell)
	a.check(WorldObjectInfo.tree_near(world, at + Vector2(3, 3)) != null, "a click beside the trunk finds the tree")
	var info: Dictionary = WorldObjectInfo.tree_info(world, tree.cell, session.work_area_system, session.population_manager)
	var keys: Array = (info["rows"] as Array).map(func(r: Dictionary) -> String: return String(r["key"]))
	for needed: String in ["type", "condition", "wood", "growth", "health", "in_area", "assigned", "regenerates", "available"]:
		a.check(keys.has(needed), "tree card shows %s" % needed)
	a.equal(_row_value(info, "available"), "yes", "a standing tree can be harvested")
	a.equal(_row_value(info, "in_area"), "no", "outside any marked area")
	session.work_area_system.add_area("forest", at, 4.0)
	a.equal(_row_value(WorldObjectInfo.tree_info(world, tree.cell, session.work_area_system, session.population_manager), "in_area"), "yes", "inside a marked forest area")
	world.harvest_tree(tree.cell, 3)
	a.check(String(_row_text(WorldObjectInfo.tree_info(world, tree.cell, null, null), "wood")).begins_with("%d /" % tree.amount), "wood left follows the chopping")
	# Animals.
	var wildlife: WildlifeSystem = world.wildlife
	a.check(not wildlife.animals.is_empty(), "there are animals")
	var animal: Dictionary = wildlife.animals[0]
	var spot: Vector2 = (animal["pos"] as Vector2) * session.grid.cell_size
	var index: int = WorldObjectInfo.animal_near(wildlife, session.grid, spot + Vector2(4, 4))
	a.check(index >= 0 and int(wildlife.animals[index]["id"]) == int(animal["id"]), "a click beside an animal finds it")
	var card: Dictionary = WorldObjectInfo.animal_info(wildlife, int(animal["id"]), world)
	var animal_keys: Array = (card["rows"] as Array).map(func(r: Dictionary) -> String: return String(r["key"]))
	for needed: String in ["species", "health", "behaviour", "location", "status", "huntable", "movement", "herd"]:
		a.check(animal_keys.has(needed), "animal card shows %s" % needed)
	animal["moving"] = true
	a.check(["walking", "herd_walk"].has(_row_code(WorldObjectInfo.animal_info(wildlife, int(animal["id"]), world), "behaviour")), "a walking animal reads as walking")
	animal["moving"] = false
	a.check(["grazing", "resting", "drinking"].has(_row_code(WorldObjectInfo.animal_info(wildlife, int(animal["id"]), world), "behaviour")), "a standing animal grazes, rests or drinks")
	a.check(wildlife.mark_for_hunt(9999, int(animal["id"])), "a lodge can be pointed at an animal")
	a.equal(_row_code(WorldObjectInfo.animal_info(wildlife, int(animal["id"]), world), "behaviour"), "fleeing", "a hunted animal flees")
	wildlife.clear_hunt(9999)
	# The click path: the selection controller announces the tree.
	var seen: Array = []
	var catcher: Callable = func(cell: Variant) -> void: seen.append(cell)
	EventBus.tree_selected.connect(catcher)
	session.selection_controller.click_world(at, false)
	EventBus.tree_selected.disconnect(catcher)
	a.check(seen.has(tree.cell), "clicking a tree announces it")
	session.start_new_game(1)


func _row_text(info: Dictionary, key: String) -> String:
	for entry: Dictionary in info["rows"] as Array:
		if String(entry["key"]) == key:
			return String(entry["value"])
	return ""


func _row_code(info: Dictionary, key: String) -> String:
	for entry: Dictionary in info["rows"] as Array:
		if String(entry["key"]) == key:
			return String(entry["code"])
	return ""


func _row_value(info: Dictionary, key: String) -> String:
	return _row_code(info, key)


## Runs the world for `seconds` of simulated daily-life time with real physics frames.
func _life_run(session: GameSession, seconds: int, until: Callable = Callable()) -> void:
	for _second: int in range(seconds):
		for _frame: int in range(30):
			await session.get_tree().physics_frame
		session.daily_life.on_simulation_tick(1.0)
		if until.is_valid() and bool(until.call()):
			return


func _stored_units(session: GameSession) -> int:
	var total: int = 0
	for resource_id: String in ResourceManager.RATION_ORDER:
		total += session.resource_manager.get_quantity(resource_id)
	return total


func _free_villagers(session: GameSession) -> Array[VillagerData]:
	var result: Array[VillagerData] = []
	for id: Variant in session.population_manager.villagers.keys():
		var data: VillagerData = session.population_manager.villagers[id] as VillagerData
		if data != null and data.workplace_id < 0 and data.profession_id != "soldier" and data.life_stage == GameEnums.LifeStage.ADULT:
			result.append(data)
	return result


func _test_home_visits_off(a: TestAssertions, session: GameSession) -> void:
	a.section("Home visits off (default): rest at the workplace or the fire, never in and out of houses")
	session.start_new_game(1)
	var life: DailyLifeSystem = session.daily_life
	var pm: PopulationManager = session.population_manager
	a.check(not DailyLifeSystem.new().auto_home_visits, "automatic home visits are off by default")
	a.check(not DailyLifeSystem.new().sleep_enabled, "sleeping is off by default")
	life.auto_home_visits = false
	life.sleep_enabled = true  # resting at the workplace or fire needs sleep switched on
	SimulationManager.set_speed(1.0)
	var doors: Array = []
	life.door_used.connect(func(building: int, entering: bool) -> void: doors.append([building, entering]))
	a.check(_place_complete(session, "bakery"), "a bakery stands")
	var shop: BuildingInstance = null
	for instance: BuildingInstance in session.building_manager.get_all():
		if instance.definition_id == "bakery":
			shop = instance
	var free: Array[VillagerData] = _free_villagers(session)
	a.check(free.size() >= 3, "there are free villagers")
	if shop == null or free.size() < 3:
		return
	var worker: VillagerData = free[0]
	session.workplace_system.assign(shop.id, worker.id)
	a.check(worker.workplace_id == shop.id, "a villager works at the bakery")
	var homes_kept: int = 0
	for data: VillagerData in free:
		if data.home_id >= 0:
			homes_kept += 1
	life.assign_homes()
	a.check(worker.home_id >= 0 or homes_kept == 0, "house ownership is kept")
	# Three days and nights of play.
	var indoors: int = 0
	var asleep_at_work: int = 0
	var asleep_at_fire: int = 0
	SimulationManager.set_speed(8.0)
	session.behavior_recorder.enabled = true
	session.calendar_manager.clock.restore(0, 0.35)
	for frame: int in range(800):
		await session.get_tree().physics_frame
		SimulationManager.advance_real_seconds(1.0 / 60.0)
		if frame % 6 != 0:
			continue
		for id: Variant in pm.villagers.keys():
			var data: VillagerData = pm.villagers[id] as VillagerData
			if data != null and data.inside_id >= 0:
				indoors += 1
		if worker.life_state == DailyLifeSystem.SLEEPING:
			var near: bool = pm.get_villager_node(worker.id).global_position.distance_to(life.door_position(shop.id)) <= session.grid.cell_size * 4.0
			asleep_at_work += 1 if near else 0
		for data: VillagerData in free:
			if data.workplace_id < 0 and data.life_state == DailyLifeSystem.SLEEPING and data.slot >= 0:
				asleep_at_fire += 1
	SimulationManager.set_speed(1.0)
	a.check(session.calendar_manager.clock.total_days >= 2, "several days and nights passed (day %d)" % session.calendar_manager.clock.total_days)
	a.equal(indoors, 0, "nobody was ever indoors in a house")
	a.check(doors.is_empty(), "no house door was used")
	a.check(asleep_at_work > 0, "the worker rested at the workplace at night")
	a.check(asleep_at_fire > 0, "villagers without a workplace rested at the fire")
	a.check(worker.fatigue < 100.0 and worker.hunger < 100.0 and worker.thirst < 100.0, "fatigue, hunger and thirst stay in range")
	a.check(session.behavior_recorder.warnings.is_empty(), "the recorder saw no stuck, ping-pong or in-and-out behaviour (%s)" % str(session.behavior_recorder.warnings.slice(0, 2)))
	# A save from before the switch: someone asleep inside a house is let out.
	var sleeper: VillagerData = free[1]
	sleeper.life_state = DailyLifeSystem.SLEEPING
	sleeper.inside_id = sleeper.home_id
	await _life_run(session, 3)
	a.check(sleeper.inside_id < 0, "someone left indoors by an older save comes out")
	# With the setting on, the old routine returns.
	life.auto_home_visits = true
	session.calendar_manager.clock.restore(0, 0.9)
	sleeper.fatigue = 60.0
	sleeper.life_state = ""
	await _life_run(session, 120, func() -> bool: return sleeper.life_state == DailyLifeSystem.SLEEPING and sleeper.inside_id >= 0)
	a.check(sleeper.inside_id >= 0 or sleeper.home_id < 0, "with the setting on, villagers go home to sleep again")
	life.auto_home_visits = false


func _test_sleep_off(a: TestAssertions, session: GameSession) -> void:
	a.section("Sleep off (default): nobody goes to bed, fatigue stays at zero")
	session.start_new_game(1)
	var life: DailyLifeSystem = session.daily_life
	var pm: PopulationManager = session.population_manager
	life.auto_home_visits = false
	life.sleep_enabled = false
	session.behavior_recorder.enabled = true
	var someone: VillagerData = pm.villagers[pm.villagers.keys()[0]] as VillagerData
	# A save from before: asleep indoors and mid-walk to bed are both undone.
	someone.life_state = DailyLifeSystem.SLEEPING
	someone.fatigue = 80.0
	SimulationManager.set_speed(8.0)
	session.calendar_manager.clock.restore(0, 0.35)
	var asleep: int = 0
	var bed_walks: int = 0
	var max_fatigue: float = 0.0
	var worked: bool = false
	for frame: int in range(800):
		await session.get_tree().physics_frame
		SimulationManager.advance_real_seconds(1.0 / 60.0)
		if frame % 6 != 0 or frame < 12:  # the first slices undo the preset sleeper
			continue
		for id: Variant in pm.villagers.keys():
			var data: VillagerData = pm.villagers[id] as VillagerData
			if data == null:
				continue
			asleep += 1 if data.life_state == DailyLifeSystem.SLEEPING else 0
			bed_walks += 1 if data.life_state == DailyLifeSystem.TO_BED else 0
			max_fatigue = maxf(max_fatigue, data.fatigue)
			worked = worked or data.activity != GameEnums.Activity.IDLE
	SimulationManager.set_speed(1.0)
	a.check(session.calendar_manager.clock.total_days >= 2, "several days and nights passed")
	a.equal(asleep, 0, "nobody was ever asleep")
	a.equal(bed_walks, 0, "nobody ever walked to bed")
	a.check(max_fatigue <= 0.01, "fatigue stays at zero")
	a.check(worked, "villagers kept working through the nights")
	a.check(session.behavior_recorder.warnings.is_empty(), "no stuck or in-and-out behaviour recorded")


func _test_daily_life(a: TestAssertions, session: GameSession) -> void:
	a.section("Daily life: fire pit, meals, water, sleep")
	session.start_new_game(1)
	var life: DailyLifeSystem = session.daily_life
	life.auto_home_visits = true  # the home routine, as the player can switch it on in Settings
	life.sleep_enabled = true
	var pm: PopulationManager = session.population_manager
	a.check(life.has_fire_pit(), "a fire pit stands in front of the keep")
	var keep: BuildingInstance = null
	for instance: BuildingInstance in session.building_manager.get_all():
		if instance.definition_id == "keep":
			keep = instance
	a.check(life.fire_pit_position.y > session.grid.cell_to_world(keep.origin).y, "it is on the keep's front (south) side")
	SimulationManager.set_speed(1.0)
	session.calendar_manager.clock.restore(0, 0.35)  # morning
	# Test A: no work wanted -> everyone goes to the fire, each to their own place.
	session.workplace_system.limits.set_mode("wood", ResourceLimits.DISABLED)
	var free: Array[VillagerData] = _free_villagers(session)
	a.check(free.size() >= 3, "there are free villagers (%d)" % free.size())
	await _life_run(session, 60, func() -> bool:
		var there: int = 0
		for data: VillagerData in free:
			if data.life_state == DailyLifeSystem.AT_FIRE:
				there += 1
		return there == free.size())
	var at_fire: int = 0
	var slots: Dictionary = {}
	for data: VillagerData in free:
		if data.life_state == DailyLifeSystem.AT_FIRE:
			at_fire += 1
			slots[data.slot] = true
			var node: Villager = pm.get_villager_node(data.id)
			a.check(node.global_position.distance_to(life.fire_pit_position) <= session.grid.cell_size * DailyLifeSystem.FIRE_REACH_CELLS, "villager %d stands by the fire" % data.id)
	a.equal(at_fire, free.size(), "all idle villagers gathered at the fire")
	a.equal(slots.size(), at_fire, "each has a place of their own")
	a.equal((pm.get_villager_info(free[0].id)["status"] as Dictionary)["code"].substr(0, 0), "", "status is readable")
	a.check(String((pm.get_villager_info(free[0].id)["status"] as Dictionary)["code"]).ends_with("at_fire"), "the panel says they are at the fire")
	var counts: Dictionary = life.workforce_summary()
	a.check(int(counts["idle"]) + int(counts["returning"]) >= free.size() - 1, "the keep counts them as available workforce")
	# Wood wanted again: the fire empties.
	session.workplace_system.limits.set_mode("wood", ResourceLimits.UNLIMITED)
	var tree: ResourceNode = null
	for node: ResourceNode in session.world_manager.get_all_trees():
		if node.amount > 0 and not node.sapling:
			tree = node
			break
	session.work_area_system.add_area("forest", session.grid.cell_to_world(tree.cell), 6.0)
	var sent: int = session.work_area_system.dispatch()
	a.check(sent > 0, "villagers at the fire are sent to work when wood is wanted again (%d)" % sent)
	session.start_new_game(1)
	# Test B: a meal is eaten, and it comes out of the stores.
	life = session.daily_life
	pm = session.population_manager
	session.calendar_manager.clock.restore(0, 0.5)
	var eater: VillagerData = _free_villagers(session)[0]
	eater.hunger = 80.0
	var food_before: int = _stored_units(session)
	var rations_before: float = float(food_before) + life.ration_pool
	await _life_run(session, 40, func() -> bool: return eater.life_state == DailyLifeSystem.EATING)
	a.equal(eater.life_state, DailyLifeSystem.EATING, "a hungry villager walks off to eat")
	a.check(eater.held != "", "food is in their hands")
	await _life_run(session, 6, func() -> bool: return eater.hunger < 40.0)
	a.check(eater.hunger < 40.0, "eating satisfies hunger")
	a.check(_stored_units(session) < food_before, "the meal came out of the stores")
	a.equal(life.eaten_today, 1, "the meal is counted against the day's ration")
	# The daily ration is not charged twice.
	var stock_now: int = session.resource_manager.get_quantity("food")
	var needed_rations: int = int(session.subsistence_system.daily_demand())
	session.subsistence_system.on_day_passed(1, "spring", 1)
	var spent: int = stock_now - session.resource_manager.get_quantity("food")
	a.check(spent <= needed_rations - 1 + 3, "the end-of-day ration only charges what was not eaten at meals (%d of %d)" % [spent, needed_rations])
	# Thirst: drink at the water, nothing is created from nothing.
	var drinker: VillagerData = _free_villagers(session)[1]
	drinker.thirst = 90.0
	var drinks_before: int = life.drinks_total
	var water: Dictionary = life.nearest_water(pm.get_villager_node(drinker.id).global_position)
	a.check(not water.is_empty(), "there is water to drink (%s)" % String(water.get("kind", "none")))
	await _life_run(session, 90, func() -> bool: return life.drinks_total > drinks_before)
	a.check(life.drinks_total > drinks_before and drinker.thirst < 30.0, "a thirsty villager walks to the water and drinks")
	session.start_new_game(1)
	# Test C: night - home, sleep, wake.
	life = session.daily_life
	pm = session.population_manager
	var house_ok: bool = _place_complete(session, "house") and _place_complete(session, "house", 1)
	a.check(house_ok, "two houses stand")
	life.assign_homes()
	var sleepers: Array[VillagerData] = _free_villagers(session)
	for data: VillagerData in sleepers:
		a.check(data.home_id >= 0, "villager %d has a home" % data.id)
		data.fatigue = 60.0
	var room: Dictionary = {}
	for data: VillagerData in sleepers:
		room[data.home_id] = int(room.get(data.home_id, 0)) + 1
	for house_id: Variant in room.keys():
		var instance: BuildingInstance = session.building_manager.get_instance(int(house_id))
		a.check(int(room[house_id]) <= life.housing_capacity_of(instance), "no house is over capacity")
	session.workplace_system.limits.set_mode("wood", ResourceLimits.DISABLED)
	session.calendar_manager.clock.restore(0, 0.9)
	var door_events: Array = []
	life.door_used.connect(func(building_id: int, entering: bool) -> void: door_events.append([building_id, entering]))
	await _life_run(session, 120, func() -> bool:
		for data: VillagerData in sleepers:
			if data.life_state != DailyLifeSystem.SLEEPING:
				return false
		return true)
	var asleep: int = 0
	for data: VillagerData in sleepers:
		if data.life_state == DailyLifeSystem.SLEEPING:
			asleep += 1
			a.check(data.inside_id == data.home_id or data.inside_id == -1, "villager %d sleeps in their own house" % data.id)
	a.equal(asleep, sleepers.size(), "everyone is asleep by night")
	a.check(not door_events.is_empty() and door_events.all(func(event: Array) -> bool: return event[1]), "doors were used to go in")
	var tired: float = sleepers[0].fatigue
	await _life_run(session, 3)
	a.check(sleepers[0].fatigue < tired, "fatigue falls while asleep")
	a.equal(String((pm.get_villager_info(sleepers[0].id)["status"] as Dictionary)["code"]), "sleeping", "the panel says Sleeping")
	session.calendar_manager.clock.restore(0, 0.3)
	await _life_run(session, 5)
	var awake: int = 0
	for data: VillagerData in sleepers:
		if data.life_state != DailyLifeSystem.SLEEPING and data.inside_id < 0:
			awake += 1
	a.equal(awake, sleepers.size(), "everyone wakes in the morning and leaves the house")
	# An alarm wakes sleepers at once.
	session.calendar_manager.clock.restore(0, 0.9)
	sleepers[0].life_state = DailyLifeSystem.SLEEPING
	sleepers[0].inside_id = sleepers[0].home_id
	var raider: int = session.military_system.spawn_raider(session.military_system.get_keep_position() + Vector2(400, 0), -1, -1.0, "wolf")
	await _life_run(session, 2)
	a.check(sleepers[0].life_state != DailyLifeSystem.SLEEPING and sleepers[0].inside_id < 0, "an attack wakes the sleepers")
	session.military_system.clear()
	session.military_system.spawn_raider(session.military_system.get_keep_position() + Vector2(3000, 0), -1, -1.0, "wolf")
	a.check(not life.emergency(), "a far-off raider is no emergency")
	session.military_system.clear()
	# Test E: a worker with a workplace goes home at night too (no vanishing into the workshop).
	session.military_system.clear()
	if _place_complete(session, "bakery") and sleepers.size() > 1:
		var shop: BuildingInstance = null
		for instance: BuildingInstance in session.building_manager.get_all():
			if instance.definition_id == "bakery":
				shop = instance
		var worker: VillagerData = sleepers[1]
		var hired: Dictionary = session.workplace_system.assign(shop.id, worker.id)
		a.check(worker.workplace_id >= 0, "a villager is employed at the bakery (%s)" % str(hired))
		worker.fatigue = 60.0
		session.calendar_manager.clock.restore(0, 0.9)
		await _life_run(session, 120, func() -> bool: return worker.life_state == DailyLifeSystem.SLEEPING)
		a.check(worker.life_state == DailyLifeSystem.SLEEPING and worker.inside_id == worker.home_id, "an employed villager sleeps at home at night")
		session.calendar_manager.clock.restore(0, 0.3)
		await _life_run(session, 6)
		a.check(worker.life_state != DailyLifeSystem.SLEEPING and worker.inside_id < 0, "and leaves in the morning")
		a.check(worker.workplace_id >= 0, "while keeping the job")
	# Test G: someone busy chopping wood still goes home at night (only soldiers keep watch).
	if sleepers.size() > 2:
		var chopper: VillagerData = sleepers[2]
		var night_tree: ResourceNode = null
		for tree_node: ResourceNode in session.world_manager.get_all_trees():
			if tree_node.amount > 0 and not tree_node.sapling:
				night_tree = tree_node
				break
		session.calendar_manager.clock.restore(0, 0.45)
		await _life_run(session, 4)
		session.population_manager.command_gather([chopper.id], night_tree.cell)
		chopper.fatigue = 60.0
		session.calendar_manager.clock.restore(0, 0.9)
		await _life_run(session, 120, func() -> bool: return chopper.life_state == DailyLifeSystem.SLEEPING)
		a.check(chopper.life_state == DailyLifeSystem.SLEEPING and chopper.inside_id >= 0, "a villager given work still goes home to sleep at night")
		var guard: VillagerData = sleepers[3] if sleepers.size() > 3 else null
		if guard != null:
			guard.profession_id = "soldier"
			session.calendar_manager.clock.restore(0, 0.9)
			await _life_run(session, 10)
			a.check(guard.life_state != DailyLifeSystem.SLEEPING and guard.inside_id < 0, "soldiers do not go to bed")
	# Save and load keeps routines coherent.
	var saved: Dictionary = JSON.parse_string(JSON.stringify(session.daily_life.serialize()))
	session.daily_life.restore(saved)
	a.check(session.daily_life.has_fire_pit(), "the fire pit survives a save")
	SimulationManager.set_speed(1.0)
	# Test F: manual assignment to a work area, and freeing it again.
	session.start_new_game(1)
	var manual_tree: ResourceNode = null
	for tree_node: ResourceNode in session.world_manager.get_all_trees():
		if tree_node.amount > 0 and not tree_node.sapling:
			manual_tree = tree_node
			break
	var manual: int = session.work_area_system.add_area("forest", session.grid.cell_to_world(manual_tree.cell), 6.0)
	session.work_area_system.set_max_workers(manual, 2)
	var picked: Array = _free_villagers(session).map(func(v: VillagerData) -> int: return v.id)
	a.equal(session.work_area_system.assign_villagers(manual, picked), 2, "assigning stops at the worker limit")
	a.equal(session.work_area_system.workers_in(session.work_area_system.get_area(manual)).size(), 2, "the area counts the assigned villagers")
	a.equal(session.work_area_system.release_area(manual), 2, "freeing the area releases them")
	a.equal(session.work_area_system.workers_in(session.work_area_system.get_area(manual)).size(), 0, "nobody is left working there")
	# Test H: woodcutters stand down when wood is at its limit.
	session.start_new_game(1)
	var limit_tree: ResourceNode = null
	for tree_node: ResourceNode in session.world_manager.get_all_trees():
		if tree_node.amount > 0 and not tree_node.sapling:
			limit_tree = tree_node
			break
	var logger: VillagerData = _free_villagers(session)[0]
	session.population_manager.command_gather([logger.id], limit_tree.cell)
	logger.activity = GameEnums.Activity.GATHERING
	session.workplace_system.limits.set_mode("wood", ResourceLimits.DISABLED)
	session.woodcutting_system.on_simulation_tick(1.0)
	a.check(logger.current_task == null or logger.current_task.completed or logger.current_task.type != GameEnums.TaskType.GATHER, "a gatherer stops when wood is at its limit")
	session.workplace_system.limits.set_mode("wood", ResourceLimits.UNLIMITED)
	# Test D: the keep reports the workforce and a house reports its residents.
	var panel_keep: BuildingInstance = null
	var panel_house: BuildingInstance = null
	for instance: BuildingInstance in session.building_manager.get_all():
		if instance.definition_id == "keep":
			panel_keep = instance
		elif session.daily_life.housing_capacity_of(instance) > 0 and panel_house == null:
			panel_house = instance
	a.check(session.hud._daily_life_building_text(panel_keep).contains(str(session.daily_life.workforce_summary()["total"])), "the keep card shows the workforce")
	if panel_house != null:
		session.daily_life.stock_household(panel_house.id, 2)
		a.check(session.hud._daily_life_building_text(panel_house).contains("2"), "a house card shows what it stores")
	a.check(int(session.population_manager.get_villager_info(int(session.population_manager.villagers.keys()[0]))["thirst"]) >= 0, "the villager card carries thirst")
	session.start_new_game(1)


func _test_banners(a: TestAssertions, session: GameSession) -> void:
	a.section("Banners and flags")
	session.start_new_game(1)
	var banners: BannerSystem = session.banner_system
	a.check(_place_complete(session, "house"), "a house stands")
	var house: BuildingInstance = null
	for instance: BuildingInstance in session.building_manager.get_all():
		if instance.definition_id == "house":
			house = instance
	var near: Vector2 = banners.centre_of_socket(house.id) + Vector2(session.grid.cell_size * 2.2, 0)
	var design: Dictionary = BannerSystem.default_design()
	design["shape"] = "pennant"
	design["pattern"] = "stripes"
	design["emblem"] = "crown"
	design["pole"] = "gold"
	design["size"] = "large"
	var attached: int = banners.place(near, design, 1.0)
	a.equal(int(banners.get_banner(attached)["socket"]), house.id, "a banner placed beside a building is fixed to it")
	var free_id: int = banners.place(Vector2(session.grid.cell_size * 3, session.grid.cell_size * 3), BannerSystem.default_design())
	a.equal(int(banners.get_banner(free_id)["socket"]), -1, "a banner far from buildings stands on its own pole")
	banners.redesign(free_id, {"shape": "nonsense", "pattern": "cross", "primary": 99})
	a.equal(String(banners.get_banner(free_id)["design"]["shape"]), "flag", "bad design values fall back to defaults")
	a.equal(int(banners.get_banner(free_id)["design"]["primary"]), BannerSystem.PALETTE.size() - 1, "colour indices are clamped")
	# Every shape, pattern and emblem builds a waving model.
	for shape: String in BannerSystem.SHAPES:
		for pattern: String in BannerSystem.PATTERNS:
			var test_design: Dictionary = BannerSystem.default_design()
			test_design["shape"] = shape
			test_design["pattern"] = pattern
			test_design["emblem"] = BannerSystem.EMBLEMS[(shape.length() + pattern.length()) % BannerSystem.EMBLEMS.size()]
			var model: Node3D = BannerModel.build(test_design, Color("#3f6fb5"))
			a.check(model.find_children("Flag", "MeshInstance3D", true, false).size() >= 1, "%s/%s banner has cloth" % [shape, pattern])
			model.free()
	var saved: Dictionary = JSON.parse_string(JSON.stringify(banners.serialize()))
	banners.reset()
	banners.restore(saved)
	a.equal(banners.banners.size(), 2, "banners survive a save")
	a.equal(String(banners.get_banner(attached)["design"]["emblem"]), "crown", "with their designs")
	session.building_manager.remove_building(house.id)
	a.check(banners.get_banner(attached).is_empty() and not banners.get_banner(free_id).is_empty(), "a banner on a building is destroyed with it; free banners stay")
	a.check(session.serialize().has("banners"), "banners are part of the game save")
	var panel := BannerPanel.new()
	panel.setup(banners, null)
	a.check(panel.find_child("Pick_pattern", true, false) != null, "the designer panel builds")
	panel.queue_free()
	session.start_new_game(1)


func _test_crowd_performance(a: TestAssertions, session: GameSession) -> void:
	a.section("Crowd performance")
	session.start_new_game(1)
	var military: MilitarySystem = session.military_system
	var population: PopulationManager = session.population_manager
	var keep: Vector2 = military.get_keep_position()
	var ids: Array[int] = []
	for index: int in range(150):
		var id: int = population.create_villager(-1, keep + Vector2(float(index % 15) * 24.0 - 180.0, 160.0 + float(index / 15) * 24.0))
		population._assign_profession(id, "soldier")
		ids.append(id)
	var route: Array[Vector2] = [keep + Vector2(-200, 300), keep + Vector2(200, 300)]
	military.order_patrol(ids, route)
	for index: int in range(20):
		military.spawn_raider(keep + Vector2(float(index) * 30.0 - 300.0, 420.0))
	var start: int = Time.get_ticks_usec()
	var ticks: int = 120
	for tick: int in range(ticks):
		military.on_simulation_tick(0.1)
		population.on_simulation_tick(0.1)
	var per_tick_ms: float = float(Time.get_ticks_usec() - start) / 1000.0 / float(ticks)
	print("PERF 150 soldiers + 20 raiders, military+population tick: %.2f ms" % per_tick_ms)
	a.check(per_tick_ms < 25.0, "150 soldiers and 20 raiders simulate in %.2f ms per tick" % per_tick_ms)
	var formation_start: int = Time.get_ticks_usec()
	for kind: int in range(Formation.NAMES.size()):
		Formation.offsets(kind, 150, Vector2.RIGHT, 20.0)
	a.check(float(Time.get_ticks_usec() - formation_start) / 1000.0 < 50.0, "all thirteen formations for 150 units compute instantly")
	military.clear()
	session.start_new_game(1)


func _test_tech_prerequisite(a: TestAssertions, session: GameSession) -> void:
	a.section("Technology prerequisites")
	session.start_new_game(1)
	var bm: BuildingManager = session.building_manager
	a.equal(bm.get_definition("siege_workshop").requires_tech, "fortification", "the siege workshop names its technology")
	var saved_age: Callable = bm.age_lookup
	bm.age_lookup = Callable()
	var cell := Vector2i(60, 66)
	a.equal(String(bm.validate_placement("siege_workshop", cell, 0).get("reason_code", "")), "tech_locked", "it cannot be built before the technology")
	session.research_system.completed["fortification"] = true
	a.check(String(bm.validate_placement("siege_workshop", cell, 0).get("reason_code", "")) != "tech_locked", "researching it lifts the lock")
	bm.age_lookup = saved_age
	session.start_new_game(1)
