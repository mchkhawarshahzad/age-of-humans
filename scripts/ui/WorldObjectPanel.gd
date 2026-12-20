class_name WorldObjectPanel
extends PanelContainer
## Info card for a clicked tree or wild animal (see WorldObjectInfo). Read-only except for the
## hunting button, which asks for a hunting lodge to take the animal.

signal hunt_requested(animal_id: int)
signal close_requested

var localization: LocalizationRepository = null
var _title: Label = null
var _body: VBoxContainer = null
var _hunt: Button = null
var _animal_id: int = -1


func setup(texts: LocalizationRepository) -> void:
	localization = texts
	name = "WorldObjectPanel"
	custom_minimum_size = Vector2(260, 0)
	position = Vector2(14, 118)
	add_theme_stylebox_override("panel", ThemeFactory.panel_style())
	mouse_filter = Control.MOUSE_FILTER_STOP
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	add_child(column)
	var head := HBoxContainer.new()
	column.add_child(head)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 20)
	_title.add_theme_font_override("font", ThemeFactory.serif_font())
	_title.add_theme_color_override("font_color", ThemeFactory.GOLD)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	var close := Button.new()
	close.text = "X"
	close.focus_mode = Control.FOCUS_NONE
	close.custom_minimum_size = Vector2(28, 26)
	ThemeFactory.style_tile_button(close)
	close.pressed.connect(func() -> void: close_requested.emit())
	head.add_child(close)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 2)
	column.add_child(_body)
	_hunt = Button.new()
	_hunt.text = _t("hud.object.hunt", "Mark for hunting")
	_hunt.focus_mode = Control.FOCUS_NONE
	ThemeFactory.style_tile_button(_hunt)
	_hunt.pressed.connect(func() -> void: hunt_requested.emit(_animal_id))
	column.add_child(_hunt)
	visible = false


func _t(key: String, fallback: String) -> String:
	return localization.translate(key, fallback) if localization != null else fallback


## Fills the card from WorldObjectInfo data. `can_hunt` shows the hunting button for animals.
func show_info(info: Dictionary, can_hunt: bool) -> void:
	if info.is_empty():
		visible = false
		return
	var code: String = String(info["title_code"])
	_title.text = _t("hud.object.title." + code, code.capitalize())
	for child: Node in _body.get_children():
		child.queue_free()
	_animal_id = int(info.get("animal_id", -1))
	for entry: Dictionary in info["rows"] as Array:
		var value: String = String(entry["value"])
		if String(entry["code"]) != "":
			value = _t("hud.object.v." + String(entry["code"]), String(entry["code"]).replace("_", " ").capitalize())
		var line := Label.new()
		line.text = "%s: %s" % [_t("hud.object.k." + String(entry["key"]), String(entry["key"]).replace("_", " ").capitalize()), value]
		line.add_theme_font_size_override("font_size", 13)
		_body.add_child(line)
	_hunt.visible = _animal_id >= 0
	_hunt.disabled = not can_hunt
	visible = true
