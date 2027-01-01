class_name PlacementManager
extends Node

## Player-facing building placement mode: preview, validation, rotation, commit.

signal status_changed

var building_manager: BuildingManager = null
var resource_manager: ResourceManager = null
var construction_manager: ConstructionManager = null
var grid: GridManager = null
var preview: PlacementPreview = null

var active_definition_id: String = ""
var rotation: int = 0
var hover_cell: Vector2i = Vector2i.ZERO
var valid: bool = false
var reason: String = ""
var reason_code: String = ""
var reason_params: Dictionary = {}
var _has_hover: bool = false
var footprint: Vector2i = Vector2i.ONE
var repeat_mode: bool = false
## Stronghold-style drag placement for walls: press, drag along a line, release.
var line_active: bool = false
var line_start: Vector2i = Vector2i.ZERO
var line_cells: Array[Vector2i] = []


func _ready() -> void:
	EventBus.resource_inventory_changed.connect(_on_inventory_changed)


func setup(
	buildings: BuildingManager,
	resources: ResourceManager,
	construction: ConstructionManager,
	grid_manager: GridManager,
	placement_preview: PlacementPreview
) -> void:
	building_manager = buildings
	resource_manager = resources
	construction_manager = construction
	grid = grid_manager
	preview = placement_preview


func begin(definition_id: String) -> bool:
	var definition: BuildingDefinition = building_manager.get_definition(definition_id)
	if definition == null or not definition.buildable:
		EventBus.notify("That building cannot be constructed.", GameEnums.NotificationKind.WARNING)
		return false
	active_definition_id = definition_id
	repeat_mode = false
	rotation = 0
	valid = false
	reason = "Move the cursor to choose a location."
	reason_code = "choose_location"
	reason_params = {}
	_has_hover = false
	footprint = definition.get_rotated_footprint(rotation)
	_update_preview()
	status_changed.emit()
	return true


func set_repeat_mode(enabled: bool) -> void:
	repeat_mode = enabled


func cancel() -> void:
	line_active = false
	line_cells.clear()
	active_definition_id = ""
	repeat_mode = false
	valid = false
	reason = ""
	reason_code = ""
	reason_params = {}
	_has_hover = false
	if preview != null:
		preview.set_preview(false, Vector2i.ZERO, Vector2i.ONE, false)
	status_changed.emit()


func is_active() -> bool:
	return not active_definition_id.is_empty()


func rotate() -> void:
	if not is_active():
		return
	rotation = (rotation + 1) % 4
	var definition: BuildingDefinition = building_manager.get_definition(active_definition_id)
	footprint = definition.get_rotated_footprint(rotation) if definition != null else Vector2i.ONE
	if _has_hover:
		_validate()
	_update_preview()
	status_changed.emit()


func set_hover_world(world_position: Vector2) -> void:
	if not is_active():
		return
	hover_cell = grid.clamp_cell(grid.world_to_cell(world_position))
	_has_hover = true
	_validate()
	_update_preview()
	status_changed.emit()


func _validate() -> void:
	var result: Dictionary = building_manager.validate_placement(
		active_definition_id, hover_cell, rotation
	)
	if bool(result.get("ok", false)):
		var slope: Dictionary = building_manager.slope_check(active_definition_id, hover_cell, rotation)
		if not bool(slope["ok"]):
			result = {"ok": false, "reason": slope["reason"], "reason_code": slope["reason_code"], "footprint": result.get("footprint", Vector2i.ONE)}
	valid = bool(result.get("ok", false))
	var definition: BuildingDefinition = building_manager.get_definition(active_definition_id)
	var expected_footprint: Vector2i = (
		definition.get_rotated_footprint(rotation) if definition != null else Vector2i.ONE
	)
	footprint = result.get("footprint", expected_footprint)
	reason = String(result.get("reason", ""))
	reason_code = String(result.get("reason_code", ""))
	reason_params = (result.get("reason_params", {}) as Dictionary).duplicate(true)
	if valid:
		if definition != null and not resource_manager.can_afford(definition.costs):
			valid = false
			reason = resource_manager.shortfall_text(definition.costs)
			reason_code = "insufficient_resources"


func _on_inventory_changed(_snapshot: Variant) -> void:
	if is_active() and _has_hover:
		_validate()
		_update_preview()
		status_changed.emit()


