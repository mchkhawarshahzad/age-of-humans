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
const PAGE_CREDITS: String = "credits"

## Third-party art that needs a credit (CC-BY) or that we credit out of courtesy (CC0). The full register with files,
## licences and changes is docs/ASSET_LICENCES.md.
const CREDITS_TEXT: String = """Characters
Villagers, archers, soldiers, spearmen and knights are built from the Universal Base Characters and Modular Character Outfits (Fantasy) by Quaternius (CC0), with weapons and shields from the Quaternius medieval props (CC0), retargeted and given a helmet for this game.
The rival raider is "Animated Defender AKA Brigand" by Danimal, from OpenGameArt.org, licensed CC-BY 3.0 (https://creativecommons.org/licenses/by/3.0/). Bones renamed, clips re-baked and scaled for this game.

Buildings and props
Medieval Village MegaKit, animals, boats and props by Quaternius (CC0); Kenney asset packs (CC0); castle, palace, ancient-house and log-house packs as listed in docs/ASSET_LICENCES.md.
The Mongol ger, the water wells, the gatehouses and the bridges were modelled for this game.

Everything else (terrain, roads, walls, ships, effects, interface, audio) was made for this game or comes from the CC0 sources listed in the register."""

var session: Node = null
var page: String = PAGE_MAIN
var _was_paused: bool = false
var _backdrop: ColorRect = null
var _scene: Control = null
var _main_layer: Control = null
var _page_centre: CenterContainer = null
var _column: VBoxContainer = null
var _scroll: ScrollContainer = null
var _footer: VBoxContainer = null
var _theme: Theme = null
var _difficulty: OptionButton = null
var _clothing: OptionButton = null
var _seed_edit: LineEdit = null
var _opponent: OptionButton = null
var _lords: OptionButton = null
var _mode: OptionButton = null
var _mode_text: Label = null
var _opponent_row: Control = null
var _lords_row: Control = null
var _map_type: OptionButton = null
var _map_options: Dictionary = {}
var _map_preview: TextureRect = null
var _start_pickers: Dictionary = {}
var _map_size: OptionButton = null
var _map_size_note: Label = null
var _active_map_size: int = 2
## [key, label, [[id, text, value]...]]: the first choice of each is the default.
const START_CHOICES: Array = [
	["season", "Starting season", [["default", "Default", ""], ["spring", "Spring", "spring"], ["summer", "Summer", "summer"], ["autumn", "Autumn", "autumn"], ["winter", "Winter", "winter"]]],
	["time", "Time of day", [["default", "Default", -1.0], ["dawn", "Dawn", 0.27], ["noon", "Noon", 0.5], ["dusk", "Dusk", 0.72], ["night", "Night", 0.9]]],
	["distance", "Rival distance", [["default", "Default", 1], ["near", "Near", 0], ["far", "Far", 2]]],
	["layout", "Start positions", [["default", "Default", 0], ["ring", "Ring round you", 1], ["random", "Random", 2]]],
	["fair", "Fair starts", [["default", "Default", false], ["fair", "On", true]]],
	["weather", "Starting weather", [["default", "Default", ""], ["clear", "Clear", "clear"], ["rain", "Rain", "rain"], ["storm", "Storm", "storm"], ["snow", "Snow", "snow"]]],
]
const MAP_OPTION_NAMES: Dictionary = {"forest": "Forest density", "water": "Water", "resources": "Resource abundance", "roughness": "Terrain roughness"}
var _personality: OptionButton = null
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
	if DisplayServer.get_name() != "headless":
		_scene = MenuBackdrop.new()
		_backdrop.add_child(_scene)
	_main_layer = Control.new()
	_main_layer.name = "MainLayer"
	_main_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_main_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.add_child(_main_layer)
	_page_centre = CenterContainer.new()
	_page_centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.add_child(_page_centre)
	var center: CenterContainer = _page_centre
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", ThemeFactory.dark_panel_style())
	panel.custom_minimum_size = Vector2(380, 0)
	center.add_child(panel)
	# Fields scroll (wheel, touchpad, drag); Start/Back sit in a footer that never scrolls away.
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	panel.add_child(outer)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll.follow_focus = true
	outer.add_child(_scroll)
	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 8)
	_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_column)
	_footer = VBoxContainer.new()
	_footer.add_theme_constant_override("separation", 6)
	outer.add_child(_footer)
	visible = false


