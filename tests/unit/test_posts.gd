class_name TestPosts
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Soldiers on the defences")
	session.start_new_game(1)
	var posts: PostSystem = session.post_system
	a.check(posts != null, "the session owns a post system")
	if posts == null:
		return
	var keep: Vector2i = session.config.get_vector2i("world.keep_origin", Vector2i(62, 62))
	var buildings: BuildingManager = session.building_manager
	var tower: BuildingInstance = _place(session, "tower", keep + Vector2i(6, 8))
	var wall: BuildingInstance = _place(session, "wall", keep + Vector2i(-6, 8))
	var gate: BuildingInstance = _place(session, "gate", keep + Vector2i(14, 12))
	a.check(tower != null and wall != null, "a tower and a wall piece stand")
	if tower == null or wall == null:
		return
	a.equal(posts.capacity_of(tower.id), 2, "a tower has two posts")
	a.equal(posts.capacity_of(wall.id), 1, "a wall piece has one post")
	if gate != null:
		a.equal(posts.capacity_of(gate.id), 2, "a gate has two guard posts")
	# soldiers: one archer, one spearman
	var archer_id: int = session.population_manager.create_villager(-1, session.grid.cell_to_world(tower.origin + Vector2i(0, 3)))
	var spear_id: int = session.population_manager.create_villager(-1, session.grid.cell_to_world(tower.origin + Vector2i(1, 3)))
	for id: int in [archer_id, spear_id]:
		session.population_manager.get_villager_data(id).profession_id = "soldier"
	session.military_system.archers[archer_id] = true
	a.check(posts.accepts("tower", archer_id) and not posts.accepts("tower", spear_id), "only archers man towers and walls")
	a.check(posts.accepts("gate", spear_id), "any soldier can guard a gate")
	a.equal(posts.man(tower.id, 2), 1, "only the archer answers a tower call")
	a.check(posts.is_posted(archer_id), "the archer is on the way")
	for _i: int in range(80):
		session.population_manager.on_simulation_tick(0.5)
		posts.on_simulation_tick(0.5)
		if posts.where.has(archer_id):
			break
	a.equal(posts.count_at(tower.id), 1, "the archer takes up the post")
	a.approx(posts.height_of(archer_id), PostSystem.HEIGHT["tower"], 0.01, "a tower archer stands on the tower top")
	var node: Villager = session.population_manager.get_villager_node(archer_id)
	a.check(node.global_position.distance_to(posts.post_position(tower, 0)) < 2.0, "the archer stands on the tower")
	a.check(node.visible, "a posted soldier stays in plain sight")
	a.equal(posts.free_slots(tower.id), 1, "one tower post is left")
	a.equal(posts.man(wall.id, 1), 0, "the one archer is already busy")
	# posted archers shoot raiders
	session.military_system.spawn_raider(posts.post_position(tower, 0) + Vector2(90, 0), -1, -1.0, "raider")
	var raider_id: int = session.military_system.enemies.keys()[0]
	var health_before: float = session.military_system.get_enemy(raider_id).health
	for _i: int in range(40):
		posts.on_simulation_tick(0.5)
		session.projectile_system.on_simulation_tick(0.5)
	var raider: Raider = session.military_system.get_enemy(raider_id)
	a.check(raider == null or raider.health < health_before, "a posted archer shoots the raider")
	# a regular soldier tick leaves the posted archer alone
	session.military_system.on_simulation_tick(0.5)
	a.check(posts.where.has(archer_id), "the military tick does not pull a posted soldier off the post")
	# The garrison can be selected and obeys a right-click: it leaves by the door, then moves.
	a.equal(posts.posted_in(tower.id), [archer_id], "the tower lists its garrison")
	session.selection_controller.select_villagers(posts.posted_in(tower.id))
	a.equal(session.selection_controller.get_selected_villager_ids(), [archer_id], "the garrison can be selected")
	var march_to: Vector2 = session.grid.cell_to_world(tower.origin + Vector2i(0, 6))
	session._on_smart_command(march_to)
	a.check(not posts.is_posted(archer_id), "a right-click sends the garrison out of the tower")
	a.check(node.global_position.distance_to(posts._door(tower)) < 80.0, "the archer steps out at the door, not through a wall")
	a.equal(posts.count_at(tower.id), 0, "the post is free again")
	session.population_manager.cancel_tasks([archer_id])
	session.population_manager.get_villager_data(archer_id).activity = GameEnums.Activity.IDLE
	a.equal(posts.man(tower.id, 1), 1, "the archer can be posted again after leaving")
	for _i: int in range(80):
		session.population_manager.on_simulation_tick(0.5)
		posts.on_simulation_tick(0.5)
		if posts.where.has(archer_id):
			break
	a.check(posts.where.has(archer_id), "and takes the post once more")
	# saving keeps the posts
	var saved: Dictionary = posts.serialize()
	posts.reset()
	posts.restore(JSON.parse_string(JSON.stringify(saved)) as Dictionary)
	a.equal(posts.count_at(tower.id), 1, "a saved post is restored")
	# standing down returns the soldier to the ground, and removing the tower frees the post
	a.equal(posts.stand_down(tower.id, -1), 1, "stand down releases the archer")
	a.check(not posts.is_posted(archer_id) and posts.height_of(archer_id) == 0.0, "the archer is back on the ground")
	posts.man(tower.id, 1)
	for _i: int in range(80):
		session.population_manager.on_simulation_tick(0.5)
		posts.on_simulation_tick(0.5)
	a.equal(posts.count_at(tower.id), 1, "the archer can be posted again")
	buildings.remove_building(tower.id)
	a.check(not posts.is_posted(archer_id), "a destroyed tower frees its soldiers")
	session.start_new_game(1)


func _place(session: GameSession, id: String, near: Vector2i) -> BuildingInstance:
	for r: int in range(0, 10):
		for dy: int in range(-r, r + 1):
			for dx: int in range(-r, r + 1):
				var cell: Vector2i = near + Vector2i(dx, dy)
				if session.building_manager.validate_placement(id, cell, 0).get("ok", false):
					return session.building_manager.add_building(id, cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
	return null
