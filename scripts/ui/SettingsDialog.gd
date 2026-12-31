class_name SettingsDialog
extends ModalDialog

## Sound levels, game speed, 2D/3D view, key bindings, mouse cursor and the player's name and colour.

var hud: Object = null
var sliders: Dictionary = {}
var graphics_selector: OptionButton = null
var custom_controls: Dictionary = {}
var speed_selector: OptionButton = null
var wall_toggle: CheckButton = null
var home_toggle: CheckButton = null
var sleep_toggle: CheckButton = null
var cursor_selector: OptionButton = null
var name_edit: LineEdit = null
var color_selector: OptionButton = null
var keys_box: VBoxContainer = null
var key_buttons: Dictionary = {}
var _waiting_for: String = ""
var _key_message: Label = null
const SPEEDS: Array[float] = [0.0, 1.0, 2.0, 4.0]
const SPEED_NAMES: Array[String] = ["Paused", "Normal", "Fast (x2)", "Fastest (x4)"]


func setup_dialog(owner_hud: Object, theme: Theme) -> void:
	hud = owner_hud
	setup_modal("Settings", Vector2(600, 620), theme)
	name = "SettingsDialog"
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 480)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	scroll.add_child(body)
	_heading(body, "Sound")
	for channel: Array in [["effects", "Effects volume"], ["music", "Music volume"], ["speech", "Speech volume"]]:
		var slider: HSlider = _slider_row(body, String(channel[1]))
		slider.name = "Volume_" + String(channel[0])
		slider.value = GameSettings.preferences.get_float(String(channel[0]) + "_level", 1.0)
		slider.value_changed.connect(func(value: float) -> void: hud.call("_on_volume_changed", value, String(channel[0])))
		sliders[String(channel[0])] = slider
	_heading(body, "Graphics")
	graphics_selector = OptionButton.new()
	graphics_selector.name = "GraphicsSelector"
	graphics_selector.theme = theme
	for label: String in GraphicsQuality.NAMES:
		graphics_selector.add_item(Tx.t(label))
	graphics_selector.select(GraphicsQuality.saved_level())
	graphics_selector.item_selected.connect(func(index: int) -> void: EventBus.command_set_graphics.emit(index))
	_row(body, Tx.t("Quality"), graphics_selector)
	var grade_selector := OptionButton.new()
	grade_selector.name = "ColorGradeSelector"
	grade_selector.theme = theme
	for label: String in ColorGrade.NAMES:
		grade_selector.add_item(Tx.t(label))
	grade_selector.select(ColorGrade.saved_index())
	grade_selector.item_selected.connect(func(index: int) -> void:
		ColorGrade.store(index)
		EventBus.command_set_color_grade.emit(index))
	_row(body, Tx.t("Colour grade"), grade_selector)
	# Custom: each of these starts from the current level and switches the quality to Custom.
	for entry: Array in [["shadows", "Shadows"], ["ssao", "Ambient occlusion"], ["glow", "Glow"]]:
		var toggle := CheckButton.new()
		toggle.name = "Custom_" + String(entry[0])
		toggle.theme = theme
		toggle.text = Tx.t(String(entry[1]))
		toggle.focus_mode = Control.FOCUS_NONE
		toggle.toggled.connect(func(on: bool) -> void: _set_custom(String(entry[0]), on))
		custom_controls[String(entry[0])] = toggle
		body.add_child(toggle)
	var msaa := OptionButton.new()
	msaa.name = "Custom_msaa"
	msaa.theme = theme
	for label: String in ["Off", "2x", "4x"]:
		msaa.add_item(Tx.t(label))
	msaa.item_selected.connect(func(index: int) -> void: _set_custom("msaa", index))
	custom_controls["msaa"] = msaa
	_row(body, Tx.t("Anti-aliasing"), msaa)
	var scale := OptionButton.new()
	scale.name = "Custom_scale"
	scale.theme = theme
	for factor: float in GraphicsQuality.SCALES:
		scale.add_item("%d%%" % int(round(factor * 100.0)))
	scale.item_selected.connect(func(index: int) -> void: _set_custom("scale", GraphicsQuality.SCALES[index]))
	custom_controls["scale"] = scale
	_row(body, Tx.t("Render scale"), scale)
	_heading(body, "Game")
	speed_selector = OptionButton.new()
	speed_selector.name = "SpeedSelector"
	speed_selector.theme = theme
	for label: String in SPEED_NAMES:
		speed_selector.add_item(label)
	speed_selector.item_selected.connect(func(index: int) -> void: EventBus.command_speed_selected.emit(SPEEDS[index]))
	_row(body, Tx.t("Game speed"), speed_selector)
	wall_toggle = CheckButton.new()
	wall_toggle.name = "WallRepeatToggle"
	wall_toggle.theme = theme
	wall_toggle.text = Tx.t("Keep placing wall segments")
	wall_toggle.focus_mode = Control.FOCUS_NONE
	wall_toggle.toggled.connect(func(on: bool) -> void: hud.call("_on_wall_toggled", on))
	body.add_child(wall_toggle)
	home_toggle = CheckButton.new()
	home_toggle.name = "HomeVisitsToggle"
	home_toggle.theme = theme
	home_toggle.text = Tx.t("Automatic villager home visits")
	home_toggle.tooltip_text = Tx.t("Off: villagers eat, drink and rest where they work or at the fire. On: they walk home for meals, water and sleep.")
	home_toggle.focus_mode = Control.FOCUS_NONE
	home_toggle.toggled.connect(func(on: bool) -> void: EventBus.command_set_home_visits.emit(on))
	body.add_child(home_toggle)
	sleep_toggle = CheckButton.new()
	sleep_toggle.name = "SleepToggle"
	sleep_toggle.theme = theme
	sleep_toggle.text = Tx.t("Villagers sleep at night")
	sleep_toggle.tooltip_text = Tx.t("Off: nobody goes to bed and fatigue is not tracked. On: villagers get tired and sleep through the night.")
	sleep_toggle.focus_mode = Control.FOCUS_NONE
	sleep_toggle.toggled.connect(func(on: bool) -> void: EventBus.command_set_sleep.emit(on))
	body.add_child(sleep_toggle)
	_heading(body, "Player")
	name_edit = LineEdit.new()
	name_edit.name = "PlayerNameEdit"
	name_edit.max_length = 24
	name_edit.text = String(GameSettings.preferences.get_value("player_name", "Lord"))
	name_edit.text_changed.connect(func(text: String) -> void: GameSettings.preferences.set_value("player_name", text.strip_edges()))
	_row(body, Tx.t("Player name"), name_edit)
	color_selector = OptionButton.new()
	color_selector.name = "PlayerColorSelector"
	color_selector.theme = theme
	for entry: Dictionary in Models3D.PLAYER_COLORS:
		color_selector.add_item(String(entry["name"]))
	color_selector.item_selected.connect(func(index: int) -> void: EventBus.command_set_player_color.emit(index))
	_row(body, Tx.t("Player colour"), color_selector)
	cursor_selector = OptionButton.new()
	cursor_selector.name = "CursorSelector"
	cursor_selector.theme = theme
	for style: String in CursorStyles.STYLES:
		cursor_selector.add_item(String(CursorStyles.LABELS[style]))
	cursor_selector.item_selected.connect(func(index: int) -> void:
		GameSettings.preferences.set_value(CursorStyles.PREFERENCE, CursorStyles.STYLES[index])
		CursorStyles.apply(CursorStyles.STYLES[index]))
	_row(body, Tx.t("Mouse cursor"), cursor_selector)
	_heading(body, "Game controls (click a key, then press the new one)")
	_key_message = Label.new()
	_key_message.add_theme_font_size_override("font_size", 12)
	_key_message.add_theme_color_override("font_color", Color("#e0a05c"))
	body.add_child(_key_message)
	keys_box = VBoxContainer.new()
	keys_box.name = "KeyBindings"
	keys_box.add_theme_constant_override("separation", 3)
	body.add_child(keys_box)
	for action: Dictionary in KeyBindings.ACTIONS:
		var id: String = String(action["id"])
		var button: Button = make_button("")
		button.name = "Key_" + id
		button.custom_minimum_size = Vector2(130, 26)
		button.pressed.connect(_on_key_button.bind(id))
		key_buttons[id] = button
		_row(keys_box, Tx.t(String(action["label"])), button)
	var reset := make_button(Tx.t("Reset keys to default"))
	reset.name = "ResetKeys"
	reset.pressed.connect(func() -> void:
		KeyBindings.reset_all()
		_waiting_for = ""
		refresh())
	body.add_child(reset)
	var close := make_button(Tx.t("Close"))
	close.name = "SettingsClose"
	close.pressed.connect(close_modal)
	content.add_child(close)