func _update_preview() -> void:
	if preview == null:
		return
	var definition: BuildingDefinition = building_manager.get_definition(active_definition_id)
	var display_name: String = (
		definition.display_name if definition != null else active_definition_id
	)
	preview.set_preview(is_active(), hover_cell, footprint, valid, display_name)


func try_place(preferred_worker_ids: Array) -> Dictionary:
	if not is_active():
		return {"ok": false, "error": "No building selected.", "instance_id": -1}
	_has_hover = true
	_validate()
	_update_preview()
	status_changed.emit()
	if not valid:
		EventBus.placement_invalid.emit(reason)
		EventBus.notify(reason, GameEnums.NotificationKind.WARNING)
		return {"ok": false, "error": reason, "instance_id": -1}
	var result: Dictionary = construction_manager.place_building(
		active_definition_id, hover_cell, rotation, preferred_worker_ids
	)
	if bool(result.get("ok", false)):
		if repeat_mode and LINE_IDS.has(active_definition_id):
			_validate()
			_update_preview()
			status_changed.emit()
		else:
			cancel()
	return result


## Length and total price of the run being dragged out (valid segments only).
var line_valid_count: int = 0
## True when the run goes along x: a bridge deck is then turned a quarter so its rails stay beside the way.
var line_horizontal: bool = false
var line_cost: Dictionary = {}


## Pieces that are dragged out in a row.
const LINE_IDS: Array[String] = ["wall", "moat", "road", "bridge"]


## Longest bridge, in deck pieces beyond the one the player dragged to.
const MAX_BRIDGE_EXTRA_PIECES: int = 8


## True when the deck piece at `origin` would sit on water, so the span has to go on.
func _deck_over_water(origin: Vector2i, piece: Vector2i) -> bool:
	var world: WorldManager = building_manager.world_manager
	for y: int in range(piece.y):
		for x: int in range(piece.x):
			var cell := Vector2i(origin.x + x, origin.y + y)
			if not grid.is_inside(cell) or world.get_terrain_id(cell) != "water":
				return false
	return true


func _piece_size() -> Vector2i:
	var definition: BuildingDefinition = building_manager.get_definition(active_definition_id)
	return definition.footprint if definition != null else Vector2i.ONE


func supports_line() -> bool:
	return LINE_IDS.has(active_definition_id)


func begin_line(world_position: Vector2) -> void:
	if not supports_line():
		return
	line_active = true
	line_start = grid.clamp_cell(grid.world_to_cell(world_position))
	update_line(world_position)


## Straight, axis-aligned run of cells from the press point to the cursor.
func update_line(world_position: Vector2) -> void:
	if not line_active:
		return
	var cell: Vector2i = grid.clamp_cell(grid.world_to_cell(world_position))
	var end: Vector2i = cell
	if absi(cell.x - line_start.x) >= absi(cell.y - line_start.y):
		end = Vector2i(cell.x, line_start.y)
	else:
		end = Vector2i(line_start.x, cell.y)
	line_cells.clear()
	line_horizontal = end.y == line_start.y and end.x != line_start.x
	var delta: Vector2i = Vector2i(signi(end.x - line_start.x), signi(end.y - line_start.y))
	# A piece wider than one cell (a two-cell bridge deck) is laid end to end, so the run steps by its size.
	var piece: Vector2i = _piece_size()
	var stride: int = maxi(piece.x, piece.y)
	var count: int = (maxi(absi(end.x - line_start.x), absi(end.y - line_start.y)) + stride) / stride
	for i: int in range(count):
		line_cells.append(line_start + delta * i * stride)
	if active_definition_id == "bridge" and delta != Vector2i.ZERO:
		# The bridge reaches on by itself until it lands on the opposite bank (or gives up at the longest span).
		var extra: int = 0
		while extra < MAX_BRIDGE_EXTRA_PIECES:
			var ahead: Vector2i = line_cells[line_cells.size() - 1] + delta * stride
			if not _deck_over_water(ahead, piece):
				break
			line_cells.append(ahead)
			extra += 1
	var low := Vector2i(mini(line_start.x, end.x), mini(line_start.y, end.y))
	var high := Vector2i(maxi(line_start.x, end.x), maxi(line_start.y, end.y))
	if stride > 1:
		var last: Vector2i = line_cells[line_cells.size() - 1]
		low = Vector2i(mini(line_start.x, last.x), mini(line_start.y, last.y))
		high = Vector2i(maxi(line_start.x, last.x) + piece.x - 1, maxi(line_start.y, last.y) + piece.y - 1)
	hover_cell = low
	footprint = high - low + Vector2i.ONE
	_has_hover = true
	var definition: BuildingDefinition = building_manager.get_definition(active_definition_id)
	var valid_count: int = 0
	var first_bad: Dictionary = {}
	var previous_ok: bool = false
	for line_cell: Vector2i in line_cells:
		var check: Dictionary = building_manager.validate_placement(active_definition_id, line_cell, 0)
		# Each span of a bridge rests on the one before it, which is not built yet while it is only a preview.
		if active_definition_id == "bridge" and previous_ok and String(check.get("reason_code", "")) == "bridge_anchor":
			check = {"ok": true}
		previous_ok = bool(check.get("ok", false))
		if previous_ok:
			valid_count += 1
		elif first_bad.is_empty():
			first_bad = check
	var total_cost: Dictionary = {}
	if definition != null:
		for resource_id: Variant in definition.costs.keys():
			total_cost[resource_id] = int(definition.costs[resource_id]) * valid_count
	line_valid_count = valid_count
	line_cost = total_cost
	valid = valid_count > 0 and definition != null and resource_manager.can_afford(total_cost)
	if valid:
		reason = ""
		reason_code = ""
	elif valid_count > 0:
		reason = "Not enough resources for the whole run; it will be built as far as they last."
		reason_code = "line_cost"
		valid = true
	else:
		reason = String(first_bad.get("reason", "Cannot build a wall here."))
		reason_code = String(first_bad.get("reason_code", ""))
	_update_preview()
	status_changed.emit()


