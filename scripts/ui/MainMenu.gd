class_name MainMenu
extends CanvasLayer
## Full-screen home screen shown when the game opens (and on F10): Continue,
## New Game (skirmish with difficulty and seed), Load Game, Campaign (not yet
## available), Settings (language and volume), Help and Quit. The settlement
## behind it is paused while the menu is open.

const PAGE_MAIN: String = "main"
const PAGE_SKIRMISH: String = "skirmish"
const PAGE_LOAD: String = "load"
const PAGE_SETTINGS: String = "settings"
const PAGE_CAMPAIGN: String = "campaign"

var session: Node = null
var page: String = PAGE_MAIN
var _was_paused: bool = false
var _backdrop: ColorRect = null
var _column: VBoxContainer = null
var _theme: Theme = null
var _difficulty: OptionButton = null
var _clothing: OptionButton = null
var _seed_edit: LineEdit = null
var _opponent: OptionButton = null
var _lords: OptionButton = null
var _map_type: OptionButton = null
var _resources: OptionButton = null


func setup(game_session: Node) -> void:
	session = game_session
	layer = 100
	name = "MainMenu"
	_theme = ThemeFactory.button_theme()
	_backdrop = ColorRect.new()
	_backdrop.color = Color(0.06, 0.07, 0.09, 0.93)
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_backdrop)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", ThemeFactory.dark_panel_style())
	panel.custom_minimum_size = Vector2(380, 0)
	center.add_child(panel)
	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 8)
	panel.add_child(_column)
	visible = false


func is_open() -> bool:
	return visible


func open(start_page: String = PAGE_MAIN) -> void:
	if not visible:
		_was_paused = SimulationManager.paused
		SimulationManager.set_paused(true)
	visible = true
	show_page(start_page)


func close() -> void:
	if not visible:
		return
	visible = false
	SimulationManager.set_paused(_was_paused)


func show_page(new_page: String) -> void:
	page = new_page
	for child: Node in _column.get_children():
		_column.remove_child(child)
		child.queue_free()
	match page:
		PAGE_SKIRMISH:
			_build_skirmish()
		PAGE_LOAD:
			_build_load()
		PAGE_SETTINGS:
			_build_settings()
		PAGE_CAMPAIGN:
			_build_campaign()
		_:
			_build_main()


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_F10:
		if visible:
			close()
		else:
			open()
		get_viewport().set_input_as_handled()
	elif visible:
		if key.keycode == KEY_ESCAPE:
			if page != PAGE_MAIN:
				show_page(PAGE_MAIN)
			else:
				close()
		# The game behind the menu must not react to shortcuts.
		get_viewport().set_input_as_handled()


# --- Text and widgets ----------------------------------------------------------


func _t(key: String, fallback: String) -> String:
	var hud: Object = session.get("hud") if session != null else null
	var localization: Variant = hud.get("localization") if hud != null else null
	if localization != null:
		return String(localization.translate(key, fallback))
	return fallback


