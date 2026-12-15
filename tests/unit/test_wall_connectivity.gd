class_name TestWallConnectivity
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Wall connectivity presentation")
	var view := BuildingsView.new()
	var definitions: Dictionary = {"wall": session.building_manager.get_definition("wall")}
	view.setup(session.grid, definitions)
	session.add_child(view)
	var center := Vector2i(10, 10)
	var middle: BuildingInstance = _building("wall", center, GameEnums.BuildingState.COMPLETE)
	var north: BuildingInstance = _building(
		"wall", center + Vector2i.UP, GameEnums.BuildingState.COMPLETE
	)
	var east: BuildingInstance = _building(
		"wall", center + Vector2i.RIGHT, GameEnums.BuildingState.COMPLETE
	)
	var south: BuildingInstance = _building(
		"wall", center + Vector2i.DOWN, GameEnums.BuildingState.COMPLETE
	)
	var west: BuildingInstance = _building(
		"wall", center + Vector2i.LEFT, GameEnums.BuildingState.COMPLETE
	)
	var diagonal: BuildingInstance = _building(
		"wall", center + Vector2i(1, 1), GameEnums.BuildingState.COMPLETE
	)
	var house: BuildingInstance = _building(
		"house", center + Vector2i.LEFT, GameEnums.BuildingState.COMPLETE
	)
	var building_site: BuildingInstance = _building(
		"wall", center + Vector2i.RIGHT, GameEnums.BuildingState.UNDER_CONSTRUCTION
	)
	var segments: Array[BuildingInstance] = [middle]
	view.render(segments)
	a.equal(view.get_wall_connections(center), 0, "isolated wall has no connections")
	a.equal(view.get_wall_connections(center + Vector2i.UP), 0, "empty cell has no connections")

	segments = [middle, diagonal, house, building_site]
	view.render(segments)
	a.equal(
		view.get_wall_connections(center),
		0,
		"diagonals, other buildings and unfinished walls do not connect"
	)
	a.equal(view.get_wall_connections(building_site.origin), 0, "unfinished segment has no mask")

	segments = [middle, north, east, south, west]
	view.render(segments)
	a.equal(view.get_wall_connections(center), 15, "all four cardinal connections form a junction")
	a.equal(
		view.get_wall_connections(north.origin),
		BuildingsView.WALL_SOUTH,
		"north connects back south"
	)
	a.equal(
		view.get_wall_connections(east.origin), BuildingsView.WALL_WEST, "east connects back west"
	)
	a.equal(
		view.get_wall_connections(south.origin),
		BuildingsView.WALL_NORTH,
		"south connects back north"
	)
	a.equal(
		view.get_wall_connections(west.origin), BuildingsView.WALL_EAST, "west connects back east"
	)

	var neighbors: Array[BuildingInstance] = [north, east, south, west]
	for mask: int in range(16):
		var arrangement: Array[BuildingInstance] = [middle]
		for direction: int in range(4):
			if (mask & (1 << direction)) != 0:
				arrangement.append(neighbors[direction])
		view.render(arrangement)
		a.equal(view.get_wall_connections(center), mask, "cardinal combination %d" % mask)

	segments = [east, middle, north]
	view.render(segments)
	a.equal(
		view.get_wall_connections(center),
		BuildingsView.WALL_NORTH | BuildingsView.WALL_EAST,
		"corner connections ignore input order"
	)
	a.equal(view.get_wall_connections(west.origin), 0, "render rebuild removes stale segments")

	var restored: Array[BuildingInstance] = []
	for instance: BuildingInstance in segments:
		restored.append(BuildingInstance.from_dictionary(instance.serialize()))
	view.render(restored)
	a.equal(
		view.get_wall_connections(center),
		BuildingsView.WALL_NORTH | BuildingsView.WALL_EAST,
		"serialized segments reconstruct connectivity"
	)
	segments.clear()
	view.render(segments)
	a.equal(view.get_wall_connections(center), 0, "empty render clears connectivity")

	# Exercise all draw branches in a real CanvasItem on the headless scene tree.
	var draw_segments: Array[BuildingInstance] = []
	var offsets: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
	for mask: int in range(16):
		var position := Vector2i((mask % 4) * 4 + 5, int(mask / 4) * 4 + 5)
		draw_segments.append(_building("wall", position, GameEnums.BuildingState.COMPLETE))
		for direction: int in range(4):
			if (mask & (1 << direction)) != 0:
				draw_segments.append(
					_building(
						"wall", position + offsets[direction], GameEnums.BuildingState.COMPLETE
					)
				)
	view.render(draw_segments)
	await session.get_tree().process_frame
	await session.get_tree().process_frame
	a.check(view.is_inside_tree(), "wall view is in the scene tree for draw smoke test")
	view.queue_free()


func _building(id: String, cell: Vector2i, state: int) -> BuildingInstance:
	var instance := BuildingInstance.new()
	instance.definition_id = id
	instance.origin = cell
	instance.state = state
	return instance
