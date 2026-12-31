class_name InputRouter
extends Node

## Global keyboard and mouse-wheel bindings. Camera panning uses polled keys in
## CameraController; discrete actions are routed through EventBus commands.

var camera_controller: CameraController = null
## Optional (direction, screen position) -> bool: a feature that wants the wheel (work-area sizing).
var wheel_hook: Callable = Callable()
var placement_manager: PlacementManager = null
## Sideways middle-button drag accumulated towards the next quarter turn.
var _turn_drag: float = 0.0
const TURN_DRAG_PIXELS: float = 90.0


func setup(camera: CameraController, placement: PlacementManager) -> void:
	camera_controller = camera
	placement_manager = placement
	set_process_unhandled_input(true)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE):
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		# The view turns in quarter turns only (like Q and E): dragging sideways far enough is one turn.
		_turn_drag += motion.relative.x
		if absf(_turn_drag) >= TURN_DRAG_PIXELS:
			camera_controller.rotate_camera(-1 if _turn_drag > 0.0 else 1)
			_turn_drag = 0.0
		camera_controller.tilt_camera(-motion.relative.y * 0.2)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event as InputEventMouseButton
		if mouse_event.button_index == MOUSE_BUTTON_MIDDLE:
			_turn_drag = 0.0
		if not mouse_event.pressed:
			return
		if mouse_event.ctrl_pressed and (mouse_event.button_index == MOUSE_BUTTON_WHEEL_UP or mouse_event.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			camera_controller.tilt_camera(4.0 if mouse_event.button_index == MOUSE_BUTTON_WHEEL_UP else -4.0)
			get_viewport().set_input_as_handled()
			return
		var wheel_direction: int = 1 if mouse_event.button_index == MOUSE_BUTTON_WHEEL_UP else (-1 if mouse_event.button_index == MOUSE_BUTTON_WHEEL_DOWN else 0)
		if wheel_direction != 0 and wheel_hook.is_valid() and bool(wheel_hook.call(wheel_direction, mouse_event.position)):
			get_viewport().set_input_as_handled()
			return
		if mouse_event.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera_controller.apply_zoom(1, mouse_event.position)
			get_viewport().set_input_as_handled()
		elif mouse_event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera_controller.apply_zoom(-1, mouse_event.position)
			get_viewport().set_input_as_handled()
		return
	if not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	var code: int = key_event.keycode
	if key_event.ctrl_pressed:
		match code:
			KEY_S:
				EventBus.command_open_save_dialog.emit()
				get_viewport().set_input_as_handled()
				return
			KEY_L:
				EventBus.command_open_load_dialog.emit()
				get_viewport().set_input_as_handled()
				return
			KEY_N:
				EventBus.command_new_game.emit()
				get_viewport().set_input_as_handled()
				return
	if code == KEY_PAGEUP or code == KEY_PAGEDOWN:
		camera_controller.tilt_camera(5.0 if code == KEY_PAGEUP else -5.0)
		get_viewport().set_input_as_handled()
		return
	code = KeyBindings.resolve(code)
	if code < 0:
		return
	match code:
		KEY_E:
			EventBus.command_rotate_camera.emit(1)
		KEY_Q:
			EventBus.command_rotate_camera.emit(-1)
		KEY_C:
			EventBus.command_cycle_formation.emit()
		KEY_R:
			EventBus.command_rotate_building.emit()
		KEY_H:
			EventBus.command_toggle_help.emit()
		KEY_T:
			EventBus.command_toggle_research.emit()
		KEY_B:
			EventBus.command_toggle_trade.emit()
		KEY_N:
			EventBus.command_toggle_diplomacy.emit()
		KEY_ESCAPE:
			EventBus.command_cancel.emit()
		KEY_SPACE:
			EventBus.command_toggle_bottom_panel.emit()
		KEY_BACKSLASH:
			EventBus.command_center_selection.emit()
		KEY_K:
			EventBus.command_ring_bell.emit()
		KEY_G:
			EventBus.command_select_soldiers.emit()
		KEY_HOME:
			EventBus.command_center_keep.emit()
		KEY_Y:
			EventBus.command_toggle_alert_pause.emit()
		KEY_Z:
			EventBus.command_repair_all.emit()
		KEY_F:
			EventBus.command_hold_festival.emit()
		KEY_U:
			EventBus.command_toggle_auto_repair.emit()
		KEY_F5:
			EventBus.command_cycle_difficulty.emit()
		KEY_F6, KEY_F7, KEY_F8:
			EventBus.command_camera_bookmark.emit(code - KEY_F6, key_event.shift_pressed)
		KEY_V:
			EventBus.command_show_status.emit()
		KEY_O:
			EventBus.command_assault_rival.emit()
		KEY_I:
			EventBus.command_recall_soldiers.emit()
		KEY_BRACKETLEFT:
			EventBus.command_soldier_target.emit(-5)
		KEY_BRACKETRIGHT:
			EventBus.command_soldier_target.emit(5)
		KEY_L:
			EventBus.command_toggle_auto_bell.emit()
		KEY_J:
			EventBus.command_auto_staff.emit()
		KEY_PERIOD:
			EventBus.command_select_idle.emit()
		KEY_1:
			EventBus.command_tool_selected.emit(GameEnums.Tool.SELECT)
		KEY_2:
			EventBus.command_tool_selected.emit(GameEnums.Tool.MOVE)
		KEY_3:
			EventBus.command_tool_selected.emit(GameEnums.Tool.GATHER)
		KEY_4:
			EventBus.command_tool_selected.emit(GameEnums.Tool.BUILD)
		KEY_X, KEY_5:
			EventBus.command_tool_selected.emit(GameEnums.Tool.DEMOLISH)
		KEY_F1:
			EventBus.command_speed_selected.emit(1.0)
		KEY_F2:
			EventBus.command_speed_selected.emit(2.0)
		KEY_F4:
			EventBus.command_speed_selected.emit(4.0)
		KEY_0, KEY_P:
			EventBus.command_speed_selected.emit(0.0)
		_:
			return
	get_viewport().set_input_as_handled()