## Caps the scroll area to the window so the footer buttons stay on screen at any resolution.
func _fit_scroll() -> void:
	if _scroll == null:
		return
	var avail: float = get_viewport().get_visible_rect().size.y - 140.0
	var wanted: float = _column.get_combined_minimum_size().y
	_scroll.custom_minimum_size = Vector2(maxf(380.0, _column.get_combined_minimum_size().x + 14.0), clampf(wanted, 120.0, maxf(160.0, avail)))


func is_open() -> bool:
	return visible


func open(start_page: String = PAGE_MAIN) -> void:
	if not visible:
		_was_paused = SimulationManager.paused
		SimulationManager.set_paused(true)
	visible = true
	if not get_viewport().size_changed.is_connected(_fit_scroll):
		get_viewport().size_changed.connect(_fit_scroll)
	show_page(start_page)


func close() -> void:
	if not visible:
		return
	visible = false
	SimulationManager.set_paused(_was_paused)
	if DisplayServer.get_name() != "headless" and not bool(GameSettings.preferences.get_value("tutorial_seen", false)):
		EventBus.command_show_tutorial.emit()


func show_page(new_page: String) -> void:
	page = new_page
	for child: Node in _column.get_children():
		_column.remove_child(child)
		child.queue_free()
	for child: Node in _footer.get_children():
		_footer.remove_child(child)
		child.queue_free()
	for child: Node in _main_layer.get_children():
		_main_layer.remove_child(child)
		child.queue_free()
	var on_home: bool = page == PAGE_MAIN or not [PAGE_SKIRMISH, PAGE_LOAD, PAGE_SETTINGS, PAGE_CAMPAIGN, PAGE_CREDITS].has(page)
	_page_centre.visible = not on_home
	_main_layer.visible = on_home
	# The picture shows through; sub-pages dim it so their panel reads clearly.
	_backdrop.color = Color(0.03, 0.03, 0.05, 0.0 if (on_home and _scene != null) else (0.45 if _scene != null else 0.93))
	match page:
		PAGE_SKIRMISH:
			_build_skirmish()
		PAGE_LOAD:
			_build_load()
		PAGE_SETTINGS:
			_build_settings()
		PAGE_CAMPAIGN:
			_build_campaign()
		PAGE_CREDITS:
			_build_credits()
		_:
			_build_main()
	_scroll.scroll_vertical = 0
	_fit_scroll.call_deferred()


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


func _button(text: String, callback: Callable, enabled: bool = true, tip: String = "", pinned: bool = false) -> Button:
	var button := Button.new()
	button.text = text
	button.theme = _theme
	button.custom_minimum_size = Vector2(0, 40)
	button.disabled = not enabled
	button.tooltip_text = tip
	if callback.is_valid():
		button.pressed.connect(callback)
	(_footer if pinned else _column).add_child(button)
	return button


func _header(subtitle: String) -> void:
	_column.add_child(_title("Age of Humans", 34))
	var sub: Label = _title(subtitle, 14)
	sub.modulate = Color(1, 1, 1, 0.7)
	_column.add_child(sub)
	_column.add_child(HSeparator.new())


# --- Pages ---------------------------------------------------------------------


