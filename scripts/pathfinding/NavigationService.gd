class_name NavigationService
extends RefCounted

## Replaceable navigation interface. Economy and population systems depend only
## on this contract, never on AStarGrid2D directly.


func setup(_grid: GridManager) -> void:
	push_error("NavigationService.setup() is abstract; use a concrete implementation.")


func set_solid(_cell: Vector2i, _solid: bool) -> void:
	push_error("NavigationService.set_solid() is abstract; use a concrete implementation.")


func is_walkable_cell(_cell: Vector2i) -> bool:
	push_error("NavigationService.is_walkable_cell() is abstract; use a concrete implementation.")
	return false


func mark_footprint(origin: Vector2i, footprint: Vector2i, solid: bool) -> void:
	for y: int in range(footprint.y):
		for x: int in range(footprint.x):
			set_solid(Vector2i(origin.x + x, origin.y + y), solid)


func is_walkable_world(_world_position: Vector2) -> bool:
	return is_walkable_cell(world_to_cell(_world_position))


# A hint for retry scheduling; find_path remains the authority and consumes a slot.
# Unrestricted navigation implementations can use this default.
func can_request_path() -> bool:
	return true


func find_path(_from_world: Vector2, _to_world: Vector2) -> PackedVector2Array:
	push_error("NavigationService.find_path() is abstract; use a concrete implementation.")
	return PackedVector2Array()


func get_nearest_walkable_cell(_preferred: Vector2i) -> Vector2i:
	push_error(
		"NavigationService.get_nearest_walkable_cell() is abstract; use a concrete implementation."
	)
	return Vector2i(-1, -1)


func get_nearest_walkable_world(_preferred_world: Vector2) -> Vector2:
	return Vector2.ZERO


func world_to_cell(_world_position: Vector2) -> Vector2i:
	return Vector2i.ZERO


func cell_to_world(_cell: Vector2i) -> Vector2:
	return Vector2.ZERO
