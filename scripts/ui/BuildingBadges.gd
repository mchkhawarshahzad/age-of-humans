class_name BuildingBadges
extends Control

## Screen-space badges above buildings: dots for villagers sheltering inside a
## keep or tower, and a warning sign on workplaces that are not producing (with
## the reason shown while the mouse is over it). Works in 2D and 3D because it
## projects through the camera controller.

const DOT_RADIUS: float = 3.5
const DOT_GAP: float = 9.0
const WARN_SIZE: float = 9.0
const REFRESH: float = 0.25

var camera_controller: CameraController = null
var grid: GridManager = null
var building_manager: BuildingManager = null
var workplace_system: WorkplaceSystem = null
var garrison_system: GarrisonSystem = null
var military_system: MilitarySystem = null
var population_manager: PopulationManager = null
var localization: LocalizationRepository = null
var _timer: float = 0.0
var _warnings: Array[Dictionary] = []  # {id, text}
var _hover_text: String = ""
var _hover_at: Vector2 = Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	if camera_controller == null or building_manager == null or not visible:
		return
	_timer -= delta
	if _timer <= 0.0:
		_timer = REFRESH
		_collect_warnings()
	queue_redraw()


func reason_text(reason: Dictionary) -> String:
	var kind: String = String(reason.get("kind", ""))
	match kind:
		"no_worker":
			return _tr("badge.no_worker", "No villager assigned: select the building and assign a worker.")
		"storage":
			return _tr("badge.storage", "Storage is full: nowhere to put the output.")
		"no_builder":
			return _tr("badge.no_builder", "No builder is working here: send a villager to build it.")
		"season":
			return _tr("badge.season", "Idle this season.")
		"missing":
			var names: PackedStringArray = PackedStringArray()
			for item: Variant in reason.get("items", []):
				names.append(_tr("resource." + String(item), String(item)))
			return _tr("badge.missing", "Missing ingredients: {items}").replace("{items}", ", ".join(names))
	return ""


func _tr(key: String, fallback: String) -> String:
	return localization.translate(key, fallback) if localization != null else fallback


func _collect_warnings() -> void:
	_warnings.clear()
	if population_manager != null:
		for site: BuildingInstance in building_manager.get_all():
			if (
				site.state == GameEnums.BuildingState.UNDER_CONSTRUCTION
				and population_manager.get_active_builder_count(site.id) <= 0
			):
				_warnings.append({"id": site.id, "text": reason_text({"kind": "no_builder"})})
	if workplace_system == null:
		return
	for instance: BuildingInstance in building_manager.get_all():
		if not instance.is_complete() or workplace_system.get_workplace(instance.id).is_empty():
			continue
		var text: String = reason_text(workplace_system.get_stop_reason(instance.id))
		if not text.is_empty():
			_warnings.append({"id": instance.id, "text": text})


func _top_of(instance: BuildingInstance) -> Vector2:
	var definition: BuildingDefinition = building_manager.get_definition(instance.definition_id)
	var size_px: Vector2 = Vector2(instance.get_footprint(definition)) * grid.cell_size
	var centre: Vector2 = grid.cell_to_world_top_left(instance.origin) + size_px * 0.5
	return camera_controller.world_to_screen(centre) + Vector2(0.0, -size_px.y * 0.5 * camera_controller.zoom.y - 26.0)


func _draw() -> void:
	if camera_controller == null or building_manager == null or grid == null:
		return
	var view: Rect2 = Rect2(Vector2(-40.0, -40.0), size.max(Vector2.ZERO) + Vector2(80.0, 80.0))
	_hover_text = ""
	var mouse: Vector2 = get_local_mouse_position()
	if garrison_system != null:
		for instance: BuildingInstance in building_manager.get_all():
			var count: int = garrison_system.count_in(instance.id)
			if count <= 0:
				continue
			var top: Vector2 = _top_of(instance)
			if not view.has_point(top):
				continue
			var cap: int = garrison_system.capacity_of(instance.id)
			var total: int = maxi(cap, count)
			var rows: int = 2 if total > 10 else 1
			var per_row: int = int(ceil(float(total) / float(rows)))
			for i: int in range(total):
				var row: int = i / per_row
				var col: int = i % per_row
				var x: float = top.x + (float(col) - float(per_row - 1) * 0.5) * DOT_GAP
				var spot := Vector2(x, top.y - float(row) * DOT_GAP)
				if i < count:
					draw_circle(spot, DOT_RADIUS + 1.0, Color(0.05, 0.1, 0.05, 0.9))
					draw_circle(spot, DOT_RADIUS, Color("#7be26a"))
				else:
					draw_arc(spot, DOT_RADIUS, 0.0, TAU, 12, Color(1, 1, 1, 0.35), 1.0)
	for warning: Dictionary in _warnings:
		var instance: BuildingInstance = building_manager.get_instance(int(warning["id"]))
		if instance == null:
			continue
		var top: Vector2 = _top_of(instance)
		if not view.has_point(top):
			continue
		_draw_warning(top)
		if mouse.distance_to(top) <= WARN_SIZE + 5.0:
			_hover_text = String(warning["text"])
			_hover_at = top
	if not _hover_text.is_empty():
		_draw_tooltip(_hover_text, _hover_at)
	_draw_enemy_arrows()