func _build_main() -> void:
	var latest: String = latest_save_slot()
	var layer: Control = _main_layer
	# Title, top left
	var title_box := VBoxContainer.new()
	title_box.position = Vector2(34, 22)
	title_box.add_theme_constant_override("separation", 0)
	layer.add_child(title_box)
	var title := _title("AGE OF HUMANS", 54)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title.add_theme_color_override("font_color", Color("#ecd9a8"))
	title.add_theme_color_override("font_outline_color", Color("#1a1209"))
	title.add_theme_constant_override("outline_size", 8)
	title_box.add_child(title)
	var subtitle := _title(_t("menu.subtitle", "Medieval colony and defence").to_upper(), 20)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	subtitle.add_theme_color_override("font_color", Color("#e8b94a"))
	subtitle.add_theme_color_override("font_outline_color", Color("#1a1209"))
	subtitle.add_theme_constant_override("outline_size", 6)
	title_box.add_child(subtitle)
	# Main choices, right side
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 26)
	column.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	column.offset_left = -520.0
	column.offset_right = -80.0
	column.offset_top = -190.0
	column.offset_bottom = 190.0
	column.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	layer.add_child(column)
	var continue_tip: String = SaveManager.slot_summary(latest) if not latest.is_empty() else _t("menu.no_save", "No saved game yet")
	_plate(column, _t("menu.continue", "Continue"), "play", _on_continue, not latest.is_empty(), continue_tip)
	if session.campaign.is_running():
		_plate(column, _t("menu.restart", "Restart Scenario"), "flag", _on_start_campaign.bind(session.campaign.active))
	_plate(column, _t("menu.new_game", "New Game (Skirmish)"), "sword", show_page.bind(PAGE_SKIRMISH))
	_plate(column, _t("menu.campaign", "Campaign"), "scroll", show_page.bind(PAGE_CAMPAIGN))
	_plate(column, _t("menu.resume", "Back to Game"), "flag", close)
	# Bottom row: Load Game, emblem, Settings
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 40)
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -86.0
	bottom.offset_bottom = -22.0
	layer.add_child(bottom)
	_plate(bottom, _t("menu.load", "Load Game"), "folder", show_page.bind(PAGE_LOAD), has_any_save(), "", false)
	var emblem := EmblemArt.new()
	emblem.custom_minimum_size = Vector2(70, 70)
	bottom.add_child(emblem)
	_plate(bottom, _t("menu.settings", "Settings"), "gear", show_page.bind(PAGE_SETTINGS), true, "", false)
	# Corners: quit (door) and how to play (book)
	var quit_button: PlateButton = PlateButton.create("", "door", false)
	quit_button.custom_minimum_size = Vector2(60, 56)
	quit_button.tooltip_text = _t("menu.quit", "Quit")
	quit_button.position = Vector2(38, 640)
	quit_button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	quit_button.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	quit_button.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	quit_button.badge.position = Vector2(0, 0)
	quit_button.pressed.connect(_on_quit)
	layer.add_child(quit_button)
	var help_button: PlateButton = PlateButton.create("", "book", false)
	help_button.custom_minimum_size = Vector2(60, 56)
	help_button.tooltip_text = _t("menu.help", "How to Play")
	help_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	help_button.offset_left = -100.0
	help_button.offset_top = -78.0
	help_button.offset_right = -40.0
	help_button.offset_bottom = -22.0
	help_button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	help_button.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	help_button.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	help_button.badge.position = Vector2(0, 0)
	help_button.pressed.connect(_on_help)
	layer.add_child(help_button)
	# Language, top right
	var language_box := HBoxContainer.new()
	language_box.name = "LanguageBox"
	language_box.add_theme_constant_override("separation", 8)
	language_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	language_box.offset_left = -300.0
	language_box.offset_top = 22.0
	language_box.offset_right = -34.0
	language_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	layer.add_child(language_box)
	var language_label := Label.new()
	language_label.text = _t("hud.language", "Language:")
	language_label.add_theme_font_override("font", ThemeFactory.serif_font())
	language_label.add_theme_font_size_override("font_size", 18)
	language_label.add_theme_color_override("font_color", Color("#f1e6cc"))
	language_label.add_theme_color_override("font_outline_color", Color("#1a1209"))
	language_label.add_theme_constant_override("outline_size", 5)
	language_box.add_child(language_label)
	var selector := OptionButton.new()
	selector.name = "LanguageSelector"
	selector.theme = _theme
	selector.custom_minimum_size = Vector2(150, 34)
	var current: String = String(session.hud.localization.get_locale()) if session != null and session.hud != null else "en"
	for entry: Array in HUD.LOCALES:
		selector.add_item(String(entry[1]))
		selector.set_item_metadata(selector.item_count - 1, String(entry[0]))
		if String(entry[0]) == current:
			selector.select(selector.item_count - 1)
	selector.item_selected.connect(func(index: int) -> void:
		var code: String = String(selector.get_item_metadata(index))
		session.hud.set_locale(code)
		GameSettings.preferences.set_locale(code)
		show_page.call_deferred(PAGE_MAIN))
	language_box.add_child(selector)
	var version := Label.new()
	version.text = "Version " + GameSettings.get_game_version()
	version.add_theme_font_size_override("font_size", 11)
	version.add_theme_color_override("font_color", Color("#cfc2a0"))
	version.position = Vector2(26, 700)
	layer.add_child(version)


