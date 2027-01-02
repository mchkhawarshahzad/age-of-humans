class_name BuildingIconStudio
extends Node

## Renders the build-menu icon of a building from its real 3D model: the model of the player's civilization, at the
## civilization's current age and the building's upgrade level, seen from one fixed camera angle with one light rig on a
## transparent background. Icons are cached by (building, civilization, stage, level) and are rendered one per frame in
## the background; `icon_ready` fires when a new one is available. Where nothing can be drawn (a headless run) the request
## stays empty and the caller keeps its fallback art.

signal icon_ready(key: String)

const SIZE: int = 160
## Angle of the icon camera: looking down at the building from the front-right, like the game camera.
const YAW_DEGREES: float = 35.0
const PITCH_DEGREES: float = -32.0
const CAMERA_DISTANCE: float = 24.0

var _viewport: SubViewport = null
var _camera: Camera3D = null
var _stage: Node3D = null
var _cache: Dictionary = {}
var _queue: Array[Dictionary] = []
var _queued_keys: Dictionary = {}
var _failed: Dictionary = {}
var _busy: bool = false
var available: bool = true


static func key_of(definition_id: String, civ: String, stage: int, level: int) -> String:
	return "%s|%s|%d|%d" % [definition_id, civ, stage, level]


func _ready() -> void:
	available = DisplayServer.get_name() != "headless"
	if not available:
		return
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(SIZE, SIZE)
	_viewport.transparent_bg = true
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	_stage = Node3D.new()
	_viewport.add_child(_stage)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.near = 0.5
	_camera.far = 120.0
	_viewport.add_child(_camera)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, -35.0, 0.0)
	sun.light_energy = 1.25
	sun.light_color = Color("#fff1d8")
	_viewport.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-25.0, 140.0, 0.0)
	fill.light_energy = 0.35
	fill.light_color = Color("#bcd0ff")
	_viewport.add_child(fill)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#d8dcee")
	environment.ambient_light_energy = 0.7
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	_viewport.add_child(world_environment)


## The icon if it is already drawn, otherwise null (and it is queued).
func request(definition_id: String, cells: Vector2i, civ: String, stage: int, level: int = 1) -> Texture2D:
	if not available:
		return null
	var key: String = key_of(definition_id, civ, stage, level)
	if _cache.has(key):
		return _cache[key] as Texture2D
	if _failed.has(key) or _queued_keys.has(key):
		return null
	_queued_keys[key] = true
	_queue.append({"key": key, "id": definition_id, "cells": cells, "civ": civ, "stage": stage, "level": level})
	if not _busy:
		_drain()
	return null


func cached(definition_id: String, civ: String, stage: int, level: int = 1) -> Texture2D:
	return _cache.get(key_of(definition_id, civ, stage, level)) as Texture2D


func _drain() -> void:
	_busy = true
	while not _queue.is_empty():
		var job: Dictionary = _queue.pop_front()
		var key: String = String(job["key"])
		_queued_keys.erase(key)
		var texture: Texture2D = await _render(job)
		if texture != null:
			_cache[key] = texture
			icon_ready.emit(key)
		else:
			_failed[key] = true
	_busy = false


func _render(job: Dictionary) -> Texture2D:
	if not is_inside_tree() or _viewport == null:
		return null
	var cells: Vector2i = job["cells"] as Vector2i
	var built: Dictionary = Models3D.build_building(String(job["id"]), cells, int(job["level"]), 0, true, -1, String(job["civ"]), int(job["stage"]))
	var model: Node3D = built.get("root") as Node3D
	if model == null:
		return null
	_stage.add_child(model)
	_show_detail_only(model)
	var bounds: AABB = _bounds_of(model)
	if bounds.size.length() < 0.01:
		model.queue_free()
		return null
	# Centre the model under the camera and size the orthographic view to its projected extent.
	var centre: Vector3 = bounds.get_center()
	var basis := Basis.from_euler(Vector3(deg_to_rad(PITCH_DEGREES), deg_to_rad(YAW_DEGREES), 0.0))
	_camera.transform = Transform3D(basis, centre + basis.z * CAMERA_DISTANCE)
	var extent: float = 0.0
	for corner: int in range(8):
		var point: Vector3 = bounds.get_endpoint(corner) - centre
		var local: Vector3 = basis.inverse() * point
		extent = maxf(extent, maxf(absf(local.x), absf(local.y)))
	_camera.size = maxf(2.0, extent * 2.0 * 1.12)
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image: Image = _viewport.get_texture().get_image()
	model.queue_free()
	if image == null or image.is_empty() or _is_blank(image):
		return null
	return ImageTexture.create_from_image(image)


## The game swaps a building's hand-modelled mesh for a light shell with distance. An icon always wants the detailed
## model: the shell (drawn only from far away) is hidden and the detailed mesh is shown at any range.
static func _show_detail_only(node: Node) -> void:
	if node is GeometryInstance3D:
		var geometry := node as GeometryInstance3D
		if geometry.visibility_range_begin > 0.0:
			geometry.visible = false
		else:
			geometry.visibility_range_end = 0.0
	for child: Node in node.get_children():
		_show_detail_only(child)


static func _bounds_of(node: Node) -> AABB:
	var result := AABB()
	var first: bool = true
	for found: Node in node.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := found as MeshInstance3D
		if mesh_instance.mesh == null or not mesh_instance.visible:
			continue
		var box: AABB = (mesh_instance.global_transform * mesh_instance.mesh.get_aabb()) if mesh_instance.is_inside_tree() else mesh_instance.mesh.get_aabb()
		if first:
			result = box
			first = false
		else:
			result = result.merge(box)
	return result


static func _is_blank(image: Image) -> bool:
	for y: int in range(0, image.get_height(), 8):
		for x: int in range(0, image.get_width(), 8):
			if image.get_pixel(x, y).a > 0.05:
				return false
	return true