## Red arrows on the screen edge point at enemies that are out of view.
func _draw_enemy_arrows() -> void:
	if military_system == null or military_system.get_enemy_count() == 0:
		return
	var centre: Vector2 = size * 0.5
	if size.x < 400.0 or size.y < 400.0:
		return
	var inner: Rect2 = Rect2(Vector2(60.0, 90.0), (size - Vector2(120.0, 190.0)).max(Vector2(10.0, 10.0)))
	var drawn: Array[Vector2] = []
	for id: Variant in military_system.enemies.keys():
		var raider: Raider = military_system.enemies[id] as Raider
		if raider == null or raider.kind.begins_with("r_"):
			continue
		var screen: Vector2 = camera_controller.world_to_screen(raider.global_position)
		if inner.grow(60.0).has_point(screen):
			continue
		var direction: Vector2 = (screen - centre).normalized()
		var edge: Vector2 = centre + direction * 10000.0
		var t: float = minf(
			(inner.size.x * 0.5) / maxf(0.001, absf(direction.x)),
			(inner.size.y * 0.5) / maxf(0.001, absf(direction.y))
		)
		edge = centre + direction * t
		var too_close: bool = false
		for other: Vector2 in drawn:
			if other.distance_to(edge) < 26.0:
				too_close = true
				break
		if too_close:
			continue
		drawn.append(edge)
		var side: Vector2 = direction.orthogonal()
		var tip: Vector2 = edge + direction * 14.0
		var tri := PackedVector2Array([tip, edge + side * 9.0, edge - side * 9.0])
		draw_colored_polygon(tri, Color(0.85, 0.16, 0.14, 0.9))
		draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color("#2a0807"), 1.5)


func _draw_warning(at: Vector2) -> void:
	var tri := PackedVector2Array([
		at + Vector2(0.0, -WARN_SIZE), at + Vector2(WARN_SIZE, WARN_SIZE * 0.8),
		at + Vector2(-WARN_SIZE, WARN_SIZE * 0.8),
	])
	draw_colored_polygon(tri, Color("#f2b134"))
	draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color("#3a2606"), 1.6)
	draw_line(at + Vector2(0.0, -WARN_SIZE * 0.4), at + Vector2(0.0, WARN_SIZE * 0.25), Color("#3a2606"), 2.0)
	draw_circle(at + Vector2(0.0, WARN_SIZE * 0.52), 1.2, Color("#3a2606"))


func _draw_tooltip(text: String, at: Vector2) -> void:
	var font: Font = ThemeDB.fallback_font
	var font_size: int = 13
	var max_width: float = 260.0
	var measured: Vector2 = font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, max_width, font_size)
	var box := Rect2(at + Vector2(-measured.x * 0.5 - 8.0, -WARN_SIZE - measured.y - 22.0), measured + Vector2(16.0, 12.0))
	box.position.x = clampf(box.position.x, 4.0, maxf(4.0, size.x - box.size.x - 4.0))
	box.position.y = maxf(box.position.y, 4.0)
	draw_rect(box, Color(0.05, 0.1, 0.13, 0.95), true)
	draw_rect(box, Color("#c9a24a"), false, 1.5)
	draw_multiline_string(font, box.position + Vector2(8.0, 6.0 + font.get_ascent(font_size)), text, HORIZONTAL_ALIGNMENT_LEFT, max_width, font_size, -1, Color("#f1e7c8"))