func _plate(parent: Control, text: String, glyph: String, callback: Callable, enabled: bool = true, tip: String = "", big: bool = true) -> PlateButton:
	var button: PlateButton = PlateButton.create(text, glyph, big)
	button.disabled = not enabled
	button.tooltip_text = tip
	if callback.is_valid():
		button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _build_skirmish() -> void:
	_header(_t("menu.skirmish", "Skirmish"))
	var mode_row := HBoxContainer.new()
	var mode_label := Label.new()
	mode_label.text = _t("menu.mode", "Game mode")
	mode_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mode_row.add_child(mode_label)
	_mode = OptionButton.new()
	_mode.theme = _theme
	for mode_id: String in ModeSystem.IDS:
		_mode.add_item(_t("mode." + mode_id, ModeSystem.label_of(mode_id)))
	_mode.item_selected.connect(_on_mode_selected)
	mode_row.add_child(_mode)
	_column.add_child(mode_row)
	_mode_text = Label.new()
	_mode_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mode_text.custom_minimum_size = Vector2(420, 0)
	_mode_text.text = _t("mode.desc.custom", ModeSystem.description_of(ModeSystem.CUSTOM))
	_column.add_child(_mode_text)
	# Civilization: sets how the player's buildings look and a small bonus; rivals always get others.
	var civ_row := HBoxContainer.new()
	var civ_label := Label.new()
	civ_label.text = Tx.t("Your civilization")
	civ_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	civ_row.add_child(civ_label)
	_civ_picker = OptionButton.new()
	_civ_picker.theme = _theme
	for civ_id: String in Civilizations.ids():
		_civ_picker.add_item("%s: %s" % [Civilizations.display_name(civ_id), Civilizations.localized(civ_id, "epithet")])
	var wanted: int = Civilizations.ids().find(session.player_civ) if session != null else 0
	_civ_picker.select(maxi(0, wanted))
	civ_row.add_child(_civ_picker)
	_column.add_child(civ_row)
	_civ_text = Label.new()
	_civ_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_civ_text.custom_minimum_size = Vector2(420, 0)
	_civ_text.add_theme_font_size_override("font_size", 12)
	_column.add_child(_civ_text)
	_civ_picker.item_selected.connect(func(index: int) -> void: _show_civ(index))
	_show_civ(maxi(0, wanted))
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = _t("menu.difficulty", "Enemy skill")
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	_difficulty = OptionButton.new()
	_difficulty.theme = _theme
	for i: int in range(AiProfile.level_count()):
		_difficulty.add_item(_t("menu.level." + str(i), AiProfile.level_name(i)))
	_difficulty.select(2)
	_difficulty.tooltip_text = _t("menu.level.tip", "Higher levels scout, counter your army, flank, retreat and regroup; they do not just hit harder.")
	row.add_child(_difficulty)
	_column.add_child(row)
	var personality_row := HBoxContainer.new()
	var personality_label := Label.new()
	personality_label.text = _t("menu.personality", "Rival personality")
	personality_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	personality_row.add_child(personality_label)
	_personality = OptionButton.new()
	_personality.theme = _theme
	_personality.add_item(_t("menu.personality.random", "Random (by map seed)"))
	for entry: Dictionary in AiProfile.PERSONALITIES:
		_personality.add_item(_t("personality." + String(entry["id"]), String(entry["label"])))
	_personality.select(0)
	personality_row.add_child(_personality)
	_column.add_child(personality_row)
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
	_opponent_row = opponent_row
	var map_row := HBoxContainer.new()
	var map_label := Label.new()
	map_label.text = _t("menu.map_type", "Map type")
	map_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_row.add_child(map_label)
	_map_type = OptionButton.new()
	_map_type.theme = _theme
	for map_id: String in MapTypes.MENU:
		_map_type.add_item(_t("map." + map_id, String(MapTypes.NAMES[map_id])))
	_map_type.tooltip_text = String(MapTypes.DESCRIPTIONS["classic"])
	_map_type.item_selected.connect(func(index: int) -> void: _map_type.tooltip_text = _t("map.desc." + MapTypes.MENU[index], String(MapTypes.DESCRIPTIONS[MapTypes.MENU[index]])))
	map_row.add_child(_map_type)
	_column.add_child(map_row)
	# Map size: a preference that applies the next time the game starts.
	var size_row := HBoxContainer.new()
	var size_label := Label.new()
	size_label.text = _t("menu.map_size", "Map size")
	size_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_row.add_child(size_label)
	_map_size = OptionButton.new()
	_map_size.theme = _theme
	for i: int in range(MapSizes.CELLS.size()):
		_map_size.add_item("%s (%d x %d)" % [_t("menu.map_size." + String(MapSizes.NAMES[i]).to_lower(), String(MapSizes.NAMES[i])), MapSizes.CELLS[i], MapSizes.CELLS[i]])
	_map_size.select(MapSizes.saved_index())
	_active_map_size = MapSizes.saved_index()
	size_row.add_child(_map_size)
	_column.add_child(size_row)
	_map_size_note = Label.new()
	_map_size_note.add_theme_font_size_override("font_size", 12)
	_map_size_note.add_theme_color_override("font_color", ThemeFactory.GOLD)
	_map_size_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_map_size_note.visible = false
	_map_size.item_selected.connect(func(index: int) -> void:
		MapSizes.store(index)
		_map_size_note.visible = index != _active_map_size
		_map_size_note.text = _t("menu.map_size.restart", "The new size applies after you restart the game."))
	_column.add_child(_map_size_note)
	# Four optional scales on top of the map type: each Low / Normal / High.
	for option: String in MapTypes.OPTION_KEYS:
		var option_row := HBoxContainer.new()
		var option_label := Label.new()
		option_label.text = _t("menu.map_option." + option, String(MAP_OPTION_NAMES[option]))
		option_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		option_row.add_child(option_label)
		var picker := OptionButton.new()
		picker.theme = _theme
		picker.add_item(_t("menu.level.low", "Low"))
		picker.add_item(_t("menu.level.normal", "Normal"))
		picker.add_item(_t("menu.level.high", "High"))
		picker.select(1)
		option_row.add_child(picker)
		_map_options[option] = picker
		picker.item_selected.connect(func(_i: int) -> void: _refresh_map_preview())
		_column.add_child(option_row)
	# Start conditions: season, time of day and weather ("Default" keeps the usual spring morning, clear).
	for entry: Array in START_CHOICES:
		var start_row := HBoxContainer.new()
		var start_label := Label.new()
		start_label.text = _t("menu.start." + String(entry[0]), String(entry[1]))
		start_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		start_row.add_child(start_label)
		var start_picker := OptionButton.new()
		start_picker.theme = _theme
		for choice: Array in entry[2]:
			start_picker.add_item(_t("menu.start.choice." + String(choice[0]), String(choice[1])))
		start_row.add_child(start_picker)
		_start_pickers[String(entry[0])] = start_picker
		_column.add_child(start_row)
	_map_preview = TextureRect.new()
	_map_preview.custom_minimum_size = Vector2(192, 192)
	_map_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_map_preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_map_preview.tooltip_text = _t("menu.map_preview.tip", "A preview of the map you will get (the red mark is your keep). A typed seed shows that exact map.")
	_column.add_child(_map_preview)
	_map_type.item_selected.connect(func(_i: int) -> void: _refresh_map_preview())
	call_deferred("_refresh_map_preview")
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
	_lords_row = lords_row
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
	_seed_edit.text_submitted.connect(func(_text: String) -> void: _refresh_map_preview())
	_seed_edit.focus_exited.connect(_refresh_map_preview)
	seed_row.add_child(_seed_edit)
	_column.add_child(seed_row)
	_button(_t("menu.start", "Start"), _on_start_skirmish, true, "", true)
	_button(_t("menu.back", "Back"), show_page.bind(PAGE_MAIN), true, "", true)


