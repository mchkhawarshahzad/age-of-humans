class_name TestWildlife
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Wildlife and hunting")
	session.start_new_game(7)
	var wild: WildlifeSystem = session.world_manager.wildlife
	var keep: Vector2i = session.config.get_vector2i("world.keep_origin", Vector2i(62, 62))
	a.check(wild.count() > 10, "the land starts with game (%d animals)" % wild.count())
	a.check(wild.count("deer") > 0 and wild.count("fox") > 0, "several species are present")
	var misplaced: int = 0
	for animal: Dictionary in wild.animals:
		var cell := Vector2i(int((animal["pos"] as Vector2).x), int((animal["pos"] as Vector2).y))
		var kind: String = session.world_manager.get_terrain_id(cell)
		if kind == "water" or kind == "mountain":
			misplaced += 1
		if Vector2(cell).distance_to(Vector2(keep)) < WildlifeSystem.KEEP_CLEAR_CELLS - 3.0:
			misplaced += 1
	a.equal(misplaced, 0, "no animal starts in water, on a mountain or beside the keep")
	# animals wander but stay near their home
	var moved: bool = false
	var before: Vector2 = wild.animals[0]["pos"]
	for _i: int in range(60):
		wild.on_simulation_tick(1.0)
	for animal: Dictionary in wild.animals:
		if (animal["pos"] as Vector2).distance_to(animal["home"] as Vector2) > 12.0:
			moved = moved or false
			a.check(false, "animals stay near their home")
			break
	moved = (wild.animals[0]["pos"] as Vector2) != before
	a.check(moved, "animals graze and wander")
	# hunting takes the nearest animal and gives its meat
	var target: Dictionary = wild.animals[0]
	var start_count: int = wild.count()
	var kill: Dictionary = wild.take_nearest(target["pos"] as Vector2, 2.0)
	a.check(not kill.is_empty() and int(kill["meat"]) > 0, "a hunter brings down game worth meat")
	a.equal(wild.count(), start_count - 1, "the animal is gone from the woods")
	a.check(wild.carcasses.size() == 1, "the carcass is kept for the view")
	a.check(wild.take_nearest(Vector2(-100, -100), 5.0).is_empty(), "nothing is taken when no game is in reach")
	# the herd recovers slowly, but only while a breeding stock survives
	var species: String = String(kill["species"])
	var low: int = wild.count(species)
	for _i: int in range(40):
		wild.on_simulation_tick(WildlifeSystem.BREED_INTERVAL)
	a.check(wild.count(species) >= low, "game breeds back over time")
	a.check(wild.count(species) <= int(ceil(float(WildlifeSystem.SPECIES[species]["count"]) * WildlifeSystem.RECOVERY_CAP)) + 1, "recovery is capped near the original number")
	# saving keeps the herd
	var saved: Dictionary = wild.serialize()
	var saved_count: int = wild.count()
	wild.animals.clear()
	wild.restore(JSON.parse_string(JSON.stringify(saved)) as Dictionary)
	a.equal(wild.count(), saved_count, "a saved herd comes back whole")
	# a hunting lodge works only with game nearby, and takes it
	var spot := Vector2i(-1, -1)
	var near: Vector2 = wild.animals[0]["pos"]
	for r: int in range(3, 12):
		for dy: int in range(-r, r + 1):
			for dx: int in range(-r, r + 1):
				var cell: Vector2i = Vector2i(int(near.x), int(near.y)) + Vector2i(dx, dy)
				if spot.x < 0 and session.building_manager.validate_placement("hunting_lodge", cell, 0).get("ok", false):
					spot = cell
	if spot.x < 0:
		a.check(false, "found a place for a hunting lodge")
		session.start_new_game(1)
		return
	var lodge: BuildingInstance = session.building_manager.add_building("hunting_lodge", spot, 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
	session.workplace_system._register_building(lodge)
	var workplace: WorkplaceSystem = session.workplace_system
	a.check(workplace.game_in_reach(lodge.id) > 0, "the lodge sees the game around it")
	var definition: WorkplaceDefinition = workplace.get_definition("hunt_game")
	a.check(definition != null and definition.is_valid(), "the hunting workplace definition is valid")
	var game_before: int = wild.count()
	var meat_before: int = session.resource_manager.get_quantity("meat")
	var got: int = workplace._produce(definition, lodge.id, 1)
	a.check(got > 0 and wild.count() == game_before - 1, "a finished hunt removes one animal and yields meat")
	if not workplace._is_hauled():
		a.check(session.resource_manager.get_quantity("meat") >= meat_before, "the meat reaches the stores")
	var full_rate: float = workplace.get_environment_rate(lodge.id, definition)
	wild.animals.clear()
	a.equal(workplace._missing_inputs(definition, lodge.id), ["game"], "with no game left the lodge reports it")
	a.check(workplace.get_environment_rate(lodge.id, definition) <= full_rate, "scarce game slows hunting")
	a.equal(workplace._produce(definition, lodge.id, 2), 0, "no kill without game")
	# Walls stop animals: one caught under a new wall steps out, and none cross a wall line.
	var wall: BuildingInstance = null
	var wall_near: Vector2i = spot + Vector2i(0, 6)
	for r: int in range(0, 8):
		for dx: int in range(-r, r + 1):
			if wall == null and session.building_manager.validate_placement("wall", wall_near + Vector2i(dx, r), 0).get("ok", false):
				wall = session.building_manager.add_building("wall", wall_near + Vector2i(dx, r), 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
	if wall != null:
		var beast: Dictionary = wild._add("deer", Vector2(wall.origin) + Vector2(0.5, 0.5))
		beast["wait"] = 0.0
		wild._wander(beast, 0.1)
		var cell := Vector2i(int(beast["pos"].x), int(beast["pos"].y))
		a.check(not session.grid.is_occupied(cell), "an animal under a new wall is moved out")
		var line_blocked: bool = not wild._clear_line(Vector2(wall.origin) + Vector2(-1.5, 0.5), Vector2(wall.origin) + Vector2(2.5, 0.5), "deer")
		a.check(line_blocked, "a straight path through a wall is not clear")
	# Pen animals must idle, not play their death clip ("eat" used to match "Death").
	var cow: Node3D = Models3D.prop_fit("Cow", 1.7)
	if cow != null:
		Models3D.play_any(cow, ["eat", "idle"])
		var cow_player: AnimationPlayer = Models3D._find_animation_player(cow)
		a.check(cow_player != null and not cow_player.current_animation.to_lower().contains("death"), "a pasture cow idles instead of playing death")
		cow.free()
	# leave the shared session as other tests expect it
	session.start_new_game(1)
