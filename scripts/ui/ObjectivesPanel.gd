class_name ObjectivesPanel
extends PanelContainer

## Top-right "Objectives" checklist. Read-only: it renders ObjectiveManager
## snapshots and never changes simulation state.

var title_label: Label = null
var rows: Dictionary = {}
var _list: VBoxContainer = null
var _translate: Callable = Callable()
var _goal_box: VBoxContainer = null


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


## Only the next few open objectives are shown, plus the latest finished ones,
## so a long tutorial chain never crowds the screen.
const MAX_OPEN_SHOWN: int = 5
const MAX_DONE_SHOWN: int = 2


func render(snapshot: Array[Dictionary]) -> void:
	title_label.text = _tr("hud.objectives.title", "Objectives")
	var open_seen: int = 0
	var done_ids: Array[String] = []
	var visible_ids: Dictionary = {}
	for entry: Dictionary in snapshot:
		var entry_id: String = String(entry["id"])
		if bool(entry["complete"]):
			done_ids.append(entry_id)
		elif open_seen < MAX_OPEN_SHOWN:
			open_seen += 1
			visible_ids[entry_id] = true
	for i: int in range(maxi(0, done_ids.size() - MAX_DONE_SHOWN), done_ids.size()):
		visible_ids[done_ids[i]] = true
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
		row.visible = visible_ids.has(id)
		row.add_theme_color_override(
			"font_color", ThemeFactory.SUCCESS if bool(entry["complete"]) else ThemeFactory.INK
		)


## Scenario goals (campaign or rival skirmish), shown above the tutorial list.
func set_goal_lines(lines: Array) -> void:
	if _goal_box == null:
		_goal_box = VBoxContainer.new()
		_goal_box.name = "ScenarioGoals"
		_goal_box.add_theme_constant_override("separation", 2)
		(_list.get_parent() as Node).add_child(_goal_box)
		(_list.get_parent() as Node).move_child(_goal_box, 0)
	for child: Node in _goal_box.get_children():
		_goal_box.remove_child(child)
		child.queue_free()
	_goal_box.visible = not lines.is_empty()
	if lines.is_empty():
		return
	var header := Label.new()
	header.text = _tr("hud.objectives.scenario", "Scenario goals")
	header.add_theme_font_size_override("font_size", 15)
	header.add_theme_color_override("font_color", ThemeFactory.GOLD)
	_goal_box.add_child(header)
	for entry: Variant in lines:
		var line: Dictionary = entry as Dictionary
		var row := Label.new()
		var done: bool = bool(line.get("done", false))
		row.text = ("[x] " if done else "[ ] ") + _translate_goal(String(line.get("text", "")))
		row.add_theme_font_size_override("font_size", 13)
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.custom_minimum_size = Vector2(210, 0)
		row.add_theme_color_override("font_color", ThemeFactory.SUCCESS if done else ThemeFactory.INK)
		_goal_box.add_child(row)


## Goal text carries numbers; look it up as a template with "#" for each number.
func _translate_goal(text: String) -> String:
	var digits := RegEx.new()
	digits.compile("\\d+")
	var numbers: Array[String] = []
	for found: RegExMatch in digits.search_all(text):
		numbers.append(found.get_string())
	var template: String = digits.sub(text, "#", true)
	var translated: String = _tr("goal#." + template, template)
	var parts: PackedStringArray = translated.split("#")
	var out: String = parts[0]
	for i: int in range(1, parts.size()):
		out += (numbers[i - 1] if i - 1 < numbers.size() else "#") + parts[i]
	return out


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