func _build_load() -> void:
	_header(_t("menu.load", "Load Game"))
	for entry: Dictionary in SaveManager.list_saves():
		var text: String = "%s  %s" % [String(entry["name"]), String(entry["summary"])]
		_button(text, _on_load_slot.bind(String(entry["slot"])), true, String(entry["stamp"]))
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
	_button(_t("menu.credits", "Credits"), show_page.bind(PAGE_CREDITS))
	_button(_t("menu.back", "Back"), show_page.bind(PAGE_MAIN))


func _build_credits() -> void:
	_header(_t("menu.credits", "Credits"))
	var text := Label.new()
	text.text = CREDITS_TEXT
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(620, 0)
	_column.add_child(text)
	_button(_t("menu.back", "Back"), show_page.bind(PAGE_SETTINGS))


# --- Actions -------------------------------------------------------------------


## The most recently written save slot, or "" when there are none.
func latest_save_slot() -> String:
	var saves: Array[Dictionary] = SaveManager.list_saves()
	return String(saves[0]["slot"]) if not saves.is_empty() else ""


func has_any_save() -> bool:
	return not latest_save_slot().is_empty()


func _on_continue() -> void:
	_on_load_slot(latest_save_slot())


func _on_load_slot(slot: String) -> void:
	if slot.is_empty():
		return
	if GameManager.loading:
		return
	_was_paused = false
	if not await GameManager.load_game_with_screen(slot, close):
		_was_paused = true


