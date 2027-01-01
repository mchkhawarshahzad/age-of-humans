class_name SelectionController
extends Node

## Mouse selection and command dispatch. All coordinates are converted through
## CameraCoordinates, so every camera orientation uses the same logic.

const DRAG_THRESHOLD: float = 6.0

var camera_controller: CameraController = null
var grid: GridManager = null
var population_manager: PopulationManager = null
var building_manager: BuildingManager = null
var placement_manager: PlacementManager = null
var world_view: WorldView = null
var hud: HUD = null
var tool: int = GameEnums.Tool.SELECT
var selected_villagers: Array[int] = []
var selected_building_id: int = -1
## Every selected building (the one in `selected_building_id`, which the card shows, is first).
var selected_building_ids: Array[int] = []
var _drag_start: Vector2 = Vector2.ZERO
var _drag_current: Vector2 = Vector2.ZERO
var _dragging: bool = false
## While >= 0 the next ground click sets that building's rally point.
var rally_building_id: int = -1
var ship_system: ShipSystem = null


func setup(
	camera: CameraController,
	grid_manager: GridManager,
	population: PopulationManager,
	buildings: BuildingManager,
	placement: PlacementManager,
	view: WorldView,
	heads_up_display: HUD
) -> void:
	camera_controller = camera
	grid = grid_manager
	population_manager = population
	building_manager = buildings
	placement_manager = placement
	world_view = view
	hud = heads_up_display
	set_process_unhandled_input(true)
	EventBus.command_rally_mode.connect(func(building_id: int) -> void:
		rally_building_id = building_id
		EventBus.notify("Click the ground to set the rally point (Esc cancels).", GameEnums.NotificationKind.INFO))
	EventBus.command_cancel.connect(func() -> void: rally_building_id = -1)


var patrol_points: Array[Vector2] = []
var work_area_system: WorkAreaSystem = null
var _area_dragging: bool = false
var military_system: MilitarySystem = null


func set_tool(new_tool: int) -> void:
	if tool == GameEnums.Tool.PATROL and new_tool != GameEnums.Tool.PATROL:
		patrol_points.clear()
	tool = clampi(new_tool, GameEnums.Tool.SELECT, GameEnums.Tool.BANNER)
	if tool == GameEnums.Tool.PATROL:
		patrol_points.clear()
		EventBus.notify(Tx.t("Patrol: click each waypoint, then right-click to start (Esc cancels)."), GameEnums.NotificationKind.INFO)
	elif tool == GameEnums.Tool.ATTACK_MOVE:
		EventBus.notify(Tx.t("Attack-move: click where the soldiers should advance, fighting on the way."), GameEnums.NotificationKind.INFO)
	if tool == GameEnums.Tool.DEMOLISH:
		EventBus.notify(Tx.t("Demolish tool: click a building or drag over several to remove them (right-click or Esc to stop)."), GameEnums.NotificationKind.INFO)
	if tool != GameEnums.Tool.BUILD:
		placement_manager.cancel()
	EventBus.tool_changed.emit(tool)


func get_selected_villager_ids() -> Array[int]:
	return selected_villagers.duplicate()


func get_selected_building_id() -> int:
	return selected_building_id


func deselect_villager(villager_id: int) -> void:
	if selected_villagers.has(villager_id):
		selected_villagers.erase(villager_id)
		_publish_selection()


func select_villagers(ids: Array) -> void:
	selected_villagers = _empty_ids()
	for value: Variant in ids:
		selected_villagers.append(int(value))
	selected_building_id = -1
	_publish_selection()


func deselect_building() -> void:
	if selected_building_id >= 0:
		selected_building_id = -1
		_publish_selection()


func clear_selection() -> void:
	selected_villagers = _empty_ids()
	selected_building_id = -1
	_publish_selection()


func center_on_selection() -> void:
	if not selected_villagers.is_empty():
		var total := Vector2.ZERO
		var count: int = 0
		for villager_id: int in selected_villagers:
			var node: Villager = population_manager.get_villager_node(villager_id)
			if node != null:
				total += node.global_position
				count += 1
		if count > 0:
			camera_controller.center_on(total / float(count))
			return
	if selected_building_id >= 0:
		var instance: BuildingInstance = building_manager.get_instance(selected_building_id)
		if instance != null:
			var definition: BuildingDefinition = building_manager.get_definition(
				instance.definition_id
			)
			if definition != null:
				camera_controller.center_on(
					(
						grid.cell_to_world(instance.origin)
						+ Vector2(instance.get_footprint(definition)) * grid.cell_size * 0.5
					)
				)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		_handle_mouse_button(event as InputEventMouseButton)
	elif event is InputEventMouseMotion:
		_handle_mouse_motion(event as InputEventMouseMotion)