## Places every valid segment of the dragged line until resources run out.
func commit_line(preferred_worker_ids: Array) -> Dictionary:
	if not line_active:
		return {"ok": false, "placed": 0}
	var cells: Array[Vector2i] = line_cells.duplicate()
	var line_was_horizontal: bool = line_horizontal
	line_active = false
	line_cells.clear()
	var placed: int = 0
	var workers: Array = preferred_worker_ids
	var stopped_for_cost: bool = false
	for cell: Vector2i in cells:
		if not bool(building_manager.validate_placement(active_definition_id, cell, 0).get("ok", false)):
			continue
		var definition: BuildingDefinition = building_manager.get_definition(active_definition_id)
		if definition == null or not resource_manager.can_afford(definition.costs):
			stopped_for_cost = true
			break
		var result: Dictionary = construction_manager.place_building(active_definition_id, cell, 1 if (line_was_horizontal and active_definition_id == "bridge") else 0, workers)
		if bool(result.get("ok", false)):
			placed += 1
			workers = []
	if placed == 0:
		var message: String = Tx.t("Not enough resources for %s.") % _line_noun(true) if stopped_for_cost else Tx.t("Cannot build a %s here.") % _line_noun(false)
		EventBus.notify(message, GameEnums.NotificationKind.WARNING)
	elif stopped_for_cost:
		EventBus.notify(Tx.t("Placed %d %s segments; out of materials.") % [placed, _line_noun(false)], GameEnums.NotificationKind.WARNING)
	elif placed > 1:
		EventBus.notify(Tx.t("Placed %d %s segments.") % [placed, _line_noun(false)], GameEnums.NotificationKind.INFO)
	if repeat_mode:
		_validate()
		_update_preview()
		status_changed.emit()
	else:
		cancel()
	return {"ok": placed > 0, "placed": placed}


func _line_noun(plural: bool) -> String:
	var noun: String = Tx.t(active_definition_id) if active_definition_id in ["moat", "road", "bridge"] else Tx.t("wall")
	return noun + ("s" if plural else "")


func get_status() -> Dictionary:
	var definition: BuildingDefinition = building_manager.get_definition(active_definition_id)
	return {
		"active": is_active(),
		"definition_id": active_definition_id,
		"name": definition.display_name if definition != null else "",
		"rotation": rotation,
		"valid": valid,
		"reason": reason,
		"reason_code": reason_code,
		"reason_params": reason_params.duplicate(true),
		"cell": [hover_cell.x, hover_cell.y],
		"costs": definition.costs.duplicate(true) if definition != null else {},
		"line_length": line_valid_count if line_active else 0,
		"line_cost": line_cost.duplicate(true) if line_active else {},
	}