func _on_start_skirmish() -> void:
	var real_display: bool = DisplayServer.get_name() != "headless"
	var loading: LoadingScreen = null
	if real_display:
		loading = LoadingScreen.new()
		session.add_child(loading)
		loading.set_progress(0.03, "Preparing…")
		session.load_progress = loading.set_progress
		# Let the loading screen appear before the (blocking) world generation starts.
		await get_tree().process_frame
		await get_tree().process_frame
	_start_skirmish_now()
	if loading != null:
		session.load_progress = Callable()
		loading.set_progress(0.97, "Building the view…")
		await get_tree().process_frame
		await get_tree().process_frame
		loading.set_progress(1.0, "Ready")
		await get_tree().process_frame
		loading.queue_free()


## Modes other than Custom fix the opponent; hide the options that no longer apply.
func _on_mode_selected(index: int) -> void:
	var id: String = ModeSystem.IDS[index]
	_mode_text.text = _t("mode.desc." + id, ModeSystem.description_of(id))
	var custom: bool = id == ModeSystem.CUSTOM
	_opponent_row.visible = custom
	_lords_row.visible = custom or id == ModeSystem.CONQUEST or id == ModeSystem.KOTH or id == ModeSystem.NAVAL


func _start_choice(key: String, fallback: Variant) -> Variant:
	var picker: OptionButton = _start_pickers.get(key, null) as OptionButton
	if picker == null:
		return fallback
	for entry: Array in START_CHOICES:
		if String(entry[0]) == key:
			return (entry[2] as Array)[clampi(picker.selected, 0, (entry[2] as Array).size() - 1)][2]
	return fallback