func _handle_mouse_button(event: InputEventMouseButton) -> void:
	if event.button_index == MOUSE_BUTTON_LEFT and _area_dragging and not event.pressed:
		_area_dragging = false
		work_area_system.end_drag()
		EventBus.work_areas_edited.emit()
		get_viewport().set_input_as_handled()
		return
	if event.button_index == MOUSE_BUTTON_LEFT and event.pressed and _try_begin_area_drag(event.position):
		get_viewport().set_input_as_handled()
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_drag_start = event.position
			_drag_current = event.position
			_dragging = true
			_double_click_pending = event.double_click
			if tool == GameEnums.Tool.BUILD and placement_manager.supports_line():
				placement_manager.begin_line(camera_controller.screen_to_world(event.position))
				_dragging = false
				hud.set_drag_rect(Rect2(), false)
				get_viewport().set_input_as_handled()
			elif tool == GameEnums.Tool.BUILD:
				var world_position: Vector2 = camera_controller.screen_to_world(event.position)
				placement_manager.set_hover_world(world_position)
				var result: Dictionary = placement_manager.try_place(selected_villagers.duplicate())
				_dragging = false
				hud.set_drag_rect(Rect2(), false)
				if bool(result.get("ok", false)) and not placement_manager.is_active():
					set_tool(GameEnums.Tool.SELECT)
				get_viewport().set_input_as_handled()
		elif placement_manager.line_active:
			placement_manager.update_line(camera_controller.screen_to_world(event.position))
			placement_manager.commit_line(selected_villagers.duplicate())
			_dragging = false
			hud.set_drag_rect(Rect2(), false)
			if not placement_manager.is_active():
				set_tool(GameEnums.Tool.SELECT)
			get_viewport().set_input_as_handled()
		elif not _dragging:
			# The press was taken by the interface (a command button, say): this release
			# must not select or deselect anything in the world.
			return
		else:
			_dragging = false
			hud.set_drag_rect(Rect2(), false)
			var drag_size: Vector2 = (event.position - _drag_start).abs()
			if tool == GameEnums.Tool.DEMOLISH:
				if drag_size.x >= DRAG_THRESHOLD or drag_size.y >= DRAG_THRESHOLD:
					EventBus.command_demolish_many.emit(buildings_in_rect(_rect_from_points(_drag_start, event.position)))
				else:
					var target: BuildingInstance = building_manager.get_at_cell(grid.clamp_cell(grid.world_to_cell(camera_controller.pick_world(event.position))))
					if target != null:
						EventBus.command_demolish_many.emit([target.id])
			elif drag_size.x >= DRAG_THRESHOLD or drag_size.y >= DRAG_THRESHOLD:
				_select_villagers_in_rect(
					_rect_from_points(_drag_start, event.position), event.shift_pressed
				)
			elif _double_click_pending and double_click_at(event.position, event.shift_pressed):
				pass
			else:
				_handle_single_click(event.position, event.shift_pressed)
			_double_click_pending = false
			get_viewport().set_input_as_handled()
		return
	if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		_dragging = false
		hud.set_drag_rect(Rect2(), false)
		if placement_manager.is_active():
			placement_manager.cancel()
			set_tool(GameEnums.Tool.SELECT)
		elif tool == GameEnums.Tool.AREA or tool == GameEnums.Tool.BANNER:
			set_tool(GameEnums.Tool.SELECT)
		elif tool == GameEnums.Tool.PATROL:
			if not patrol_points.is_empty() and not selected_villagers.is_empty():
				EventBus.command_patrol.emit(selected_villagers.duplicate(), patrol_points.duplicate())
			set_tool(GameEnums.Tool.SELECT)
		elif tool == GameEnums.Tool.ATTACK_MOVE:
			set_tool(GameEnums.Tool.SELECT)
		elif tool == GameEnums.Tool.DEMOLISH:
			# The demolish tool (and its cursor) stays until a right-click.
			set_tool(GameEnums.Tool.SELECT)
		elif selected_villagers.is_empty() and selected_building_id >= 0 and military_system != null and military_system.can_rally(selected_building_id):
			# Right-click on the ground with a garrison/barracks building selected sets its rally point.
			EventBus.command_rally_set.emit(selected_building_id, camera_controller.pick_world(event.position))
		elif selected_villagers.is_empty() and ship_system != null and ship_system.has_selection():
			EventBus.command_ship_move.emit(camera_controller.pick_world(event.position))
		elif not selected_villagers.is_empty():
			# GameSession resolves the target: build, work, gather or move.
			EventBus.command_smart.emit(camera_controller.pick_world(event.position))
			# A quick second right-click in nearly the same place makes the group run there.
			var now: int = Time.get_ticks_msec()
			if now - _last_right_click_ms <= DOUBLE_CLICK_MS and event.position.distance_to(_last_right_click_at) <= 24.0:
				_make_selected_run()
				_last_right_click_ms = 0
			else:
				_last_right_click_ms = now
				_last_right_click_at = event.position
		get_viewport().set_input_as_handled()


