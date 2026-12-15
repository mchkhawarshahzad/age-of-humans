class_name Minimap
extends Control

## Placeholder strategic minimap. Terrain/resource positions come from a
## read-only world snapshot; it never mutates simulation state.

var world_manager: WorldManager = null
var grid: GridManager = null
var camera_controller: CameraController = null
var building_manager: BuildingManager = null
var season_tint: Color = Color.WHITE


func setup(
	world: WorldManager,
	grid_manager: GridManager,
	camera: CameraController,
	buildings: BuildingManager
) -> void:
	world_manager = world
	grid = grid_manager
	camera_controller = camera
	building_manager = buildings
	mouse_filter = Control.MOUSE_FILTER_STOP


func set_season_tint(tint: Color) -> void:
	season_tint = tint.lerp(Color.WHITE, 0.55)
	queue_redraw()


func refresh() -> void:
	queue_redraw()


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	draw_rect(rect, Color("#17130f"), true)
	draw_rect(rect, Color("#7c6240"), false, 2.0)
	if world_manager == null or grid == null:
		draw_string(
			ThemeDB.fallback_font,
			Vector2(8, 20),
			"Minimap",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			12,
			Color("#c8b68a")
		)
		return
	var map_rect := Rect2(Vector2(4, 4), size - Vector2(8, 8))
	draw_rect(map_rect, Color("#3f5c38").lerp(season_tint, 0.25), true)
	var scale: Vector2 = map_rect.size / Vector2(grid.size)
	for key: Variant in world_manager.trees.keys():
		var node: ResourceNode = world_manager.trees[key] as ResourceNode
		if node == null or node.is_depleted():
			continue
		var point: Vector2 = map_rect.position + Vector2(node.cell) * scale
		draw_rect(Rect2(point, Vector2(1.5, 1.5)), Color("#234d2a"))
	for key: Variant in world_manager.stones.keys():
		var node: ResourceNode = world_manager.stones[key] as ResourceNode
		if node == null or node.is_depleted():
			continue
		var point: Vector2 = map_rect.position + Vector2(node.cell) * scale
		draw_rect(Rect2(point, Vector2(1.5, 1.5)), Color("#8b8e86"))
	if building_manager != null:
		for instance: BuildingInstance in building_manager.get_all():
			var definition: BuildingDefinition = building_manager.get_definition(
				instance.definition_id
			)
			if definition == null:
				continue
			var footprint: Vector2i = instance.get_footprint(definition)
			var point: Vector2 = map_rect.position + Vector2(instance.origin) * scale
			var building_rect := Rect2(point, Vector2(footprint) * scale)
			draw_rect(
				building_rect,
				Color("#d7c28a") if instance.is_complete() else Color("#a47c4a"),
				true
			)
	if camera_controller != null:
		var viewport_size: Vector2 = (
			camera_controller.get_viewport_rect().size / maxf(0.1, camera_controller.zoom.x)
		)
		var top_left: Vector2 = camera_controller.position - viewport_size * 0.5
		var view_rect := Rect2(map_rect.position + top_left * scale, viewport_size * scale)
		draw_rect(view_rect, Color(0.95, 0.85, 0.55, 0.08), true)
		draw_rect(view_rect, Color("#e8cf86"), false, 1.0)
