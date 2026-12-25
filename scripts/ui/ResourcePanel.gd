class_name ResourcePanel
extends PanelContainer
## "Resource management": one row per resource with its stock, gathering limit mode, target,
## priority, the workers producing it and a storage warning. Only edits ResourceLimits.

signal close_requested

const PRIORITY_NAMES: Array[String] = ["Lowest", "Low", "Normal", "High", "Highest"]

var limits: ResourceLimits = null
var resources: ResourceManager = null
var workplaces: WorkplaceSystem = null
var localization: LocalizationRepository = null
var rows: Dictionary = {}
var _list: VBoxContainer = null
var _updating: bool = false


func setup(limit_data: ResourceLimits, stock: ResourceManager, workplace_system: WorkplaceSystem, texts: LocalizationRepository) -> void:
	limits = limit_data
	resources = stock
	workplaces = workplace_system
	localization = texts
	name = "ResourcePanel"
	set_anchors_preset(Control.PRESET_CENTER)
	custom_minimum_size = Vector2(820, 460)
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
	title.text = _t("hud.resources.title", "Resource management")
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
	hint.text = _t("hud.resources.hint", "Set how much of each resource to gather. Producers pause at the limit, their workers move to resources that are still wanted, and nothing is thrown away.")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 12)
	column.add_child(hint)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	column.add_child(header)
	for entry: Array in [["Resource", 120], ["Stock", 120], ["Mode", 130], ["Limit", 120], ["Priority", 100], ["Workers", 70], ["Storage", 150]]:
		var label := Label.new()
		label.text = _t("hud.resources.col." + String(entry[0]).to_lower(), String(entry[0]))
		label.custom_minimum_size = Vector2(float(entry[1]), 0)
		label.add_theme_font_size_override("font_size", 12)
		label.add_theme_color_override("font_color", ThemeFactory.GOLD)
		header.add_child(label)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 4)
	scroll.add_child(_list)
	for resource_id: String in _listed_resources():
		_build_row(resource_id)
	refresh()


func _t(key: String, fallback: String) -> String:
	return localization.translate(key, fallback) if localization != null else fallback


## Every resource that something produces, plus whatever the settlement holds.
func _listed_resources() -> Array[String]:
	var ids: Array[String] = []
	for definition: WorkplaceDefinition in workplaces.definitions:
		if not definition.output_id.is_empty() and not ids.has(definition.output_id):
			ids.append(definition.output_id)
	for resource_id: Variant in resources.definitions.keys():
		if resources.get_quantity(String(resource_id)) > 0 and not ids.has(String(resource_id)):
			ids.append(String(resource_id))
	var preferred: Array[String] = ["wood", "stone", "food", "meat", "fish", "apples", "wheat", "flour", "bread", "milk", "cheese", "leather", "iron", "gold", "tools"]
	ids.sort_custom(func(first: String, second: String) -> bool:
		var first_index: int = preferred.find(first) if preferred.has(first) else 99
		var second_index: int = preferred.find(second) if preferred.has(second) else 99
		return first_index < second_index)
	return ids