var _double_click_pending: bool = false

const DOUBLE_CLICK_MS: int = 450
var _last_right_click_ms: int = 0
var _last_right_click_at: Vector2 = Vector2.ZERO


## Selected units that are on the move break into a run.
func _make_selected_run() -> void:
	for id: int in selected_villagers:
		var node: Villager = population_manager.get_villager_node(id)
		if node != null and not node.path.is_empty():
			node.running = true


## A press on the selected work area's rim (resize) or open ground inside it (move) starts a drag.
func _try_begin_area_drag(screen_position: Vector2) -> bool:
	if work_area_system == null or work_area_system.selected_id < 0 or tool != GameEnums.Tool.SELECT:
		return false
	var world_position: Vector2 = camera_controller.pick_world(screen_position)
	var area: Dictionary = work_area_system.get_area(work_area_system.selected_id)
	if area.is_empty():
		return false
	if work_area_system.hit_mode(area, world_position) == "move":
		# Villagers and buildings inside the circle keep their own clicks.
		if population_manager.get_villager_at_world(world_position, 16.0 / maxf(0.5, camera_controller.zoom.x)) >= 0:
			return false
		if building_manager.get_at_cell(grid.clamp_cell(grid.world_to_cell(world_position))) != null:
			return false
	if not work_area_system.begin_drag(world_position):
		return false
	_area_dragging = true
	_dragging = false
	hud.set_drag_rect(Rect2(), false)
	return true


func _handle_mouse_motion(event: InputEventMouseMotion) -> void:
	if _area_dragging:
		work_area_system.drag_to(camera_controller.pick_world(event.position))
		return
	if placement_manager.line_active:
		placement_manager.update_line(camera_controller.screen_to_world(event.position))
	elif placement_manager.is_active():
		placement_manager.set_hover_world(camera_controller.screen_to_world(event.position))
	if _dragging:
		_drag_current = event.position
		hud.set_drag_rect(_rect_from_points(_drag_start, _drag_current), true)


func _handle_single_click(screen_position: Vector2, additive: bool) -> void:
	click_world(camera_controller.pick_world(screen_position), additive)


