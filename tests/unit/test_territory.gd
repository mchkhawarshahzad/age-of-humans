class_name TestTerritory
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Territory border")
	session.start_new_game(1)
	var territory: TerritorySystem = session.territory
	a.check(territory != null, "the session owns a territory system")
	if territory == null:
		return
	territory.mark_dirty()
	territory.update()
	var keep_cell: Vector2i = session.grid.world_to_cell(session.military_system.get_keep_position())
	a.check(not territory.claims.is_empty(), "the keep claims ground")
	a.check(territory.owns_cell(keep_cell), "the cell under the keep is inside the territory")
	a.check(not territory.owns_cell(keep_cell + Vector2i(60, 0)), "far ground is outside")
	a.check(territory.segments.size() > 20, "the border is a smooth contour of many segments")
	a.equal(TerritorySystem.radius_of("wall"), 0.0, "walls claim no ground")
	a.check(TerritorySystem.radius_of("keep") > TerritorySystem.radius_of("house"), "a keep claims more than a house")
	# a far tower extends the border; destroying it takes the extra ground away again
	var buildings: BuildingManager = session.building_manager
	var before: int = territory.claims.size()
	var tower: BuildingInstance = null
	for r: int in range(14, 22):
		for dx: int in range(-r, r + 1, 2):
			var cell: Vector2i = keep_cell + Vector2i(dx, r)
			if tower == null and buildings.validate_placement("tower", cell, 0).get("ok", false):
				tower = buildings.add_building("tower", cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
	if tower != null:
		territory.update()
		a.equal(territory.claims.size(), before + 1, "a finished tower adds a claim")
		var far: Vector2i = tower.origin + Vector2i(0, 6)
		a.check(territory.owns_cell(far), "ground beside the new tower is now inside the border")
		var version: int = territory.version
		buildings.remove_building(tower.id)
		territory.update()
		a.check(territory.version > version and territory.claims.size() == before, "destroying the tower shrinks the territory")
