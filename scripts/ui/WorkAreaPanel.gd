class_name WorkAreaPanel
extends PanelContainer
## Work areas window: pick a kind to mark on the map, then tune each area (workers, radius,
## priority, enabled), move or delete it.

signal close_requested

var areas: WorkAreaSystem = null
var localization: LocalizationRepository = null
var _list: VBoxContainer = null
var _summary: Label = null
var selected_provider: Callable = Callable()  ## returns the selected villager ids


func setup(system: WorkAreaSystem, texts: LocalizationRepository) -> void:
	areas = system
	localization = texts
	name = "WorkAreaPanel"
	set_anchors_preset(Control.PRESET_CENTER)
	custom_minimum_size = Vector2(900, 420)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	add_theme_stylebox_override("panel", ThemeFactory.panel_style())
	mouse_filter = Control.MOUSE_FILTER_STOP
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	var head := HBoxContainer.new()
	column.add_child(head)
	var title := Label.new()
	title.text = _t("hud.areas.title", "Work areas")
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_font_override("font", ThemeFactory.serif_font())
	title.add_theme_color_override("font_color", ThemeFactory.GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close := Button.new()
	close.text = "X"
	close.focus_mode = Control.FOCUS_NONE
	close.custom_minimum_size = Vector2(34, 30)
	ThemeFactory.style_tile_button(close)
	close.pressed.connect(func() -> void: close_requested.emit())
	head.add_child(close)
	var hint := Label.new()
	hint.text = _t("hud.areas.hint", "Mark an area, and idle villagers go there to gather whatever the resource limits still want. Camps, quarries and lodges nearby make the work faster.")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 12)
	column.add_child(hint)
	var kinds := HFlowContainer.new()
	kinds.add_theme_constant_override("h_separation", 4)
	column.add_child(kinds)
	for kind: Variant in WorkAreaSystem.KINDS.keys():
		var button := Button.new()
		button.name = "Mark_" + String(kind)
		button.text = "+ " + _t("hud.areas.kind." + String(kind), String(WorkAreaSystem.KINDS[kind]["name"]))
		button.focus_mode = Control.FOCUS_NONE
		var kind_id: String = String(kind)
		button.pressed.connect(func() -> void: EventBus.command_area_place.emit(kind_id))
		kinds.add_child(button)
	_summary = Label.new()
	_summary.add_theme_font_size_override("font_size", 12)
	column.add_child(_summary)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 4)
	scroll.add_child(_list)
	refresh()


func _t(key: String, fallback: String) -> String:
	return localization.translate(key, fallback) if localization != null else fallback


func refresh() -> void:
	if areas == null or _list == null:
		return
	for child: Node in _list.get_children():
		child.queue_free()
	_summary.text = _t("hud.areas.count", "{n} areas marked").replace("{n}", str(areas.areas.size()))
	for area: Dictionary in areas.areas:
		_list.add_child(_row(area))
		var status: String = areas.status_of(area)
		if status != "" and status != "off":
			var note := Label.new()
			note.text = "    " + _t("hud.areas.status." + status, status)
			note.add_theme_font_size_override("font_size", 12)
			note.add_theme_color_override("font_color", Color("#e8a85a"))
			_list.add_child(note)


func _row(area: Dictionary) -> Control:
	var area_id: int = int(area["id"])
	var row := HBoxContainer.new()
	row.name = "Area_%d" % area_id
	row.add_theme_constant_override("separation", 6)
	var dot := ColorRect.new()
	dot.color = Color(String(WorkAreaSystem.KINDS[area["kind"]]["colour"]))
	dot.custom_minimum_size = Vector2(12, 12)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(dot)
	var label := Label.new()
	label.custom_minimum_size = Vector2(150, 0)
	label.text = "%s #%d  (%d/%d)" % [_t("hud.areas.kind." + String(area["kind"]), String(WorkAreaSystem.KINDS[area["kind"]]["name"])), area_id, areas.workers_in(area).size(), int(area["max_workers"])]
	row.add_child(label)
	var enabled := CheckBox.new()
	enabled.text = _t("hud.areas.on", "On")
	enabled.button_pressed = bool(area["enabled"])
	enabled.focus_mode = Control.FOCUS_NONE
	enabled.toggled.connect(func(on: bool) -> void: areas.set_enabled(area_id, on))
	row.add_child(enabled)
	row.add_child(_stepper(_t("hud.areas.workers", "Workers"), int(area["max_workers"]), func(value: int) -> void:
		areas.set_max_workers(area_id, value)
		refresh(), 0, 20))
	row.add_child(_stepper(_t("hud.areas.radius", "Radius"), int(area["radius"]), func(value: int) -> void:
		areas.resize_area(area_id, float(value))
		refresh(), 2, 16))
	row.add_child(_stepper(_t("hud.areas.priority", "Priority"), int(area["priority"]), func(value: int) -> void:
		areas.set_priority(area_id, value)
		refresh(), 1, 5))
	var assign := Button.new()
	assign.text = _t("hud.areas.assign", "Assign")
	assign.tooltip_text = _t("hud.areas.assign_tip", "Send the selected villagers to work here")
	assign.focus_mode = Control.FOCUS_NONE
	assign.pressed.connect(func() -> void:
		var picked: Array = selected_provider.call() if selected_provider.is_valid() else []
		var sent: int = areas.assign_villagers(area_id, picked)
		EventBus.notification.emit(_t("hud.areas.assigned", "{n} villagers sent to the area").replace("{n}", str(sent)), GameEnums.NotificationKind.INFO)
		refresh())
	row.add_child(assign)
	var free := Button.new()
	free.text = _t("hud.areas.free", "Free")
	free.tooltip_text = _t("hud.areas.free_tip", "Send this area's workers back to the fire")
	free.focus_mode = Control.FOCUS_NONE
	free.pressed.connect(func() -> void:
		areas.release_area(area_id)
		refresh())
	row.add_child(free)
	var move := Button.new()
	move.text = _t("hud.areas.move", "Move")
	move.focus_mode = Control.FOCUS_NONE
	move.pressed.connect(func() -> void: EventBus.command_area_move.emit(area_id))
	row.add_child(move)
	var remove := Button.new()
	remove.text = _t("hud.areas.delete", "Delete")
	remove.focus_mode = Control.FOCUS_NONE
	remove.pressed.connect(func() -> void:
		areas.remove_area(area_id)
		refresh())
	row.add_child(remove)
	return row


func _stepper(caption: String, value: int, on_change: Callable, low: int, high: int) -> Control:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	var name_label := Label.new()
	name_label.text = caption
	name_label.add_theme_font_size_override("font_size", 11)
	box.add_child(name_label)
	var minus := Button.new()
	minus.text = "-"
	minus.focus_mode = Control.FOCUS_NONE
	minus.custom_minimum_size = Vector2(22, 0)
	minus.pressed.connect(func() -> void: on_change.call(clampi(value - 1, low, high)))
	box.add_child(minus)
	var number := Label.new()
	number.text = str(value)
	number.custom_minimum_size = Vector2(20, 0)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(number)
	var plus := Button.new()
	plus.text = "+"
	plus.focus_mode = Control.FOCUS_NONE
	plus.custom_minimum_size = Vector2(22, 0)
	plus.pressed.connect(func() -> void: on_change.call(clampi(value + 1, low, high)))
	box.add_child(plus)
	return box
