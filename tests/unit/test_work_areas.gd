class_name TestWorkAreas
extends RefCounted
## Work areas can be selected, moved and resized directly on the map; their workers follow.


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Editable work areas")
	var areas: WorkAreaSystem = session.work_area_system
	var cell_size: float = session.grid.cell_size
	var centre: Vector2 = session.military_system.get_keep_position() + Vector2(8, 5) * cell_size
	var id: int = areas.add_area("forest", centre, 5.0)
	var area: Dictionary = areas.get_area(id)
	a.equal(areas.hit_mode(area, centre), "move", "the middle of an area moves it")
	a.equal(areas.hit_mode(area, centre + Vector2(5.0 * cell_size, 0)), "resize", "the rim resizes it")
	a.equal(areas.hit_mode(area, centre + Vector2(12.0 * cell_size, 0)), "", "outside is not part of the area")
	a.check(areas.select_at(centre + Vector2(cell_size, 0)), "a click inside selects the area")
	a.equal(areas.selected_id, id, "the clicked area is the selected one")
	# Drag the middle: the area follows the cursor, keeping the grab offset.
	a.check(areas.begin_drag(centre + Vector2(cell_size, 0)), "a press inside begins a move")
	areas.drag_to(centre + Vector2(cell_size, 0) + Vector2(3.0 * cell_size, 0))
	areas.end_drag()
	a.approx((areas.get_area(id)["center"] as Vector2).x, centre.x + 3.0 * cell_size, 0.5, "dragging moves the area")
	# Drag the rim: the radius follows, within the limits.
	var moved: Vector2 = areas.get_area(id)["center"]
	a.check(areas.begin_drag(moved + Vector2(5.0 * cell_size, 0)), "a press on the rim begins a resize")
	areas.drag_to(moved + Vector2(8.0 * cell_size, 0))
	a.approx(float(areas.get_area(id)["radius"]), 8.0, 0.01, "dragging the rim grows the radius")
	areas.drag_to(moved + Vector2(0.2 * cell_size, 0))
	a.approx(float(areas.get_area(id)["radius"]), WorkAreaSystem.MIN_RADIUS_CELLS, 0.01, "the radius never drops below the minimum")
	areas.drag_to(moved + Vector2(90.0 * cell_size, 0))
	a.approx(float(areas.get_area(id)["radius"]), WorkAreaSystem.MAX_RADIUS_CELLS, 0.01, "nor rises above the maximum")
	areas.end_drag()
	# A move onto water is refused.
	var water_cell: Vector2i = Vector2i(-1, -1)
	for y: int in range(0, session.grid.size.y):
		for x: int in range(0, session.grid.size.x):
			if not session.world_manager.is_walkable_terrain(Vector2i(x, y)):
				water_cell = Vector2i(x, y)
				break
		if water_cell.x >= 0:
			break
	if water_cell.x >= 0:
		var before: Vector2 = areas.get_area(id)["center"]
		areas.begin_drag(before)
		areas.drag_to(session.grid.cell_to_world(water_cell))
		a.equal(areas.get_area(id)["center"], before, "an area cannot be dragged onto water")
		a.check(not areas.drag_valid, "the drag reports the spot as invalid")
		areas.end_drag()
	areas.deselect()
	a.equal(areas.selected_id, -1, "deselecting clears the selection")
	a.check(not areas.select_at(centre + Vector2(60.0 * cell_size, 0)), "a click far away selects nothing")
	areas.remove_area(id)


## Children and elders are housed and counted but never put to work.
func test_children(a: TestAssertions, session: GameSession) -> void:
	a.section("Children are not workers")
	var population: PopulationManager = session.population_manager
	var ids: Array = population.villagers.keys()
	var kid: int = int(ids[0])
	var adult: int = int(ids[1])
	var kid_data: VillagerData = population.get_villager_data(kid)
	var saved_stage: int = kid_data.life_stage
	kid_data.life_stage = GameEnums.LifeStage.CHILD
	kid_data.workplace_id = -1
	a.check(not population.is_working_age(kid), "a child is not of working age")
	a.check(population.is_working_age(adult) or population.get_villager_data(adult).life_stage != GameEnums.LifeStage.ADULT, "adults are of working age")
	a.check(not population.get_idle_ids().has(kid), "a child is never in the idle workforce")
	a.check(not population.assign_workplace(kid, 1, "farmer"), "a child cannot be given a job")
	a.check(not population.assign_workplace(kid, -1, "soldier"), "a child cannot be made a soldier")
	var site: Vector2i = session.grid.world_to_cell(session.military_system.get_keep_position()) + Vector2i(14, 0)
	a.equal(population.command_mine([kid], site, "stone_miner"), 0, "a child cannot be sent to mine")
	var census: Dictionary = population.census(0)
	a.check(int(census["children"]) >= 1, "the census counts the child")
	a.equal(int(census["adults"]) + int(census["children"]) + int(census["elders"]), int(census["total"]), "adults, children and elders add up to the population")
	# Children play: after a pause they wander off near home instead of standing about.
	var kid_node: Villager = population.get_villager_node(kid)
	var life: DailyLifeSystem = session.daily_life
	kid_data.activity = GameEnums.Activity.IDLE
	life._next_play.erase(kid)
	var start: Vector2 = kid_node.global_position
	life._child_play(kid_data, kid_node, false)
	a.check(kid_data.activity == GameEnums.Activity.MOVING or not kid_node.path.is_empty(), "an idle child goes off to play")
	a.check(float(life._next_play.get(kid, 0.0)) > 0.0, "the next outing is scheduled")
	var first_outing: float = float(life._next_play[kid])
	life._child_play(kid_data, kid_node, false)
	a.equal(float(life._next_play[kid]), first_outing, "a child does not set off again before the pause is over")
	kid_data.life_stage = saved_stage
	kid_data.activity = GameEnums.Activity.IDLE
	kid_node.path = PackedVector2Array()
	population.cancel_tasks([kid])