func _build_row(resource_id: String) -> void:
	var row := HBoxContainer.new()
	row.name = "Row_" + resource_id
	row.add_theme_constant_override("separation", 6)
	_list.add_child(row)
	var name_label := Label.new()
	name_label.text = resources.get_display_name(resource_id)
	name_label.custom_minimum_size = Vector2(120, 0)
	row.add_child(name_label)
	var stock_label := Label.new()
	stock_label.custom_minimum_size = Vector2(120, 0)
	row.add_child(stock_label)
	var mode := OptionButton.new()
	mode.custom_minimum_size = Vector2(130, 0)
	mode.focus_mode = Control.FOCUS_NONE
	for index: int in range(ResourceLimits.MODE_NAMES.size()):
		mode.add_item(_t("hud.resources.mode.%d" % index, ResourceLimits.MODE_NAMES[index]), index)
	mode.tooltip_text = _t("hud.resources.mode.tip", "How much of this resource to gather.")
	mode.item_selected.connect(func(index: int) -> void:
		if _updating:
			return
		limits.set_mode(resource_id, index)
		refresh())
	row.add_child(mode)
	var limit_box := HBoxContainer.new()
	limit_box.custom_minimum_size = Vector2(120, 0)
	limit_box.add_theme_constant_override("separation", 2)
	row.add_child(limit_box)
	var minus := Button.new()
	minus.text = "-"
	minus.focus_mode = Control.FOCUS_NONE
	minus.custom_minimum_size = Vector2(26, 0)
	var spin := SpinBox.new()
	spin.min_value = 0
	spin.max_value = 99999
	spin.step = 5
	spin.custom_minimum_size = Vector2(70, 0)
	var plus := Button.new()
	plus.text = "+"
	plus.focus_mode = Control.FOCUS_NONE
	plus.custom_minimum_size = Vector2(26, 0)
	limit_box.add_child(minus)
	limit_box.add_child(spin)
	limit_box.add_child(plus)
	spin.value_changed.connect(func(value: float) -> void:
		if _updating:
			return
		if limits.mode_of(resource_id) == ResourceLimits.POPULATION:
			limits.set_per_head(resource_id, int(value))
		else:
			limits.set_target(resource_id, int(value)))
	minus.pressed.connect(func() -> void: spin.value -= spin.step)
	plus.pressed.connect(func() -> void: spin.value += spin.step)
	var priority := OptionButton.new()
	priority.custom_minimum_size = Vector2(100, 0)
	priority.focus_mode = Control.FOCUS_NONE
	for index: int in range(PRIORITY_NAMES.size()):
		priority.add_item(_t("hud.resources.priority.%d" % index, PRIORITY_NAMES[index]), index)
	priority.item_selected.connect(func(index: int) -> void:
		if not _updating:
			limits.set_priority(resource_id, index + 1))
	row.add_child(priority)
	var workers_label := Label.new()
	workers_label.custom_minimum_size = Vector2(70, 0)
	row.add_child(workers_label)
	var storage_label := Label.new()
	storage_label.custom_minimum_size = Vector2(150, 0)
	storage_label.add_theme_font_size_override("font_size", 12)
	row.add_child(storage_label)
	rows[resource_id] = {"stock": stock_label, "mode": mode, "spin": spin, "limit_box": limit_box, "priority": priority, "workers": workers_label, "storage": storage_label}


func workers_on(resource_id: String) -> int:
	var count: int = 0
	for workplace: Dictionary in workplaces.get_workplaces():
		var definition: WorkplaceDefinition = workplaces.get_definition(String(workplace.get("definition_id", "")))
		if definition != null and definition.output_id == resource_id:
			count += (workplace.get("workers", []) as Array).size()
	return count


func refresh() -> void:
	if limits == null or not visible and not rows.is_empty() and false:
		return
	_updating = true
	for resource_id: Variant in rows.keys():
		var id: String = String(resource_id)
		var row: Dictionary = rows[id]
		var cap: int = limits.cap_of(id)
		var mode: int = limits.mode_of(id)
		var stock: int = resources.get_quantity(id)
		(row["stock"] as Label).text = "%d" % stock + ("" if cap >= ResourceLimits.NO_LIMIT else " / %d" % cap)
		(row["mode"] as OptionButton).select(mode)
		(row["mode"] as OptionButton).tooltip_text = ResourceLimits.MODE_HINTS[mode]
		var spin: SpinBox = row["spin"] as SpinBox
		var editable: bool = mode == ResourceLimits.FIXED or mode == ResourceLimits.POPULATION
		for child: Node in (row["limit_box"] as Control).get_children():
			(child as Control).visible = editable
		spin.value = limits.entry(id)["per_head"] if mode == ResourceLimits.POPULATION else limits.entry(id)["target"]
		spin.suffix = " / person" if mode == ResourceLimits.POPULATION else ""
		(row["priority"] as OptionButton).select(limits.priority_of(id) - 1)
		(row["workers"] as Label).text = str(workers_on(id))
		var group: String = ResourceManager.storage_group_of(id)
		var capacity: int = resources.get_group_capacity(group)
		var storage: Label = row["storage"] as Label
		if capacity < 0:
			storage.text = ""
		else:
			var used: int = resources.get_group_total(group)
			storage.text = "%s %d / %d" % [group, used, capacity]
			var warn: bool = used * 10 >= capacity * 9
			storage.add_theme_color_override("font_color", Color("#e0614a") if warn else Color("#d8d0c0"))
			if warn:
				storage.text += " !"
	_updating = false


func _on_resource_wanted_changed() -> void:
	refresh()
