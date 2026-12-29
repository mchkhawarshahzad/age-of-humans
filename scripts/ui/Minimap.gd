class_name Minimap
extends Control

## Strategic minimap of the whole world. Terrain, water, forests and deposits come from a
## read-only world snapshot (painted once into a cached texture and repainted only when the
## world changes); buildings, villagers and enemies are drawn on top each refresh.
## It never mutates simulation state.

var world_manager: WorldManager = null
var grid: GridManager = null
var camera_controller: CameraController = null
var building_manager: BuildingManager = null
var season_tint: Color = Color.WHITE
var military_system: MilitarySystem = null
var fog: FogOfWar = null
var territory: TerritorySystem = null
var population_manager: PopulationManager = null
var _terrain_texture: ImageTexture = null
var _terrain_signature: String = ""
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
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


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
		var map_rect: Rect2 = minimap._map_rect()
		var view_rect: Rect2 = minimap._camera_view_rect(map_rect).intersection(map_rect)
		draw_rect(view_rect, Color(1.0, 0.95, 0.7, 0.10), true)
		draw_rect(view_rect, Color(0.0, 0.0, 0.0, 0.6), false, 3.0)
		draw_rect(view_rect, Color("#fff1b8"), false, 1.5)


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


## The map square (or rectangle) kept at the world's own proportions and centred in the control.
func _map_rect() -> Rect2:
	var avail := Rect2(Vector2(4, 4), size - Vector2(8, 8))
	if grid == null or avail.size.x <= 0.0 or avail.size.y <= 0.0:
		return avail
	var aspect: float = float(grid.size.x) / maxf(1.0, float(grid.size.y))
	var fitted := Vector2(avail.size.x, avail.size.x / aspect)
	if fitted.y > avail.size.y:
		fitted = Vector2(avail.size.y * aspect, avail.size.y)
	return Rect2(avail.position + (avail.size - fitted) * 0.5, fitted)


func _local_to_world(local_point: Vector2) -> Vector2:
	var map_rect: Rect2 = _map_rect()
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
	var map_rect: Rect2 = _map_rect()
	_ensure_terrain_texture()
	if _terrain_texture != null:
		draw_texture_rect(_terrain_texture, map_rect, false, season_tint.lerp(Color.WHITE, 0.6))
	var scale: Vector2 = map_rect.size / Vector2(grid.size)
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
			building_rect.size = Vector2(maxf(building_rect.size.x, 2.5), maxf(building_rect.size.y, 2.5))
			draw_rect(
				building_rect,
				Color("#f1deb0") if instance.is_complete() else Color("#b98a4e"),
				true
			)
			draw_rect(building_rect, Color("#2a1d0e"), false, 1.0)
	if territory != null and not territory.segments.is_empty():
		for segment: Variant in territory.segments:
			var pair: Array = segment as Array
			if pair.size() >= 2:
				draw_line(map_rect.position + (pair[0] as Vector2) * scale, map_rect.position + (pair[1] as Vector2) * scale, Color(0.98, 0.9, 0.45, 0.85), 1.0)
	if world_manager != null and world_manager.wildlife != null:
		for animal: Dictionary in world_manager.wildlife.animals:
			var spot_a: Vector2 = animal["pos"]
			draw_rect(Rect2(map_rect.position + spot_a * scale - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), Color("#d9a066"))
	if population_manager != null:
		for villager: Node in population_manager.get_all_nodes():
			var villager_node: Node2D = villager as Node2D
			if villager_node == null:
				continue
			var at: Vector2 = map_rect.position + Vector2(grid.world_to_cell(villager_node.position)) * scale
			draw_rect(Rect2(at - Vector2(1.5, 1.5), Vector2(3.0, 3.0)), Color("#7cc8ff"))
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
		draw_texture_rect(fog.texture, map_rect, false, Color(1, 1, 1, 0.4))


## Colour of each terrain type on the map, with a little per-cell variation so the land looks natural.
const TERRAIN_COLORS: Dictionary = {
	0: Color("#5f8a42"), 1: Color("#3e6b36"), 2: Color("#8d8a7e"), 3: Color("#3f78b0"),
	4: Color("#8aa648"), 5: Color("#8a8a58"), 6: Color("#4d7a6a"), 7: Color("#7a7468"),
}


func _ensure_terrain_texture() -> void:
	var signature: String = "%d:%d:%d:%d:%s:%d" % [world_manager.seed_value, world_manager.trees.size(), world_manager.stones.size(), grid.size.x * 1000 + grid.size.y, world_manager.map_type, world_manager.map_attempt]
	if signature == _terrain_signature and _terrain_texture != null:
		return
	_terrain_signature = signature
	var image := Image.create(grid.size.x, grid.size.y, false, Image.FORMAT_RGBA8)
	for y: int in range(grid.size.y):
		for x: int in range(grid.size.x):
			var kind: int = world_manager.get_terrain_value(Vector2i(x, y))
			var colour: Color = TERRAIN_COLORS.get(kind, TERRAIN_COLORS[0])
			var biome: int = world_manager.get_biome(Vector2i(x, y))
			if biome >= BiomeMap.DESERT and kind != GameEnums.Terrain.WATER:
				colour = BiomeMap.ground(biome, colour)
			var wobble: float = float((x * 73856093) ^ (y * 19349663)) / 4294967296.0
			wobble = fposmod(wobble * 977.0, 1.0)
			image.set_pixel(x, y, colour.lightened(0.07 * (wobble - 0.5) * 2.0))
	for key: Variant in world_manager.trees.keys():
		var tree_node: ResourceNode = world_manager.trees[key] as ResourceNode
		if tree_node != null and not tree_node.is_depleted() and grid.is_inside(tree_node.cell):
			image.set_pixelv(tree_node.cell, Color("#1f4a27"))
	for key: Variant in world_manager.stones.keys():
		var deposit: ResourceNode = world_manager.stones[key] as ResourceNode
		if deposit == null or deposit.is_depleted() or not grid.is_inside(deposit.cell):
			continue
		var dot: Color = Color("#b9bcb2")
		if deposit.resource_id == "iron":
			dot = Color("#d98b5a")
		elif deposit.resource_id == "gold":
			dot = Color("#ffd23a")
		image.set_pixelv(deposit.cell, dot)
	_terrain_texture = ImageTexture.create_from_image(image)


func _camera_view_rect(map_rect: Rect2) -> Rect2:
	var viewport_size: Vector2 = (
		camera_controller.get_viewport_rect().size / maxf(0.1, camera_controller.zoom.x)
	)
	if camera_controller.orientation % 2 != 0:
		viewport_size = Vector2(viewport_size.y, viewport_size.x)
	var world_scale: Vector2 = map_rect.size / grid.world_bounds().size
	var top_left: Vector2 = camera_controller.position - viewport_size * 0.5
	return Rect2(map_rect.position + top_left * world_scale, viewport_size * world_scale)
