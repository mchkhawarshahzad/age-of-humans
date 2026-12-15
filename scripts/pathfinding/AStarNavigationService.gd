class_name AStarNavigationService
extends NavigationService

## Initial pathfinding implementation using Godot 4 AStarGrid2D.
## Requests are rate-limited so a storm of commands cannot spam pathfinding.

const MAX_REQUESTS_PER_SECOND: int = 120

var grid: GridManager = null
var astar: AStarGrid2D = null
var _window_start_msec: int = 0
var _requests_in_window: int = 0
var _dirty: bool = false


func setup(grid_manager: GridManager) -> void:
	grid = grid_manager
	astar = AStarGrid2D.new()
	astar.region = Rect2i(Vector2i.ZERO, grid.size)
	astar.cell_size = Vector2(grid.cell_size, grid.cell_size)
	astar.offset = Vector2(grid.cell_size * 0.5, grid.cell_size * 0.5)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.update()
	_dirty = false
	_window_start_msec = Time.get_ticks_msec()
	_requests_in_window = 0


func set_solid(cell: Vector2i, solid: bool) -> void:
	if grid == null or astar == null or not grid.is_inside(cell):
		return
	astar.set_point_solid(cell, solid)
	_dirty = true


func mark_footprint(origin: Vector2i, footprint: Vector2i, solid: bool) -> void:
	for y: int in range(footprint.y):
		for x: int in range(footprint.x):
			set_solid(Vector2i(origin.x + x, origin.y + y), solid)


func is_walkable_cell(cell: Vector2i) -> bool:
	if grid == null or astar == null or not grid.is_inside(cell):
		return false
	if grid.is_occupied(cell):
		return false
	return not astar.is_point_solid(cell)


func world_to_cell(world_position: Vector2) -> Vector2i:
	if grid == null:
		return Vector2i.ZERO
	return grid.world_to_cell(world_position)


func cell_to_world(cell: Vector2i) -> Vector2:
	if grid == null:
		return Vector2.ZERO
	return grid.cell_to_world(cell)


func get_nearest_walkable_cell(preferred: Vector2i) -> Vector2i:
	if grid == null:
		return Vector2i(-1, -1)
	var start: Vector2i = grid.clamp_cell(preferred)
	if is_walkable_cell(start):
		return start
	for radius: int in range(1, 13):
		for y: int in range(-radius, radius + 1):
			for x: int in range(-radius, radius + 1):
				if maxi(absi(x), absi(y)) != radius:
					continue
				var candidate := Vector2i(start.x + x, start.y + y)
				if is_walkable_cell(candidate):
					return candidate
	return Vector2i(-1, -1)


func get_nearest_walkable_world(preferred_world: Vector2) -> Vector2:
	var cell: Vector2i = get_nearest_walkable_cell(world_to_cell(preferred_world))
	if cell.x < 0:
		return grid.clamp_world(preferred_world)
	return cell_to_world(cell)


func find_path(from_world: Vector2, to_world: Vector2) -> PackedVector2Array:
	if not _consume_request_slot():
		return PackedVector2Array()
	if _dirty:
		astar.update()
		_dirty = false
	var from_cell: Vector2i = get_nearest_walkable_cell(world_to_cell(from_world))
	var to_cell: Vector2i = get_nearest_walkable_cell(world_to_cell(to_world))
	if from_cell.x < 0 or to_cell.x < 0:
		return PackedVector2Array()
	var points: PackedVector2Array = astar.get_point_path(from_cell, to_cell, true)
	if points.is_empty():
		return PackedVector2Array()
	# AStar can return a partial path when the goal is unreachable. Never
	# replace its last reachable waypoint with a point across an obstacle.
	var clamped_destination: Vector2 = grid.clamp_world(to_world)
	if (
		grid.world_to_cell(points[points.size() - 1]) == to_cell
		and grid.world_to_cell(clamped_destination) == to_cell
		and is_walkable_world(clamped_destination)
	):
		points[points.size() - 1] = clamped_destination
	return points


func can_request_path() -> bool:
	_refresh_request_window()
	return _requests_in_window < MAX_REQUESTS_PER_SECOND


func _refresh_request_window() -> void:
	var now: int = Time.get_ticks_msec()
	if now - _window_start_msec >= 1000:
		_window_start_msec = now
		_requests_in_window = 0


func _consume_request_slot() -> bool:
	if not can_request_path():
		return false
	_requests_in_window += 1
	return true