## A left click on the ground at `world_position`: selects whatever is there (villager, ship,
## building, animal, ore deposit, tree - in that order) or clears the selection.
func click_world(world_position: Vector2, additive: bool) -> void:
	var cell: Vector2i = grid.clamp_cell(grid.world_to_cell(world_position))
	if work_area_system != null and tool == GameEnums.Tool.SELECT:
		work_area_system.deselect()
	if rally_building_id >= 0:
		var target_building: int = rally_building_id
		rally_building_id = -1
		EventBus.command_rally_set.emit(target_building, grid.cell_to_world(cell))
		return
	if tool == GameEnums.Tool.MOVE and not selected_villagers.is_empty():
		population_manager.command_move(selected_villagers.duplicate(), world_position)
		return
	if tool == GameEnums.Tool.BANNER:
		EventBus.command_banner_click.emit(world_position)
		return
	if tool == GameEnums.Tool.AREA:
		EventBus.command_area_click.emit(world_position)
		return
	if tool == GameEnums.Tool.PATROL and not selected_villagers.is_empty():
		patrol_points.append(world_position)
		EventBus.destination_marked.emit(world_position, "patrol_point", {})
		return
	if tool == GameEnums.Tool.ATTACK_MOVE and not selected_villagers.is_empty():
		EventBus.command_attack_move.emit(selected_villagers.duplicate(), world_position)
		set_tool(GameEnums.Tool.SELECT)
		return
	if tool == GameEnums.Tool.GATHER and not selected_villagers.is_empty():
		population_manager.command_gather(selected_villagers.duplicate(), cell)
		return
	if tool == GameEnums.Tool.BUILD:
		return
	var villager_id: int = population_manager.get_villager_at_world(
		world_position, 16.0 / maxf(0.5, camera_controller.zoom.x)
	)
	if villager_id < 0 and ship_system != null:
		var ship: Vector2i = ship_system.ship_near(world_position, 30.0 / maxf(0.5, camera_controller.zoom.x))
		if ship.x >= 0:
			ship_system.select(ship.x, ship.y, additive)
			selected_villagers = _empty_ids()
			selected_building_id = ship.x
			EventBus.deposit_selected.emit(Vector2i(-1, -1))
			_publish_selection()
			return
	if ship_system != null:
		ship_system.selected = Vector2i(-1, -1)
	if villager_id >= 0:
		if additive:
			if not selected_villagers.has(villager_id):
				selected_villagers.append(villager_id)
		else:
			selected_villagers = _empty_ids()
			selected_villagers.append(villager_id)
		if not additive:
			selected_building_id = -1
		EventBus.deposit_selected.emit(Vector2i(-1, -1))
		_publish_selection()
		return
	var instance: BuildingInstance = building_manager.get_at_cell(cell)
	if instance != null:
		if not additive:
			selected_villagers = _empty_ids()
		selected_building_id = instance.id
		EventBus.deposit_selected.emit(Vector2i(-1, -1))
		_publish_selection()
		return
	var world_for_pick: WorldManager = building_manager.world_manager
	if world_for_pick != null and world_for_pick.wildlife != null:
		var animal_index: int = WorldObjectInfo.animal_near(world_for_pick.wildlife, grid, world_position)
		if animal_index >= 0:
			if not additive:
				selected_villagers = _empty_ids()
				selected_building_id = -1
				_publish_selection()
			EventBus.deposit_selected.emit(Vector2i(-1, -1))
			EventBus.tree_selected.emit(Vector2i(-1, -1))
			EventBus.animal_selected.emit(int(world_for_pick.wildlife.animals[animal_index]["id"]))
			return
	var deposit: ResourceNode = _deposit_near(world_position)
	if deposit == null and world_for_pick != null:
		var tree: ResourceNode = WorldObjectInfo.tree_near(world_for_pick, world_position)
		if tree != null:
			if not additive:
				selected_villagers = _empty_ids()
				selected_building_id = -1
				_publish_selection()
			EventBus.deposit_selected.emit(Vector2i(-1, -1))
			EventBus.animal_selected.emit(-1)
			EventBus.tree_selected.emit(tree.cell)
			return
	if deposit != null:
		if not additive:
			selected_villagers = _empty_ids()
			selected_building_id = -1
			_publish_selection()
		EventBus.deposit_selected.emit(deposit.cell)
		return
	if work_area_system != null and tool == GameEnums.Tool.SELECT and work_area_system.select_at(world_position):
		clear_selection()
		EventBus.work_areas_edited.emit()
		return
	if not additive:
		clear_selection()
	EventBus.deposit_selected.emit(Vector2i(-1, -1))
	EventBus.tree_selected.emit(Vector2i(-1, -1))
	EventBus.animal_selected.emit(-1)


## The live stone, iron or gold deposit under a click, if any.
func _deposit_near(world_position: Vector2) -> ResourceNode:
	var world: WorldManager = building_manager.world_manager
	if world == null:
		return null
	var centre: Vector2i = grid.world_to_cell(world_position)
	var best: ResourceNode = null
	var best_distance: float = grid.cell_size * 0.9
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var node: ResourceNode = world.get_stone_node(centre + Vector2i(dx, dy))
			if node == null or node.is_depleted():
				continue
			var distance: float = grid.cell_to_world(node.cell).distance_to(world_position)
			if distance < best_distance:
				best_distance = distance
				best = node
	return best


