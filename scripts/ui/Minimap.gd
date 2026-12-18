class_name Minimap
extends Control

## Placeholder strategic minimap. Terrain/resource positions come from a
## read-only world snapshot; it never mutates simulation state.

var world_manager: WorldManager = null
var grid: GridManager = null
var camera_controller: CameraController = null
var building_manager: BuildingManager = null
var season_tint: Color = Color.WHITE
var military_system: MilitarySystem = null
var fog: FogOfWar = null
var _panning: bool = false
var _view_overlay: Control = null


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


func _ready() -> void:
	mouse_exited.connect(func() -> void: _panning = false)
	# The camera frame is drawn by a light overlay that redraws whenever the camera moves,
	# so the map follows the mouse-edge scroll even though the terrain layer is refreshed slowly.
	_view_overlay = _ViewOverlay.new()
	_view_overlay.name = "ViewOverlay"
	_view_overlay.minimap = self
	_view_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_view_overlay)


class _ViewOverlay:
	extends Control
	var minimap: Minimap = null
	var _last_state: Array = []

	func _process(_delta: float) -> void:
		if minimap == null or minimap.camera_controller == null:
			return
		var camera: CameraController = minimap.camera_controller
		var state: Array = [camera.position, camera.zoom, camera.orientation, size]
		if state != _last_state:
			_last_state = state
			queue_redraw()

	func _draw() -> void:
		if minimap == null or minimap.grid == null or minimap.camera_controller == null:
			return
		var map_rect := Rect2(Vector2(4, 4), size - Vector2(8, 8))
		var view_rect: Rect2 = minimap._camera_view_rect(map_rect)
		draw_rect(view_rect, Color(0.95, 0.85, 0.55, 0.08), true)
		draw_rect(view_rect, Color("#e8cf86"), false, 1.0)


func _gui_input(event: InputEvent) -> void:
	if grid == null or camera_controller == null:
		return
	if event is InputEventMouseButton:
		var button_event: InputEventMouseButton = event as InputEventMouseButton
		if button_event.button_index != MOUSE_BUTTON_LEFT:
			return
		_panning = button_event.pressed
		if button_event.pressed:
			EventBus.command_center_world.emit(_local_to_world(button_event.position))
		accept_event()
	elif event is InputEventMouseMotion and _panning:
		var motion_event: InputEventMouseMotion = event as InputEventMouseMotion
		EventBus.command_center_world.emit(_local_to_world(motion_event.position))
		accept_event()


func _local_to_world(local_point: Vector2) -> Vector2:
	var map_rect := Rect2(Vector2(4, 4), size - Vector2(8, 8))
	var safe_size := Vector2(maxf(1.0, map_rect.size.x), maxf(1.0, map_rect.size.y))
	var normalized: Vector2 = (local_point - map_rect.position) / safe_size
	normalized = Vector2(clampf(normalized.x, 0.0, 1.0), clampf(normalized.y, 0.0, 1.0))
	var world_size: Vector2 = grid.world_bounds().size
	return grid.clamp_world(Vector2(normalized.x * world_size.x, normalized.y * world_size.y))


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
		var dot: Color = Color("#8b8e86")
		if node.resource_id == "iron":
			dot = Color("#b5734a")
		elif node.resource_id == "gold":
			dot = Color("#f2c52e")
		draw_rect(Rect2(point, Vector2(2.0, 2.0)), dot)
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
	if military_system != null:
		for id: Variant in military_system.enemies.keys():
			var raider: Raider = military_system.enemies[id] as Raider
			if raider == null:
				continue
			if not raider.visible:
				continue
			var spot: Vector2 = map_rect.position + Vector2(grid.world_to_cell(raider.position)) * scale
			if raider.kind == "fort":
				draw_rect(Rect2(spot - Vector2(4.0, 4.0), Vector2(8.0, 8.0)), Color("#e0392d"))
				draw_rect(Rect2(spot - Vector2(4.0, 4.0), Vector2(8.0, 8.0)), Color("#ffe9a8"), false, 1.0)
				continue
			if raider.is_wall():
				continue
			if raider.is_structure():
				draw_rect(Rect2(spot - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), Color("#c9742c"))
				continue
			draw_rect(Rect2(spot - Vector2(1.5, 1.5), Vector2(3.5, 3.5)), Color("#e0392d"))
	if fog != null and fog.enabled and fog.texture != null:
		draw_texture_rect(fog.texture, map_rect, false)


func _camera_view_rect(map_rect: Rect2) -> Rect2:
	var viewport_size: Vector2 = (
		camera_controller.get_viewport_rect().size / maxf(0.1, camera_controller.zoom.x)
	)
	if camera_controller.orientation % 2 != 0:
		viewport_size = Vector2(viewport_size.y, viewport_size.x)
	var world_scale: Vector2 = map_rect.size / grid.world_bounds().size
	var top_left: Vector2 = camera_controller.position - viewport_size * 0.5
	return Rect2(map_rect.position + top_left * world_scale, viewport_size * world_scale)
