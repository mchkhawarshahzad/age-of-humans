class_name CameraController
extends Camera2D

## RTS camera: WASD/edge pan, discrete four-way rotation, zoom and limits.
## The HUD is a CanvasLayer and is therefore unaffected by this rotation.

var grid: GridManager = null
var config: ConfigRepository = null
var orientation: int = 0
var _last_scroll_usec: int = 0
var pan_speed: float = 480.0
var edge_scroll_speed: float = 420.0
var edge_margin: float = 14.0
var edge_scroll_enabled: bool = true
var zoom_min: float = 0.5
var zoom_max: float = 2.5
var zoom_step: float = 0.12
var limit_margin: float = 96.0
## While set, picking and projection use this 3D view instead of the 2D camera.
var view3d: World3DView = null


func setup(grid_manager: GridManager, game_config: ConfigRepository) -> void:
	grid = grid_manager
	config = game_config
	pan_speed = config.get_float("camera.pan_speed", 480.0)
	edge_scroll_speed = config.get_float("camera.edge_scroll_speed", 420.0)
	edge_margin = config.get_float("camera.edge_margin", 14.0)
	edge_scroll_enabled = config.get_bool("camera.edge_scroll_enabled", true)
	zoom_min = maxf(0.1, config.get_float("camera.zoom_min", 0.5))
	zoom_max = maxf(zoom_min + 0.1, config.get_float("camera.zoom_max", 2.5))
	zoom_step = maxf(0.01, config.get_float("camera.zoom_step", 0.12))
	limit_margin = config.get_float("camera.limit_margin", 96.0)
	var initial_zoom: float = clampf(
		config.get_float("camera.initial_zoom", 1.0), zoom_min, zoom_max
	)
	zoom = Vector2(initial_zoom, initial_zoom)
	enabled = true
	ignore_rotation = false
	_apply_limits()
	position = grid.cell_to_world(Vector2i(grid.size.x / 2, grid.size.y / 2))
	set_orientation(0, false)
	set_process(true)


func _apply_limits() -> void:
	if grid == null:
		return
	var bounds: Rect2 = grid.world_bounds().grow(limit_margin)
	limit_left = int(bounds.position.x)
	limit_top = int(bounds.position.y)
	limit_right = int(bounds.end.x)
	limit_bottom = int(bounds.end.y)


func _process(engine_delta: float) -> void:
	if grid == null:
		return
	# The engine clamps the frame step to 133 ms; on a slow machine that made scrolling crawl at a third of
	# its speed. Use the real time since the last frame (up to half a second) so the camera keeps its speed.
	var now: int = Time.get_ticks_usec()
	var delta: float = engine_delta
	if _last_scroll_usec > 0:
		delta = maxf(engine_delta, minf(float(now - _last_scroll_usec) / 1000000.0, 0.5))
	_last_scroll_usec = now
	if view3d != null:
		view3d.set_view(position, zoom.x, rotation)
	var held_turn: float = 0.0
	if Input.is_key_pressed(KEY_E):
		held_turn += 1.0
	if Input.is_key_pressed(KEY_Q):
		held_turn -= 1.0
	if held_turn != 0.0 and not Input.is_key_pressed(KEY_CTRL):
		turn_free(held_turn * KEY_TURN_SPEED * minf(delta, 0.1))
	var screen_direction := Vector2.ZERO
	var using_edge_scroll: bool = false
	if Input.is_key_pressed(KEY_W):
		screen_direction.y -= 1.0
	if Input.is_key_pressed(KEY_S):
		screen_direction.y += 1.0
	if Input.is_key_pressed(KEY_A):
		screen_direction.x -= 1.0
	if Input.is_key_pressed(KEY_D):
		screen_direction.x += 1.0
	if screen_direction == Vector2.ZERO and edge_scroll_enabled:
		screen_direction = _edge_direction()
		using_edge_scroll = screen_direction != Vector2.ZERO
	if screen_direction == Vector2.ZERO:
		return
	var world_direction: Vector2 = CameraCoordinates.screen_direction_to_world_direction(
		screen_direction.normalized(), orientation
	).rotated(rotation - CameraCoordinates.orientation_to_radians(orientation))
	var speed: float = edge_scroll_speed if using_edge_scroll else pan_speed
	position = _clamp_position(position + world_direction * speed * delta / maxf(0.1, zoom.x))


func _edge_direction() -> Vector2:
	var viewport: Viewport = get_viewport()
	if viewport == null or viewport.gui_get_hovered_control() != null:
		return Vector2.ZERO
	var mouse: Vector2 = viewport.get_mouse_position()
	var size: Vector2 = get_viewport_rect().size
	if mouse.x < 0.0 or mouse.y < 0.0 or mouse.x > size.x or mouse.y > size.y:
		return Vector2.ZERO
	var result := Vector2.ZERO
	if mouse.x <= edge_margin:
		result.x -= 1.0
	elif mouse.x >= size.x - edge_margin:
		result.x += 1.0
	if mouse.y <= edge_margin:
		result.y -= 1.0
	elif mouse.y >= size.y - edge_margin:
		result.y += 1.0
	return result