func _heading(parent: Control, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", ThemeFactory.GOLD)
	parent.add_child(label)


func _row(parent: Control, caption: String, control: Control) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = caption
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", 13)
	row.add_child(label)
	control.custom_minimum_size.x = maxf(control.custom_minimum_size.x, 200.0 if not (control is Button and not (control is OptionButton)) else 130.0)
	row.add_child(control)
	parent.add_child(row)


func _slider_row(parent: Control, caption: String) -> HSlider:
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.custom_minimum_size = Vector2(200, 20)
	_row(parent, caption, slider)
	return slider


## Changes one graphics setting: the current level's values are kept, the change is added and
## the quality becomes Custom.
func _set_custom(field: String, value: Variant) -> void:
	var current: Dictionary = GraphicsQuality.preset(GraphicsQuality.saved_level())
	var overrides: Dictionary = {}
	for key: String in GraphicsQuality.CUSTOM_FIELDS:
		overrides[key] = current[key]
	overrides[field] = value
	GameSettings.preferences.set_value(GraphicsQuality.CUSTOM_KEY, overrides)
	EventBus.command_set_graphics.emit(GraphicsQuality.CUSTOM)
	refresh()


func refresh() -> void:
	var shown: Dictionary = GraphicsQuality.preset(GraphicsQuality.saved_level())
	for field: String in custom_controls.keys():
		var control: Control = custom_controls[field] as Control
		if control is CheckButton:
			(control as CheckButton).set_pressed_no_signal(bool(shown[field]))
		elif field == "msaa":
			(control as OptionButton).select(int(shown["msaa"]))
		else:
			var nearest: int = 0
			for i: int in range(GraphicsQuality.SCALES.size()):
				if absf(GraphicsQuality.SCALES[i] - float(shown["scale"])) < absf(GraphicsQuality.SCALES[nearest] - float(shown["scale"])):
					nearest = i
			(control as OptionButton).select(nearest)
	for channel: String in sliders.keys():
		(sliders[channel] as HSlider).set_value_no_signal(GameSettings.preferences.get_float(channel + "_level", 1.0))
	var speed: float = float(hud.get("current_speed"))
	speed_selector.select(maxi(0, SPEEDS.find(speed)))
	graphics_selector.select(GraphicsQuality.saved_level())
	wall_toggle.set_pressed_no_signal(bool(hud.get("wall_repeat_on")))
	sleep_toggle.set_pressed_no_signal(bool(GameSettings.preferences.get_value(DailyLifeSystem.SLEEP_PREFERENCE, false)))
	home_toggle.set_pressed_no_signal(bool(GameSettings.preferences.get_value(DailyLifeSystem.HOME_VISITS_PREFERENCE, false)))
	cursor_selector.select(maxi(0, CursorStyles.STYLES.find(CursorStyles.current())))
	color_selector.select(int(hud.get("player_color_index")))
	for id: String in key_buttons.keys():
		var button: Button = key_buttons[id] as Button
		button.text = Tx.t("Press a key…") if _waiting_for == id else OS.get_keycode_string(KeyBindings.key_of(id))


func _on_key_button(id: String) -> void:
	_waiting_for = id
	_key_message.text = Tx.t("Press the new key for “%s” (Escape cancels).") % Tx.t(KeyBindings.label_of(id))
	refresh()


func _input(event: InputEvent) -> void:
	if visible and _waiting_for != "":
		var key: InputEventKey = event as InputEventKey
		if key != null and key.pressed and not key.echo:
			if key.keycode != KEY_ESCAPE:
				var problem: String = KeyBindings.rebind(_waiting_for, key.keycode)
				_key_message.text = problem
			else:
				_key_message.text = ""
			_waiting_for = ""
			refresh()
			get_viewport().set_input_as_handled()
			return
	super._input(event)