## Ids of the buildings whose centre lies inside a screen rectangle.
func buildings_in_rect(rect: Rect2) -> Array[int]:
	var found: Array[int] = []
	for instance: BuildingInstance in building_manager.get_all():
		var definition: BuildingDefinition = building_manager.get_definition(instance.definition_id)
		if definition == null:
			continue
		var centre: Vector2 = grid.cell_to_world_top_left(instance.origin) + Vector2(instance.get_footprint(definition)) * grid.cell_size * 0.5
		if rect.has_point(camera_controller.world_to_screen(centre)):
			found.append(instance.id)
	return found


## Which part of the screen counts as "in view" for the double-click selection.
func _view_rect() -> Rect2:
	return get_viewport().get_visible_rect()


func _in_view(world_position: Vector2) -> bool:
	return _view_rect().has_point(camera_controller.world_to_screen(world_position))


## Double-click: selects every one of your own units of the same type (or buildings of the same type)
## that is in the visible part of the map. Returns false when the click was not on one of your own.
## `additive` (shift) keeps what was already selected.
func double_click_at(screen_position: Vector2, additive: bool = false) -> bool:
	var world_position: Vector2 = camera_controller.pick_world(screen_position)
	var villager_id: int = population_manager.get_villager_at_world(world_position, 16.0 / maxf(0.5, camera_controller.zoom.x))
	if villager_id >= 0:
		return select_same_unit_type(villager_id, additive)
	if ship_system != null:
		var ship: Vector2i = ship_system.ship_near(world_position, 30.0 / maxf(0.5, camera_controller.zoom.x))
		if ship.x >= 0:
			# Every ship of the same kind in the visible part of the map.
			var top_left: Vector2 = camera_controller.pick_world(Vector2.ZERO)
			var bottom_right: Vector2 = camera_controller.pick_world(get_viewport().get_visible_rect().size)
			var view_box: Rect2 = Rect2(top_left, Vector2.ZERO).expand(bottom_right).expand(camera_controller.pick_world(Vector2(get_viewport().get_visible_rect().size.x, 0.0))).expand(camera_controller.pick_world(Vector2(0.0, get_viewport().get_visible_rect().size.y)))
			ship_system.select_many(ship_system.same_kind_in_rect(ship, view_box), additive)
			if not additive:
				selected_villagers = _empty_ids()
			selected_building_id = ship.x
			EventBus.deposit_selected.emit(Vector2i(-1, -1))
			_publish_selection()
			return true
	var instance: BuildingInstance = building_manager.get_at_cell(grid.clamp_cell(grid.world_to_cell(world_position)))
	if instance != null:
		return select_same_building_type(instance.id, additive)
	return false


## The "type" two units must share to be picked together: a soldier's kind (archer, horseman...), or
## a civilian's trade and age group (woodcutters, farmers, children...).
func unit_type_key(villager_id: int) -> String:
	var data: VillagerData = population_manager.get_villager_data(villager_id)
	if data == null:
		return ""
	if military_system != null and military_system.is_soldier(villager_id):
		return "soldier:" + military_system.unit_type_of(villager_id)
	return "civil:%d:%s" % [data.life_stage, data.profession_id]


func select_same_unit_type(villager_id: int, additive: bool = false) -> bool:
	var key: String = unit_type_key(villager_id)
	if key == "":
		return false
	var found: Array[int] = []
	for node: Villager in population_manager.get_all_nodes():
		if node.data == null or not _in_view(node.global_position):
			continue
		if unit_type_key(node.data.id) == key:
			found.append(node.data.id)
	if not found.has(villager_id):
		found.append(villager_id)
	if additive:
		for id: int in selected_villagers:
			if not found.has(id):
				found.append(id)
	else:
		selected_building_id = -1
	selected_villagers = found
	_publish_selection()
	return true


func select_same_building_type(building_id: int, additive: bool = false) -> bool:
	var clicked: BuildingInstance = building_manager.get_instance(building_id)
	if clicked == null:
		return false
	var found: Array[int] = [clicked.id]
	for instance: BuildingInstance in building_manager.get_all():
		if instance.id == clicked.id or instance.definition_id != clicked.definition_id:
			continue
		var definition: BuildingDefinition = building_manager.get_definition(instance.definition_id)
		if definition == null:
			continue
		var centre: Vector2 = grid.cell_to_world_top_left(instance.origin) + Vector2(instance.get_footprint(definition)) * grid.cell_size * 0.5
		if _in_view(centre):
			found.append(instance.id)
	if not additive:
		selected_villagers = _empty_ids()
	selected_building_id = clicked.id
	selected_building_ids = found
	EventBus.deposit_selected.emit(Vector2i(-1, -1))
	_publish_selection()
	return true