func _title(text: String, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_font_override("font", ThemeFactory.serif_font())
	return label


func _button(text: String, callback: Callable, enabled: bool = true, tip: String = "") -> Button:
	var button := Button.new()
	button.text = text
	button.theme = _theme
	button.custom_minimum_size = Vector2(0, 40)
	button.disabled = not enabled
	button.tooltip_text = tip
	if callback.is_valid():
		button.pressed.connect(callback)
	_column.add_child(button)
	return button


func _header(subtitle: String) -> void:
	_column.add_child(_title("Age of Humans", 34))
	var sub: Label = _title(subtitle, 14)
	sub.modulate = Color(1, 1, 1, 0.7)
	_column.add_child(sub)
	_column.add_child(HSeparator.new())


# --- Pages ---------------------------------------------------------------------


func _build_main() -> void:
	_header(_t("menu.subtitle", "Medieval colony and defence"))
	var latest: String = latest_save_slot()
	var continue_tip: String = SaveManager.slot_summary(latest) if not latest.is_empty() else _t("menu.no_save", "No saved game yet")
	_button(_t("menu.continue", "Continue"), _on_continue, not latest.is_empty(), continue_tip)
	if session.campaign.is_running():
		_button(_t("menu.restart", "Restart Scenario"), _on_start_campaign.bind(session.campaign.active))
	_button(_t("menu.new_game", "New Game (Skirmish)"), show_page.bind(PAGE_SKIRMISH))
	_button(_t("menu.load", "Load Game"), show_page.bind(PAGE_LOAD), has_any_save())
	_button(_t("menu.campaign", "Campaign"), show_page.bind(PAGE_CAMPAIGN))
	_button(_t("menu.settings", "Settings"), show_page.bind(PAGE_SETTINGS))
	_button(_t("menu.help", "How to Play"), _on_help)
	_button(_t("menu.resume", "Back to Game"), close)
	_button(_t("menu.quit", "Quit"), _on_quit)


func _build_skirmish() -> void:
	_header(_t("menu.skirmish", "Skirmish"))
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = _t("menu.difficulty", "Raid difficulty")
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	_difficulty = OptionButton.new()
	_difficulty.theme = _theme
	for i: int in range(RaidSystem.DIFFICULTY_NAMES.size()):
		_difficulty.add_item(_t("menu.difficulty." + str(i), RaidSystem.DIFFICULTY_NAMES[i]))
	_difficulty.select(1)
	row.add_child(_difficulty)
	_column.add_child(row)
	var colour_row := HBoxContainer.new()
	var colour_label := Label.new()
	colour_label.text = _t("menu.clothing", "Clothing colour")
	colour_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	colour_row.add_child(colour_label)
	_clothing = OptionButton.new()
	_clothing.theme = _theme
	for entry: Dictionary in Models3D.PLAYER_COLORS:
		_clothing.add_item(_t("menu.clothing." + String(entry["name"]).to_lower(), String(entry["name"])))
	_clothing.select(session.player_color if session != null else 0)
	colour_row.add_child(_clothing)
	_column.add_child(colour_row)
	var opponent_row := HBoxContainer.new()
	var opponent_label := Label.new()
	opponent_label.text = _t("menu.opponent", "Opponent")
	opponent_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opponent_row.add_child(opponent_label)
	_opponent = OptionButton.new()
	_opponent.theme = _theme
	_opponent.add_item(_t("menu.opponent.waves", "Raid waves"))
	_opponent.add_item(_t("menu.opponent.rival", "Rival lord (vs AI)"))
	_opponent.add_item(_t("menu.opponent.none", "Peaceful (no enemies)"))
	opponent_row.add_child(_opponent)
	_column.add_child(opponent_row)
	var map_row := HBoxContainer.new()
	var map_label := Label.new()
	map_label.text = _t("menu.map_type", "Map type")
	map_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_row.add_child(map_label)
	_map_type = OptionButton.new()
	_map_type.theme = _theme
	for map_id: String in MapTypes.IDS:
		_map_type.add_item(_t("map." + map_id, String(MapTypes.NAMES[map_id])))
	_map_type.tooltip_text = String(MapTypes.DESCRIPTIONS["classic"])
	_map_type.item_selected.connect(func(index: int) -> void: _map_type.tooltip_text = _t("map.desc." + MapTypes.IDS[index], String(MapTypes.DESCRIPTIONS[MapTypes.IDS[index]])))
	map_row.add_child(_map_type)
	_column.add_child(map_row)
	var lords_row := HBoxContainer.new()
	var lords_label := Label.new()
	lords_label.text = _t("menu.lords", "Rival lords (vs AI)")
	lords_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lords_row.add_child(lords_label)
	_lords = OptionButton.new()
	_lords.theme = _theme
	for i: int in range(1, RivalCouncil.MAX_LORDS + 1):
		_lords.add_item(str(i))
	lords_row.add_child(_lords)
	_column.add_child(lords_row)
	var resources_row := HBoxContainer.new()
	var resources_label := Label.new()
	resources_label.text = _t("menu.resources", "Starting resources")
	resources_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resources_row.add_child(resources_label)
	_resources = OptionButton.new()
	_resources.theme = _theme
	_resources.add_item(_t("menu.resources.0", "Poor"))
	_resources.add_item(_t("menu.resources.1", "Normal"))
	_resources.add_item(_t("menu.resources.2", "Rich"))
	_resources.select(1)
	resources_row.add_child(_resources)
	_column.add_child(resources_row)
	var seed_row := HBoxContainer.new()
	var seed_label := Label.new()
	seed_label.text = _t("menu.seed", "Map seed")
	seed_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_row.add_child(seed_label)
	_seed_edit = LineEdit.new()
	_seed_edit.placeholder_text = _t("menu.seed_random", "random")
	_seed_edit.custom_minimum_size = Vector2(140, 0)
	seed_row.add_child(_seed_edit)
	_column.add_child(seed_row)
	_button(_t("menu.start", "Start"), _on_start_skirmish)
	_button(_t("menu.back", "Back"), show_page.bind(PAGE_MAIN))


func _build_load() -> void:
	_header(_t("menu.load", "Load Game"))
	for slot: String in SaveManager.SLOTS:
		var summary: String = SaveManager.slot_summary(slot)
		var stamp: String = SaveManager.slot_stamp(slot)
		var text: String = "%s  %s" % [_t("menu.slot", "Slot") + " " + SaveManager.slot_label(slot), summary if not summary.is_empty() else _t("menu.empty", "(empty)")]
		_button(text, _on_load_slot.bind(slot), not summary.is_empty(), stamp)
	_button(_t("menu.back", "Back"), show_page.bind(PAGE_MAIN))


func _build_campaign() -> void:
	_header(_t("menu.campaign", "Campaign"))
	var campaign: CampaignSystem = session.campaign
	campaign.load_progress()
	for i: int in range(campaign.count()):
		var info: Dictionary = campaign.scenario(i)
		var mark: String = "  ✓" if i < campaign.completed else ("" if campaign.is_unlocked(i) else "  🔒")
		var title: String = _t("campaign.%s.title" % info["id"], String(info["title"]))
		var brief: String = _t("campaign.%s.brief" % info["id"], String(info["brief"]))
		_button("%d. %s%s" % [i + 1, title, mark], _on_start_campaign.bind(i), campaign.is_unlocked(i), brief)
	_button(_t("menu.back", "Back"), show_page.bind(PAGE_MAIN))


func _on_start_campaign(index: int) -> void:
	_was_paused = false
	if session.start_campaign(index):
		close()
	else:
		_was_paused = true


func _build_settings() -> void:
	_header(_t("menu.settings", "Settings"))
	var language_row := HBoxContainer.new()
	var language_label := Label.new()
	language_label.text = _t("hud.language", "Language:")
	language_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	language_row.add_child(language_label)
	var selector := OptionButton.new()
	selector.theme = _theme
	var current: String = String(session.hud.localization.get_locale()) if session != null and session.hud != null else "en"
	for entry: Array in HUD.LOCALES:
		selector.add_item(String(entry[1]))
		selector.set_item_metadata(selector.item_count - 1, String(entry[0]))
		if String(entry[0]) == current:
			selector.select(selector.item_count - 1)
	selector.item_selected.connect(func(index: int) -> void:
		session.hud.set_locale(String(selector.get_item_metadata(index)))
		GameSettings.preferences.set_locale(String(selector.get_item_metadata(index)))
		show_page(PAGE_SETTINGS))
	language_row.add_child(selector)
	_column.add_child(language_row)
	for channel: String in ["music", "effects"]:
		var row := HBoxContainer.new()
		var label := Label.new()
		label.text = _t("hud.volume." + channel, channel.capitalize())
		label.custom_minimum_size = Vector2(90, 0)
		row.add_child(label)
		var slider := HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.05
		slider.value = GameSettings.preferences.get_float(channel + "_level", 1.0)
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.value_changed.connect(func(value: float) -> void: session.hud._on_volume_changed(value, channel))
		row.add_child(slider)
		_column.add_child(row)
	var view_row := CheckButton.new()
	view_row.text = _t("menu.start_3d", "Start in the 3D view")
	view_row.theme = _theme
	view_row.button_pressed = session.wants_3d_on_start()
	view_row.toggled.connect(func(pressed: bool) -> void:
		GameSettings.preferences.set_value("start_in_3d", 1.0 if pressed else 0.0))
	_column.add_child(view_row)
	_button(_t("menu.back", "Back"), show_page.bind(PAGE_MAIN))


# --- Actions -------------------------------------------------------------------


## The most recently written save slot, or "" when there are none.
func latest_save_slot() -> String:
	var best: String = ""
	var best_time: int = -1
	for slot: String in SaveManager.SLOTS:
		var path: String = SaveManager.path_for(slot)
		if not FileAccess.file_exists(path) or SaveManager.slot_summary(slot).is_empty():
			continue
		var modified: int = int(FileAccess.get_modified_time(path))
		if modified > best_time:
			best_time = modified
			best = slot
	return best


func has_any_save() -> bool:
	return not latest_save_slot().is_empty()


func _on_continue() -> void:
	_on_load_slot(latest_save_slot())


func _on_load_slot(slot: String) -> void:
	if slot.is_empty():
		return
	SaveManager.current_slot = slot
	_was_paused = false
	if GameManager.load_game():
		close()
	else:
		_was_paused = true


func _on_start_skirmish() -> void:
	var seed_value: int = int(Time.get_unix_time_from_system())
	var typed: String = _seed_edit.text.strip_edges() if _seed_edit != null else ""
	if typed.is_valid_int():
		seed_value = absi(int(typed))
	var level: int = _difficulty.selected if _difficulty != null else 1
	_was_paused = false
	if session != null and _clothing != null:
		session.player_color = _clothing.selected
	if session != null and _map_type != null:
		session.next_map_type = MapTypes.IDS[_map_type.selected]
	var versus_ai: bool = _opponent != null and _opponent.selected == 1
	var wealth: int = _resources.selected if _resources != null else 1
	if _opponent != null and _opponent.selected == 2:
		if session.start_peaceful_game(seed_value):
			session.apply_start_resources(wealth)
			close()
		else:
			_was_paused = true
		return
	if versus_ai:
		if session.start_rival_game(seed_value, level, (_lords.selected + 1) if _lords != null else 1):
			session.apply_start_resources(wealth)
			close()
		else:
			_was_paused = true
		return
	if GameManager.start_new_game(seed_value):
		session.raid_system.set_difficulty(level)
		session.apply_start_resources(wealth)
		if session.has_method("_offer_granary"):
			session._offer_granary()
		close()
	else:
		_was_paused = true


func _on_help() -> void:
	close()
	EventBus.command_toggle_help.emit()


func _on_quit() -> void:
	get_tree().quit()
