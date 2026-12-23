class_name FogOfWar
extends RefCounted
## Fog of war for the player: cells start unexplored, become explored (remembered)
## once a building or person has seen them, and are "visible" while one is near.
## Purely a view concern: nothing in the simulation depends on it.

const UNSEEN: int = 0
const EXPLORED: int = 1
const VISIBLE: int = 2
const UPDATE_SECONDS: float = 0.5
## Sight radius in cells.
const SIGHT_VILLAGER: int = 7
const SIGHT_SOLDIER: int = 9
const SIGHT_BUILDING: int = 6
const SIGHT_KEEP: int = 13
const SIGHT_TOWER: int = 14

var enabled: bool = true
## False for a computer lord's map of the world: no texture is kept.
var render: bool = true
var size: Vector2i = Vector2i(128, 128)
var cell_size: float = 32.0
var cells: PackedByteArray = PackedByteArray()
var texture: ImageTexture = null
var revision: int = 0
var _image: Image = null
var _clock: float = 99.0
var _disc_cache: Dictionary = {}


func setup(grid_size: Vector2i, new_cell_size: float) -> void:
	size = grid_size
	cell_size = new_cell_size
	reset()


func reset() -> void:
	cells = PackedByteArray()
	cells.resize(size.x * size.y)
	cells.fill(UNSEEN)
	_clock = 99.0
	revision += 1
	_refresh_texture()


func reveal_everything() -> void:
	cells.fill(VISIBLE)
	revision += 1
	_refresh_texture()


func set_enabled(on: bool) -> void:
	enabled = on
	revision += 1
	_refresh_texture()


## Every UPDATE_SECONDS the provider returns `sources`: an Array of [world_position: Vector2, radius_cells: int].
func tick(step: float, provider: Callable) -> bool:
	_clock += step
	if _clock < UPDATE_SECONDS:
		return false
	_clock = 0.0
	update(provider.call())
	return true


func update(sources: Array) -> void:
	for i: int in range(cells.size()):
		if cells[i] == VISIBLE:
			cells[i] = EXPLORED
	for source: Array in sources:
		_stamp(Vector2(source[0]), int(source[1]))
	revision += 1
	_refresh_texture()


## Marks a disc as explored (not currently visible): news of an enemy camp, a map from an ally.
func mark_explored(world_position: Vector2, radius: int) -> void:
	var centre := Vector2i(int(floor(world_position.x / cell_size)), int(floor(world_position.y / cell_size)))
	for offset: Vector2i in _disc(radius):
		var cell: Vector2i = centre + offset
		if cell.x < 0 or cell.y < 0 or cell.x >= size.x or cell.y >= size.y:
			continue
		if cells[cell.y * size.x + cell.x] == UNSEEN:
			cells[cell.y * size.x + cell.x] = EXPLORED
	revision += 1
	_refresh_texture()


func _stamp(world_position: Vector2, radius: int) -> void:
	var centre := Vector2i(int(floor(world_position.x / cell_size)), int(floor(world_position.y / cell_size)))
	for offset: Vector2i in _disc(radius):
		var cell: Vector2i = centre + offset
		if cell.x < 0 or cell.y < 0 or cell.x >= size.x or cell.y >= size.y:
			continue
		cells[cell.y * size.x + cell.x] = VISIBLE


func _disc(radius: int) -> Array[Vector2i]:
	if _disc_cache.has(radius):
		return _disc_cache[radius]
	var offsets: Array[Vector2i] = []
	for dy: int in range(-radius, radius + 1):
		for dx: int in range(-radius, radius + 1):
			if dx * dx + dy * dy <= radius * radius:
				offsets.append(Vector2i(dx, dy))
	_disc_cache[radius] = offsets
	return offsets


## Adds everything `other` has explored to this map. Returns how many cells were new.
func merge_explored(other: FogOfWar) -> int:
	if other == null or other.cells.size() != cells.size():
		return 0
	var added: int = 0
	for i: int in range(cells.size()):
		if cells[i] == UNSEEN and other.cells[i] != UNSEEN:
			cells[i] = EXPLORED
			added += 1
	if added > 0:
		revision += 1
		_refresh_texture()
	return added


func state_at(world_position: Vector2) -> int:
	if not enabled:
		return VISIBLE
	var cx: int = int(floor(world_position.x / cell_size))
	var cy: int = int(floor(world_position.y / cell_size))
	if cx < 0 or cy < 0 or cx >= size.x or cy >= size.y:
		return UNSEEN
	return cells[cy * size.x + cx]


func state_of_cell(cell: Vector2i) -> int:
	if not enabled:
		return VISIBLE
	if cell.x < 0 or cell.y < 0 or cell.x >= size.x or cell.y >= size.y:
		return UNSEEN
	return cells[cell.y * size.x + cell.x]


## Something standing here can be seen right now.
func is_visible_at(world_position: Vector2) -> bool:
	return state_at(world_position) == VISIBLE


## The ground here has been seen at some point (buildings stay remembered).
func is_explored_at(world_position: Vector2) -> bool:
	return state_at(world_position) != UNSEEN


func explored_count() -> int:
	var total: int = 0
	for value: int in cells:
		if value != UNSEEN:
			total += 1
	return total


func explored_fraction() -> float:
	return float(explored_count()) / float(maxi(1, cells.size()))


func _refresh_texture() -> void:
	if not render:
		return
	if _image == null or _image.get_size() != size:
		_image = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var shades: Array[Color] = [Color(0.03, 0.03, 0.04, 1.0), Color(0.03, 0.03, 0.04, 0.52), Color(0.0, 0.0, 0.0, 0.0)]
	for y: int in range(size.y):
		for x: int in range(size.x):
			var state: int = cells[y * size.x + x] if enabled else VISIBLE
			_image.set_pixel(x, y, shades[state])
	if texture == null:
		texture = ImageTexture.create_from_image(_image)
	else:
		texture.update(_image)


func serialize() -> Dictionary:
	# Only explored-or-not matters across saves.
	var packed: PackedByteArray = PackedByteArray()
	packed.resize(cells.size())
	for i: int in range(cells.size()):
		packed[i] = 1 if cells[i] != UNSEEN else 0
	return {"cells": Marshalls.raw_to_base64(packed), "enabled": enabled}


func restore(state: Dictionary) -> void:
	reset()
	enabled = bool(state.get("enabled", true))
	var packed: PackedByteArray = Marshalls.base64_to_raw(String(state.get("cells", "")))
	if packed.size() == cells.size():
		for i: int in range(cells.size()):
			cells[i] = EXPLORED if packed[i] != 0 else UNSEEN
	revision += 1
	_refresh_texture()