## What is selected, by type: [{"label": "Archers", "count": 12}, ...] (units first, then buildings).
func selection_summary() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var counts: Dictionary = {}
	var order: Array[String] = []
	for id: int in selected_villagers:
		var key: String = unit_type_key(id)
		if key == "":
			continue
		if not counts.has(key):
			counts[key] = {"label": _unit_label(id), "count": 0}
			order.append(key)
		counts[key]["count"] = int(counts[key]["count"]) + 1
	for key: String in order:
		rows.append(counts[key])
	var building_counts: Dictionary = {}
	var building_order: Array[String] = []
	for id: int in selected_building_ids:
		var instance: BuildingInstance = building_manager.get_instance(id)
		if instance == null:
			continue
		if not building_counts.has(instance.definition_id):
			var definition: BuildingDefinition = building_manager.get_definition(instance.definition_id)
			building_counts[instance.definition_id] = {"label": definition.display_name if definition != null else instance.definition_id, "count": 0}
			building_order.append(instance.definition_id)
		building_counts[instance.definition_id]["count"] = int(building_counts[instance.definition_id]["count"]) + 1
	for key: String in building_order:
		rows.append(building_counts[key])
	return rows


func _unit_label(villager_id: int) -> String:
	if military_system != null and military_system.is_soldier(villager_id):
		return MilitarySystem.unit_type_label(military_system.unit_type_of(villager_id))
	var info: Dictionary = population_manager.get_villager_info(villager_id)
	return String(info.get("profession", "Villager"))


## "12 Archers" / "3 Houses, 2 Farms": the line the selection panel shows.
static func summary_text(rows: Array[Dictionary]) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for row: Dictionary in rows:
		parts.append("%d %s" % [int(row["count"]), String(row["label"])])
	return ", ".join(parts)


func _select_villagers_in_rect(rect: Rect2, additive: bool) -> void:
	# A box that holds ships and no people picks the ships.
	if ship_system != null:
		var boat_found: Array[Vector2i] = []
		for dock_key: Variant in ship_system.ships.keys():
			for index: int in range((ship_system.ships[dock_key] as Array).size()):
				if int(((ship_system.ships[dock_key] as Array)[index] as Dictionary)["away"]) > 0:
					continue
				if rect.has_point(camera_controller.world_to_screen(ship_system.position_of(int(dock_key), index))):
					boat_found.append(Vector2i(int(dock_key), index))
		var anyone: bool = false
		for node: Villager in population_manager.get_all_nodes():
			if node.data != null and rect.has_point(camera_controller.world_to_screen(node.global_position)):
				anyone = true
				break
		if not boat_found.is_empty() and not anyone:
			ship_system.select_many(boat_found, additive)
			if not additive:
				selected_villagers = _empty_ids()
			selected_building_id = boat_found[0].x
			EventBus.deposit_selected.emit(Vector2i(-1, -1))
			_publish_selection()
			return
	var found: Array[int] = []
	for node: Villager in population_manager.get_all_nodes():
		if node.data == null:
			continue
		if rect.has_point(camera_controller.world_to_screen(node.global_position)):
			found.append(node.data.id)
	if additive:
		for villager_id: int in found:
			if not selected_villagers.has(villager_id):
				selected_villagers.append(villager_id)
	else:
		selected_villagers = found
	selected_building_id = -1
	_publish_selection()


func _publish_selection() -> void:
	# Keep the list of buildings in step with the one the card shows.
	if selected_building_id < 0:
		selected_building_ids = []
	elif selected_building_ids.is_empty() or selected_building_ids[0] != selected_building_id:
		selected_building_ids = [selected_building_id]
	population_manager.set_selection(selected_villagers)
	if world_view != null:
		world_view.set_selected_building(selected_building_id)
		world_view.set_selected_buildings(selected_building_ids)
	EventBus.selection_changed.emit(selected_villagers.duplicate(), selected_building_id)
	EventBus.selection_set_changed.emit(selected_villagers.duplicate(), selected_building_ids.duplicate())


static func _empty_ids() -> Array[int]:
	var result: Array[int] = []
	return result


func _rect_from_points(a: Vector2, b: Vector2) -> Rect2:
	return Rect2(Vector2(minf(a.x, b.x), minf(a.y, b.y)), Vector2(absf(a.x - b.x), absf(a.y - b.y)))
