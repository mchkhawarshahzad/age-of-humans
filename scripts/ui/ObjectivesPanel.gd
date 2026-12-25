class_name ObjectivesPanel
extends PanelContainer

## Top-right "Objectives" checklist with check boxes, compact progress bars and a collapse
## button. Read-only: it renders ObjectiveManager snapshots and never changes simulation state.

var title_label: Label = null
var rows: Dictionary = {}
var _list: VBoxContainer = null
var _translate: Callable = Callable()
var _goal_box: VBoxContainer = null
var bars: Dictionary = {}
var collapsed: bool = false
var count_label: Label = null
var toggle_button: Button = null
var _row_boxes: Dictionary = {}


## Small gold check box: ticked and green once the objective is done.
class CheckBox14:
	extends Control
	var done: bool = false:
		set(value):
			done = value
			queue_redraw()

	func _init() -> void:
		custom_minimum_size = Vector2(15, 15)
		size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var box := Rect2(Vector2(1, 2), Vector2(12, 12))
		draw_rect(box, Color("#120c07"))
		draw_rect(box, Color("#8fce7f") if done else Color("#b8923c"), false, 1.5)
		if done:
			draw_polyline(PackedVector2Array([Vector2(3.5, 8.5), Vector2(6.0, 11.0), Vector2(11.5, 4.0)]), Color("#8fce7f"), 2.0)



func _init() -> void:
	name = "ObjectivesPanel"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", ThemeFactory.panel_style())
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	add_child(column)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	column.add_child(header)
	title_label = Label.new()
	title_label.name = "ObjectivesTitle"
	title_label.text = Tx.t("Objectives")
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.add_theme_font_size_override("font_size", 17)
	title_label.add_theme_font_override("font", ThemeFactory.serif_font())
	title_label.add_theme_color_override("font_color", ThemeFactory.GOLD)
	header.add_child(title_label)
	count_label = Label.new()
	count_label.name = "ObjectivesCount"
	count_label.add_theme_font_size_override("font_size", 12)
	count_label.add_theme_color_override("font_color", Color("#9d927a"))
	header.add_child(count_label)
	toggle_button = Button.new()
	toggle_button.name = "ObjectivesToggle"
	toggle_button.text = "-"
	toggle_button.focus_mode = Control.FOCUS_NONE
	toggle_button.custom_minimum_size = Vector2(24, 22)
	toggle_button.tooltip_text = Tx.t("Collapse or expand the objectives")
	ThemeFactory.style_tile_button(toggle_button)
	toggle_button.mouse_filter = Control.MOUSE_FILTER_STOP
	toggle_button.pressed.connect(_on_toggle)
	header.add_child(toggle_button)
	var rule := ColorRect.new()
	rule.color = Color("#7a5e28")
	rule.custom_minimum_size = Vector2(0, 1)
	column.add_child(rule)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 2)
	column.add_child(_list)


## `translate` is called as translate.call(key, fallback) -> String.
func _on_toggle() -> void:
	set_collapsed(not collapsed)


func set_collapsed(value: bool) -> void:
	collapsed = value
	toggle_button.text = "+" if collapsed else "-"
	_list.visible = not collapsed
	if _goal_box != null:
		_goal_box.visible = not collapsed and _goal_box.get_child_count() > 0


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
	var done_total: int = 0
	for entry: Dictionary in snapshot:
		var id: String = String(entry["id"])
		var complete: bool = bool(entry["complete"])
		if complete:
			done_total += 1
		var row: Label = rows.get(id, null) as Label
		if row == null:
			var holder := VBoxContainer.new()
			holder.add_theme_constant_override("separation", 1)
			var line := HBoxContainer.new()
			line.add_theme_constant_override("separation", 6)
			var check := CheckBox14.new()
			check.name = "Check"
			line.add_child(check)
			row = Label.new()
			row.name = "Objective_" + id
			row.add_theme_font_size_override("font_size", 13)
			row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			row.custom_minimum_size = Vector2(196, 0)
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.add_child(row)
			holder.add_child(line)
			var bar := ProgressBar.new()
			bar.show_percentage = false
			bar.custom_minimum_size = Vector2(0, 5)
			var fill := StyleBoxFlat.new()
			fill.bg_color = Color("#d8b45c")
			bar.add_theme_stylebox_override("fill", fill)
			bar.add_theme_stylebox_override("background", ThemeFactory.inset_style())
			holder.add_child(bar)
			bars[id] = bar
			_row_boxes[id] = holder
			_list.add_child(holder)
			rows[id] = row
		row.text = _row_text(entry)
		row.set_meta("done", complete)
		((row.get_parent() as Control).get_node("Check") as CheckBox14).done = complete
		var bar_node: ProgressBar = bars[id] as ProgressBar
		bar_node.visible = bool(entry["show_counter"]) and not complete
		bar_node.max_value = maxf(1.0, float(entry["target"]))
		bar_node.value = float(entry["progress"])
		(_row_boxes[id] as Control).visible = visible_ids.has(id)
		row.visible = visible_ids.has(id)
		row.add_theme_color_override(
			"font_color", Color("#8fce7f") if complete else ThemeFactory.INK
		)
	count_label.text = "%d/%d" % [done_total, snapshot.size()]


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
		row.text = ("+ " if done else "- ") + _translate_goal(String(line.get("text", "")))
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
	if bool(entry["show_counter"]) and not bool(entry["complete"]):
		return "%s (%d / %d)" % [title, int(entry["progress"]), int(entry["target"])]
	return title


func _tr(key: String, fallback: String) -> String:
	if _translate.is_valid():
		return String(_translate.call(key, fallback))
	return fallback