func _clamp_position(value: Vector2) -> Vector2:
	var bounds: Rect2 = grid.world_bounds().grow(limit_margin)
	var safe_end: Vector2 = bounds.end - Vector2(0.001, 0.001)
	return Vector2(
		clampf(value.x, bounds.position.x, safe_end.x),
		clampf(value.y, bounds.position.y, safe_end.y)
	)


func set_orientation(new_orientation: int, emit_event: bool = true) -> void:
	orientation = CameraCoordinates.normalize_orientation(new_orientation)
	rotation = CameraCoordinates.orientation_to_radians(orientation)
	if emit_event:
		EventBus.camera_orientation_changed.emit(orientation, rotation)


## Q/E: snap to the next quarter turn from wherever the free rotation is now.
func rotate_camera(direction: int) -> void:
	var quarter: float = PI * 0.5
	var current: int = roundi(rotation / quarter)
	var d: int = signi(direction)
	if absf(rotation - float(current) * quarter) > 0.01:
		# Between quarters: go to the next one in that direction.
		current = (floori(rotation / quarter) + 1) if d > 0 else ceili(rotation / quarter) - 1
		set_orientation(current)
	else:
		set_orientation(current + d)


## Smooth turning: rotates the view by any angle (radians; positive turns clockwise) and keeps `orientation` at the nearest quarter.
func turn_free(radians: float) -> void:
	if absf(radians) < 0.00001:
		return
	rotation = fposmod(rotation + radians, TAU)
	orientation = CameraCoordinates.normalize_orientation(roundi(rotation / (PI * 0.5)))
	EventBus.camera_orientation_changed.emit(orientation, rotation)
	if view3d != null:
		view3d.set_view(position, zoom.x, rotation)


## Turn speed of Q and E when held, in radians per second (about 75 degrees).
const KEY_TURN_SPEED: float = 1.3


## Kept for callers that turn by an angle: the view only ever stops at 0, 90, 180 or 270 degrees.
func turn_camera(radians: float) -> void:
	# No free rotation: any request turns to the neighbouring quarter in that direction.
	if absf(radians) > 0.0001:
		rotate_camera(1 if radians > 0.0 else -1)


func apply_zoom(direction: int, screen_position: Vector2) -> void:
	if direction == 0:
		return
	var before: Vector2 = screen_to_world(screen_position)
	var new_zoom: float = clampf(zoom.x + float(direction) * zoom_step, zoom_min, zoom_max)
	if is_equal_approx(new_zoom, zoom.x):
		return
	zoom = Vector2(new_zoom, new_zoom)
	var after: Vector2
	if view3d != null:
		after = view3d.ground_point_at(screen_position, position, new_zoom, rotation)
	else:
		after = screen_to_world(screen_position)
	position = _clamp_position(position + before - after)
	if view3d != null:
		view3d.set_view(position, zoom.x, rotation)


## Raises or lowers the viewing angle (degrees; positive looks more from above).
func tilt_camera(degrees: float) -> void:
	if view3d == null:
		return
	view3d.pitch_degrees = clampf(view3d.pitch_degrees + degrees, World3DView.PITCH_MIN, World3DView.PITCH_MAX)
	view3d.set_view(position, zoom.x, rotation)


func center_on(world_position: Vector2) -> void:
	position = _clamp_position(world_position)
	if view3d != null:
		view3d.set_view(position, zoom.x, rotation)


func screen_to_world(screen_position: Vector2) -> Vector2:
	if view3d != null:
		return view3d.ground_point(screen_position)
	return CameraCoordinates.screen_to_world(screen_position, self)


## Click target: roofs and standing people count in 3D, ground otherwise.
func pick_world(screen_position: Vector2) -> Vector2:
	if view3d != null:
		return view3d.pick_point(screen_position)
	return screen_to_world(screen_position)


func world_to_screen(world_position: Vector2) -> Vector2:
	if view3d != null:
		return view3d.to_screen(world_position)
	return CameraCoordinates.world_to_screen(world_position, self)


func get_state() -> Dictionary:
	return {
		"position": [position.x, position.y],
		"orientation": orientation,
		"rotation": rotation,
		"zoom": zoom.x,
	}


func serialize() -> Dictionary:
	return {
		"position": [position.x, position.y],
		"orientation": orientation,
		"rotation": rotation,
		"zoom": zoom.x,
	}


func restore(state: Dictionary) -> bool:
	if typeof(state) != TYPE_DICTIONARY:
		return false
	var raw_position: Variant = state.get("position", [0, 0])
	if typeof(raw_position) != TYPE_ARRAY:
		return false
	var items: Array = raw_position
	if items.size() < 2:
		return false
	var new_zoom: float = clampf(float(state.get("zoom", 1.0)), zoom_min, zoom_max)
	zoom = Vector2(new_zoom, new_zoom)
	position = _clamp_position(Vector2(float(items[0]), float(items[1])))
	set_orientation(int(state.get("orientation", 0)), true)
	if state.has("rotation"):
		rotation = fposmod(float(state["rotation"]), TAU)
	return true
