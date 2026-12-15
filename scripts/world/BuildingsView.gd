class_name BuildingsView
extends Node2D

## Batched presentation of building instances. Does not own gameplay state.

var grid: GridManager = null
var definitions: Dictionary = {}
var buildings: Array[BuildingInstance] = []
var selected_building_id: int = -1

# Cardinal bits are in world coordinates; camera rotation does not affect them.
const WALL_NORTH: int = 1
const WALL_EAST: int = 2
const WALL_SOUTH: int = 4
const WALL_WEST: int = 8
const WALL_ID: String = "wall"

# A presentation-only index, rebuilt from completed instances on each render.
var _completed_walls: Dictionary = {}


func setup(grid_manager: GridManager, building_definitions: Dictionary) -> void:
	grid = grid_manager
	definitions = building_definitions


func render(instances: Array[BuildingInstance]) -> void:
	buildings = instances
	_completed_walls.clear()
	for instance: BuildingInstance in buildings:
		if instance != null and instance.definition_id == WALL_ID and instance.is_complete():
			_completed_walls[instance.origin] = true
	queue_redraw()


func get_wall_connections(cell: Vector2i) -> int:
	if not _completed_walls.has(cell):
		return 0
	var mask: int = 0
	if _completed_walls.has(cell + Vector2i.UP):
		mask |= WALL_NORTH
	if _completed_walls.has(cell + Vector2i.RIGHT):
		mask |= WALL_EAST
	if _completed_walls.has(cell + Vector2i.DOWN):
		mask |= WALL_SOUTH
	if _completed_walls.has(cell + Vector2i.LEFT):
		mask |= WALL_WEST
	return mask


func set_selected(building_id: int) -> void:
	selected_building_id = building_id
	queue_redraw()


func _draw() -> void:
	if grid == null:
		return
	for instance: BuildingInstance in buildings:
		var definition: BuildingDefinition = (
			definitions.get(instance.definition_id, null) as BuildingDefinition
		)
		if definition == null:
			continue
		var footprint: Vector2i = instance.get_footprint(definition)
		var top_left: Vector2 = grid.cell_to_world_top_left(instance.origin)
		var rect := Rect2(top_left, Vector2(footprint) * grid.cell_size)
		var base_color: Color = _base_color(definition.category)
		if instance.state == GameEnums.BuildingState.UNDER_CONSTRUCTION:
			base_color = base_color.lerp(Color("#6b5940"), 0.45)
			draw_rect(rect, Color("#2d251b"), false, 2.0)
			draw_rect(rect.grow(-3.0), base_color)
			draw_rect(
				Rect2(
					rect.position + Vector2(4, rect.size.y - 8),
					Vector2((rect.size.x - 8) * instance.progress, 4)
				),
				Color("#d7b45a")
			)
			for i: int in range(3):
				var post := rect.position + Vector2(6 + i * (rect.size.x - 12) / 2.0, 6)
				draw_line(post, post + Vector2(0, rect.size.y - 12), Color("#4a3827"), 2.0)
		elif definition.id == WALL_ID and instance.is_complete():
			_draw_wall(rect, get_wall_connections(instance.origin))
		else:
			draw_rect(rect.grow(-2.0), Color("#241d16"), true)
			draw_rect(rect.grow(-4.0), base_color, true)
			draw_rect(rect.grow(-4.0), base_color.lightened(0.18), false, 2.0)
			var roof := Rect2(rect.position + Vector2(5, 5), Vector2(rect.size.x - 10, 8))
			draw_rect(roof, Color("#7b4b35"), true)
			if definition.id == "keep":
				draw_rect(
					Rect2(rect.position + rect.size * 0.35, rect.size * 0.3),
					Color("#c9b27a"),
					false,
					2.0
				)
		if instance.id == selected_building_id:
			draw_rect(rect.grow(3.0), Color("#f0d98a"), false, 2.0)


func _draw_wall(rect: Rect2, connections: int) -> void:
	# Draw a central stone pier and arms that meet at the tile boundary.
	# Only completed cardinal neighbors connect; unfinished sites remain distinct.
	var unit: float = minf(rect.size.x, rect.size.y)
	var half_width: float = unit * 0.28
	var center: Vector2 = rect.get_center()
	var stone := Color("#a69b83")
	var shade := Color("#554d41")
	var pier := Rect2(center - Vector2.ONE * half_width, Vector2.ONE * half_width * 2.0)
	var arms: Array[Rect2] = []
	if connections & WALL_NORTH:
		arms.append(
			Rect2(
				Vector2(center.x - half_width, rect.position.y),
				Vector2(half_width * 2.0, unit * 0.5)
			)
		)
	if connections & WALL_EAST:
		arms.append(
			Rect2(Vector2(center.x, center.y - half_width), Vector2(unit * 0.5, half_width * 2.0))
		)
	if connections & WALL_SOUTH:
		arms.append(
			Rect2(Vector2(center.x - half_width, center.y), Vector2(half_width * 2.0, unit * 0.5))
		)
	if connections & WALL_WEST:
		arms.append(
			Rect2(
				Vector2(rect.position.x, center.y - half_width),
				Vector2(unit * 0.5, half_width * 2.0)
			)
		)
	for arm: Rect2 in arms:
		draw_rect(arm, shade)
		draw_rect(arm.grow(-unit * 0.05), stone)
	# Extend the stone fill to the seam so adjacent segments do not leave gaps.
	var inner: float = half_width - unit * 0.05
	if connections & WALL_NORTH:
		draw_rect(
			Rect2(Vector2(center.x - inner, rect.position.y), Vector2(inner * 2.0, unit * 0.5)),
			stone
		)
	if connections & WALL_EAST:
		draw_rect(
			Rect2(Vector2(center.x, center.y - inner), Vector2(unit * 0.5, inner * 2.0)), stone
		)
	if connections & WALL_SOUTH:
		draw_rect(
			Rect2(Vector2(center.x - inner, center.y), Vector2(inner * 2.0, unit * 0.5)), stone
		)
	if connections & WALL_WEST:
		draw_rect(
			Rect2(Vector2(rect.position.x, center.y - inner), Vector2(unit * 0.5, inner * 2.0)),
			stone
		)
	draw_rect(pier, shade)
	draw_rect(pier.grow(-unit * 0.06), stone)
	draw_rect(pier.grow(-unit * 0.1), stone.lightened(0.16), false, 1.0)


func _base_color(category: String) -> Color:
	match category:
		"housing":
			return Color("#b99a6b")
		"production":
			return Color("#8c7a55")
		"storage":
			return Color("#9a8b67")
		"civic":
			return Color("#a8a08b")
		"agriculture":
			return Color("#8b9b55")
		_:
			return Color("#a08d6c")
