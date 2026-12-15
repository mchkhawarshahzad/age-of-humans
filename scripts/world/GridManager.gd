class_name GridManager
extends RefCounted

## Logical grid, independent of camera rotation or rendering.
## Occupancy is derived from BuildingManager and is not serialized separately.

var size: Vector2i = Vector2i(128, 128)
var cell_size: float = 32.0
var _occupancy: Dictionary = {}


func setup(grid_size: Vector2i, new_cell_size: float) -> void:
	size = Vector2i(maxi(1, grid_size.x), maxi(1, grid_size.y))
	cell_size = maxf(1.0, new_cell_size)
	_occupancy.clear()


func is_inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < size.x and cell.y < size.y


func clamp_cell(cell: Vector2i) -> Vector2i:
	return Vector2i(clampi(cell.x, 0, size.x - 1), clampi(cell.y, 0, size.y - 1))


func index(cell: Vector2i) -> int:
	return cell.y * size.x + cell.x


func cell_from_index(index_value: int) -> Vector2i:
	if index_value < 0:
		return Vector2i.ZERO
	return Vector2i(index_value % size.x, int(index_value / size.x))


func world_to_cell(world_position: Vector2) -> Vector2i:
	return Vector2i(
		int(floor(world_position.x / cell_size)), int(floor(world_position.y / cell_size))
	)


func cell_to_world(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * cell_size


func cell_to_world_top_left(cell: Vector2i) -> Vector2:
	return Vector2(cell) * cell_size


func world_bounds() -> Rect2:
	return Rect2(Vector2.ZERO, Vector2(size) * cell_size)


func clamp_world(world_position: Vector2) -> Vector2:
	var bounds: Rect2 = world_bounds()
	var safe_end: Vector2 = bounds.end - Vector2(0.001, 0.001)
	return Vector2(
		clampf(world_position.x, bounds.position.x, safe_end.x),
		clampf(world_position.y, bounds.position.y, safe_end.y)
	)


func cell_key(cell: Vector2i) -> String:
	return "%d,%d" % [cell.x, cell.y]


func key_to_cell(key: String) -> Vector2i:
	var parts: PackedStringArray = key.split(",", false)
	if parts.size() != 2:
		return Vector2i(-1, -1)
	return Vector2i(int(parts[0]), int(parts[1]))


func is_occupied(cell: Vector2i) -> bool:
	return _occupancy.has(cell_key(cell))


func get_occupant(cell: Vector2i) -> int:
	return int(_occupancy.get(cell_key(cell), -1))


func set_occupant(cell: Vector2i, building_id: int) -> bool:
	if not is_inside(cell) or is_occupied(cell):
		return false
	_occupancy[cell_key(cell)] = building_id
	return true


func clear_occupant(cell: Vector2i, building_id: int) -> bool:
	var key: String = cell_key(cell)
	if int(_occupancy.get(key, -1)) != building_id:
		return false
	_occupancy.erase(key)
	return true


func are_cells_free(origin: Vector2i, footprint: Vector2i) -> bool:
	for y: int in range(footprint.y):
		for x: int in range(footprint.x):
			var cell := Vector2i(origin.x + x, origin.y + y)
			if not is_inside(cell) or is_occupied(cell):
				return false
	return true


func occupy_footprint(origin: Vector2i, footprint: Vector2i, building_id: int) -> bool:
	if not are_cells_free(origin, footprint):
		return false
	for y: int in range(footprint.y):
		for x: int in range(footprint.x):
			set_occupant(Vector2i(origin.x + x, origin.y + y), building_id)
	return true


func clear_footprint(origin: Vector2i, footprint: Vector2i, building_id: int) -> void:
	for y: int in range(footprint.y):
		for x: int in range(footprint.x):
			clear_occupant(Vector2i(origin.x + x, origin.y + y), building_id)


func get_nearest_free_cell(preferred: Vector2i, max_radius: int = 8) -> Vector2i:
	if is_inside(preferred) and not is_occupied(preferred):
		return preferred
	for radius: int in range(1, max_radius + 1):
		for y: int in range(-radius, radius + 1):
			for x: int in range(-radius, radius + 1):
				if maxi(absi(x), absi(y)) != radius:
					continue
				var candidate := Vector2i(preferred.x + x, preferred.y + y)
				if is_inside(candidate) and not is_occupied(candidate):
					return candidate
	return Vector2i(-1, -1)


func get_occupancy_snapshot() -> Dictionary:
	return _occupancy.duplicate(true)
