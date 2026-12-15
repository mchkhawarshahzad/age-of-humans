class_name ObjectivesPanel
extends PanelContainer

## Top-right "Objectives" checklist. Read-only: it renders ObjectiveManager
## snapshots and never changes simulation state.

var title_label: Label = null
var rows: Dictionary = {}
var _list: VBoxContainer = null
var _translate: Callable = Callable()


func _init() -> void:
	name = "ObjectivesPanel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", ThemeFactory.panel_style())
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 3)
	add_child(column)
	title_label = Label.new()
	title_label.name = "ObjectivesTitle"
	title_label.text = "Objectives"
	title_label.add_theme_font_size_override("font_size", 16)
	title_label.add_theme_color_override("font_color", ThemeFactory.GOLD)
	column.add_child(title_label)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 2)
	column.add_child(_list)


## `translate` is called as translate.call(key, fallback) -> String.
func set_translator(translate: Callable) -> void:
	_translate = translate


func render(snapshot: Array[Dictionary]) -> void:
	title_label.text = _tr("hud.objectives.title", "Objectives")
	for entry: Dictionary in snapshot:
		var id: String = String(entry["id"])
		var row: Label = rows.get(id, null) as Label
		if row == null:
			row = Label.new()
			row.name = "Objective_" + id
			row.add_theme_font_size_override("font_size", 13)
			row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			row.custom_minimum_size = Vector2(210, 0)
			_list.add_child(row)
			rows[id] = row
		row.text = _row_text(entry)
		row.add_theme_color_override(
			"font_color", ThemeFactory.SUCCESS if bool(entry["complete"]) else ThemeFactory.INK
		)


func _row_text(entry: Dictionary) -> String:
	var title: String = _tr(String(entry["title_key"]), String(entry["title"]))
	title = title.replace("{target}", str(int(entry["target"])))
	var mark: String = "[x] " if bool(entry["complete"]) else "[ ] "
	if bool(entry["show_counter"]) and not bool(entry["complete"]):
		return "%s%s (%d / %d)" % [mark, title, int(entry["progress"]), int(entry["target"])]
	return mark + title


func _tr(key: String, fallback: String) -> String:
	if _translate.is_valid():
		return String(_translate.call(key, fallback))
	return fallback
