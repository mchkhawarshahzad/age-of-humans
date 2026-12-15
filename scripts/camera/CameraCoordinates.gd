class_name CameraCoordinates
extends RefCounted

## Pure coordinate math for a four-orientation RTS camera.
## Logical world coordinates never change when the camera rotates.

const ORIENTATION_COUNT: int = 4


static func normalize_orientation(orientation: int) -> int:
	return ((orientation % ORIENTATION_COUNT) + ORIENTATION_COUNT) % ORIENTATION_COUNT


static func orientation_to_radians(orientation: int) -> float:
	return float(normalize_orientation(orientation)) * PI * 0.5


static func screen_direction_to_world_direction(
	screen_direction: Vector2, orientation: int
) -> Vector2:
	return screen_direction.rotated(orientation_to_radians(orientation))


static func world_to_screen(world_position: Vector2, camera: Camera2D) -> Vector2:
	if camera == null or not camera.is_inside_tree():
		return world_position
	return camera.get_canvas_transform() * world_position


static func screen_to_world(screen_position: Vector2, camera: Camera2D) -> Vector2:
	if camera == null or not camera.is_inside_tree():
		return screen_position
	return camera.get_canvas_transform().affine_inverse() * screen_position


static func screen_rect_contains_world_point(
	screen_rect: Rect2, world_position: Vector2, camera: Camera2D
) -> bool:
	return screen_rect.has_point(world_to_screen(world_position, camera))


static func world_to_cell(world_position: Vector2, grid: GridManager) -> Vector2i:
	return grid.world_to_cell(world_position)


static func cell_to_world(cell: Vector2i, grid: GridManager) -> Vector2:
	return grid.cell_to_world(cell)


static func snapped_world_position(world_position: Vector2, grid: GridManager) -> Vector2:
	return grid.cell_to_world(grid.clamp_cell(grid.world_to_cell(world_position)))
