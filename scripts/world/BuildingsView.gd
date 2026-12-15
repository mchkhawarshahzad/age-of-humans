class_name BuildingsView
extends Node2D

## Batched presentation of building instances. Does not own gameplay state.

var grid: GridManager = null
var definitions: Dictionary = {}
var buildings: Array[BuildingInstance] = []
var selected_building_id: int = -1


func setup(grid_manager: GridManager, building_definitions: Dictionary) -> void:
	grid = grid_manager
	definitions = building_definitions


func render(instances: Array[BuildingInstance]) -> void:
	buildings = instances
	queue_redraw()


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
