class_name PlacementPreview
extends Node

## Placement ghost state (what is being placed, where, and whether it fits).
## World3DView draws the ghost; the logical grid is never modified by the preview.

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
