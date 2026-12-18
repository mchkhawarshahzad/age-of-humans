class_name ModalDialog
extends Control

## A centred panel over a dimmed screen. Clicks outside the panel do nothing and Escape closes it.

var content: VBoxContainer = null
var title_label: Label = null
var panel: PanelContainer = null
var ui_theme: Theme = null


func setup_modal(title: String, panel_size: Vector2, theme: Theme) -> void:
	ui_theme = theme
	name = "ModalDialog"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centre)
	panel = PanelContainer.new()
	panel.custom_minimum_size = panel_size
	panel.add_theme_stylebox_override("panel", ThemeFactory.panel_style())
	centre.add_child(panel)
	content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	panel.add_child(content)
	title_label = Label.new()
	title_label.text = title
	title_label.add_theme_font_size_override("font_size", 24)
	title_label.add_theme_color_override("font_color", ThemeFactory.GOLD)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(title_label)


func make_button(text: String, toggle: bool = false) -> Button:
	var button := Button.new()
	button.text = text
	button.theme = ui_theme
	button.toggle_mode = toggle
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(88, 30)
	return button


func open_modal() -> void:
	visible = true
	move_to_front()
	refresh()


func close_modal() -> void:
	visible = false


## Rebuilds whatever the dialog shows; subclasses override.
func refresh() -> void:
	pass


func _input(event: InputEvent) -> void:
	if not visible:
		return
	var key: InputEventKey = event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
		close_modal()
		get_viewport().set_input_as_handled()
