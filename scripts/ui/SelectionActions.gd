class_name SelectionActions
extends PanelContainer

## The strip above the bottom panel that names what is selected ("12 Archers, 3 Houses") and offers the
## two destructive commands: remove the selected units, demolish the selected buildings. Both ask first.

signal remove_units_requested(ids)
signal demolish_requested(ids)

var summary_label: Label = null
var remove_button: Button = null
var demolish_button: Button = null
var unit_ids: Array[int] = []
var building_ids: Array[int] = []


func setup(theme: Theme) -> void:
	name = "SelectionActions"
	add_theme_stylebox_override("panel", ThemeFactory.panel_style())
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	add_child(column)
	summary_label = Label.new()
	summary_label.name = "SelectionSummary"
	summary_label.add_theme_font_size_override("font_size", 13)
	summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary_label.custom_minimum_size = Vector2(250, 0)
	column.add_child(summary_label)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	column.add_child(row)
	remove_button = Button.new()
	remove_button.name = "RemoveUnitsButton"
	remove_button.theme = theme
	remove_button.focus_mode = Control.FOCUS_NONE
	remove_button.expand_icon = true
	remove_button.custom_minimum_size = Vector2(64, 34)
	remove_button.add_theme_constant_override("icon_max_width", 24)
	remove_button.pressed.connect(func() -> void: remove_units_requested.emit(unit_ids.duplicate()))
	row.add_child(remove_button)
	demolish_button = Button.new()
	demolish_button.name = "DemolishSelectedButton"
	demolish_button.theme = theme
	demolish_button.focus_mode = Control.FOCUS_NONE
	demolish_button.expand_icon = true
	demolish_button.custom_minimum_size = Vector2(64, 34)
	demolish_button.add_theme_constant_override("icon_max_width", 24)
	demolish_button.pressed.connect(func() -> void: demolish_requested.emit(building_ids.duplicate()))
	row.add_child(demolish_button)
	visible = false


## Shows the strip for a selection. `summary` is the "12 Archers, 3 Houses" text; `demolishable` the
## buildings that may be removed (the keep may not).
func show_selection(units: Array[int], buildings: Array[int], demolishable: Array[int], summary: String) -> void:
	unit_ids = units
	building_ids = demolishable
	var any: bool = not units.is_empty() or not buildings.is_empty()
	visible = any
	if not any:
		return
	summary_label.text = Tx.t("Selected: %s") % summary
	remove_button.visible = not units.is_empty()
	remove_button.icon = OrderIcons.make("remove_units")
	remove_button.text = " %d" % units.size()
	remove_button.tooltip_text = Tx.t("Remove units (%d)") % units.size() + ": " + Tx.t("Remove the selected units from the game. You are asked to confirm.")
	demolish_button.visible = not demolishable.is_empty()
	demolish_button.icon = CommandIcons.make("demolish")
	demolish_button.text = " %d" % demolishable.size()
	demolish_button.tooltip_text = Tx.t("Demolish (%d)") % demolishable.size() + ": " + Tx.t("Pull down the selected buildings and get part of their cost back. You are asked to confirm.")
