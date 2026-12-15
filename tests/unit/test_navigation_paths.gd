extends RefCounted


func run(a: TestAssertions) -> void:
	a.section("AStar complete and partial path safety")
	var grid := GridManager.new()
	grid.setup(Vector2i(9, 7), 32.0)
	var navigation := AStarNavigationService.new()
	navigation.setup(grid)
	var start: Vector2 = grid.cell_to_world(Vector2i(1, 3))
	var destination: Vector2 = grid.cell_to_world(Vector2i(7, 3)) + Vector2(5.0, -4.0)
	for y: int in range(grid.size.y):
		navigation.set_solid(Vector2i(4, y), true)
	var partial: PackedVector2Array = navigation.find_path(start, destination)
	a.check(not partial.is_empty(), "separated goal produces a partial path")
	if not partial.is_empty():
		var last_cell: Vector2i = grid.world_to_cell(partial[partial.size() - 1])
		a.check(last_cell.x < 4, "partial path ends on reachable side of wall")
		a.check(
			not partial[partial.size() - 1].is_equal_approx(destination),
			"partial path does not jump to unreachable destination"
		)
		var continuous: bool = true
		for i: int in range(1, partial.size()):
			var delta: Vector2i = (
				grid.world_to_cell(partial[i]) - grid.world_to_cell(partial[i - 1])
			)
			if absi(delta.x) > 1 or absi(delta.y) > 1:
				continuous = false
		a.check(continuous, "partial waypoints remain adjacent")

	navigation.set_solid(Vector2i(4, 3), false)
	var complete: PackedVector2Array = navigation.find_path(start, destination)
	a.check(not complete.is_empty(), "opening the wall makes the goal reachable")
	if not complete.is_empty():
		a.check(
			complete[complete.size() - 1].is_equal_approx(destination),
			"complete path preserves the precise clicked position"
		)

	var goal_cell: Vector2i = grid.world_to_cell(destination)
	navigation.set_solid(goal_cell, true)
	var nearest: Vector2i = navigation.get_nearest_walkable_cell(goal_cell)
	var adjusted: PackedVector2Array = navigation.find_path(start, destination)
	a.check(not adjusted.is_empty(), "blocked goal uses a nearby walkable cell")
	if not adjusted.is_empty():
		a.equal(
			grid.world_to_cell(adjusted[adjusted.size() - 1]),
			nearest,
			"blocked goal does not override adjusted endpoint"
		)
	for y: int in range(grid.size.y):
		for x: int in range(grid.size.x):
			navigation.set_solid(Vector2i(x, y), true)
	a.check(navigation.find_path(start, destination).is_empty(), "fully blocked map has no path")
