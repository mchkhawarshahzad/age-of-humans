class_name WorldBoundaryView
extends Node2D

## Draws map limits and a subtle logical grid. Coordinates stay world-fixed.

var grid: GridManager = null
var show_grid: bool = true


func setup(grid_manager: GridManager) -> void:
	grid = grid_manager


func _draw() -> void:
	if grid == null:
		return
	var bounds: Rect2 = grid.world_bounds()
	draw_rect(bounds, Color("#e0c98b"), false, 3.0)
	draw_rect(bounds.grow(3.0), Color(0.08, 0.07, 0.05, 0.55), false, 6.0)
	if not show_grid:
		return
	var step: int = 8
	for x: int in range(0, grid.size.x + 1, step):
		var world_x: float = float(x) * grid.cell_size
		draw_line(
			Vector2(world_x, 0), Vector2(world_x, bounds.size.y), Color(1.0, 1.0, 1.0, 0.035), 1.0
		)
	for y: int in range(0, grid.size.y + 1, step):
		var world_y: float = float(y) * grid.cell_size
		draw_line(
			Vector2(0, world_y), Vector2(bounds.size.x, world_y), Color(1.0, 1.0, 1.0, 0.035), 1.0
		)
