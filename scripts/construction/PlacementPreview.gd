class_name PlacementPreview
extends Node2D

## World-space placement ghost. The logical grid is never modified by the preview.

var grid: GridManager = null
var active: bool = false
var origin: Vector2i = Vector2i.ZERO
var footprint: Vector2i = Vector2i.ONE
var valid: bool = false
var definition_name: String = ""


func setup(grid_manager: GridManager) -> void:
	grid = grid_manager


func set_preview(
	is_active: bool,
	new_origin: Vector2i,
	new_footprint: Vector2i,
	is_valid: bool,
	new_name: String = ""
) -> void:
	active = is_active
	origin = new_origin
	footprint = new_footprint
	valid = is_valid
	definition_name = new_name
	queue_redraw()


func _draw() -> void:
	if not active or grid == null:
		return
	var rect := Rect2(grid.cell_to_world_top_left(origin), Vector2(footprint) * grid.cell_size)
	var fill: Color = Color(0.35, 0.75, 0.35, 0.24) if valid else Color(0.85, 0.25, 0.20, 0.28)
	var outline: Color = Color("#8bd47c") if valid else Color("#e06a55")
	draw_rect(rect, fill)
	draw_rect(rect, outline, false, 2.0)
	for x: int in range(1, footprint.x):
		draw_line(
			rect.position + Vector2(x * grid.cell_size, 0),
			rect.position + Vector2(x * grid.cell_size, rect.size.y),
			outline,
			1.0
		)
	for y: int in range(1, footprint.y):
		draw_line(
			rect.position + Vector2(0, y * grid.cell_size),
			rect.position + Vector2(rect.size.x, y * grid.cell_size),
			outline,
			1.0
		)