## Redraws the map preview for the chosen type, options and seed (a sample seed when none is typed).
func _refresh_map_preview() -> void:
	if _map_preview == null or session == null or session.config == null or _map_type == null:
		return
	var typed: String = _seed_edit.text.strip_edges() if _seed_edit != null else ""
	var preview_seed: int = absi(int(typed)) if typed.is_valid_int() else 1
	var chosen: Dictionary = {}
	for option: String in _map_options.keys():
		var scale: float = MapTypes.LEVELS[clampi((_map_options[option] as OptionButton).selected, 0, MapTypes.LEVELS.size() - 1)]
		if not is_equal_approx(scale, 1.0):
			chosen[option] = scale
	var size: Vector2i = Vector2i(session.config.get_int("world.width", 128), session.config.get_int("world.height", 128))
	var built: Dictionary = MapBuilder.build(session.config, size, MapTypes.MENU[_map_type.selected], chosen, preview_seed, true)
	_map_preview.texture = ImageTexture.create_from_image(MapBuilder.preview_image(session.config, size, built, 2))


var _civ_picker: OptionButton = null
var _civ_text: Label = null


func _show_civ(index: int) -> void:
	var civ_id: String = Civilizations.ids()[clampi(index, 0, Civilizations.ids().size() - 1)]
	if _civ_text != null:
		_civ_text.text = "%s\n%s %s" % [Civilizations.localized(civ_id, "description"), Tx.t("Bonus:"), Civilizations.localized(civ_id, "bonus_text")]


func _start_skirmish_now() -> void:
	var seed_value: int = int(Time.get_unix_time_from_system())
	var typed: String = _seed_edit.text.strip_edges() if _seed_edit != null else ""
	if typed.is_valid_int():
		seed_value = absi(int(typed))
	var skill: int = _difficulty.selected if _difficulty != null else 2
	var level: int = AiProfile.legacy_for_level(skill)
	var personality: String = ""
	if _personality != null and _personality.selected > 0:
		personality = String(AiProfile.PERSONALITIES[_personality.selected - 1]["id"])
	_was_paused = false
	if session != null and _civ_picker != null:
		session.set_player_civ(Civilizations.ids()[clampi(_civ_picker.selected, 0, Civilizations.ids().size() - 1)])
	if session != null and _clothing != null:
		session.player_color = _clothing.selected
	if session != null and _map_type != null:
		session.next_map_type = MapTypes.MENU[_map_type.selected]
		var chosen: Dictionary = {}
		for option: String in _map_options.keys():
			var scale: float = MapTypes.LEVELS[clampi((_map_options[option] as OptionButton).selected, 0, MapTypes.LEVELS.size() - 1)]
			if not is_equal_approx(scale, 1.0):
				chosen[option] = scale
		session.next_map_options = chosen
		session.next_start_season = String(_start_choice("season", ""))
		session.next_start_time = float(_start_choice("time", -1.0))
		session.next_start_weather = String(_start_choice("weather", ""))
		session.next_rival_distance = int(_start_choice("distance", 1))
		session.next_start_layout = int(_start_choice("layout", 0))
		session.next_fair_start = bool(_start_choice("fair", false))
	var mode_id: String = ModeSystem.IDS[_mode.selected] if _mode != null else ModeSystem.CUSTOM
	if mode_id != ModeSystem.CUSTOM:
		var chosen_lords: int = (_lords.selected + 1) if _lords != null else 2
		if session.start_mode(mode_id, seed_value, level, chosen_lords, skill, personality, _resources.selected if _resources != null else 1):
			close()
		else:
			_was_paused = true
		return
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
		if session.start_rival_game(seed_value, level, (_lords.selected + 1) if _lords != null else 1, skill, personality):
			session.apply_start_resources(wealth)
			close()
		else:
			_was_paused = true
		return
	if GameManager.start_new_game(seed_value):
		session.raid_system.set_difficulty(level)
		session.raid_system.set_ai_level(skill)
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
