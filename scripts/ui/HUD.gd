class_name HUD
extends CanvasLayer

## Fixed-screen classic RTS HUD. It reads system snapshots and emits commands
## through EventBus; it never mutates simulation state directly.

var resource_manager: ResourceManager = null
var population_manager: PopulationManager = null
var building_manager: BuildingManager = null
var calendar_manager: CalendarManager = null
var world_manager: WorldManager = null
var grid: GridManager = null
var camera_controller: CameraController = null
var placement_manager: PlacementManager = null

var root: Control = null
var top_bar: PanelContainer = null
var bottom_bar: PanelContainer = null
## Space hides or shows the bottom panel; the selection stays as it is.
var bottom_panel_shown: bool = true
var selection_actions: SelectionActions = null
var selection_summary_provider: Callable = Callable()
var _bottom_tween: Tween = null
const BOTTOM_SLIDE_SECONDS: float = 0.22
var notification_box: VBoxContainer = null
var objective_manager: ObjectiveManager = null
var objectives_panel: ObjectivesPanel = null
## Returns the scenario goal lines [{text, done}] for the objectives panel.
var goal_provider: Callable = Callable()
var top_right_column: VBoxContainer = null
var drag_overlay: DragSelectionOverlay = null
var building_badges: BuildingBadges = null
var minimap: Minimap = null
var minimap_panel: PanelContainer = null
var notification_log: NotificationLog = null
var notification_history_label: RichTextLabel = null
var notification_toggle_button: Button = null
var notification_history_visible: bool = false
var localization: LocalizationRepository = null
var workplace_system: WorkplaceSystem = null
var workplace_info_label: Label = null
var wall_toggle_button: Button = null
var slot_button: Button = null
var save_dialog: SaveLoadDialog = null
var settings_dialog: SettingsDialog = null
var choice_dialog: ChoiceDialog = null
var diplomacy_dialog: DiplomacyDialog = null
var tutorial_dialog: TutorialDialog = null
var alarm_overlay: AlarmOverlay = null
var current_speed: float = 1.0
var wall_repeat_on: bool = false
var player_color_index: int = 0
var help_panel: PanelContainer = null
var trade_panel: PanelContainer = null
var trade_list: VBoxContainer = null
var trade_source: TradeSystem = null
var research_panel: PanelContainer = null
var resource_panel: ResourcePanel = null
var object_panel: WorldObjectPanel = null
var _object_cell: Vector2i = Vector2i(-1, -1)
var _object_animal: int = -1
var area_panel: WorkAreaPanel = null
var _areas_hidden_for_aim: bool = false
var banner_panel: BannerPanel = null
var banner_system: BannerSystem = null
var work_area_system: WorkAreaSystem = null
var daily_life: DailyLifeSystem = null
var view3d_inspecting: int = -1
var tech_button: Button = null
var research_source: ResearchSystem = null
var sfx_source: SfxPlayer = null
var ending_panel: PanelContainer = null
var ending_title: Label = null
var ending_text: Label = null
var ending_continue: Button = null
var ending_source: EndingSystem = null
var locale_selector: OptionButton = null
var _localized_controls: Array[Dictionary] = []
const LOCALES: Array[Array] = [["en", "English"], ["es", "Español"]]

const TOP_H: float = 66.0
const BOTTOM_H: float = 196.0
const LEFT_W: float = 236.0
const BUILD_W: float = 466.0
## Days of resource history behind the per-day change shown in the top bar.
const RATE_WINDOW_DAYS: int = 3
const SECTION_GAP: int = 8
const STORAGE_WARN_MS: int = 20000
var _storage_warned: Dictionary = {}
var info_panel: PanelContainer = null
var menu_panel: PanelContainer = null
var menu_button: Button = null
var banner_label: Label = null
var top_labels: Dictionary = {}
var top_icons: Dictionary = {}
var subsistence_system: SubsistenceSystem = null
var garrison_system: GarrisonSystem = null
var post_system: PostSystem = null
var ship_system: ShipSystem = null
var ship_label: Label = null
var ship_box: HBoxContainer = null
var ship_buttons: Dictionary = {}
var ship_recall_button: Button = null
var post_label: Label = null
var post_box: HBoxContainer = null
var post_man_button: Button = null
var post_release_button: Button = null
var post_all_button: Button = null
var post_select_button: Button = null
var garrison_label: Label = null
var garrison_box: HBoxContainer = null
var garrison_one_button: Button = null
var garrison_all_button: Button = null
var bell_button: Button = null
const ICON_KEYS: Array[String] = ["population", "wood", "stone", "food", "iron", "gold"]
const ICON_KEYS_ORDER: Array[String] = ["food", "wood", "stone", "iron", "gold", "population"]
var portrait: PortraitView = null
var left_labels: Dictionary = {}
var health_bar: ProgressBar = null
var command_buttons: Dictionary = {}
var building_info_label: Label = null
var building_card: PanelContainer = null
var building_info_box: VBoxContainer = null
var building_workers_label: Label = null
var building_icon: TextureRect = null
var build_area_box: VBoxContainer = null
var card_back_button: Button = null
var info_title_label: Label = null
var demolish_tool_active: bool = false
var _food_history: Array = []
var building_card_title: Label = null
var building_hint_label: Label = null
var demolish_button: Button = null
var repair_button: Button = null
var upgrade_button: Button = null
var recruit_button: Button = null
var train_spear_button: Button = null
var train_archer_button: Button = null
var train_horse_button: Button = null
var train_ram_button: Button = null
## The advanced grades (swordsman, crossbowman, scout), keyed by kind.
var grade_buttons: Dictionary = {}
var train_catapult_button: Button = null
var rally_button: Button = null
var rally_clear_button: Button = null
var gate_button: Button = null
var inspect_button: Button = null
var gate_pair_button: Button = null
var gate_mode_box: HBoxContainer = null
var gate_mode_buttons: Array[Button] = []
var defense_system: DefenseSystem = null
var unassign_button: Button = null
var placement_panel: PanelContainer = null
var military_system: MilitarySystem = null
var growth_system: GrowthSystem = null
var train_button: Button = null
var training_label: Label = null
## Called with a building id; returns what it is training ("" when nothing).
var training_provider: Callable = Callable()
var queue_provider: Callable = Callable()
var _queue_refreshing: bool = false
var queue_strip: QueueStrip = null
var queue_controls: HBoxContainer = null
var queue_pause_button: Button = null
var queue_repeat_button: Button = null
var queue_status_label: Label = null
var queue_status_provider: Callable = Callable()
var popularity_system: PopularitySystem = null
var weather_system: WeatherSystem = null
var popularity_button: Button = null
var kingdom_panel: PanelContainer = null
var kingdom_label: Label = null
var ration_label: Label = null
var tax_label: Label = null
var idle_button: Button = null
var granary_box: VBoxContainer = null
var granary_stock_label: Label = null
var keep_box: VBoxContainer = null
var keep_info_label: Label = null
var food_rows: Dictionary = {}
const FOOD_NAMES: Dictionary = {"bread": "Bread", "meat": "Meat", "fish": "Fish", "apples": "Apples", "food": "Grain & other"}
var placement_status_label: Label = null
var tool_buttons: Dictionary = {}
var speed_buttons: Dictionary = {}
var build_buttons: Dictionary = {}
var build_menu: Container = null
var build_tab_buttons: Dictionary = {}
var build_empty_label: Label = null
var active_build_tab: String = BuildCategories.DEFAULT_TAB
var top_rates: Dictionary = {}
var rank_label: Label = null
var rank_badge: RankBadge = null
var notification_panel: PanelContainer = null
var building_icon_frame: PanelContainer = null
var _bi_health: Label = null
var _bi_bar: ProgressBar = null
var top_logo: Control = null
var top_banner: Control = null
var info_row_main: Control = null
var active_building_id: String = ""
var build_preview: Control = null
var _build_tab_row: Control = null
var _build_list_column: Control = null
var _build_back_button: Button = null
var _build_title_label: Label = null
var build_view_open: bool = false
var _bp_icon: TextureRect = null
var _bp_name: Label = null
var _bp_desc: Label = null
var _bp_costs: HBoxContainer = null
var _bp_hint: Label = null
var _bp_health: Label = null
var _bp_health_row: Control = null
var _bp_button: Button = null
var _preview_id: String = ""
var _hover_id: String = ""
var _new_buildings: Dictionary = {}
var side_buttons: Dictionary = {}
var top_title: Control = null
var top_rank_cell: Control = null
var settlement_rank: SettlementRank = null
var _rate_history: Array[Dictionary] = []
var _build_costs: Dictionary = {}
var _selected_villagers: Array = []
var military_panel: VBoxContainer = null
var stance_buttons: Array[Button] = []
var formation_row: HFlowContainer = null
var formation_buttons: Array[Button] = []
var _selected_villager_ids: Dictionary = {}
var _selection_refresh_pending: bool = false
var _selected_building_id: int = -1
var _last_minimap_refresh: int = 0


func setup(
	resources: ResourceManager,
	population: PopulationManager,
	buildings: BuildingManager,
	calendar: CalendarManager,
	world: WorldManager,
	grid_manager: GridManager,
	camera: CameraController,
	placement: PlacementManager
) -> void:
	resource_manager = resources
	population_manager = population
	building_manager = buildings
	calendar_manager = calendar
	world_manager = world
	grid = grid_manager
	camera_controller = camera
	placement_manager = placement


func _ready() -> void:
	notification_log = NotificationLog.new(32)
	localization = LocalizationRepository.new()
	localization.setup(
		GameSettings.preferences.get_locale(GameSettings.get_string("localization.locale", "en")),
		GameSettings.get_string("localization.fallback_locale", "en")
	)
	if localization.strings.is_empty():
		localization.set_locale(GameSettings.get_string("localization.fallback_locale", "en"))
	Tx.repo = localization
	_build_ui()
	_connect_signals()
	root.resized.connect(_fit_top_bar)
	_fit_top_bar.call_deferred()
	CursorStyles.apply()
	_populate_build_menu()
	refresh()


func _build_ui() -> void:
	var theme: Theme = ThemeFactory.button_theme()
	root = Control.new()
	root.name = "HUDRoot"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	top_bar = _make_frame("TopBar", Control.PRESET_TOP_WIDE, 0.0, 0.0, 0.0, TOP_H)
	var bar_style: StyleBoxTexture = ThemeFactory.dark_panel_style() as StyleBoxTexture
	bar_style.content_margin_top = 4.0
	bar_style.content_margin_bottom = 4.0
	bar_style.content_margin_left = 10.0
	bar_style.content_margin_right = 12.0
	top_bar.add_theme_stylebox_override("panel", bar_style)
	top_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	var top_row := HBoxContainer.new()
	top_row.name = "TopRow"
	top_row.add_theme_constant_override("separation", 8)
	top_bar.add_child(top_row)

	# Logo banner: emblem, title and the calendar date on a royal-blue plate.
	var banner := PanelContainer.new()
	banner.name = "TitleBanner"
	var banner_style := StyleBoxFlat.new()
	banner_style.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	banner_style.border_color = Color("#2d62b4")
	banner_style.border_width_right = 9
	banner_style.set_corner_radius_all(1)
	banner_style.content_margin_left = 6.0
	banner_style.content_margin_right = 12.0
	banner_style.content_margin_top = 1.0
	banner_style.content_margin_bottom = 1.0
	top_banner = banner
	banner.add_theme_stylebox_override("panel", banner_style)
	top_row.add_child(banner)
	var banner_row := HBoxContainer.new()
	banner_row.add_theme_constant_override("separation", 8)
	banner.add_child(banner_row)
	var emblem := EmblemArt.new()
	top_logo = emblem
	emblem.name = "TopLogo"
	emblem.custom_minimum_size = Vector2(40, 40)
	emblem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	banner_row.add_child(emblem)
	var title_box := VBoxContainer.new()
	top_title = title_box
	title_box.name = "TitleBox"
	title_box.alignment = BoxContainer.ALIGNMENT_CENTER
	title_box.custom_minimum_size = Vector2(158, 0)
	title_box.add_theme_constant_override("separation", -3)
	banner_row.add_child(title_box)
	banner_label = Label.new()
	banner_label.name = "TopBanner"
	_bind_localized(banner_label, "hud.banner", "AGE OF HUMANS")
	banner_label.clip_text = true
	banner_label.add_theme_font_size_override("font_size", 18)
	banner_label.add_theme_color_override("font_color", Color("#f6e7b8"))
	banner_label.add_theme_font_override("font", ThemeFactory.serif_font())
	title_box.add_child(banner_label)
	var calendar_label := Label.new()
	calendar_label.name = "Top_calendar"
	calendar_label.clip_text = true
	calendar_label.mouse_filter = Control.MOUSE_FILTER_PASS
	calendar_label.add_theme_font_size_override("font_size", 11)
	calendar_label.add_theme_color_override("font_color", Color("#b9c4de"))
	top_labels["calendar"] = calendar_label
	title_box.add_child(calendar_label)

	# Resources: a large icon, the amount and the net change per day, split by thin gold rules.
	var top_row_resources := HBoxContainer.new()
	top_row_resources.name = "ResourceRow"
	top_row_resources.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row_resources.alignment = BoxContainer.ALIGNMENT_CENTER
	top_row_resources.add_theme_constant_override("separation", 4)
	top_row.add_child(top_row_resources)
	for key: String in ICON_KEYS_ORDER:
		var label := Label.new()
		label.name = "Top_" + key
		label.text = "0"
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.custom_minimum_size = Vector2(34, 0)
		label.add_theme_font_size_override("font_size", 19)
		label.add_theme_color_override("font_color", Color("#fff6dc"))
		label.mouse_filter = Control.MOUSE_FILTER_PASS
		top_labels[key] = label
		var rate := Label.new()
		rate.name = "TopRate_" + key
		rate.add_theme_font_size_override("font_size", 12)
		rate.add_theme_color_override("font_color", Color("#9d927a"))
		rate.mouse_filter = Control.MOUSE_FILTER_PASS
		top_rates[key] = rate
		var cell := HBoxContainer.new()
		cell.name = "TopCell_" + key
		cell.mouse_filter = Control.MOUSE_FILTER_PASS
		cell.add_theme_constant_override("separation", 6)
		cell.alignment = BoxContainer.ALIGNMENT_CENTER
		cell.custom_minimum_size = Vector2(82, 0)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if key == "population":
			# Click the population to jump to the next idle villager.
			var jump_idle: Callable = func(event: InputEvent) -> void:
				if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
					EventBus.command_select_idle.emit()
			cell.gui_input.connect(jump_idle)
			label.gui_input.connect(jump_idle)
			rate.gui_input.connect(jump_idle)
			cell.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var icon := ResourceIcon.new(key)
		icon.name = "TopIcon_" + key
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.custom_minimum_size = Vector2(30, 30)
		top_icons[key] = icon
		cell.add_child(icon)
		var column := VBoxContainer.new()
		column.name = "TopColumn_" + key
		column.alignment = BoxContainer.ALIGNMENT_CENTER
		column.add_theme_constant_override("separation", -4)
		column.mouse_filter = Control.MOUSE_FILTER_PASS
		column.add_child(label)
		column.add_child(rate)
		cell.add_child(column)
		top_row_resources.add_child(cell)
		if key != ICON_KEYS_ORDER[ICON_KEYS_ORDER.size() - 1]:
			top_row_resources.add_child(_top_divider())

	# Settlement rank (the game's progression: hamlet, village, town, city) as an age badge.
	top_row.add_child(_top_divider())
	var rank_cell := HBoxContainer.new()
	top_rank_cell = rank_cell
	rank_cell.name = "RankCell"
	rank_cell.mouse_filter = Control.MOUSE_FILTER_PASS
	rank_cell.add_theme_constant_override("separation", 8)
	rank_badge = RankBadge.new()
	rank_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rank_cell.add_child(rank_badge)
	rank_label = Label.new()
	rank_label.name = "TopRank"
	rank_label.text = "Hamlet"
	rank_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rank_label.add_theme_font_size_override("font_size", 19)
	rank_label.add_theme_font_override("font", ThemeFactory.serif_font())
	rank_label.add_theme_color_override("font_color", ThemeFactory.GOLD)
	rank_label.mouse_filter = Control.MOUSE_FILTER_PASS
	rank_cell.add_child(rank_label)
	top_row.add_child(rank_cell)
	top_row.add_child(_top_divider())

	# Game speed (pause, normal, fast, faster), the bell and the settings menu.
	var speed_box := HBoxContainer.new()
	speed_box.name = "SpeedBox"
	speed_box.add_theme_constant_override("separation", 4)
	# speed, localization key, English fallback, icon
	var speeds: Array = [
		[0.0, "hud.speed.pause", "Pause", "pause"],
		[1.0, "hud.speed.normal", "Normal speed", "play"],
		[2.0, "hud.speed.fast", "Fast", "fast"],
		[4.0, "hud.speed.very_fast", "Very fast", "faster"],
	]
	for entry: Array in speeds:
		var speed_value: float = float(entry[0])
		var speed_button := _make_icon_button(String(entry[3]), theme, true, 42)
		speed_button.name = "Speed_%d" % int(speed_value)
		speed_button.tooltip_text = localization.translate(String(entry[1]), String(entry[2]))
		speed_button.pressed.connect(Callable(self, "_on_speed_button").bind(speed_value))
		speed_buttons[speed_value] = speed_button
		speed_button.visible = not is_equal_approx(speed_value, 1.0)
		speed_box.add_child(speed_button)
	top_row.add_child(speed_box)
	menu_button = _make_icon_button("gear", theme, true, 42)
	menu_button.name = "MenuButton"
	menu_button.tooltip_text = localization.translate("hud.menu", "Menu")
	menu_button.toggled.connect(Callable(self, "_on_menu_toggled"))
	top_row.add_child(menu_button)

	bottom_bar = _make_frame("BottomToolbar", Control.PRESET_BOTTOM_WIDE, 0.0, -BOTTOM_H, 0.0, 0.0)
	var bottom_row := HBoxContainer.new()
	bottom_row.add_theme_constant_override("separation", SECTION_GAP)
	bottom_bar.add_child(bottom_row)

	# Left section: play speed over the minimap.
	minimap_panel = _section_panel("MinimapPanel", Vector2(250, 0))
	minimap_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	minimap_panel.size_flags_stretch_ratio = 22.0
	var left_column := VBoxContainer.new()
	left_column.add_theme_constant_override("separation", 6)
	var panel_row := HBoxContainer.new()
	panel_row.add_theme_constant_override("separation", 6)
	minimap_panel.add_child(panel_row)
	left_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel_row.add_child(left_column)
	bell_button = _make_button("", theme, true)
	bell_button.name = "BellButton"
	bell_button.name = "BellButton"
	ThemeFactory.style_tile_button(bell_button)
	bell_button.custom_minimum_size = Vector2(22, 22)
	bell_button.tooltip_text = localization.translate("hud.bell.tooltip", "Village bell: everyone takes shelter in the nearest keep or tower. Ring again to go back to work.")
	var bell_icon := BellIcon.new()
	bell_icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	bell_button.add_child(bell_icon)
	bell_button.pressed.connect(func() -> void: EventBus.command_ring_bell.emit())
	# Vertical strip of panel shortcuts beside the map: research, trade, help, 2D/3D view.
	var side_column := VBoxContainer.new()
	side_column.name = "SideButtons"
	side_column.add_theme_constant_override("separation", 3)
	panel_row.add_child(side_column)
	for state: String in ["normal", "hover", "pressed"]:
		var bell_style := StyleBoxFlat.new()
		bell_style.bg_color = Color("#1d140b") if state == "normal" else Color("#33240f")
		bell_style.border_color = Color("#d8b45c")
		bell_style.set_border_width_all(2)
		bell_style.set_corner_radius_all(11)
		bell_button.add_theme_stylebox_override(state, bell_style)
	side_column.add_child(bell_button)
	for entry: Array in [["research", "book", "Research"], ["trade", "coins", "Trade"], ["resources", "cat_industry", "Resource limits"], ["areas", "cat_farms", "Work areas"], ["banners", "rally", "Banners and flags"], ["mood", "heart", "Mood of your people"]]:
		var side_button: Button = _make_icon_button(String(entry[1]), theme, entry[0] == "mood", 22)
		side_button.name = "Side_" + String(entry[0])
		for state: String in ["normal", "hover", "pressed"]:
			var round_style := StyleBoxFlat.new()
			round_style.bg_color = Color("#1d140b") if state == "normal" else Color("#33240f")
			round_style.border_color = Color("#d8b45c")
			round_style.set_border_width_all(2)
			round_style.set_corner_radius_all(11)
			side_button.add_theme_stylebox_override(state, round_style)
		side_button.tooltip_text = localization.translate("hud.side." + String(entry[0]), String(entry[2]))
		side_buttons[String(entry[0])] = side_button
		side_column.add_child(side_button)
	side_buttons["research"].pressed.connect(func() -> void: EventBus.command_toggle_research.emit())
	side_buttons["trade"].pressed.connect(func() -> void: EventBus.command_toggle_trade.emit())
	side_buttons["resources"].pressed.connect(Callable(self, "_toggle_resources"))
	side_buttons["areas"].pressed.connect(Callable(self, "_toggle_areas"))
	side_buttons["banners"].pressed.connect(Callable(self, "_toggle_banners"))
	side_buttons["mood"].toggled.connect(func(on: bool) -> void:
		popularity_button.button_pressed = on)

	# Selected-unit info: big portrait plus the detail rows (they scroll rather
	# than growing the bar on short windows).
	info_panel = PanelContainer.new()
	info_panel.name = "InfoPanel"
	info_panel.custom_minimum_size = Vector2(250, 0)
	info_panel.size_flags_stretch_ratio = 43.0
	info_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_panel.add_theme_stylebox_override("panel", ThemeFactory.panel_style())
	info_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var info_row := HBoxContainer.new()
	info_row_main = info_row
	info_row.add_theme_constant_override("separation", 8)
	info_panel.add_child(info_row)
	_build_preview_panel(theme)
	portrait = PortraitView.new()
	portrait.custom_minimum_size = Vector2(84, 84)
	portrait.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	info_row.add_child(portrait)
	building_icon = TextureRect.new()
	building_icon.name = "BuildingIcon"
	building_icon.custom_minimum_size = Vector2(84, 84)
	building_icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	building_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	building_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	building_icon.visible = false
	building_icon.custom_minimum_size = Vector2(96, 96)
	building_icon_frame = PanelContainer.new()
	building_icon_frame.name = "BuildingIconFrame"
	building_icon_frame.visible = false
	var icon_frame_style := StyleBoxFlat.new()
	icon_frame_style.bg_color = Color("#120c07")
	icon_frame_style.border_color = ThemeFactory.BORDER
	icon_frame_style.set_border_width_all(2)
	icon_frame_style.set_content_margin_all(3)
	building_icon_frame.add_theme_stylebox_override("panel", icon_frame_style)
	building_icon_frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	info_row.add_child(building_icon_frame)
	building_icon_frame.add_child(building_icon)
	building_icon.visibility_changed.connect(func() -> void: building_icon_frame.visible = building_icon.visible)
	var info_scroll := ScrollContainer.new()
	info_scroll.name = "SelectionScroll"
	info_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	info_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_scroll.custom_minimum_size = Vector2(110, 0)
	info_row.add_child(info_scroll)
	var info_column := VBoxContainer.new()
	info_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_column.add_theme_constant_override("separation", 2)
	info_scroll.add_child(info_column)
	var left_title := Label.new()
	_bind_localized(left_title, "hud.selection.title", "— SELECTED VILLAGER —")
	left_title.add_theme_font_size_override("font_size", 12)
	left_title.add_theme_color_override("font_color", ThemeFactory.GOLD)
	left_title.add_theme_font_override("font", ThemeFactory.serif_font())
	left_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_column.add_child(left_title)
	info_title_label = left_title
	building_info_box = VBoxContainer.new()
	building_info_box.name = "BuildingInfoBox"
	building_info_box.add_theme_constant_override("separation", 2)
	building_info_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	building_info_box.visible = false
	info_column.add_child(building_info_box)
	for key: String in ["name", "profession", "health", "needs", "task", "movement", "ai"]:
		var label := Label.new()
		label.text = ""
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size = Vector2(0, 0)
		label.add_theme_font_size_override("font_size", 13)
		left_labels[key] = label
		info_column.add_child(label)
	health_bar = ProgressBar.new()
	health_bar.name = "SelectionHealthBar"
	health_bar.min_value = 0.0
	health_bar.max_value = 100.0
	health_bar.show_percentage = false
	health_bar.custom_minimum_size = Vector2(0, 10)
	health_bar.visible = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = ThemeFactory.SUCCESS
	health_bar.add_theme_stylebox_override("fill", fill)
	health_bar.add_theme_stylebox_override("background", ThemeFactory.inset_style())
	info_column.add_child(health_bar)
	var stop_button := _make_button("", theme, false)
	stop_button.name = "Command_stop"
	_iconize(stop_button, "stop", localization.translate("hud.command.stop", "Stop") + " (S)", 36, "hud.command.stop", "Stop", " (S)")
	stop_button.visible = false
	stop_button.pressed.connect(Callable(self, "_on_stop_command"))
	command_buttons["stop"] = stop_button
	info_column.add_child(stop_button)
	_build_military_panel(theme, info_column)

	# Building choice: category tabs over a wrapping strip of icon tiles.
	var build_area := VBoxContainer.new()
	build_area_box = build_area
	build_area.name = "BuildArea"
	build_area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	build_area.add_theme_constant_override("separation", 4)
	var build_section: PanelContainer = _section_panel("BuildSection", Vector2(404, 0))
	build_section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	build_section.size_flags_stretch_ratio = 35.0
	bottom_row.add_child(build_section)
	build_section.add_child(build_area)
	bottom_row.add_child(info_panel)
	bottom_row.add_child(minimap_panel)
	demolish_button = Button.new()
	demolish_button.name = "DemolishToolButton"
	demolish_button.theme = theme
	demolish_button.toggle_mode = true
	demolish_button.focus_mode = Control.FOCUS_NONE
	demolish_button.icon = CommandIcons.make("demolish")
	demolish_button.expand_icon = true
	demolish_button.add_theme_constant_override("icon_max_width", 26)
	demolish_button.custom_minimum_size = Vector2(36, 36)
	demolish_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	demolish_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	demolish_button.tooltip_text = Tx.t("Demolish tool: click buildings (or drag over several) to tear them down.\nRight-click to put the tool away.")
	demolish_button.toggled.connect(func(on: bool) -> void:
		EventBus.command_tool_selected.emit(GameEnums.Tool.DEMOLISH if on else GameEnums.Tool.SELECT))
	info_panel.add_child(demolish_button)
	var title_row := HBoxContainer.new()
	title_row.name = "BuildTitleRow"
	title_row.add_theme_constant_override("separation", 6)
	build_area.add_child(title_row)
	var hammer := TextureRect.new()
	hammer.texture = CommandIcons.make("demolish")
	hammer.custom_minimum_size = Vector2(18, 18)
	hammer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hammer.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	title_row.add_child(hammer)
	var build_title := Label.new()
	build_title.name = "BuildTitle"
	_bind_localized(build_title, "hud.build.title", "Construction")
	build_title.add_theme_font_size_override("font_size", 17)
	build_title.add_theme_font_override("font", ThemeFactory.serif_font())
	build_title.add_theme_color_override("font_color", ThemeFactory.GOLD)
	title_row.add_child(build_title)
	var back_spacer := Control.new()
	back_spacer.name = "BuildBackSpacer"
	back_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_row.add_child(back_spacer)
	_build_back_button = _make_button("", theme, false)
	_build_back_button.name = "BuildBack"
	_bind_localized(_build_back_button, "hud.build.back_short", "Back")
	_build_back_button.flat = true
	_build_back_button.custom_minimum_size = Vector2(64, 20)
	_build_back_button.visible = false
	_build_back_button.tooltip_text = localization.translate("hud.build.back", "Back to categories")
	_build_back_button.pressed.connect(func() -> void: show_build_categories())
	title_row.add_child(_build_back_button)
	_build_title_label = build_title
	var title_rule := ColorRect.new()
	title_rule.color = Color("#7a5e28")
	title_rule.custom_minimum_size = Vector2(0, 1)
	build_area.add_child(title_rule)
	var build_body := VBoxContainer.new()
	build_body.name = "BuildBody"
	build_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	build_body.add_theme_constant_override("separation", 4)
	build_area.add_child(build_body)
	var tab_row := GridContainer.new()
	tab_row.name = "BuildTabs"
	tab_row.columns = BuildCategories.TABS.size()
	tab_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tab_row.size_flags_vertical = Control.SIZE_SHRINK_END
	tab_row.add_theme_constant_override("h_separation", 4)
	tab_row.add_theme_constant_override("v_separation", 4)
	_build_tab_row = tab_row
	for tab: Array in BuildCategories.TABS:
		var tab_button := _make_button("", theme, true)
		_bind_localized(tab_button, String(tab[1]), String(tab[2]))
		tab_button.custom_minimum_size = Vector2(36, 36)
		tab_button.tooltip_text = localization.translate(String(tab[1]), String(tab[2]))
		tab_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		tab_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ThemeFactory.style_round_button(tab_button)
		tab_button.add_theme_font_size_override("font_size", 12)
		tab_button.add_theme_font_override("font", ThemeFactory.serif_font())
		tab_button.clip_text = true
		tab_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		tab_button.add_theme_constant_override("icon_max_width", 22)
		tab_button.add_theme_constant_override("h_separation", 0)
		tab_button.add_theme_constant_override("outline_size", 0)
		tab_button.icon = CommandIcons.make(String(tab[3]))
		tab_button.expand_icon = true
		tab_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tab_button.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
		tab_button.pressed.connect(Callable(self, "set_build_tab").bind(String(tab[0])))
		build_tab_buttons[String(tab[0])] = tab_button
		tab_row.add_child(tab_button)
	var build_column := VBoxContainer.new()
	build_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	build_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	build_column.visible = false
	_build_list_column = build_column
	build_body.add_child(build_column)
	build_body.add_child(tab_row)
	build_empty_label = Label.new()
	build_empty_label.name = "BuildTabEmpty"
	build_empty_label.visible = false
	build_empty_label.add_theme_font_size_override("font_size", 12)
	_bind_localized(build_empty_label, "hud.build.tab.empty", "Nothing to build here yet.")
	build_column.add_child(build_empty_label)
	build_menu = HFlowContainer.new()
	build_menu.name = "BuildMenu"
	build_menu.add_theme_constant_override("h_separation", 4)
	build_menu.add_theme_constant_override("v_separation", 4)
	build_menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var build_scroll := ScrollContainer.new()
	build_scroll.name = "BuildMenuScroll"
	build_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	build_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	build_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	build_scroll.custom_minimum_size = Vector2(0, 64)
	build_scroll.add_child(build_menu)
	build_column.add_child(build_scroll)

	minimap = Minimap.new()
	minimap.name = "Minimap"
	minimap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	minimap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	minimap.custom_minimum_size = Vector2(0, 80)
	minimap.setup(world_manager, grid, camera_controller, building_manager)
	minimap.population_manager = population_manager
	var map_frame := PanelContainer.new()
	map_frame.name = "MinimapFrame"
	map_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var map_style := StyleBoxFlat.new()
	map_style.bg_color = Color("#06090c")
	map_style.border_color = Color("#d8b45c")
	map_style.set_border_width_all(2)
	map_style.set_content_margin_all(2)
	map_frame.add_theme_stylebox_override("panel", map_style)
	left_column.add_child(map_frame)
	map_frame.add_child(minimap)
	# Idle villagers (top corner) and popularity (bottom corner) sit on the minimap.
	idle_button = _make_button("", theme, false)
	idle_button.name = "IdleButton"
	idle_button.text = Tx.t("Idle: 0")
	idle_button.tooltip_text = Tx.t("Select the next idle villager")
	idle_button.add_theme_font_size_override("font_size", 12)
	idle_button.custom_minimum_size = Vector2(0, 24)
	idle_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	idle_button.pressed.connect(func() -> void: EventBus.command_select_idle.emit())
	# The buttons sit under the map so they never hide a fortress marker.
	var minimap_buttons := HBoxContainer.new()
	minimap_buttons.name = "MinimapButtons"
	minimap_buttons.visible = false
	minimap_buttons.add_theme_constant_override("separation", 4)
	left_column.add_child(minimap_buttons)
	minimap_buttons.add_child(idle_button)
	popularity_button = _make_button("", theme, true)
	popularity_button.name = "PopularityButton"
	popularity_button.text = Tx.t("Popularity: 50")
	popularity_button.tooltip_text = Tx.t("Mood of your people")
	popularity_button.add_theme_font_size_override("font_size", 12)
	popularity_button.custom_minimum_size = Vector2(0, 24)
	popularity_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	popularity_button.toggled.connect(Callable(self, "_on_popularity_toggled"))
	minimap_buttons.add_child(popularity_button)

	# Objectives and toast notifications stack in one column at the top right.
	top_right_column = VBoxContainer.new()
	top_right_column.name = "TopRightColumn"
	top_right_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_right_column.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_right_column.offset_left = -258.0
	top_right_column.offset_right = -8.0
	top_right_column.offset_top = TOP_H + 8.0
	top_right_column.offset_bottom = TOP_H + 8.0
	top_right_column.add_theme_constant_override("separation", 6)
	root.add_child(top_right_column)

	objective_manager = ObjectiveManager.new()
	objective_manager.setup(resource_manager, building_manager)
	objectives_panel = ObjectivesPanel.new()
	objectives_panel.set_translator(Callable(self, "_translate_objective"))
	top_right_column.add_child(objectives_panel)
	objectives_panel.set_collapsed(true)

	notification_box = VBoxContainer.new()
	notification_box.name = "Notifications"
	notification_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notification_box.add_theme_constant_override("separation", 3)
	notification_panel = PanelContainer.new()
	notification_panel.name = "NotificationPanel"
	notification_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notification_panel.visible = false
	var note_style := StyleBoxFlat.new()
	note_style.bg_color = Color(0.07, 0.045, 0.027, 0.88)
	note_style.border_color = Color("#7a5e28")
	note_style.set_border_width_all(1)
	note_style.set_corner_radius_all(3)
	note_style.set_content_margin_all(7)
	notification_panel.add_theme_stylebox_override("panel", note_style)
	notification_panel.add_child(notification_box)
	# Toasts sit top-centre, below the bar, so they never cover the minimap or the objectives.
	notification_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	notification_panel.offset_left = -250.0
	notification_panel.offset_right = 250.0
	notification_panel.offset_top = TOP_H + 8.0
	notification_panel.offset_bottom = TOP_H + 8.0
	notification_panel.grow_vertical = Control.GROW_DIRECTION_END
	root.add_child(notification_panel)
	notification_box.child_order_changed.connect(_sync_notification_panel.call_deferred)

	menu_panel = _make_panel(
		"SessionMenu", Control.PRESET_TOP_RIGHT, -268.0, TOP_H + 4.0, -8.0, TOP_H + 4.0
	)
	menu_panel.visible = false
	_build_kingdom_panel(theme)
	selection_actions = SelectionActions.new()
	selection_actions.setup(theme)
	selection_actions.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	selection_actions.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	selection_actions.grow_vertical = Control.GROW_DIRECTION_BEGIN
	selection_actions.offset_right = -8.0
	selection_actions.offset_bottom = -BOTTOM_H - 6.0
	selection_actions.offset_left = -300.0
	selection_actions.offset_top = -BOTTOM_H - 70.0
	root.add_child(selection_actions)
	selection_actions.remove_units_requested.connect(_confirm_remove_units)
	selection_actions.demolish_requested.connect(_confirm_demolish)
	EventBus.selection_set_changed.connect(_on_selection_set_changed)
	var menu_column := VBoxContainer.new()
	menu_column.add_theme_constant_override("separation", 4)
	# The menu is tall (sliders, panels, language, log); it scrolls instead of
	# running off small windows.
	menu_panel.anchor_bottom = 1.0
	menu_panel.offset_bottom = -(BOTTOM_H + 8.0)
	var menu_scroll := ScrollContainer.new()
	menu_scroll.name = "MenuScroll"
	menu_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	menu_panel.add_child(menu_scroll)
	menu_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_scroll.add_child(menu_column)
	var speed_label := Label.new()
	speed_label.name = "Top_speed"
	speed_label.text = localization.translate("hud.top.speed", "Speed")
	speed_label.add_theme_font_size_override("font_size", 12)
	top_labels["speed"] = speed_label
	menu_column.add_child(speed_label)
	var new_button := _make_button(localization.translate("hud.session.new", "New"), theme, false)
	_bind_localized(new_button, "hud.session.new", "New")
	new_button.pressed.connect(Callable(self, "_on_new_game"))
	menu_column.add_child(new_button)
	var save_button := _make_button(
		localization.translate("hud.session.save", "Save [Ctrl+S]"), theme, false
	)
	_bind_localized(save_button, "hud.session.save", "Save [Ctrl+S]")
	save_button.pressed.connect(Callable(self, "_on_save_game"))
	menu_column.add_child(save_button)
	var home_button := _make_button(localization.translate("hud.session.home", "Main Menu [F10]"), theme, false)
	_bind_localized(home_button, "hud.session.home", "Main Menu [F10]")
	home_button.name = "HomeButton"
	home_button.pressed.connect(func() -> void: EventBus.command_open_main_menu.emit())
	menu_column.add_child(home_button)
	var load_button := _make_button(
		localization.translate("hud.session.load", "Load [Ctrl+L]"), theme, false
	)
	load_button.text = localization.translate("hud.session.load", "Load [Ctrl+L]")
	_bind_localized(load_button, "hud.session.load", "Load [Ctrl+L]")
	load_button.pressed.connect(Callable(self, "_on_load_game"))
	menu_column.add_child(load_button)
	var settings_button := _make_button(localization.translate("hud.session.settings", "Settings"), theme, false)
	settings_button.name = "SettingsButton"
	_bind_localized(settings_button, "hud.session.settings", "Settings")
	settings_button.pressed.connect(Callable(self, "_open_settings"))
	menu_column.add_child(settings_button)
	var diplomacy_button := Button.new()
	diplomacy_button.name = "DiplomacyButton"
	diplomacy_button.text = Tx.t("Diplomacy") + " (N)"
	diplomacy_button.theme = theme
	diplomacy_button.focus_mode = Control.FOCUS_NONE
	diplomacy_button.pressed.connect(func() -> void:
		menu_panel.visible = false
		EventBus.command_toggle_diplomacy.emit())
	menu_column.add_child(diplomacy_button)
	save_dialog = SaveLoadDialog.new()
	save_dialog.setup_dialog(theme)
	root.add_child(save_dialog)
	settings_dialog = SettingsDialog.new()
	settings_dialog.setup_dialog(self, theme)
	root.add_child(settings_dialog)
	choice_dialog = ChoiceDialog.new()
	choice_dialog.setup_dialog(theme)
	root.add_child(choice_dialog)
	diplomacy_dialog = DiplomacyDialog.new()
	diplomacy_dialog.setup_dialog(theme)
	root.add_child(diplomacy_dialog)
	tutorial_dialog = TutorialDialog.new()
	tutorial_dialog.setup_dialog(theme, localization)
	root.add_child(tutorial_dialog)
	EventBus.command_show_tutorial.connect(func() -> void: tutorial_dialog.open_from_start())
	wall_toggle_button = settings_dialog.wall_toggle
	# Language and the notification log no longer sit in the session menu (language is chosen
	# on the home screen); their controls live in a hidden holder so the HUD logic is unchanged.
	var retired_menu := VBoxContainer.new()
	retired_menu.name = "RetiredMenuControls"
	retired_menu.visible = false
	root.add_child(retired_menu)
	var language_row := HBoxContainer.new()
	language_row.name = "LanguageRow"
	retired_menu.add_child(language_row)
	var language_label := Label.new()
	_bind_localized(language_label, "hud.language", "Language:")
	language_row.add_child(language_label)
	locale_selector = OptionButton.new()
	locale_selector.name = "LanguageSelector"
	locale_selector.theme = theme
	locale_selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for locale_entry: Array in LOCALES:
		locale_selector.add_item(String(locale_entry[1]))
		locale_selector.set_item_metadata(locale_selector.item_count - 1, String(locale_entry[0]))
	locale_selector.item_selected.connect(_on_locale_selected)
	language_row.add_child(locale_selector)
	_select_locale_option(localization.get_locale())
	notification_toggle_button = _make_button(
		localization.translate("hud.log.toggle", "Notification Log") + " ▾", theme, true
	)
	notification_toggle_button.custom_minimum_size = Vector2(0, 28)
	notification_toggle_button.pressed.connect(Callable(self, "_on_toggle_notification_history"))
	retired_menu.add_child(notification_toggle_button)
	notification_history_label = RichTextLabel.new()
	notification_history_label.name = "NotificationHistory"
	notification_history_label.bbcode_enabled = true
	notification_history_label.scroll_active = true
	notification_history_label.scroll_following = true
	notification_history_label.custom_minimum_size = Vector2(0, 90)
	notification_history_label.visible = false
	notification_history_label.add_theme_stylebox_override("normal", ThemeFactory.inset_style())
	retired_menu.add_child(notification_history_label)
	var hint := Label.new()
	_bind_localized(
		hint,
		"hud.hint.controls",
		"WASD / edge pan · hold Q/E or middle-drag to turn smoothly · Page Up/Down tilt · wheel zoom · Space centre · C formation · R rotate building"
	)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(220, 0)
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color("#bda981"))
	menu_column.add_child(hint)

	# Building commands live in the bottom-middle pane (in place of the build menu
	# while a building is selected); its details are shown in the bottom-right pane.
	building_card = PanelContainer.new()
	building_card.name = "BuildingCard"
	building_card.visible = false
	building_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	building_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	building_card.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var card_scroll := ScrollContainer.new()
	card_scroll.name = "CommandScroll"
	card_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	building_card.add_child(card_scroll)
	var card_column := VBoxContainer.new()
	card_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_column.add_theme_constant_override("separation", 4)
	card_scroll.add_child(card_column)
	building_card.custom_minimum_size = Vector2(176, 0)
	info_row.add_child(building_card)
	var card_header := HBoxContainer.new()
	card_header.add_theme_constant_override("separation", 6)
	card_column.add_child(card_header)
	var commands_title := Label.new()
	commands_title.text = Tx.t("COMMANDS")
	commands_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	commands_title.add_theme_font_size_override("font_size", 12)
	commands_title.add_theme_color_override("font_color", ThemeFactory.GOLD)
	commands_title.add_theme_font_override("font", ThemeFactory.serif_font())
	commands_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_header.add_child(commands_title)
	building_card_title = Label.new()
	building_card_title.add_theme_font_size_override("font_size", 16)
	building_card_title.add_theme_color_override("font_color", ThemeFactory.GOLD)
	building_card_title.add_theme_font_override("font", ThemeFactory.serif_font())
	building_card_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	building_card_title.add_theme_font_size_override("font_size", 21)
	building_card_title.add_theme_color_override("font_color", ThemeFactory.INK)
	building_info_box.add_child(building_card_title)
	var bi_health_row := HBoxContainer.new()
	bi_health_row.add_theme_constant_override("separation", 6)
	var bi_heart := TextureRect.new()
	bi_heart.texture = CommandIcons.make("heart")
	bi_heart.custom_minimum_size = Vector2(18, 18)
	bi_heart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bi_heart.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bi_health_row.add_child(bi_heart)
	_bi_health = Label.new()
	_bi_health.add_theme_font_size_override("font_size", 14)
	bi_health_row.add_child(_bi_health)
	_bi_bar = ProgressBar.new()
	_bi_bar.show_percentage = false
	_bi_bar.custom_minimum_size = Vector2(80, 8)
	_bi_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bi_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bi_fill := StyleBoxFlat.new()
	bi_fill.bg_color = ThemeFactory.SUCCESS
	_bi_bar.add_theme_stylebox_override("fill", bi_fill)
	_bi_bar.add_theme_stylebox_override("background", ThemeFactory.inset_style())
	bi_health_row.add_child(_bi_bar)
	building_info_box.add_child(bi_health_row)
	building_info_label = Label.new()
	building_info_label.text = "None"
	building_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	building_info_label.add_theme_font_size_override("font_size", 13)
	building_info_box.add_child(building_info_label)
	workplace_info_label = Label.new()
	workplace_info_label.name = "WorkplaceInfo"
	workplace_info_label.text = localization.translate("hud.workplace.none", "No linked workplace.")
	workplace_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	workplace_info_label.add_theme_font_size_override("font_size", 12)
	building_info_box.add_child(workplace_info_label)
	building_workers_label = Label.new()
	building_workers_label.name = "WorkersInfo"
	building_workers_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	building_workers_label.add_theme_font_size_override("font_size", 12)
	building_workers_label.add_theme_color_override("font_color", Color("#d9c9a0"))
	building_workers_label.visible = false
	building_info_box.add_child(building_workers_label)
	building_hint_label = Label.new()
	building_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	building_hint_label.add_theme_font_size_override("font_size", 12)
	building_hint_label.add_theme_color_override("font_color", Color("#bda981"))
	building_info_box.add_child(building_hint_label)
	var card_buttons := HFlowContainer.new()
	card_buttons.name = "CommandRow"
	card_buttons.add_theme_constant_override("h_separation", 6)
	card_buttons.add_theme_constant_override("v_separation", 6)
	card_column.add_child(card_buttons)
	_build_card_sections(card_column, theme, building_info_box)
	train_button = Button.new()
	train_button.name = "TrainVillagerButton"
	train_button.theme = theme
	train_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	train_button.pressed.connect(func() -> void:
		if Input.is_key_pressed(KEY_SHIFT):
			EventBus.command_train_villagers.emit(5)
		else:
			EventBus.command_train_villager.emit())
	train_button.tooltip_text = localization.translate("hud.train.tooltip", "Shift-click: train up to 5")
	card_buttons.add_child(train_button)
	tech_button = Button.new()
	tech_button.name = "OpenResearchButton"
	tech_button.theme = theme
	tech_button.visible = false
	tech_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_iconize(tech_button, "research", localization.translate("hud.research.open", "Research [T]"), 44, "hud.research.open", "Research [T]")
	tech_button.pressed.connect(func() -> void: EventBus.command_toggle_research.emit())
	card_buttons.add_child(tech_button)
	training_label = Label.new()
	training_label.name = "TrainingLabel"
	training_label.add_theme_color_override("font_color", Color("#e8c868"))
	training_label.visible = false
	training_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	building_info_box.add_child(training_label)
	queue_strip = QueueStrip.new()
	queue_strip.visible = false
	queue_strip.cancel_requested.connect(func(index: int) -> void:
		EventBus.command_cancel_training.emit(_selected_building_id, index))
	building_info_box.add_child(queue_strip)
	building_info_box.move_child(queue_strip, bi_health_row.get_index() + 1)
	queue_controls = HBoxContainer.new()
	queue_controls.name = "QueueControls"
	queue_controls.visible = false
	queue_controls.add_theme_constant_override("separation", 6)
	queue_pause_button = Button.new()
	queue_pause_button.name = "QueuePause"
	queue_pause_button.theme = theme
	queue_pause_button.toggle_mode = true
	_iconize(queue_pause_button, "queue_pause", Tx.t("Pause") + ": " + Tx.t("Stop production here without losing the queue."), 34)
	queue_pause_button.toggled.connect(func(on: bool) -> void:
		if not _queue_refreshing:
			EventBus.command_queue_pause.emit(_selected_building_id, on))
	queue_controls.add_child(queue_pause_button)
	queue_repeat_button = Button.new()
	queue_repeat_button.name = "QueueRepeat"
	queue_repeat_button.theme = theme
	queue_repeat_button.toggle_mode = true
	_iconize(queue_repeat_button, "queue_repeat", Tx.t("Repeat") + ": " + Tx.t("Continuous production: queue the same unit again whenever the queue runs dry. Resources and housing still limit it."), 34)
	queue_repeat_button.toggled.connect(func(on: bool) -> void:
		if not _queue_refreshing:
			EventBus.command_queue_repeat.emit(_selected_building_id, on))
	queue_controls.add_child(queue_repeat_button)
	queue_status_label = Label.new()
	queue_status_label.name = "QueueStatus"
	queue_status_label.add_theme_color_override("font_color", Color("#e89a58"))
	queue_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	queue_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	queue_controls.add_child(queue_status_label)
	building_info_box.add_child(queue_controls)
	building_info_box.move_child(queue_controls, queue_strip.get_index() + 1)
	unassign_button = Button.new()
	unassign_button.theme = theme
	unassign_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	unassign_button.pressed.connect(Callable(self, "_on_unassign_workers"))
	card_buttons.add_child(unassign_button)
	recruit_button = Button.new()
	recruit_button.name = "RecruitModeButton"
	recruit_button.theme = theme
	recruit_button.visible = false
	recruit_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	recruit_button.pressed.connect(func() -> void:
		if military_system != null:
			military_system.recruit_archers = not military_system.recruit_archers
		_update_building_card())
	card_buttons.add_child(recruit_button)
	train_spear_button = Button.new()
	train_spear_button.name = "TrainSpearmanButton"
	train_spear_button.theme = theme
	train_spear_button.visible = false
	train_spear_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	train_spear_button.pressed.connect(func() -> void: EventBus.command_train_soldier.emit(_selected_building_id, false))
	card_buttons.add_child(train_spear_button)
	train_archer_button = Button.new()
	train_archer_button.name = "TrainArcherButton"
	train_archer_button.theme = theme
	train_archer_button.visible = false
	train_archer_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	train_archer_button.pressed.connect(func() -> void: EventBus.command_train_soldier.emit(_selected_building_id, true))
	card_buttons.add_child(train_archer_button)
	train_horse_button = Button.new()
	train_horse_button.name = "TrainHorsemanButton"
	train_horse_button.theme = theme
	train_horse_button.visible = false
	train_horse_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	train_horse_button.pressed.connect(func() -> void: EventBus.command_train_soldier.emit(_selected_building_id, false))
	card_buttons.add_child(train_horse_button)
	for engine: String in ["ram", "catapult"]:
		var engine_button := Button.new()
		engine_button.name = "Train%sButton" % engine.capitalize()
		engine_button.theme = theme
		engine_button.visible = false
		engine_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		engine_button.pressed.connect(func() -> void: EventBus.command_train_unit.emit(_selected_building_id, engine))
		card_buttons.add_child(engine_button)
		if engine == "ram":
			train_ram_button = engine_button
		else:
			train_catapult_button = engine_button
	for grade_kind: String in MilitarySystem.VARIANTS.keys():
		var grade_button := Button.new()
		grade_button.name = "Train%sButton" % grade_kind.capitalize()
		grade_button.theme = theme
		grade_button.visible = false
		grade_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grade_button.pressed.connect(func() -> void: EventBus.command_train_unit.emit(_selected_building_id, grade_kind))
		card_buttons.add_child(grade_button)
		grade_buttons[grade_kind] = grade_button
	rally_button = Button.new()
	rally_button.name = "RallyPointButton"
	rally_button.theme = theme
	rally_button.visible = false
	rally_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rally_button.pressed.connect(func() -> void: EventBus.command_rally_mode.emit(_selected_building_id))
	card_buttons.add_child(rally_button)
	rally_clear_button = Button.new()
	rally_clear_button.name = "RallyClearButton"
	rally_clear_button.theme = theme
	rally_clear_button.visible = false
	_iconize(rally_clear_button, "rally_clear", Tx.t("Remove rally"))
	rally_clear_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rally_clear_button.pressed.connect(func() -> void: EventBus.command_rally_set.emit(_selected_building_id, Vector2(-1, -1)))
	card_buttons.add_child(rally_clear_button)
	garrison_label = Label.new()
	garrison_label.name = "GarrisonLabel"
	garrison_label.visible = false
	garrison_label.add_theme_font_size_override("font_size", 13)
	card_column.add_child(garrison_label)
	garrison_box = HBoxContainer.new()
	garrison_box.name = "GarrisonBox"
	garrison_box.add_theme_constant_override("separation", 4)
	garrison_box.visible = false
	card_column.add_child(garrison_box)
	garrison_one_button = Button.new()
	garrison_one_button.name = "GarrisonOneButton"
	garrison_one_button.theme = theme
	_iconize(garrison_one_button, "release_one", localization.translate("hud.garrison.one", "Send out one"))
	garrison_one_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	garrison_one_button.pressed.connect(func() -> void: EventBus.command_garrison_release.emit(_selected_building_id, 1))
	garrison_box.add_child(garrison_one_button)
	garrison_all_button = Button.new()
	garrison_all_button.name = "GarrisonAllButton"
	garrison_all_button.theme = theme
	_iconize(garrison_all_button, "release_all", localization.translate("hud.garrison.all", "Send out all"))
	garrison_all_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	garrison_all_button.pressed.connect(func() -> void: EventBus.command_garrison_release.emit(_selected_building_id, -1))
	garrison_box.add_child(garrison_all_button)
	post_label = Label.new()
	post_label.name = "PostLabel"
	post_label.visible = false
	post_label.add_theme_font_size_override("font_size", 13)
	card_column.add_child(post_label)
	ship_label = Label.new()
	ship_label.name = "ShipLabel"
	ship_label.visible = false
	ship_label.add_theme_font_size_override("font_size", 13)
	ship_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card_column.add_child(ship_label)
	ship_box = HBoxContainer.new()
	ship_box.name = "ShipBox"
	ship_box.add_theme_constant_override("separation", 4)
	ship_box.visible = false
	card_column.add_child(ship_box)
	for kind: String in [ShipSystem.FISHING_BOAT, ShipSystem.TRADE_COG, ShipSystem.TRANSPORT, ShipSystem.WAR_GALLEY]:
		var ship_button := Button.new()
		ship_button.name = "Ship_" + kind
		ship_button.theme = theme
		_style_command(ship_button, "ship_" + kind)
		ship_button.pressed.connect(func() -> void: EventBus.command_build_ship.emit(_selected_building_id, kind))
		ship_box.add_child(ship_button)
		ship_buttons[kind] = ship_button
	ship_recall_button = Button.new()
	ship_recall_button.name = "ShipRecall"
	ship_recall_button.theme = theme
	_iconize(ship_recall_button, "ship_recall", Tx.t("Recall ship") + ": " + Tx.t("Send the selected ship back to its berth."))
	ship_recall_button.pressed.connect(func() -> void: EventBus.command_ship_recall.emit())
	card_column.add_child(ship_recall_button)
	post_box = HBoxContainer.new()
	post_box.name = "PostBox"
	post_box.add_theme_constant_override("separation", 4)
	post_box.visible = false
	card_column.add_child(post_box)
	post_man_button = Button.new()
	post_man_button.name = "PostManButton"
	post_man_button.theme = theme
	_iconize(post_man_button, "post_man", localization.translate("hud.post.man", "Post a soldier"))
	post_man_button.pressed.connect(func() -> void: EventBus.command_post_man.emit(_selected_building_id))
	post_box.add_child(post_man_button)
	post_release_button = Button.new()
	post_release_button.name = "PostReleaseButton"
	post_release_button.theme = theme
	_iconize(post_release_button, "post_release", localization.translate("hud.post.release", "Stand down"))
	post_release_button.pressed.connect(func() -> void: EventBus.command_post_release.emit(_selected_building_id))
	post_box.add_child(post_release_button)
	post_all_button = Button.new()
	post_all_button.name = "PostAllButton"
	post_all_button.theme = theme
	_iconize(post_all_button, "post_all", localization.translate("hud.post.all", "Man all") + ": " + localization.translate("hud.post.all.tip", "Post soldiers at every one of these"))
	post_all_button.pressed.connect(func() -> void:
		var picked: BuildingInstance = building_manager.get_instance(_selected_building_id)
		if picked != null:
			EventBus.command_post_man_all.emit(picked.definition_id))
	post_box.add_child(post_all_button)
	post_select_button = Button.new()
	post_select_button.name = "PostSelectButton"
	post_select_button.theme = theme
	_iconize(post_select_button, "post_select", Tx.t("Select garrison") + ": " + Tx.t("Select the soldiers in this tower. Right-click the ground to send them out, or an enemy to attack it."))
	post_select_button.pressed.connect(func() -> void:
		if post_system != null:
			EventBus.command_select_garrison.emit(post_system.posted_in(_selected_building_id)))
	post_box.add_child(post_select_button)
	upgrade_button = Button.new()
	upgrade_button.name = "UpgradeButton"
	upgrade_button.theme = theme
	upgrade_button.visible = false
	upgrade_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	upgrade_button.pressed.connect(Callable(self, "_on_upgrade_pressed"))
	card_buttons.add_child(upgrade_button)
	gate_button = Button.new()
	gate_button.name = "ConvertGateButton"
	gate_button.theme = theme
	gate_button.visible = false
	gate_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gate_button.pressed.connect(func() -> void: EventBus.command_convert_gate.emit(_selected_building_id, false))
	card_buttons.add_child(gate_button)
	inspect_button = Button.new()
	inspect_button.name = "InspectInteriorButton"
	inspect_button.theme = theme
	inspect_button.visible = false
	inspect_button.toggle_mode = true
	inspect_button.pressed.connect(func() -> void:
		view3d_inspecting = _selected_building_id if inspect_button.button_pressed else -1
		EventBus.command_inspect_interior.emit(view3d_inspecting))
	card_buttons.add_child(inspect_button)
	gate_pair_button = Button.new()
	gate_pair_button.name = "ConvertGatePairButton"
	gate_pair_button.theme = theme
	gate_pair_button.visible = false
	gate_pair_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gate_pair_button.pressed.connect(func() -> void: EventBus.command_convert_gate.emit(_selected_building_id, true))
	card_buttons.add_child(gate_pair_button)
	gate_mode_box = HBoxContainer.new()
	gate_mode_box.name = "GateModeBox"
	gate_mode_box.add_theme_constant_override("separation", 4)
	gate_mode_box.visible = false
	card_column.add_child(gate_mode_box)
	for mode: int in range(3):
		var mode_button := Button.new()
		mode_button.name = "GateMode%d" % mode
		mode_button.theme = theme
		var mode_tips: Array[String] = [
			"Opens for villagers and soldiers, shuts when raiders come.",
			"Stays open, but shuts automatically when raiders come.",
			"Stays shut for everyone until you change it.",
		]
		_iconize(mode_button, ["gate_auto", "gate_open", "gate_closed"][mode], localization.translate("hud.gate_mode.%d" % mode, ["Auto", "Hold open", "Hold closed"][mode]) + ": " + mode_tips[mode], 40, "hud.gate_mode.%d" % mode, ["Auto", "Hold open", "Hold closed"][mode], ": " + mode_tips[mode])
		mode_button.pressed.connect(func() -> void: EventBus.command_gate_mode.emit(_selected_building_id, mode))
		gate_mode_box.add_child(mode_button)
		gate_mode_buttons.append(mode_button)
	repair_button = Button.new()
	repair_button.name = "RepairButton"
	repair_button.theme = theme
	repair_button.visible = false
	repair_button.pressed.connect(func() -> void: EventBus.command_repair.emit(_selected_building_id))
	card_buttons.add_child(repair_button)
	_style_command(train_button, "train_villager")
	_style_command(unassign_button, "unassign")
	_style_command(recruit_button, "recruit")
	_style_command(train_spear_button, "train_spear")
	_style_command(train_archer_button, "train_archer")
	_style_command(train_horse_button, "train_horse")
	_style_command(train_ram_button, "train_ram")
	_style_command(train_catapult_button, "train_catapult")
	_style_command(grade_buttons["swordsman"], "train_spear")
	_style_command(grade_buttons["crossbow"], "train_archer")
	_style_command(grade_buttons["scout"], "train_horse")
	_style_command(rally_button, "rally")
	_style_command(upgrade_button, "upgrade")
	_style_command(gate_button, "gate")
	_style_command(inspect_button, "eye")
	_style_command(gate_pair_button, "gate")
	_style_command(repair_button, "repair")

	# Placement hint: shown above the build bar only while placing a building.
	placement_panel = _make_panel(
		"PlacementPanel",
		Control.PRESET_BOTTOM_LEFT,
		8.0,
		-BOTTOM_H - 54.0,
		8.0 + 380.0,
		-BOTTOM_H - 6.0
	)
	placement_panel.visible = false
	placement_status_label = Label.new()
	placement_status_label.text = ""
	placement_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	placement_status_label.add_theme_font_size_override("font_size", 12)
	placement_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var placement_row := HBoxContainer.new()
	placement_row.add_theme_constant_override("separation", 8)
	placement_panel.add_child(placement_row)
	placement_row.add_child(placement_status_label)
	var rotate_button := Button.new()
	rotate_button.focus_mode = Control.FOCUS_NONE
	_iconize(rotate_button, "rotate", localization.translate("hud.placement.rotate", "Rotate [R]") + ": " + Tx.t("Turn the building a quarter turn (R)"), 36, "hud.placement.rotate", "Rotate [R]", ": " + Tx.t("Turn the building a quarter turn (R)"))
	rotate_button.pressed.connect(func() -> void: EventBus.command_rotate_building.emit())
	placement_row.add_child(rotate_button)

	drag_overlay = DragSelectionOverlay.new()
	drag_overlay.name = "DragSelectionOverlay"
	root.add_child(drag_overlay)
	building_badges = BuildingBadges.new()
	building_badges.name = "BuildingBadges"
	building_badges.camera_controller = camera_controller
	building_badges.grid = grid
	building_badges.building_manager = building_manager
	building_badges.workplace_system = workplace_system
	building_badges.garrison_system = garrison_system
	building_badges.military_system = military_system
	building_badges.population_manager = population_manager
	building_badges.localization = localization
	root.add_child(building_badges)
	_on_tool_changed(GameEnums.Tool.SELECT)


func _bind_localized(control: Control, key: String, fallback: String) -> void:
	_localized_controls.append({"control": control, "key": key, "fallback": fallback})
	control.set("text", localization.translate(key, fallback))


func _select_locale_option(code: String) -> void:
	if locale_selector == null:
		return
	for index: int in range(locale_selector.item_count):
		if String(locale_selector.get_item_metadata(index)) == code:
			locale_selector.select(index)
			return


func set_locale(code: String) -> bool:
	var supported: bool = false
	for entry: Array in LOCALES:
		if String(entry[0]) == code:
			supported = true
	if not supported or not localization.set_locale(code):
		_select_locale_option(localization.get_locale())
		return false
	_select_locale_option(code)
	for binding: Dictionary in _localized_controls:
		var control: Control = binding["control"] as Control
		if is_instance_valid(control):
			control.set(
				String(binding.get("prop", "text")),
				localization.translate(String(binding["key"]), String(binding["fallback"])) + String(binding.get("suffix", ""))
			)
	if notification_toggle_button != null:
		notification_toggle_button.text = (
			localization.translate("hud.log.toggle", "Notification Log")
			+ (" ▴" if notification_history_visible else " ▾")
		)
	for id: Variant in build_buttons.keys():
		var definition: BuildingDefinition = building_manager.get_definition(String(id))
		var button: Button = build_buttons[id] as Button
		if definition != null and button != null:
			button.tooltip_text = _building_tooltip(definition)
	refresh()
	return true


func _on_locale_selected(index: int) -> void:
	if index >= 0 and index < locale_selector.item_count:
		var code: String = String(locale_selector.get_item_metadata(index))
		if set_locale(code) and not GameSettings.preferences.set_locale(code):
			EventBus.notify(
				localization.translate(
					"hud.language.save_failed", Tx.t("Language preference could not be saved.")
				),
				GameEnums.NotificationKind.WARNING
			)


## Transparent full-width strip that only lays out separate section panels.
func _make_frame(
	frame_name: String, preset: int, left: float, top: float, right: float, bottom: float
) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.name = frame_name
	frame.set_anchors_preset(preset)
	frame.offset_left = left
	frame.offset_top = top
	frame.offset_right = right
	frame.offset_bottom = bottom
	var empty := StyleBoxEmpty.new()
	empty.content_margin_left = 8.0
	empty.content_margin_right = 8.0
	empty.content_margin_top = 6.0
	empty.content_margin_bottom = 6.0
	frame.add_theme_stylebox_override("panel", empty)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(frame)
	return frame


## One bordered section of the top or bottom strip.
func _section_panel(panel_name: String, min_size: Vector2) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = panel_name
	panel.custom_minimum_size = min_size
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_theme_stylebox_override("panel", ThemeFactory.panel_style())
	return panel


func _make_panel(
	panel_name: String, preset: int, left: float, top: float, right: float, bottom: float
) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = panel_name
	panel.set_anchors_preset(preset)
	panel.offset_left = left
	panel.offset_top = top
	panel.offset_right = right
	panel.offset_bottom = bottom
	panel.add_theme_stylebox_override("panel", ThemeFactory.panel_style())
	root.add_child(panel)
	return panel


## Narrow windows drop the logo and the rank so the resources and speed buttons always fit.
func _fit_top_bar() -> void:
	if root == null or top_banner == null:
		return
	var wide: bool = root.size.x >= 1180.0
	top_banner.visible = wide
	top_rank_cell.visible = wide


func _sync_notification_panel() -> void:
	if notification_panel != null and notification_box != null:
		notification_panel.visible = notification_box.get_child_count() > 0


func _top_divider() -> Control:
	var rule := ColorRect.new()
	rule.color = Color("#7a5e28")
	rule.custom_minimum_size = Vector2(2, 0)
	rule.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rule


## Turns a button into an icon tile (no text) with a tooltip, like the command tiles of other medieval
## strategy games. `icon_id` comes from OrderIcons or CommandIcons.
func _iconize(button: Button, icon_id: String, tip: String, side: int = 44, key: String = "", fallback: String = "", suffix: String = "") -> void:
	if key != "":
		_localized_controls.append({"control": button, "key": key, "fallback": fallback, "prop": "tooltip_text", "suffix": suffix})
	button.text = ""
	button.icon = OrderIcons.make(icon_id) if OrderIcons.has(icon_id) else CommandIcons.make(icon_id)
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	button.add_theme_constant_override("icon_max_width", side - 14)
	button.custom_minimum_size = Vector2(side, side)
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.tooltip_text = tip
	ThemeFactory.style_tile_button(button)


## Square toggle button showing one of the code-drawn command icons.
func _make_icon_button(icon_id: String, theme: Theme, toggle: bool, side: int) -> Button:
	var button: Button = _make_button("", theme, toggle)
	button.icon = CommandIcons.make(icon_id)
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	button.add_theme_constant_override("icon_max_width", side - (10 if side < 36 else 20))
	button.custom_minimum_size = Vector2(side, side)
	ThemeFactory.style_tile_button(button)
	return button


func _make_button(text: String, theme: Theme, toggle: bool) -> Button:
	var button := Button.new()
	button.text = text
	button.theme = theme
	button.toggle_mode = toggle
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(88, 30)
	return button


## Civilization, age and upgrade level decide the look of a building icon, so one data-driven path draws them all: the icon is a
## render of the real 3D model of the player's civilization at its current age (see BuildingIconStudio). Until that render
## exists (and where nothing can be rendered) the old art for the building is shown, so a tile is never empty.
var icon_civ_source: Callable = Callable()
var icon_studio: BuildingIconStudio = null
var _icon_tiles: Dictionary = {}


func _icon_civ() -> String:
	return String(icon_civ_source.call()) if icon_civ_source.is_valid() else ""


func _icon_stage() -> int:
	return Civilizations.stage_for_age(age_source.current()) if age_source != null else 0


func _icon_for(definition_id: String, level: int) -> Texture2D:
	var civ: String = _icon_civ()
	var definition: BuildingDefinition = building_manager.get_definition(definition_id) if building_manager != null else null
	if not civ.is_empty() and definition != null:
		if icon_studio == null:
			icon_studio = BuildingIconStudio.new()
			icon_studio.name = "BuildingIconStudio"
			add_child(icon_studio)
			icon_studio.icon_ready.connect(_on_icon_ready)
		var cells: Vector2i = definition.footprint
		if definition.id == "road" or definition.id == "bridge" or definition.id == "moat":
			cells = Vector2i(2, 2)
		var rendered: Texture2D = icon_studio.request(definition_id, cells, civ, _icon_stage(), level)
		if rendered != null:
			return rendered
	var art: Texture2D = AssetTextures.load_optional("res://assets/buildings/%s.png" % definition_id)
	if art == null:
		art = BuildingIcons.make(definition_id)
	return art


func _on_icon_ready(_key: String) -> void:
	refresh_building_icons()


## Redraws every icon that shows a building (tiles, the preview card, the selected-building card) for the current civilization and age.
func refresh_building_icons() -> void:
	if building_manager == null:
		return
	for id: Variant in build_buttons.keys():
		var button: Button = build_buttons[id] as Button
		var art: Texture2D = _icon_for(String(id), building_manager.level_of(String(id)))
		if button != null and art != null:
			button.icon = art
	if build_preview != null and build_preview.visible and not _preview_id.is_empty():
		_bp_icon.texture = _icon_for(_preview_id, building_manager.level_of(_preview_id))
	if _selected_building_id >= 0 and building_icon != null and building_icon.visible:
		var instance: BuildingInstance = building_manager.get_instance(_selected_building_id)
		if instance != null:
			building_icon.texture = _icon_for(instance.definition_id, building_manager.level_of(instance.definition_id))


func _populate_build_menu() -> void:
	if build_menu == null or building_manager == null:
		return
	for child: Node in build_menu.get_children():
		child.queue_free()
	var theme: Theme = ThemeFactory.button_theme()
	build_buttons.clear()
	_build_costs.clear()
	for definition: BuildingDefinition in building_manager.get_buildable_definitions():
		var button := _make_button("", theme, true)
		button.name = "Build_" + definition.id
		button.custom_minimum_size = Vector2(48, 48)
		ThemeFactory.style_tile_button(button)
		button.tooltip_text = _building_tooltip(definition)
		var art: Texture2D = _icon_for(definition.id, building_manager.level_of(definition.id))
		if art != null:
			button.icon = art
			button.expand_icon = true
			button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			button.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
			button.add_theme_constant_override("icon_max_width", 50)
		var tile_name := Label.new()
		tile_name.text = localization.translate("building." + definition.id, definition.display_name)
		tile_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tile_name.clip_text = true
		tile_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# Tiles show only the picture; name and cost appear on hover (tooltip and the preview card).
		tile_name.visible = false
		tile_name.add_theme_font_size_override("font_size", 11)
		tile_name.add_theme_font_override("font", ThemeFactory.serif_font())
		tile_name.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		tile_name.offset_top = -40.0
		tile_name.offset_bottom = -22.0
		button.add_child(tile_name)
		# Cost row along the bottom of the tile: a small resource icon and amount each.
		var costs := HBoxContainer.new()
		costs.name = "Costs"
		costs.visible = false
		costs.alignment = BoxContainer.ALIGNMENT_CENTER
		costs.mouse_filter = Control.MOUSE_FILTER_IGNORE
		costs.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		costs.offset_top = -18.0
		costs.offset_bottom = -3.0
		costs.add_theme_constant_override("separation", 1)
		var entries: Array = []
		for resource_id: Variant in definition.costs.keys():
			var tiny := ResourceIcon.new(String(resource_id))
			tiny.custom_minimum_size = Vector2(12, 12)
			tiny.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			tiny.scale = Vector2(0.55, 0.55)
			costs.add_child(tiny)
			var amount_label := Label.new()
			amount_label.text = _compact(int(definition.costs[resource_id]))
			amount_label.add_theme_font_size_override("font_size", 10)
			amount_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			costs.add_child(amount_label)
			entries.append([String(resource_id), int(definition.costs[resource_id]), amount_label])
		button.add_child(costs)
		_build_costs[definition.id] = entries
		button.pressed.connect(Callable(self, "_on_build_button").bind(definition.id))
		var badge := Label.new()
		badge.name = "NewBadge"
		badge.text = localization.translate("hud.build.new", "NEW")
		badge.visible = false
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_theme_font_size_override("font_size", 9)
		badge.add_theme_color_override("font_color", Color("#1d140b"))
		var badge_style := StyleBoxFlat.new()
		badge_style.bg_color = Color("#e6c240")
		badge_style.set_corner_radius_all(3)
		badge.add_theme_stylebox_override("normal", badge_style)
		badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		badge.offset_left = -26.0
		badge.offset_top = 1.0
		badge.offset_right = -1.0
		button.add_child(badge)
		button.mouse_entered.connect(func() -> void:
			_hover_id = definition.id
			if _new_buildings.erase(definition.id):
				badge.visible = false
				_refresh_build_tabs()
			_refresh_build_preview())
		button.mouse_exited.connect(func() -> void:
			if _hover_id == definition.id:
				_hover_id = ""
				_refresh_build_preview())
		build_buttons[definition.id] = button
		build_menu.add_child(button)
	_refresh_build_affordability()
	set_build_tab(active_build_tab, true)


## Centre panel while a building is chosen or hovered in the construction list: preview art,
## name, what it does, its cost and a Build button (the mockup's "House ... Build" card).
func _build_preview_panel(theme: Theme) -> void:
	build_preview = HBoxContainer.new()
	build_preview.name = "BuildPreview"
	build_preview.visible = false
	build_preview.add_theme_constant_override("separation", 12)
	info_panel.add_child(build_preview)
	var frame := PanelContainer.new()
	var frame_style := StyleBoxFlat.new()
	frame_style.bg_color = Color("#120c07")
	frame_style.border_color = ThemeFactory.BORDER
	frame_style.set_border_width_all(2)
	frame_style.set_content_margin_all(4)
	frame.add_theme_stylebox_override("panel", frame_style)
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	build_preview.add_child(frame)
	_bp_icon = TextureRect.new()
	_bp_icon.custom_minimum_size = Vector2(120, 120)
	_bp_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bp_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.add_child(_bp_icon)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 5)
	build_preview.add_child(column)
	_bp_name = Label.new()
	_bp_name.add_theme_font_size_override("font_size", 26)
	_bp_name.add_theme_font_override("font", ThemeFactory.serif_font())
	_bp_name.add_theme_color_override("font_color", ThemeFactory.INK)
	column.add_child(_bp_name)
	var health_row := HBoxContainer.new()
	health_row.add_theme_constant_override("separation", 6)
	_bp_health_row = health_row
	var heart := TextureRect.new()
	heart.texture = CommandIcons.make("heart")
	heart.custom_minimum_size = Vector2(20, 20)
	heart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	heart.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	health_row.add_child(heart)
	_bp_health = Label.new()
	_bp_health.add_theme_font_size_override("font_size", 15)
	health_row.add_child(_bp_health)
	var health_bar_preview := ProgressBar.new()
	health_bar_preview.value = 100.0
	health_bar_preview.show_percentage = false
	health_bar_preview.custom_minimum_size = Vector2(90, 8)
	health_bar_preview.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var preview_fill := StyleBoxFlat.new()
	preview_fill.bg_color = ThemeFactory.SUCCESS
	health_bar_preview.add_theme_stylebox_override("fill", preview_fill)
	health_bar_preview.add_theme_stylebox_override("background", ThemeFactory.inset_style())
	health_row.add_child(health_bar_preview)
	column.add_child(health_row)
	_bp_desc = Label.new()
	_bp_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bp_desc.add_theme_font_size_override("font_size", 12)
	_bp_desc.add_theme_color_override("font_color", Color("#cfc2a0"))
	column.add_child(_bp_desc)
	_bp_costs = HBoxContainer.new()
	_bp_costs.add_theme_constant_override("separation", 5)
	column.add_child(_bp_costs)
	_bp_hint = Label.new()
	_bp_hint.add_theme_font_size_override("font_size", 11)
	_bp_hint.add_theme_color_override("font_color", Color("#9d927a"))
	_bp_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_bp_hint)
	var button_rule := ColorRect.new()
	button_rule.color = Color("#7a5e28")
	button_rule.custom_minimum_size = Vector2(2, 0)
	build_preview.add_child(button_rule)
	_bp_button = _make_button(localization.translate("hud.build.button", "Build"), theme, false)
	ThemeFactory.style_tile_button(_bp_button)
	_bp_button.add_theme_color_override("font_color", ThemeFactory.GOLD)
	_bp_button.name = "PreviewBuildButton"
	_bp_button.add_theme_font_size_override("font_size", 20)
	_bp_button.add_theme_font_override("font", ThemeFactory.serif_font())
	_bp_button.custom_minimum_size = Vector2(124, 54)
	_bp_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bp_button.pressed.connect(func() -> void:
		if not _preview_id.is_empty() and _preview_id != active_building_id:
			EventBus.command_build_selected.emit(_preview_id))
	build_preview.add_child(_bp_button)


func _refresh_build_preview() -> void:
	if build_preview == null:
		return
	var shown: String = active_building_id if not active_building_id.is_empty() else _hover_id
	if shown.is_empty() and _selected_villagers.is_empty() and _selected_building_id < 0:
		shown = _default_preview_id()
	_preview_id = shown
	var definition: BuildingDefinition = building_manager.get_definition(shown) if not shown.is_empty() else null
	build_preview.visible = definition != null
	info_row_main.visible = definition == null
	if definition == null:
		return
	_bp_icon.texture = _icon_for(definition.id, building_manager.level_of(definition.id))
	_bp_name.text = localization.translate("building." + definition.id, definition.display_name)
	_bp_button.text = localization.translate("hud.build.button", "Build")
	var planned_max: int = roundi(building_manager.max_health_of(definition.id)) if building_manager != null else int(definition.max_health)
	_bp_health.text = "%d / %d" % [planned_max, planned_max]
	var detail: String = localization.translate("building.%s.desc" % definition.id, definition.description)
	if definition.housing_capacity > 0:
		detail = localization.translate("hud.build.houses", "Houses up to {count} villagers").replace("{count}", str(definition.housing_capacity)) + "\n" + detail
	elif definition.required_workers > 0:
		detail = localization.translate("hud.build.workers", "Needs {count} workers").replace("{count}", str(definition.required_workers)) + "\n" + detail
	_bp_desc.text = detail
	for child: Node in _bp_costs.get_children():
		_bp_costs.remove_child(child)
		child.queue_free()
	var cost_title := Label.new()
	cost_title.text = localization.translate("hud.build.cost", "Cost:")
	cost_title.add_theme_font_size_override("font_size", 13)
	_bp_costs.add_child(cost_title)
	for resource_id: Variant in definition.costs.keys():
		var tiny := ResourceIcon.new(String(resource_id))
		tiny.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_bp_costs.add_child(tiny)
		var amount := Label.new()
		amount.text = str(int(definition.costs[resource_id]))
		amount.add_theme_font_size_override("font_size", 14)
		var enough: bool = resource_manager == null or resource_manager.get_quantity(String(resource_id)) >= int(definition.costs[resource_id])
		amount.add_theme_color_override("font_color", ThemeFactory.INK if enough else Color("#e0705c"))
		_bp_costs.add_child(amount)
	var placing: bool = shown == active_building_id
	_bp_hint.text = localization.translate("hud.build.placing_hint", "Click the map to place · R rotates · right-click cancels") if placing else ""
	_bp_hint.visible = placing
	_bp_button.visible = not placing


## First building of the open category: the centre card shows it until the player picks something.
func _default_preview_id() -> String:
	for id: Variant in build_buttons.keys():
		var definition: BuildingDefinition = building_manager.get_definition(String(id))
		if definition != null and _listed_in_panel(definition) and BuildCategories.matches(active_build_tab, definition):
			return String(id)
	return ""


func _compact(amount: int) -> String:
	return "%.1fk" % (float(amount) / 1000.0) if amount >= 1000 else str(amount)


## Dims buildings the stockpile cannot pay for, reddens the missing amounts and says what is
## missing on hover. Tiles stay clickable: placement gives the full shortfall message.
func _refresh_build_affordability() -> void:
	if resource_manager == null:
		return
	for id: Variant in build_buttons.keys():
		var button: Button = build_buttons[id] as Button
		var definition: BuildingDefinition = building_manager.get_definition(String(id))
		if button == null or definition == null:
			continue
		var affordable: bool = resource_manager.can_afford(definition.costs)
		for entry: Array in _build_costs.get(id, []):
			var enough: bool = resource_manager.get_quantity(String(entry[0])) >= int(entry[1])
			(entry[2] as Label).add_theme_color_override("font_color", ThemeFactory.INK if enough else Color("#e0705c"))
		var locked: bool = age_source != null and definition.min_age > age_source.current()
		var missing_tech: String = ""
		if not definition.requires_tech.is_empty() and research_source != null and not research_source.is_done(definition.requires_tech):
			missing_tech = String(research_source.get_tech(definition.requires_tech).get("name", definition.requires_tech))
		button.modulate = Color(0.55, 0.52, 0.5) if (locked or not missing_tech.is_empty()) else (Color.WHITE if affordable else Color(0.72, 0.68, 0.64))
		var tip: String = _building_tooltip(definition)
		if locked:
			tip += "\n" + localization.translate("hud.build.age_locked", "Needs the %s.") % age_source.name_of(definition.min_age)
		elif not missing_tech.is_empty():
			tip += "\n" + localization.translate("hud.build.tech_locked", "Requires the technology: %s.") % missing_tech
		elif not affordable:
			tip += "\n" + resource_manager.shortfall_text(definition.costs)
		button.tooltip_text = tip
		# A tile that cannot be paid for (or is locked) is greyed out and not pressable; the tooltip says why.
		button.disabled = (locked or not missing_tech.is_empty() or not affordable) and String(id) != active_building_id


## Back to the six big category tiles.
func show_build_categories() -> void:
	build_view_open = false
	_sync_build_view()
	_refresh_build_preview()


func _sync_build_view() -> void:
	if _build_tab_row == null:
		return
	build_view_open = true
	_build_tab_row.visible = true
	_build_list_column.visible = true
	_build_back_button.visible = false
	var base: String = localization.translate("hud.build.title", "Construction")
	if build_tab_buttons.has(active_build_tab):
		base += " · " + String((build_tab_buttons[active_build_tab] as Button).get_meta("tab_name", ""))
	_build_title_label.text = base


## Only buildings of the current age (or earlier) are offered; later ones appear when the age advances.
func _listed_in_panel(definition: BuildingDefinition) -> bool:
	return age_source == null or definition.min_age <= age_source.current()


## Buildings unlocked by the latest age, flagged NEW until the player looks at them.
func _mark_new_buildings(age_index: int) -> void:
	for definition: BuildingDefinition in building_manager.get_buildable_definitions():
		if definition.min_age == age_index and definition.min_age > 0:
			_new_buildings[definition.id] = true


func _refresh_build_tabs() -> void:
	var first_visible: String = ""
	for tab: Array in BuildCategories.TABS:
		var tab_id: String = String(tab[0])
		var available: int = 0
		var fresh: int = 0
		for id: Variant in build_buttons.keys():
			var definition: BuildingDefinition = building_manager.get_definition(String(id))
			if definition != null and _listed_in_panel(definition) and BuildCategories.matches(tab_id, definition):
				available += 1
				if _new_buildings.has(definition.id):
					fresh += 1
		var tab_button: Button = build_tab_buttons[tab_id] as Button
		tab_button.visible = available > 0
		var tab_name: String = localization.translate(String(tab[1]), String(tab[2]))
		tab_button.text = ""
		tab_button.tooltip_text = tab_name + (Tx.t(" (new buildings)") if fresh > 0 else "")
		tab_button.set_meta("tab_name", tab_name)
		if tab_button.visible and first_visible.is_empty():
			first_visible = tab_id
	for id: Variant in build_buttons.keys():
		var badge: Control = (build_buttons[id] as Button).get_node_or_null("NewBadge") as Control
		if badge != null:
			badge.visible = _new_buildings.has(String(id))
	if not first_visible.is_empty() and not (build_tab_buttons[active_build_tab] as Button).visible:
		active_build_tab = first_visible


func set_build_tab(tab_id: String, open_list: bool = true) -> void:
	if not build_tab_buttons.has(tab_id):
		return
	_refresh_build_tabs()
	if not (build_tab_buttons[tab_id] as Button).visible:
		return
	_hover_id = ""
	active_build_tab = tab_id
	build_view_open = open_list
	_sync_build_view()
	_refresh_build_preview()
	var visible_count: int = 0
	for id: Variant in build_buttons.keys():
		var definition: BuildingDefinition = building_manager.get_definition(String(id))
		var button: Button = build_buttons[id] as Button
		if definition == null or button == null:
			continue
		button.visible = _listed_in_panel(definition) and BuildCategories.matches(tab_id, definition)
		if button.visible:
			visible_count += 1
	for key: Variant in build_tab_buttons.keys():
		(build_tab_buttons[key] as Button).button_pressed = String(key) == tab_id
	if build_empty_label != null:
		build_empty_label.visible = visible_count == 0
		(build_menu.get_parent() as Control).visible = visible_count > 0


func _building_tooltip(definition: BuildingDefinition) -> String:
	var text: String = _building_button_text(definition)
	if not definition.description.is_empty():
		text += "\n" + localization.translate("building.%s.desc" % definition.id, definition.description)
	return text


func _building_button_text(definition: BuildingDefinition) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for resource_id: Variant in definition.costs.keys():
		parts.append(
			"%d %s" % [int(definition.costs[resource_id]), _localized_resource(String(resource_id))]
		)
	return (
		localization.translate("building." + definition.id, definition.display_name)
		+ (" · " + ", ".join(parts) if not parts.is_empty() else "")
	)


func _localized_resource(id: String) -> String:
	var fallback: String = resource_manager.get_display_name(id) if resource_manager != null else id
	return localization.translate("resource." + id, fallback)


func _on_volume_changed(value: float, channel: String) -> void:
	GameSettings.preferences.set_value(channel + "_level", value)
	if sfx_source != null:
		sfx_source.speech_level = GameSettings.preferences.get_float("speech_level", 1.0)
		if channel == "speech":
			sfx_source.play("grunt")
		sfx_source.set_levels(
			GameSettings.preferences.get_float("music_level", 1.0),
			GameSettings.preferences.get_float("effects_level", 1.0)
		)
		if channel == "effects":
			sfx_source.play("click")


func set_sfx_player(player: SfxPlayer) -> void:
	sfx_source = player


func set_trade_system(system: TradeSystem) -> void:
	trade_source = system
	EventBus.resource_inventory_changed.connect(func(_snapshot: Variant) -> void: _refresh_trade())


func _toggle_trade() -> void:
	if trade_panel == null:
		trade_panel = PanelContainer.new()
		trade_panel.name = "TradePanel"
		trade_panel.set_anchors_preset(Control.PRESET_CENTER)
		trade_panel.custom_minimum_size = Vector2(540, 400)
		var trade_frame: StyleBox = ThemeFactory.panel_style()
		trade_frame.set_content_margin_all(22.0)
		trade_panel.add_theme_stylebox_override("panel", trade_frame)
		trade_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
		trade_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 8)
		trade_panel.add_child(column)
		var title := Label.new()
		title.text = localization.translate("hud.trade.title", "Market")
		title.add_theme_font_size_override("font_size", 26)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(title)
		trade_list = VBoxContainer.new()
		trade_list.add_theme_constant_override("separation", 6)
		column.add_child(trade_list)
		var close := _make_button(localization.translate("hud.trade.close", "Close [B]"), ThemeFactory.button_theme(), false)
		close.pressed.connect(Callable(self, "_toggle_trade"))
		column.add_child(close)
		root.add_child(trade_panel)
		trade_panel.visible = false
	trade_panel.visible = not trade_panel.visible
	_refresh_trade()


func _refresh_trade() -> void:
	if trade_panel == null or not trade_panel.visible or trade_source == null:
		return
	for child: Node in trade_list.get_children():
		child.queue_free()
	var theme: Theme = ThemeFactory.button_theme()
	var open: bool = trade_source.has_market()
	var note := Label.new()
	note.text = "%s: %d" % [localization.translate("resource.gold", "Gold"), resource_manager.get_quantity("gold")] if open else localization.translate("hud.trade.need_market", "Build a Market to trade.")
	trade_list.add_child(note)
	for resource_id: String in ["wood", "stone", "iron", "food", "bread", "meat"]:
		var row := HBoxContainer.new()
		var label := Label.new()
		label.text = "%s (%d)" % [localization.translate("resource." + resource_id, resource_id.capitalize()), resource_manager.get_quantity(resource_id)]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var buy := _make_button("%s %d: %dg" % [localization.translate("hud.trade.buy", "Buy"), trade_source.lot_size, trade_source.buy_price(resource_id)], theme, false)
		buy.disabled = not open
		buy.icon = TechIcons.make("buy")
		buy.expand_icon = true
		buy.add_theme_constant_override("icon_max_width", 22)
		buy.pressed.connect(func() -> void: EventBus.command_trade.emit(resource_id, false))
		row.add_child(buy)
		var sell := _make_button("%s %d: %dg" % [localization.translate("hud.trade.sell", "Sell"), trade_source.lot_size, trade_source.sell_price(resource_id)], theme, false)
		sell.disabled = not open
		sell.icon = TechIcons.make("sell")
		sell.expand_icon = true
		sell.add_theme_constant_override("icon_max_width", 22)
		sell.pressed.connect(func() -> void: EventBus.command_trade.emit(resource_id, true))
		row.add_child(sell)
		trade_list.add_child(row)


var age_source: AgeSystem = null


func set_age_system(system: AgeSystem) -> void:
	age_source = system
	system.age_advanced.connect(func(index: Variant) -> void:
		_mark_new_buildings(int(index))
		refresh_building_icons()
		_refresh_build_tabs()
		set_build_tab(active_build_tab, build_view_open)
		_refresh_build_affordability()
		_refresh_research())
	EventBus.resource_inventory_changed.connect(func(_snapshot: Variant) -> void: _refresh_research())


## Slides the bottom panel off the screen and back. Does not touch the selection or the game clock.
func _on_selection_set_changed(villager_ids: Array, building_ids: Array) -> void:
	if selection_actions == null or building_manager == null:
		return
	var units: Array[int] = []
	for id: Variant in villager_ids:
		units.append(int(id))
	var buildings: Array[int] = []
	var demolishable: Array[int] = []
	for id: Variant in building_ids:
		var instance: BuildingInstance = building_manager.get_instance(int(id))
		if instance == null:
			continue
		buildings.append(instance.id)
		if instance.definition_id != "keep":
			demolishable.append(instance.id)
	var summary: String = ""
	if selection_summary_provider.is_valid():
		summary = String(selection_summary_provider.call())
	selection_actions.show_selection(units, buildings, demolishable, summary)


## Asks before removing units; the number is in the question.
func _confirm_remove_units(ids: Array) -> void:
	if ids.is_empty() or choice_dialog == null:
		return
	choice_dialog.present({
		"title": Tx.t("Remove units?"),
		"body": Tx.t("Remove %d selected unit(s) from the game? They die at once and this cannot be undone.") % ids.size(),
		"default": 1,
		"options": [{"label": Tx.t("Remove %d units") % ids.size(), "tip": ""}, {"label": Tx.t("Cancel"), "tip": ""}],
		"on_choice": func(choice: int) -> void:
			if choice == 0:
				EventBus.command_remove_units.emit(ids)})


func _confirm_demolish(ids: Array) -> void:
	if ids.is_empty() or choice_dialog == null:
		return
	choice_dialog.present({
		"title": Tx.t("Demolish buildings?"),
		"body": Tx.t("Demolish %d selected building(s)? Part of their cost comes back, and this cannot be undone.") % ids.size(),
		"default": 1,
		"options": [{"label": Tx.t("Demolish %d buildings") % ids.size(), "tip": ""}, {"label": Tx.t("Cancel"), "tip": ""}],
		"on_choice": func(choice: int) -> void:
			if choice == 0:
				EventBus.command_demolish_many.emit(ids)})


func toggle_bottom_panel() -> void:
	set_bottom_panel_shown(not bottom_panel_shown)


func set_bottom_panel_shown(shown: bool) -> void:
	if bottom_bar == null:
		return
	bottom_panel_shown = shown
	if _bottom_tween != null and _bottom_tween.is_valid():
		_bottom_tween.kill()
	var top: float = -BOTTOM_H if shown else 8.0
	var bottom: float = 0.0 if shown else BOTTOM_H + 8.0
	if shown:
		bottom_bar.visible = true
	if not is_inside_tree():
		bottom_bar.offset_top = top
		bottom_bar.offset_bottom = bottom
		bottom_bar.visible = shown
		return
	_bottom_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_bottom_tween.tween_property(bottom_bar, "offset_top", top, BOTTOM_SLIDE_SECONDS)
	_bottom_tween.tween_property(bottom_bar, "offset_bottom", bottom, BOTTOM_SLIDE_SECONDS)
	if selection_actions != null:
		var shift: float = 0.0 if shown else BOTTOM_H
		_bottom_tween.tween_property(selection_actions, "offset_bottom", -BOTTOM_H - 6.0 + shift, BOTTOM_SLIDE_SECONDS)
		_bottom_tween.tween_property(selection_actions, "offset_top", -BOTTOM_H - 70.0 + shift, BOTTOM_SLIDE_SECONDS)
	if not shown:
		_bottom_tween.chain().tween_callback(func() -> void:
			if not bottom_panel_shown:
				bottom_bar.visible = false)


func refresh_build_buttons() -> void:
	_refresh_build_affordability()


func set_research_system(system: ResearchSystem) -> void:
	research_source = system
	EventBus.research_completed.connect(func(_id: Variant) -> void: _refresh_research())
	EventBus.day_passed.connect(func(_d: Variant, _s: Variant, _y: Variant) -> void: _refresh_research())
	EventBus.resource_inventory_changed.connect(func(_snapshot: Variant) -> void: _refresh_research())


func _toggle_research() -> void:
	if research_panel == null:
		var panel := TechPanel.new()
		panel.setup(research_source, localization, resource_manager)
		panel.set_age_system(age_source)
		panel.start_requested.connect(func(tech_id: String) -> void: EventBus.command_research.emit(tech_id))
		panel.close_requested.connect(Callable(self, "_toggle_research"))
		root.add_child(panel)
		panel.visible = false
		research_panel = panel
	research_panel.visible = not research_panel.visible
	_refresh_research()


func _ensure_object_panel() -> void:
	if object_panel != null:
		return
	object_panel = WorldObjectPanel.new()
	object_panel.setup(localization)
	object_panel.close_requested.connect(Callable(self, "_close_object_panel"))
	object_panel.hunt_requested.connect(func(animal_id: int) -> void: EventBus.command_hunt_animal.emit(animal_id))
	root.add_child(object_panel)
	var timer := Timer.new()
	timer.wait_time = 0.5
	timer.autostart = true
	timer.timeout.connect(Callable(self, "_refresh_object_panel"))
	object_panel.add_child(timer)


func _on_tree_selected(cell: Variant) -> void:
	if not cell is Vector2i or (cell as Vector2i).x < 0:
		return
	_ensure_object_panel()
	_object_cell = cell
	_object_animal = -1
	_refresh_object_panel()


func _on_animal_selected(animal_id: Variant) -> void:
	if int(animal_id) < 0:
		return
	_ensure_object_panel()
	_object_animal = int(animal_id)
	_object_cell = Vector2i(-1, -1)
	_refresh_object_panel()


func _close_object_panel() -> void:
	_object_cell = Vector2i(-1, -1)
	_object_animal = -1
	if object_panel != null:
		object_panel.visible = false


## Rebuilds the open tree / animal card from the live simulation (it changes as villagers chop and herds move).
func _refresh_object_panel() -> void:
	if object_panel == null or world_manager == null:
		return
	if _object_cell.x >= 0:
		var info: Dictionary = WorldObjectInfo.tree_info(world_manager, _object_cell, work_area_system, population_manager)
		if info.is_empty():
			_close_object_panel()
			return
		object_panel.show_info(info, false)
	elif _object_animal >= 0:
		var animal: Dictionary = WorldObjectInfo.animal_info(world_manager.wildlife, _object_animal, world_manager)
		if animal.is_empty():
			_close_object_panel()
			return
		object_panel.show_info(animal, _hunting_lodges_exist())


func _hunting_lodges_exist() -> bool:
	if building_manager == null:
		return false
	for instance: BuildingInstance in building_manager.get_all():
		if instance.definition_id == "hunting_lodge" and instance.is_complete():
			return true
	return false


func _toggle_resources() -> void:
	if workplace_system == null:
		return
	if resource_panel == null:
		resource_panel = ResourcePanel.new()
		resource_panel.setup(workplace_system.limits, resource_manager, workplace_system, localization)
		resource_panel.close_requested.connect(Callable(self, "_toggle_resources"))
		root.add_child(resource_panel)
		resource_panel.visible = false
		EventBus.resource_inventory_changed.connect(func(_snapshot: Variant) -> void:
			if resource_panel.visible:
				resource_panel.refresh())
	resource_panel.visible = not resource_panel.visible
	resource_panel.refresh()


func _toggle_areas() -> void:
	if work_area_system == null:
		return
	if area_panel == null:
		area_panel = WorkAreaPanel.new()
		area_panel.setup(work_area_system, localization)
		area_panel.selected_provider = func() -> Array: return _selected_villagers.duplicate()
		area_panel.close_requested.connect(Callable(self, "_toggle_areas"))
		root.add_child(area_panel)
		area_panel.visible = false
		# Aiming needs the whole map: the window steps aside and returns when the tool is put away.
		EventBus.command_area_place.connect(func(_kind: Variant) -> void: _hide_areas_for_aiming())
		EventBus.command_area_move.connect(func(_id: Variant) -> void: _hide_areas_for_aiming())
	area_panel.visible = not area_panel.visible
	work_area_system.show_overlay = area_panel.visible
	area_panel.refresh()


func _toggle_banners() -> void:
	if banner_system == null:
		return
	if banner_panel == null:
		banner_panel = BannerPanel.new()
		banner_panel.setup(banner_system, localization)
		banner_panel.close_requested.connect(Callable(self, "_toggle_banners"))
		root.add_child(banner_panel)
		banner_panel.visible = false
	banner_panel.visible = not banner_panel.visible
	banner_panel.refresh()


func refresh_banners() -> void:
	if banner_panel != null:
		banner_panel.refresh()


func _hide_areas_for_aiming() -> void:
	if area_panel != null and area_panel.visible:
		area_panel.visible = false
		_areas_hidden_for_aim = true


func refresh_work_areas() -> void:
	if area_panel != null:
		area_panel.refresh()


func _refresh_research() -> void:
	if research_panel == null or not research_panel.visible or research_source == null:
		return
	(research_panel as TechPanel).refresh()


func _toggle_help() -> void:
	if help_panel == null:
		help_panel = PanelContainer.new()
		help_panel.name = "HelpPanel"
		help_panel.set_anchors_preset(Control.PRESET_CENTER)
		help_panel.custom_minimum_size = Vector2(660, 480)
		var help_frame: StyleBox = ThemeFactory.panel_style()
		help_frame.set_content_margin_all(22.0)
		help_panel.add_theme_stylebox_override("panel", help_frame)
		help_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
		help_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 8)
		help_panel.add_child(column)
		var title := Label.new()
		title.text = localization.translate("hud.help.title", "How to play")
		title.add_theme_font_size_override("font_size", 26)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(title)
		var scroll := ScrollContainer.new()
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		column.add_child(scroll)
		var body := Label.new()
		body.text = localization.translate("hud.help.body", "Build, feed and defend your settlement.")
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(body)
		var replay := _make_button(localization.translate("hud.help.tutorial", "Replay the walkthrough"), ThemeFactory.button_theme(), false)
		replay.name = "ReplayTutorialButton"
		replay.pressed.connect(func() -> void:
			help_panel.visible = false
			tutorial_dialog.open_from_start())
		column.add_child(replay)
		var close := _make_button(localization.translate("hud.help.close", "Close [H]"), ThemeFactory.button_theme(), false)
		close.pressed.connect(Callable(self, "_toggle_help"))
		column.add_child(close)
		root.add_child(help_panel)
		help_panel.visible = false
	help_panel.visible = not help_panel.visible


func _build_ending_panel() -> void:
	ending_panel = PanelContainer.new()
	ending_panel.name = "EndingPanel"
	ending_panel.visible = false
	ending_panel.set_anchors_preset(Control.PRESET_CENTER)
	ending_panel.custom_minimum_size = Vector2(420, 220)
	ending_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ending_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	ending_panel.add_child(column)
	ending_title = Label.new()
	ending_title.add_theme_font_size_override("font_size", 30)
	ending_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(ending_title)
	ending_text = Label.new()
	ending_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ending_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(ending_text)
	var theme: Theme = ThemeFactory.button_theme()
	ending_continue = _make_button(localization.translate("hud.ending.continue", "Keep playing"), theme, false)
	ending_continue.pressed.connect(Callable(self, "_on_ending_continue"))
	column.add_child(ending_continue)
	var again := _make_button(localization.translate("hud.ending.new", "New settlement"), theme, false)
	again.pressed.connect(func() -> void:
		ending_panel.visible = false
		EventBus.command_new_game.emit())
	column.add_child(again)
	root.add_child(ending_panel)


func _on_game_ended(won: bool, progress: Dictionary) -> void:
	if ending_panel == null:
		_build_ending_panel()
	ending_title.text = localization.translate("hud.ending.victory", "Victory!") if won else localization.translate("hud.ending.defeat", "Defeat")
	var summary: String = localization.translate("hud.ending.stats", "Days: {days}   Villagers: {population}   Raid waves faced: {waves}")
	summary = summary.format({"days": progress.get("days", 0), "population": progress.get("population", 0), "waves": progress.get("waves", 0)})
	var message: String = localization.translate("hud.ending.won_text", "Your people thrive and the raiders have been beaten back.") if won else localization.translate("hud.ending.lost_text", "The last villager is gone. The settlement has fallen.")
	var extra_line: String = localization.translate("hud.ending.extra", "Raiders defeated: {kills}   Villagers lost: {lost}   Milestones: {milestones}/{milestones_total}   Rank: {title}")
	extra_line = extra_line.format({"kills": progress.get("kills", 0), "lost": progress.get("lost", 0), "milestones": progress.get("milestones", 0), "milestones_total": progress.get("milestones_total", 0), "title": progress.get("title", "")})
	ending_text.text = message + "\n\n" + summary + "\n" + extra_line
	ending_continue.visible = won
	ending_panel.visible = true
	EventBus.command_speed_selected.emit(0.0)


func _on_ending_continue() -> void:
	ending_panel.visible = false
	EventBus.command_speed_selected.emit(1.0)
	if ending_source != null:
		ending_source.dismissed = true


func _connect_signals() -> void:
	EventBus.command_toggle_trade.connect(_toggle_trade)
	EventBus.command_toggle_diplomacy.connect(func() -> void:
		if diplomacy_dialog == null:
			return
		if diplomacy_dialog.visible:
			diplomacy_dialog.close_modal()
		else:
			diplomacy_dialog.open_modal())
	EventBus.command_toggle_research.connect(_toggle_research)
	EventBus.command_toggle_help.connect(_toggle_help)
	EventBus.command_open_save_dialog.connect(_open_save_dialog)
	EventBus.command_open_load_dialog.connect(_open_load_dialog)
	EventBus.game_ended.connect(_on_game_ended)
	EventBus.resource_inventory_changed.connect(_on_inventory_changed)
	EventBus.resource_gained.connect(_on_resource_gained)
	EventBus.storage_full.connect(_on_storage_full)
	EventBus.season_changed.connect(_on_season_changed)
	EventBus.day_passed.connect(_on_day_passed)
	EventBus.simulation_speed_changed.connect(_on_speed_changed)
	EventBus.selection_changed.connect(_on_selection_changed)
	EventBus.tree_selected.connect(_on_tree_selected)
	EventBus.animal_selected.connect(_on_animal_selected)
	EventBus.deposit_selected.connect(func(_cell: Variant) -> void: _close_object_panel())
	EventBus.villager_state_changed.connect(_on_villager_state_changed)
	EventBus.building_placed.connect(_on_building_placed)
	EventBus.building_completed.connect(_on_building_completed)
	EventBus.notification.connect(show_notification)
	EventBus.tool_changed.connect(_on_tool_changed)
	if placement_manager != null:
		placement_manager.status_changed.connect(_update_placement_status)
	EventBus.command_build_selected.connect(_on_build_selected_command)


func refresh() -> void:
	if top_bar == null:
		return
	_update_top_bar()
	_update_objectives()
	_selection_refresh_pending = false
	_update_selection_panel()
	_update_building_panel()
	_update_placement_status()
	var now: int = Time.get_ticks_msec()
	if now - _last_minimap_refresh > (250 if military_system != null and military_system.get_enemy_count() > 0 else 750):
		_last_minimap_refresh = now
		minimap.refresh()


func _update_top_bar() -> void:
	_update_kingdom_panel()
	if calendar_manager == null or resource_manager == null or population_manager == null:
		return
	_update_idle_button()
	_update_rates()
	var calendar: Dictionary = calendar_manager.get_snapshot()
	var season_id: String = String(calendar.get("season", "spring"))
	top_labels["calendar"].text = (
		localization
		. translate("hud.calendar.date", "{season} · Year {year} · Day {day}")
		. replace(
			"{season}",
			localization.translate(
				"season." + season_id, String(calendar.get("season_name", "Spring"))
			)
		)
		. replace("{year}", str(int(calendar.get("year", 1))))
		. replace("{day}", str(int(calendar.get("day", 1))))
	)
	if weather_system != null:
		var calendar_label: Label = top_labels["calendar"] as Label
		calendar_label.tooltip_text = weather_system.get_label()
		var with_weather: String = calendar_label.text + " · " + weather_system.get_label()
		var font: Font = calendar_label.get_theme_font("font")
		var font_size: int = calendar_label.get_theme_font_size("font_size")
		if calendar_label.size.x <= 0.0 or font.get_string_size(with_weather, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= calendar_label.size.x:
			calendar_label.text = with_weather
	var capacity_text: String = "%d / %d" % [
		population_manager.get_population_count(), building_manager.get_total_housing_capacity()
	]
	top_labels["population"].text = capacity_text
	var idle_count: int = population_manager.get_idle_ids().size()
	var population_tip: String = localization.translate("hud.top.population", "Population") + ": " + capacity_text
	population_tip += "\n" + localization.translate("hud.top.idle", "Idle villagers: {count} (click to select one)").replace("{count}", str(idle_count))
	var census: Dictionary = population_manager.census(military_system.get_soldier_ids().size() if military_system != null else 0)
	population_tip += "\n" + Tx.t("Adults %d · Children %d · Elders %d") % [census["adults"], census["children"], census["elders"]]
	population_tip += "\n" + Tx.t("Workforce: %d at work, %d available · Soldiers %d") % [census["assigned"], census["available"], census["military"]]
	population_tip += "\n" + Tx.t("Children and elders need housing but do not work.")
	_set_resource_tooltip("population", population_tip)
	var inventory: Dictionary = resource_manager.get_snapshot()
	for key: String in ["wood", "stone", "food", "iron", "gold"]:
		# Food shows total daily rations (raw food plus bread at its ration value).
		var shown: int = (
			resource_manager.get_ration_total() if key == "food" else int(inventory.get(key, 0))
		)
		top_labels[key].text = str(shown)
		var title: String = localization.translate("hud.top." + key, key.capitalize())
		var group: String = ResourceManager.storage_group_of(key)
		var capacity: int = resource_manager.get_group_capacity(group)
		var label: Label = top_labels[key] as Label
		if key == "food" and subsistence_system != null:
			var demand: float = subsistence_system.daily_demand()
			if demand > 0.0:
				title += "\n" + localization.translate("hud.food.demand", "Eating about {rate} per day; stores last {days} days.").replace("{rate}", "%.1f" % demand).replace("{days}", "%.0f" % (float(shown) / demand))
		if key == "food":
			title += _food_breakdown()
		if capacity < 0:
			_set_resource_tooltip(key, title)
			label.add_theme_color_override("font_color", ThemeFactory.INK)
		else:
			var stored: int = resource_manager.get_group_total(group)
			var storage_text: String = (
				localization
				. translate("hud.storage.tooltip", "{group} storage: {stored} / {capacity}")
				. replace("{group}", localization.translate("storage.group." + group, group))
				. replace("{stored}", str(stored))
				. replace("{capacity}", str(capacity))
			)
			_set_resource_tooltip(key, title + "\n" + storage_text)
			label.add_theme_color_override(
				"font_color", ThemeFactory.DANGER if stored >= capacity else ThemeFactory.INK
			)
	_update_rank()
	top_labels["speed"].text = (
		"%s  %s" % [localization.translate("hud.top.speed", "Speed"), _localized_speed_label()]
	)
	_update_speed_buttons()


## Remembers the stockpile at each day boundary so the bar can show the net change per day.
func _record_rates(day_key: int) -> void:
	if resource_manager == null:
		return
	if not _rate_history.is_empty() and int(_rate_history[-1]["day"]) >= day_key:
		_rate_history.clear()  # a new game or a loaded save restarts the history
	var totals: Dictionary = {}
	for key: String in ["wood", "stone", "food", "iron", "gold"]:
		totals[key] = resource_manager.get_ration_total() if key == "food" else resource_manager.get_quantity(key)
	_rate_history.append({"day": day_key, "totals": totals})
	while _rate_history.size() > RATE_WINDOW_DAYS + 1:
		_rate_history.pop_front()


func _daily_change(key: String) -> int:
	if _rate_history.size() < 2:
		return 0
	var first: Dictionary = _rate_history[0]
	var last: Dictionary = _rate_history[-1]
	var days: int = _rate_history.size() - 1
	return int(round(float(int(last["totals"][key]) - int(first["totals"][key])) / float(days)))


func _update_rates() -> void:
	for key: String in ["wood", "stone", "food", "iron", "gold"]:
		var rate: Label = top_rates.get(key, null) as Label
		if rate == null:
			continue
		var change: int = _daily_change(key)
		rate.text = ("%+d/d" % change) if change != 0 else "0/d"
		rate.add_theme_color_override("font_color", Color("#e8c868") if change > 0 else (Color("#e0705c") if change < 0 else Color("#b89c5a")))
		rate.tooltip_text = localization.translate("hud.rate.tooltip", "Change per day (average of the last days)")
	var idle_rate: Label = top_rates.get("population", null) as Label
	if idle_rate != null and population_manager != null:
		var idle: int = population_manager.get_idle_ids().size()
		idle_rate.text = Tx.t("%d idle") % idle if idle > 0 else Tx.t("all working")
		idle_rate.add_theme_color_override("font_color", Color("#e6b45c") if idle > 0 else Color("#9d927a"))


func set_settlement_rank(rank: SettlementRank) -> void:
	settlement_rank = rank


func _update_rank() -> void:
	if rank_label == null or population_manager == null:
		return
	var population: int = population_manager.get_population_count()
	var current: int = SettlementRank.rank_for_population(population)
	if settlement_rank != null:
		current = maxi(current, settlement_rank.best_rank)
	var title: String = SettlementRank.TITLES[current]
	rank_label.text = localization.translate("rank." + title.to_lower(), title)
	if rank_badge != null:
		rank_badge.rank = current
	var tip: String = localization.translate("hud.top.rank", "Settlement") + ": " + rank_label.text
	if current + 1 < SettlementRank.TITLES.size():
		var next_title: String = SettlementRank.TITLES[current + 1]
		tip += "\n%s: %d / %d" % [localization.translate("rank." + next_title.to_lower(), next_title), population, SettlementRank.POPULATION_FOR_RANK[current + 1]]
	rank_label.tooltip_text = tip


## Tooltip lines listing what the food stores really hold: edible stock (counted
## in the top bar) versus raw ingredients that still need a mill or bakery.
func _food_breakdown() -> String:
	var edible: PackedStringArray = PackedStringArray()
	for id: String in ["bread", "meat", "fish", "apples", "food"]:
		var held: int = resource_manager.get_quantity(id)
		if held > 0:
			edible.append("%s %d" % [localization.translate("resource." + id, id.capitalize()), held])
	var raw: PackedStringArray = PackedStringArray()
	var raw_total: int = 0
	for id: String in ["wheat", "flour", "milk", "cheese"]:
		var held: int = resource_manager.get_quantity(id)
		if held > 0:
			raw_total += held
			raw.append("%s %d" % [localization.translate("resource." + id, id.capitalize()), held])
	var text: String = ""
	if not edible.is_empty():
		text += "\n" + localization.translate("hud.food.edible", "Edible:") + " " + ", ".join(edible)
	if not raw.is_empty():
		text += "\n" + localization.translate("hud.food.raw", "Ingredients:") + " " + ", ".join(raw)
		if resource_manager.get_ration_total() == 0:
			text += "\n" + localization.translate("hud.food.raw_hint", "Wheat and flour cannot be eaten: they need a staffed Mill and Bakery.")
	var season: SeasonManager = calendar_manager.season_manager if calendar_manager != null else null
	if season != null and season.get_modifier("agriculture", 1.0) < 0.5:
		text += "\n" + localization.translate("hud.food.winter", "Winter: farms, orchards and pastures are idle. Fishing and hunting still work.")
	return text


func _set_resource_tooltip(key: String, text: String) -> void:
	var label: Label = top_labels[key] as Label
	label.tooltip_text = text
	var cell: Control = label.get_parent() as Control
	if cell != null:
		cell.tooltip_text = text
	(top_icons[key] as Control).tooltip_text = text


## " · Age 24 · Married to Anna" for the selected villager.
func _family_suffix(info: Dictionary) -> String:
	var text: String = " · " + localization.translate("hud.selection.age", "Age {value}").replace("{value}", str(int(info.get("age", 0))))
	var spouse: VillagerData = population_manager.get_villager_data(int(info.get("spouse_id", -1)))
	if spouse != null:
		text += " · " + localization.translate("hud.selection.married", "Married to {value}").replace("{value}", spouse.villager_name)
	return text


func _set_health_bar(value: float, show_bar: bool) -> void:
	if health_bar == null:
		return
	health_bar.visible = show_bar
	health_bar.value = clampf(value, 0.0, 100.0)
	var fill: StyleBoxFlat = health_bar.get_theme_stylebox("fill") as StyleBoxFlat
	if fill != null:
		fill.bg_color = (
			ThemeFactory.SUCCESS
			if value >= 60.0
			else (ThemeFactory.WARNING if value >= 30.0 else ThemeFactory.DANGER)
		)


func _translate_objective(key: String, fallback: String) -> String:
	return localization.translate(key, fallback)


func _update_objectives() -> void:
	if objectives_panel == null or objective_manager == null:
		return
	objective_manager.resource_manager = resource_manager
	objective_manager.building_manager = building_manager
	objectives_panel.render(objective_manager.get_snapshot())
	refresh_goals()


func refresh_goals() -> void:
	if objectives_panel != null:
		objectives_panel.set_goal_lines(goal_provider.call() if goal_provider.is_valid() else [])


func _localized_speed_label() -> String:
	if SimulationManager.paused:
		return localization.translate("hud.speed.label_paused", "Paused")
	var speed: float = SimulationManager.speed
	if is_equal_approx(speed, 1.0):
		return localization.translate("hud.speed.label_normal", "Normal")
	if is_equal_approx(speed, 2.0):
		return localization.translate("hud.speed.label_fast", "Fast")
	if is_equal_approx(speed, 4.0):
		return localization.translate("hud.speed.label_very_fast", "Very fast")
	return localization.translate("hud.speed.label_custom", "{speed}x").replace(
		"{speed}", "%0.1f" % speed
	)


func _update_selection_panel() -> void:
	_update_selection_panel_content()
	var stop_command: Button = command_buttons.get("stop", null) as Button
	if stop_command != null:
		stop_command.visible = not _selected_villagers.is_empty()
	_refresh_military_panel()
	# Empty rows would otherwise leave a tall gap above the command panel.
	for key: Variant in left_labels.keys():
		var row: Label = left_labels[key] as Label
		row.visible = key == "name" or not row.text.is_empty()


## With nothing selected the panel summarises the settlement instead of staying blank.
func _show_settlement_summary() -> void:
	var population: int = population_manager.get_population_count()
	var housing: int = building_manager.get_total_housing_capacity()
	var idle: int = population_manager.get_idle_ids().size()
	var rank_title: String = rank_label.text if rank_label != null else ""
	left_labels["name"].text = "%s · %s" % [
		rank_title,
		localization.translate("hud.summary.people", "{pop} of {housing} villagers").replace("{pop}", str(population)).replace("{housing}", str(housing)),
	]
	left_labels["profession"].text = localization.translate("hud.summary.work", "{working} working, {idle} idle").replace("{working}", str(maxi(0, population - idle))).replace("{idle}", str(idle))
	var food_line: String = ""
	if resource_manager != null:
		var rations: int = resource_manager.get_ration_total()
		food_line = localization.translate("hud.summary.food", "Food: {rations} rations").replace("{rations}", str(rations))
		if subsistence_system != null and subsistence_system.daily_demand() > 0.0:
			food_line += localization.translate("hud.summary.days", " (about {days} days)").replace("{days}", "%.0f" % (float(rations) / subsistence_system.daily_demand()))
	left_labels["health"].text = food_line
	left_labels["needs"].text = popularity_button.text if popularity_button != null else ""
	left_labels["task"].text = localization.translate("hud.summary.hint", "Select a building or villager for details.")
	left_labels["movement"].text = ""
	left_labels["ai"].text = ""
	_set_health_bar(0.0, false)
	portrait.clear_subject()


func _update_selection_panel_content() -> void:
	if population_manager == null:
		return
	info_title_label.text = (
		localization.translate("hud.summary.title", "— SETTLEMENT —")
		if _selected_villagers.is_empty()
		else localization.translate("hud.selection.title", "— SELECTED VILLAGER —")
	)
	if _selected_villagers.is_empty():
		_show_settlement_summary()
		return
	if _selected_villagers.size() > 1:
		left_labels["name"].text = localization.translate_count(
			"hud.selection.group", _selected_villagers.size(), "{count} villagers selected"
		)
		var health_total: float = 0.0
		var morale_total: float = 0.0
		var idle_count: int = 0
		var valid_count: int = 0
		for id: Variant in _selected_villagers:
			var member: Dictionary = population_manager.get_villager_info(int(id))
			if member.is_empty():
				continue
			valid_count += 1
			health_total += float(member["health"])
			morale_total += float(member["morale"])
			if int(member["activity"]) == GameEnums.Activity.IDLE:
				idle_count += 1
		_set_health_bar(health_total / maxf(1.0, float(valid_count)), valid_count > 0)
		portrait.show_group(valid_count, health_total / maxf(1.0, float(valid_count)))
		left_labels["profession"].text = (
			localization
			. translate("hud.selection.activity", "{idle} idle / {active} active")
			. replace("{idle}", str(idle_count))
			. replace("{active}", str(valid_count - idle_count))
		)
		left_labels["health"].text = (
			localization
			. translate(
				"hud.selection.group_health", "Average health: {health}%    Morale: {morale}%"
			)
			. replace("{health}", str(int(health_total / maxi(1, valid_count))))
			. replace("{morale}", str(int(morale_total / maxi(1, valid_count))))
		)
		left_labels["needs"].text = ""
		left_labels["task"].text = localization.translate(
			"hud.selection.group_hint", "Left-drag to select; right-click to move."
		)
		left_labels["movement"].text = ""
		left_labels["ai"].text = ""
		return
	var info: Dictionary = population_manager.get_villager_info(int(_selected_villagers[0]))
	if info.is_empty():
		return
	left_labels["name"].text = String(info["name"])
	_set_health_bar(float(info["health"]), true)
	portrait.show_villager(String(info.get("display_profession_id", info.get("profession_id", ""))), float(info["health"]))
	left_labels["profession"].text = (
		localization
		. translate("hud.selection.profession", "Profession: {value}")
		. replace(
			"{value}",
			localization.translate(
				"profession." + String(info.get("display_profession_id", info["profession_id"])), String(info["profession"])
			)
		)
	)
	left_labels["profession"].text += _family_suffix(info)
	left_labels["health"].text = (
		localization
		. translate("hud.selection.health", "Health: {health}%    Morale: {morale}%")
		. replace("{health}", str(int(info["health"])))
		. replace("{morale}", str(int(info["morale"])))
	)
	left_labels["needs"].text = (
		localization
		. translate("hud.selection.needs", "Hunger: {hunger}    Thirst: {thirst}    Fatigue: {fatigue}    Warmth: {warmth}")
		. replace("{hunger}", str(int(info["hunger"])))
		. replace("{thirst}", str(int(info.get("thirst", 0.0))))
		. replace("{fatigue}", str(int(info.get("fatigue", 0.0))))
		. replace("{warmth}", str(int(info["warmth"])))
	)
	left_labels["task"].text = (
		localization
		. translate("hud.selection.task", "Task: {value}")
		. replace("{value}", _status_text(info))
	)
	left_labels["ai"].text = _ai_debug_text(info)
	var carried: String = _carried_text(info)
	if carried != "":
		left_labels["task"].text += "    " + carried
	left_labels["movement"].text = (
		localization
		. translate("hud.selection.movement", "Movement: {value}")
		. replace(
			"{value}",
			localization.translate(
				"movement." + String(info["movement"]).to_lower(), String(info["movement"])
			)
		)
	)


## Development-only villager AI panel (F9): routine, phase, reason of the last change, owner of the task.
var ai_debug: bool = false


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_F9 and OS.is_debug_build():
		ai_debug = not ai_debug
		_update_selection_panel_content()
		get_viewport().set_input_as_handled()


func _ai_debug_text(info: Dictionary) -> String:
	if not ai_debug or daily_life == null:
		return ""
	var d: Dictionary = daily_life.debug_info(int(info["id"]))
	if d.is_empty():
		return ""
	return (
		"[AI] state: %s (was %s) because: %s\nphase: %s · next: %s · job: %s · work %d · home %d\ndestination: %s · task owner: %s"
		% [d["state"], d["previous"], d["reason"], d["phase"], d["next"], d["profession"], d["workplace"], d["home"], d["destination"], d["task_owner"]]
	)


func _update_building_panel() -> void:
	_update_building_panel_content()
	_update_building_card()


func _update_building_panel_content() -> void:
	if building_manager == null or building_info_label == null:
		return
	if _selected_building_id < 0:
		building_info_label.text = localization.translate("hud.building.none", "None")
		_update_workplace_panel()
		return
	var info: Dictionary = building_manager.get_building_info(_selected_building_id)
	if info.is_empty():
		building_info_label.text = localization.translate("hud.building.none", "None")
		_update_workplace_panel()
		return
	var shown_instance: BuildingInstance = building_manager.get_instance(_selected_building_id)
	var shown_definition: BuildingDefinition = building_manager.get_definition(shown_instance.definition_id) if shown_instance != null else null
	if shown_definition != null and _bi_bar != null:
		var shown_max: float = building_manager.max_health_of(shown_instance.definition_id)
		_bi_bar.max_value = maxf(1.0, shown_max)
		_bi_bar.value = minf(shown_instance.health, shown_max)
		_bi_health.text = "%d / %d" % [roundi(minf(shown_instance.health, shown_max)), roundi(shown_max)]
		var ratio: float = shown_instance.health / maxf(1.0, shown_max)
		var fill_style: StyleBoxFlat = _bi_bar.get_theme_stylebox("fill") as StyleBoxFlat
		fill_style.bg_color = ThemeFactory.SUCCESS if ratio > 0.6 else (ThemeFactory.WARNING if ratio > 0.3 else ThemeFactory.DANGER)
	var state_text: String = (
		localization.translate("hud.building.complete", "Complete")
		if int(info["state"]) == GameEnums.BuildingState.COMPLETE
		else localization.translate("hud.building.in_progress", "Under construction")
	)
	if int(info["state"]) == GameEnums.BuildingState.COMPLETE:
		building_info_label.text = state_text
	else:
		building_info_label.text = Tx.t("%s: %d%%\nBuilders: %d") % [
			state_text, int(float(info["progress"]) * 100.0), (info["workers"] as Array).size()
		]
	building_info_label.text += _daily_life_building_text(shown_instance)
	_update_workplace_panel()


## Extra lines for the keep (workforce) and houses (who lives there, food and water in store).
func _daily_life_building_text(instance: BuildingInstance) -> String:
	if daily_life == null or instance == null or instance.state != GameEnums.BuildingState.COMPLETE:
		return ""
	if instance.definition_id == "keep":
		var counts: Dictionary = daily_life.workforce_summary()
		return "\n" + (
			localization.translate("hud.keep.workforce", "Workforce: {idle} idle, {returning} returning, {gathering} gathering, {employed} employed, {asleep} asleep (of {total})")
			. replace("{idle}", str(counts["idle"])).replace("{returning}", str(counts["returning"]))
			. replace("{gathering}", str(counts["gathering"])).replace("{employed}", str(counts["employed"]))
			. replace("{asleep}", str(counts["asleep"])).replace("{total}", str(counts["total"]))
		)
	if daily_life.housing_capacity_of(instance) > 0:
		var tenants: Array[int] = daily_life.occupants_of(instance.id)
		var inside: int = 0
		for id: int in tenants:
			var data: VillagerData = population_manager.get_villager_data(id) if population_manager != null else null
			if data != null and data.inside_id == instance.id:
				inside += 1
		return "\n" + (
			localization.translate("hud.house.life", "Residents: {n} ({inside} inside)    Food: {food}    Water: {water}")
			. replace("{n}", str(tenants.size())).replace("{inside}", str(inside))
			. replace("{food}", str(daily_life.food_of(instance.id))).replace("{water}", str(daily_life.water_of(instance.id)))
		)
	return ""


func set_weather_system(system: WeatherSystem) -> void:
	weather_system = system
	if weather_system != null and not weather_system.changed.is_connected(_update_top_bar):
		weather_system.changed.connect(_update_top_bar)


func set_popularity_system(system: PopularitySystem) -> void:
	popularity_system = system
	if popularity_system != null and not popularity_system.changed.is_connected(_update_kingdom_panel):
		popularity_system.changed.connect(_update_kingdom_panel)
	_update_kingdom_panel()


func _build_kingdom_panel(_theme: Theme) -> void:
	kingdom_panel = _make_panel(
		"KingdomPanel", Control.PRESET_BOTTOM_LEFT, 8.0, -BOTTOM_H - 260.0, 288.0, -BOTTOM_H - 4.0
	)
	kingdom_panel.visible = false
	kingdom_label = Label.new()
	kingdom_label.add_theme_font_size_override("font_size", 12)
	kingdom_panel.add_child(kingdom_label)


## Granary (rations and foods) and keep (taxes) controls inside the building card.
func _build_card_sections(card_column: VBoxContainer, theme: Theme, info_box: VBoxContainer) -> void:
	granary_box = VBoxContainer.new()
	granary_box.name = "GranarySection"
	granary_box.add_theme_constant_override("separation", 3)
	granary_box.visible = false
	card_column.add_child(granary_box)
	granary_stock_label = Label.new()
	granary_stock_label.add_theme_font_size_override("font_size", 12)
	granary_stock_label.visible = false
	info_box.add_child(granary_stock_label)
	granary_box.add_child(_make_step_row("ration", theme))
	for resource_id: String in ResourceManager.RATION_ORDER:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		granary_box.add_child(row)
		var label := Label.new()
		label.custom_minimum_size = Vector2(230, 0)
		label.add_theme_font_size_override("font_size", 12)
		row.add_child(label)
		var toggle := _make_button("", theme, false)
		toggle.name = "Eat_" + resource_id
		_iconize(toggle, "eat_on", "", 30)
		toggle.pressed.connect(Callable(self, "_on_food_toggle").bind(resource_id))
		row.add_child(toggle)
		food_rows[resource_id] = {"label": label, "button": toggle}
	keep_box = VBoxContainer.new()
	keep_box.name = "KeepSection"
	keep_box.add_theme_constant_override("separation", 3)
	keep_box.visible = false
	card_column.add_child(keep_box)
	keep_info_label = Label.new()
	keep_info_label.add_theme_font_size_override("font_size", 12)
	keep_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	keep_box.add_child(keep_info_label)
	keep_box.add_child(_make_step_row("tax", theme))


func _make_step_row(kind: String, theme: Theme) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var less := _make_button("", theme, false)
	less.name = "%sLess" % kind.capitalize()
	_iconize(less, "step_less", Tx.t("Lower"), 30)
	var more := _make_button("", theme, false)
	more.name = "%sMore" % kind.capitalize()
	_iconize(more, "step_more", Tx.t("Raise"), 30)
	var label := Label.new()
	label.custom_minimum_size = Vector2(150, 0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 12)
	if kind == "ration":
		ration_label = label
	else:
		tax_label = label
	less.pressed.connect(Callable(self, "_on_kingdom_step").bind(kind, -1))
	more.pressed.connect(Callable(self, "_on_kingdom_step").bind(kind, 1))
	row.add_child(less)
	row.add_child(label)
	row.add_child(more)
	return row


## Granary summary: what is stored and whether each food is rising or falling
## (compared with roughly 20 seconds ago).
func _granary_stock_text(stored: int, capacity: int) -> String:
	var now: int = Time.get_ticks_msec()
	var totals: Dictionary = {}
	for resource_id: String in ResourceManager.RATION_ORDER:
		totals[resource_id] = resource_manager.get_quantity(resource_id)
	if _food_history.is_empty() or now - int((_food_history[-1] as Dictionary)["t"]) >= 2000:
		_food_history.append({"t": now, "stored": stored, "totals": totals})
	while _food_history.size() > 2 and now - int((_food_history[1] as Dictionary)["t"]) > 20000:
		_food_history.pop_front()
	var past: Dictionary = _food_history[0]
	var lines: PackedStringArray = PackedStringArray()
	lines.append(Tx.t("Food stored: %d / %d") % [stored, capacity] if capacity >= 0 else Tx.t("Food stored: %d") % stored)
	var change: int = stored - int(past["stored"])
	lines.append(Tx.t("Recently: %s") % _trend_text(change))
	for resource_id: String in ResourceManager.RATION_ORDER:
		var quantity: int = int(totals[resource_id])
		var before: int = int((past["totals"] as Dictionary).get(resource_id, quantity))
		if quantity > 0 or before > 0:
			lines.append("%s: %d  %s" % [String(FOOD_NAMES.get(resource_id, resource_id.capitalize())), quantity, _trend_text(quantity - before)])
	return "\n".join(lines)


func _trend_text(change: int) -> String:
	if change > 0:
		return "▲ +%d" % change
	if change < 0:
		return "▼ %d" % change
	return Tx.t("– steady")


func _on_food_toggle(resource_id: String) -> void:
	if popularity_system != null:
		popularity_system.set_food_enabled(resource_id, not popularity_system.is_food_enabled(resource_id))


func _update_card_sections() -> void:
	if popularity_system == null or granary_box == null:
		return
	granary_stock_label.visible = granary_box.visible
	if granary_box.visible and resource_manager != null:
		var capacity: int = resource_manager.get_group_capacity("food")
		var stored: int = resource_manager.get_group_total("food")
		granary_stock_label.text = _granary_stock_text(stored, capacity)
		ration_label.text = Tx.t("Rations: %s") % Tx.t(PopularitySystem.RATION_NAMES[popularity_system.ration_level])
		for resource_id: String in food_rows.keys():
			var entry: Dictionary = food_rows[resource_id]
			var eating: bool = popularity_system.is_food_enabled(resource_id)
			var ration_value: int = int(ResourceManager.RATION_VALUES.get(resource_id, 1))
			(entry["label"] as Label).text = (Tx.t("%s  x%d  (%d ration each)") if ration_value == 1 else Tx.t("%s  x%d  (%d rations each)")) % [
				Tx.k("resource." + resource_id, String(FOOD_NAMES.get(resource_id, resource_id.capitalize()))),
				resource_manager.get_quantity(resource_id),
				ration_value,
			]
			(entry["label"] as Label).add_theme_color_override(
				"font_color", ThemeFactory.INK if eating else Color("#8a8070")
			)
			var eat_button: Button = entry["button"] as Button
			eat_button.icon = OrderIcons.make("eat_on" if eating else "eat_off")
			eat_button.tooltip_text = Tx.t("Eating: the people eat this. Click to stop.") if eating else Tx.t("Stopped: nobody eats this. Click to allow.")
	if keep_box.visible:
		var lines: PackedStringArray = PackedStringArray()
		lines.append(Tx.t("Population mood: %s (%d)") % [popularity_system.get_mood_text(), roundi(popularity_system.popularity)])
		lines.append(Tx.t("Tax income: %.1f gold/day") % popularity_system.get_tax_gold_per_day())
		lines.append(Tx.t("Taxes affect mood by %+d.") % roundi(PopularitySystem.TAX_EFFECTS[popularity_system.tax_level]))
		keep_info_label.text = "\n".join(lines)
		tax_label.text = Tx.t("Taxes: %s") % Tx.t(PopularitySystem.TAX_NAMES[popularity_system.tax_level])


func _on_popularity_toggled(open: bool) -> void:
	if kingdom_panel != null:
		kingdom_panel.visible = open
	_update_kingdom_panel()


func _on_kingdom_step(kind: String, direction: int) -> void:
	if popularity_system == null:
		return
	if kind == "ration":
		popularity_system.set_ration_level(popularity_system.ration_level + direction)
	else:
		popularity_system.set_tax_level(popularity_system.tax_level + direction)


func _update_kingdom_panel() -> void:
	if popularity_system == null or popularity_button == null:
		return
	_update_card_sections()
	var value: int = roundi(popularity_system.popularity)
	popularity_button.text = Tx.t("Popularity: %d") % value
	var tint: Color = Color("#e08a7a") if value < 30 else (Color("#e8d27a") if value < 60 else Color("#9ed07a"))
	popularity_button.add_theme_color_override("font_color", tint)
	if kingdom_panel == null or not kingdom_panel.visible:
		return
	var lines: PackedStringArray = PackedStringArray()
	lines.append(
		"Mood: %s (%d)  →  target %d"
		% [popularity_system.get_mood_text(), value, roundi(popularity_system.get_target())]
	)
	var parts: Dictionary = popularity_system.compute_breakdown()
	for key: Variant in parts.keys():
		var amount: float = float(parts[key])
		if not is_zero_approx(amount):
			lines.append("%s %+d" % [String(key).capitalize(), roundi(amount)])
	lines.append(Tx.t("Tax income: %.1f gold/day") % popularity_system.get_tax_gold_per_day())
	if population_manager != null:
		lines.append("")
		lines.append_array(population_lines(population_manager.census(military_system.get_soldier_ids().size() if military_system != null else 0)))
	kingdom_label.text = "\n".join(lines)


## The population section of the kingdom panel, one line each.
static func population_lines(census: Dictionary) -> PackedStringArray:
	var lines := PackedStringArray()
	lines.append(Tx.t("Population: %d") % int(census["total"]))
	lines.append(Tx.t("Adults %d · Children %d · Elders %d") % [census["adults"], census["children"], census["elders"]])
	lines.append(Tx.t("Workforce: %d at work, %d available · Soldiers %d") % [census["assigned"], census["available"], census["military"]])
	return lines


func set_ending_system(system: EndingSystem) -> void:
	ending_source = system


func set_defense_system(system: DefenseSystem) -> void:
	defense_system = system


func set_growth_system(system: GrowthSystem) -> void:
	growth_system = system


func _update_idle_button() -> void:
	if idle_button == null or population_manager == null:
		return
	var count: int = population_manager.get_idle_ids().size()
	idle_button.text = localization.translate("hud.idle", "Idle: {count}").replace("{count}", str(count))


func set_subsistence_system(system: SubsistenceSystem) -> void:
	subsistence_system = system


func set_ship_system(system: ShipSystem) -> void:
	ship_system = system


func set_post_system(system: PostSystem) -> void:
	post_system = system


func set_garrison_system(system: GarrisonSystem) -> void:
	if building_badges != null:
		building_badges.garrison_system = system
	garrison_system = system
	if bell_button != null:
		bell_button.set_pressed_no_signal(system.bell_active)
	if alarm_overlay == null:
		alarm_overlay = AlarmOverlay.new()
		root.add_child(alarm_overlay)
		root.move_child(alarm_overlay, 0)
	alarm_overlay.set_ringing(system.bell_active)
	system.bell_changed.connect(func(active: bool) -> void:
		alarm_overlay.set_ringing(active)
		if bell_button != null:
			bell_button.set_pressed_no_signal(active))
	system.garrison_changed.connect(func(_building_id: int) -> void: refresh())


func set_military_system(system: MilitarySystem) -> void:
	military_system = system
	if building_badges != null:
		building_badges.military_system = system
	if minimap != null:
		minimap.military_system = system


var _tech_center_opened_for: int = -1


func _update_building_card() -> void:
	if building_card == null or building_manager == null:
		return
	var instance: BuildingInstance = (
		building_manager.get_instance(_selected_building_id) if _selected_building_id >= 0 else null
	)
	if instance == null:
		building_card.visible = false
		_tech_center_opened_for = -1
		_apply_info_mode(null)
		return
	# Selecting a finished Technology Center opens the research panel by itself (once per selection).
	if instance.definition_id == "tech_center" and instance.is_complete():
		if _tech_center_opened_for != instance.id:
			_tech_center_opened_for = instance.id
			if research_source != null and (research_panel == null or not research_panel.visible):
				_toggle_research()
	else:
		_tech_center_opened_for = -1
	var definition: BuildingDefinition = building_manager.get_definition(instance.definition_id)
	building_card_title.text = localization.translate(
		"building." + instance.definition_id,
		definition.display_name if definition != null else instance.definition_id
	)
	var is_workplace: bool = (
		workplace_system != null
		and instance.is_complete()
		and not workplace_system.get_workplace_info(instance.id).is_empty()
	)
	workplace_info_label.visible = is_workplace
	var under_construction: bool = instance.state == GameEnums.BuildingState.UNDER_CONSTRUCTION
	var hint: String = ""
	if under_construction:
		hint = localization.translate(
			"hud.card.hint.build", "Right-click the site with villagers to build it."
		)
	elif instance.definition_id == "keep" and growth_system != null:
		hint = (
			localization
			. translate("hud.card.housing", "Villagers: {count} / {capacity}")
			. replace("{count}", str(population_manager.get_population_count()))
			. replace("{capacity}", str(building_manager.get_total_housing_capacity()))
		)
	elif instance.definition_id == "barracks":
		if military_system != null:
			hint = (
				localization
				. translate("hud.card.soldiers", "Soldiers: {count} / {capacity}")
				. replace("{count}", str(military_system.get_soldier_ids().size()))
				. replace("{capacity}", str(military_system.get_soldier_capacity()))
				+ "\n"
			)
		hint += localization.translate(
			"hud.card.hint.train", "Right-click with villagers selected to train soldiers."
		)
	elif definition != null and definition.category == "defense":
		var level_now: int = defense_system.level_of(definition.id) if defense_system != null else 1
		hint = "Level %d / %d\nHealth: %d / %d" % [
			level_now, defense_system.max_level_of(definition.id) if defense_system != null else 1,
			roundi(instance.health), roundi(building_manager.max_health_of(definition.id))
		]
		if definition.attack_damage > 0.0:
			hint += "\nShoots %d dmg arrows at raiders within %d cells." % [
				roundi(defense_system.damage_of(definition)) if defense_system != null else roundi(definition.attack_damage),
				roundi((defense_system.range_of(definition) if defense_system != null else definition.attack_range) / grid.cell_size)
			]
		elif definition.passable:
			hint += "\nVillagers pass through; raiders must break it."
		else:
			hint += "\nRaiders must break through it."
	elif is_workplace:
		hint = localization.translate(
			"hud.card.hint.work", "Right-click with villagers selected to assign workers."
		)
	building_hint_label.text = hint
	building_hint_label.visible = not hint.is_empty()
	unassign_button.visible = is_workplace or under_construction
	tech_button.visible = instance.definition_id == "tech_center" and instance.is_complete()
	train_button.visible = instance.definition_id == "keep" and instance.is_complete() and growth_system != null
	if growth_system != null:
		var villager_cost: String = "%d food" % growth_system.train_food_cost
		_set_command_text(
			train_button, villager_cost,
			"Train a villager: %s and 1 free housing slot.\nShift-click: train up to 5." % villager_cost
		)
	var training: String = String(training_provider.call(instance.id)) if training_provider.is_valid() else ""
	var trains_units: bool = instance.is_complete() and (instance.definition_id == "keep" or MilitarySystem.TRAINERS.has(instance.definition_id))
	queue_strip.provider = queue_provider
	queue_strip.building_id = instance.id
	queue_strip.visible = trains_units
	if trains_units:
		queue_strip.refresh()
	queue_controls.visible = trains_units
	if trains_units:
		_queue_refreshing = true
		var status: Array = queue_status_provider.call(instance.id) if queue_status_provider.is_valid() else [false, false, ""]
		queue_pause_button.button_pressed = bool(status[0])
		queue_pause_button.icon = OrderIcons.make("queue_resume" if bool(status[0]) else "queue_pause")
		queue_repeat_button.button_pressed = bool(status[1])
		queue_status_label.text = String(status[2])
		_queue_refreshing = false
	training_label.text = training
	training_label.visible = not training.is_empty() and not trains_units
	unassign_button.tooltip_text = (
		"Unassign the selected villagers from this site" if under_construction
		else "Unassign the workers of this building"
	)
	repair_button.visible = false
	recruit_button.visible = (instance.definition_id == "barracks" or instance.definition_id == "archery_range") and instance.is_complete() and military_system != null
	if recruit_button.visible:
		recruit_button.text = ""
		recruit_button.icon = CommandIcons.make("train_archer" if military_system.recruit_archers else "train_spear")
		recruit_button.expand_icon = true
		recruit_button.add_theme_constant_override("icon_max_width", 30)
		recruit_button.custom_minimum_size = Vector2(44, 44)
		recruit_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		recruit_button.tooltip_text = "Villagers you send here become %s (%d wood each). Click to switch." % [
			"archers" if military_system.recruit_archers else "spearmen",
			MilitarySystem.unit_cost(military_system.recruit_archers)
		]
	var is_barracks: bool = instance.definition_id == "barracks" and instance.is_complete()
	var is_range: bool = instance.definition_id == "archery_range" and instance.is_complete()
	train_spear_button.visible = is_barracks
	train_archer_button.visible = is_range
	var is_stable: bool = instance.definition_id == "stable" and instance.is_complete()
	var is_workshop: bool = instance.definition_id == "siege_workshop" and instance.is_complete()
	train_ram_button.visible = is_workshop
	train_catapult_button.visible = is_workshop
	if is_workshop:
		for engine: String in ["ram", "catapult"]:
			var costs: Dictionary = MilitarySystem.costs_of(engine)
			var parts: PackedStringArray = PackedStringArray()
			for resource_id: Variant in costs.keys():
				parts.append("%d %s" % [int(costs[resource_id]), String(resource_id)])
			var engine_button: Button = train_ram_button if engine == "ram" else train_catapult_button
			var blurb: String = ("Battering ram: crewed by one soldier. Smashes walls, gates and buildings (x%d) but barely scratches people. Slow." % int(MilitarySystem.SIEGE_STRUCTURE_FACTOR[engine])) if engine == "ram" else ("Catapult: crewed by one soldier. Hurls stones from %d range at buildings (x%.1f) and weakly at people. Very slow." % [int(MilitarySystem.CATAPULT_RANGE), float(MilitarySystem.SIEGE_STRUCTURE_FACTOR[engine])])
			var tip: String = "%s\nCost: %s and 1 free housing slot. Takes %d s." % [blurb, ", ".join(parts), int(TrainingQueue.RAM_SECONDS if engine == "ram" else TrainingQueue.CATAPULT_SECONDS)]
			_set_command_text(engine_button, String(parts[0]), tip)
			engine_button.modulate = Color.WHITE if resource_manager.can_afford(costs) else Color(1, 0.7, 0.65)
	for grade_kind: String in grade_buttons.keys():
		var grade_button: Button = grade_buttons[grade_kind] as Button
		var grade_spec: Dictionary = MilitarySystem.VARIANTS[grade_kind] as Dictionary
		var shown: bool = instance.is_complete() and MilitarySystem.can_train(instance.definition_id, grade_kind)
		grade_button.visible = shown
		if not shown:
			continue
		var grade_costs: Dictionary = MilitarySystem.costs_of(grade_kind)
		var grade_parts: PackedStringArray = PackedStringArray()
		for resource_id: Variant in grade_costs.keys():
			grade_parts.append("%d %s" % [int(grade_costs[resource_id]), String(resource_id)])
		var locked: String = military_system.requirement_reason(grade_kind) if military_system != null else ""
		var label: String = QueueStrip.label_for(grade_kind)
		var grade_tip: String = "Train a %s: %s and 1 free housing slot.\nDamage x%.1f, speed x%.2f." % [label, ", ".join(grade_parts), float(grade_spec["damage"]), float(grade_spec["speed"])]
		if locked != "":
			grade_tip += "\n" + locked
		_set_command_text(grade_button, String(grade_parts[0]), grade_tip)
		grade_button.modulate = Color.WHITE if locked == "" and resource_manager.can_afford(grade_costs) else Color(1, 0.7, 0.65)
	train_horse_button.visible = is_stable
	if is_stable:
		_set_command_text(
			train_horse_button, "%d wood" % MilitarySystem.cost_of("horseman"),
			"Train a Horseman: %d wood and 1 free housing slot.\nFaster on the road and %d%% stronger in melee. Takes %d s." % [MilitarySystem.cost_of("horseman"), int((MilitarySystem.HORSEMAN_DAMAGE - 1.0) * 100.0), int(TrainingQueue.HORSEMAN_SECONDS)]
		)
	if is_barracks or is_range:
		_set_command_text(
			train_spear_button, "%d wood" % MilitarySystem.unit_cost(false),
			"Train a Spearman: %d wood and 1 free housing slot.\nNo villager needed; training starts right away." % MilitarySystem.unit_cost(false)
		)
		_set_command_text(
			train_archer_button, "%d wood" % MilitarySystem.unit_cost(true),
			"Train an Archer: %d wood and 1 free housing slot.\nNo villager needed; training starts right away." % MilitarySystem.unit_cost(true)
		)
	var inside_count: int = garrison_system.count_in(instance.id) if garrison_system != null else 0
	var shelter_room: int = garrison_system.capacity_of(instance.id) if garrison_system != null else 0
	garrison_label.visible = shelter_room > 0
	garrison_box.visible = shelter_room > 0 and inside_count > 0
	if garrison_label.visible:
		garrison_label.text = localization.translate("hud.garrison.count", "Sheltering: {n} / {cap}").replace("{n}", str(inside_count)).replace("{cap}", str(shelter_room))
	var is_dock: bool = ship_system != null and instance.definition_id == ShipSystem.DOCK and instance.is_complete()
	ship_label.visible = is_dock
	if ship_recall_button != null and not is_dock:
		ship_recall_button.visible = false
	ship_box.visible = is_dock
	if is_dock:
		var fleet: PackedStringArray = PackedStringArray()
		for ship: Dictionary in ship_system.ships_at(instance.id):
			var spec: Dictionary = ShipSystem.TYPES[String(ship["kind"])]
			fleet.append(String(spec["name"]) + (" (at sea)" if int(ship["away"]) > 0 else ""))
		var line: String = localization.translate("hud.ship.fleet", "Ships: {n} / {cap}").replace("{n}", str(ship_system.count_at(instance.id))).replace("{cap}", str(ShipSystem.MAX_SHIPS))
		if not fleet.is_empty():
			line += " — " + ", ".join(fleet)
		if ship_system.building.has(instance.id):
			line += "\n" + localization.translate("hud.ship.building", "Shipwrights: {pct}%").replace("{pct}", str(int(ship_system.progress(instance.id) * 100.0)))
		var picked: Vector2i = ship_system.selected
		var chosen: Dictionary = ship_system.ship_at_index(picked.x, picked.y) if picked.x == instance.id else {}
		if not chosen.is_empty():
			line += "\nSelected: %s. Right-click open water to sail." % String(ShipSystem.TYPES[String(chosen["kind"])]["name"])
		ship_recall_button.visible = not chosen.is_empty() and bool(chosen.get("ordered", false))
		ship_label.text = line
		for kind: Variant in ship_buttons.keys():
			var spec: Dictionary = ShipSystem.TYPES[String(kind)]
			var costs: Dictionary = spec["costs"]
			var cost_parts: PackedStringArray = PackedStringArray()
			for resource_id: Variant in costs.keys():
				cost_parts.append("%d %s" % [int(costs[resource_id]), String(resource_id)])
			var button: Button = ship_buttons[kind] as Button
			var ship_name: String = localization.translate("hud.ship." + String(kind), String(spec["name"]))
			var needs_yard: bool = ShipSystem.NEEDS_SHIPYARD.has(String(kind)) and not ship_system.has_shipyard()
			var short: Array = []
			var affordable: bool = resource_manager.can_afford(costs)
			for resource_id: Variant in costs.keys():
				short.append(int(costs[resource_id]) > resource_manager.get_quantity(String(resource_id)))
			var tip: String = "%s\n%s\n%s: %s\n%s: %d s\n%s: 1" % [ship_name, String(spec["info"]), Tx.t("Cost"), ", ".join(cost_parts), Tx.t("Build time"), int(spec["seconds"]), Tx.t("Population")]
			if needs_yard:
				tip += "\n" + Tx.t("Locked: needs a shipyard.")
			elif not affordable:
				tip += "\n" + Tx.t("Not enough resources.")
			elif ship_system.count_at(instance.id) >= ShipSystem.MAX_SHIPS:
				tip += "\n" + Tx.t("This dock holds no more ships.")
			elif ship_system.building.has(instance.id):
				tip += "\n" + Tx.t("A ship is already being built here.")
			_set_command_text(button, cost_parts[0].split(" ")[0], tip)
			button.modulate = Color(1, 0.7, 0.65) if (not affordable and not needs_yard) else (Color(0.6, 0.6, 0.65) if needs_yard else Color.WHITE)
			button.disabled = ship_system.building.has(instance.id) or ship_system.count_at(instance.id) >= ShipSystem.MAX_SHIPS or not resource_manager.can_afford(costs) or (ShipSystem.NEEDS_SHIPYARD.has(String(kind)) and not ship_system.has_shipyard())
	var post_room: int = post_system.capacity_of(instance.id) if post_system != null else 0
	post_label.visible = post_room > 0
	post_box.visible = post_room > 0
	if post_room > 0:
		var posted_here: int = post_system.count_at(instance.id)
		var archers_only: bool = PostSystem.ARCHER_POSTS.has(instance.definition_id)
		post_label.text = localization.translate("hud.post.count", "Posted: {n} / {cap}").replace("{n}", str(posted_here)).replace("{cap}", str(post_room)) + (localization.translate("hud.post.archers", " (archers)") if archers_only else localization.translate("hud.post.guards", " (guards)"))
		post_man_button.disabled = post_system.free_slots(instance.id) <= 0
		post_release_button.disabled = post_room - post_system.free_slots(instance.id) <= 0
		post_all_button.disabled = post_system.free_slots(instance.id) <= 0 and post_system.count_at(instance.id) >= post_room
		post_select_button.disabled = posted_here <= 0
	# Setting a rally point is a right-click on the ground; only removing it needs a button.
	rally_button.visible = false
	rally_clear_button.visible = military_system != null and military_system.can_rally(instance.id) and military_system.has_rally(instance.id)
	upgrade_button.visible = false
	gate_button.visible = false
	gate_pair_button.visible = false
	inspect_button.visible = false  # selecting a building opens its interior by itself
	inspect_button.button_pressed = inspect_button.visible and view3d_inspecting == instance.id
	_set_command_text(inspect_button, localization.translate("hud.inspect.caption", "Inside"), localization.translate("hud.inspect.tooltip", "Inspect the interior: cut the house open to see who is home"))
	gate_mode_box.visible = instance.definition_id == "gate" and instance.is_complete()
	if gate_mode_box.visible:
		for mode_index: int in range(gate_mode_buttons.size()):
			gate_mode_buttons[mode_index].disabled = instance.gate_mode == mode_index
		building_hint_label.text += Tx.t("\nThe gate is open.") if instance.gate_open else Tx.t("\nThe gate is closed.")
	if defense_system != null and instance.is_complete() and defense_system.levels.has(instance.definition_id):
		var upgrade_cost: Dictionary = defense_system.upgrade_cost(instance.definition_id)
		upgrade_button.visible = true
		if upgrade_cost.is_empty():
			_set_command_text(upgrade_button, "", "Highest level reached")
			upgrade_button.disabled = true
		else:
			var parts: PackedStringArray = PackedStringArray()
			for resource_id: Variant in upgrade_cost.keys():
				parts.append("%d %s" % [int(upgrade_cost[resource_id]), String(resource_id)])
			_set_command_text(upgrade_button, "\n".join(parts), "Upgrade all %ss to level %d (%s)" % [
				building_card_title.text.to_lower(), defense_system.level_of(instance.definition_id) + 1, ", ".join(parts)
			])
			upgrade_button.disabled = false
			var affordable: bool = resource_manager != null and resource_manager.can_afford(upgrade_cost)
			upgrade_button.add_theme_color_override("font_color", Color("#e8e0c8") if affordable else Color("#e0705c"))
		gate_button.visible = instance.definition_id == "wall"
	if defense_system != null and instance.is_complete():
		var repair_stone: int = defense_system.repair_cost(instance)
		repair_button.visible = repair_stone > 0
		_set_command_text(repair_button, "%d stone" % repair_stone, "Repair this building (%d stone)" % repair_stone)
	granary_box.visible = instance.definition_id == "granary" and instance.is_complete()
	keep_box.visible = instance.definition_id == "keep" and instance.is_complete()
	gate_button.tooltip_text = Tx.t("Turn this wall into a 4-tile gate")
	gate_pair_button.tooltip_text = Tx.t("Turn this wall and its neighbour into a 2-wide gate")
	_update_card_sections()
	_update_workers_label(instance)
	building_card.visible = true
	_apply_info_mode(instance)


func _style_command(button: Button, icon_id: String) -> void:
	button.icon = CommandIcons.make(icon_id)
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	button.add_theme_constant_override("icon_max_width", 34)
	button.add_theme_font_size_override("font_size", 11)
	button.custom_minimum_size = Vector2(64, 64)
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.focus_mode = Control.FOCUS_NONE
	button.text = ""


## Icon-only command buttons: the words appear on hover; an optional short caption
## (a price, say) sits under the icon.
func _set_command_text(button: Button, caption: String, tooltip: String) -> void:
	button.text = caption
	button.tooltip_text = tooltip


## The bottom-right pane shows the selected building (when no villager is selected).
func _apply_info_mode(instance: BuildingInstance) -> void:
	var building_mode: bool = instance != null and _selected_villagers.is_empty() and not _selected_building_id < 0
	building_info_box.visible = building_mode
	building_icon.visible = building_mode
	if building_mode:
		portrait.visible = false
		info_title_label.visible = false
		health_bar.visible = false
		for key: Variant in left_labels.keys():
			(left_labels[key] as Label).visible = false
		var stop_command: Button = command_buttons.get("stop", null) as Button
		if stop_command != null:
			stop_command.visible = false
		building_icon.texture = _icon_for(instance.definition_id, building_manager.level_of(instance.definition_id))
	else:
		portrait.visible = true
		info_title_label.visible = true


## The villager's current activity, translated, from the single VillagerStatus description.
func _status_text(info: Dictionary) -> String:
	var status: Dictionary = info.get("status", {}) as Dictionary
	if status.is_empty():
		return String(info.get("task", ""))
	var resource: String = String(status.get("resource", ""))
	var resource_name: String = localization.translate("resource." + resource, resource.capitalize()) if resource != "" else localization.translate("status.goods", "Goods")
	var target: String = String(status.get("target", ""))
	if target != "" and VillagerStatus.TEXT.has(target):
		target = localization.translate("status." + target, String(VillagerStatus.TEXT[target]))
	return (
		localization.translate("status." + String(status["code"]), String(status["text"]))
		. replace("{resource}", resource_name)
		. replace("{target}", target)
	)


func _carried_text(info: Dictionary) -> String:
	var status: Dictionary = info.get("status", {}) as Dictionary
	if int(status.get("carried_amount", 0)) <= 0:
		return ""
	var resource: String = String(status.get("carried_resource", ""))
	return localization.translate("hud.selection.carrying", "Carrying: {amount} {resource}").replace("{amount}", str(int(status["carried_amount"]))).replace("{resource}", localization.translate("resource." + resource, resource.capitalize()))


func _update_workers_label(instance: BuildingInstance) -> void:
	var lines: PackedStringArray = PackedStringArray()
	var worker_ids: Array = []
	if instance.state == GameEnums.BuildingState.UNDER_CONSTRUCTION:
		worker_ids = population_manager.get_assigned_builder_ids(instance.id) if population_manager != null else []
	elif workplace_system != null:
		worker_ids = workplace_system.get_workplace_info(instance.id).get("workers", [])
	if worker_ids.is_empty():
		building_workers_label.visible = instance.state == GameEnums.BuildingState.UNDER_CONSTRUCTION or workplace_system != null and not workplace_system.get_workplace_info(instance.id).is_empty()
		building_workers_label.text = Tx.t("Nobody is working here.") if building_workers_label.visible else ""
		return
	lines.append(Tx.t("Workers:"))
	for id: Variant in worker_ids:
		var info: Dictionary = population_manager.get_villager_info(int(id))
		if info.is_empty():
			continue
		lines.append("• %s: %s" % [String(info["name"]), _status_text(info)])
	building_workers_label.text = "\n".join(lines)
	building_workers_label.visible = true


func _on_upgrade_pressed() -> void:
	var instance: BuildingInstance = building_manager.get_instance(_selected_building_id)
	if instance != null:
		EventBus.command_upgrade_defense.emit(instance.definition_id)


func _on_demolish_pressed() -> void:
	if _selected_building_id >= 0:
		EventBus.command_demolish.emit(_selected_building_id)


func _update_placement_status() -> void:
	if placement_manager == null or placement_status_label == null:
		return
	var status: Dictionary = placement_manager.get_status()
	if placement_panel != null:
		placement_panel.visible = bool(status.get("active", false))
	# Right-click or Esc ends placement without going through the session: drop the stale
	# "building being placed" so the centre pane follows what is selected now.
	if not bool(status.get("active", false)) and not active_building_id.is_empty():
		set_active_building("")
	if not bool(status.get("active", false)):
		placement_status_label.text = localization.translate(
			"hud.placement.choose", "Choose a building, then left-click a valid grass tile."
		)
		return
	var reason: String = _localized_placement_reason(status)
	var validity: String = reason
	if bool(status.get("valid", false)):
		validity = localization.translate("hud.placement.valid", "Valid")
		if int(status.get("line_length", 0)) > 0:
			var parts: PackedStringArray = []
			for resource_id: Variant in (status.get("line_cost", {}) as Dictionary).keys():
				parts.append("%d %s" % [int(status["line_cost"][resource_id]), Tx.t(String(resource_id))])
			validity += " · " + Tx.t("Length") + " " + str(int(status["line_length"])) + " · " + ", ".join(parts)
	elif String(status.get("reason_code", "")) != "choose_location":
		validity = localization.translate("hud.placement.invalid", "Invalid: {reason}").replace(
			"{reason}", reason
		)
	placement_status_label.text = (
		localization
		. translate("hud.placement.details", "{name} · Rotation {rotation}°\n{validity}")
		. replace(
			"{name}",
			localization.translate(
				"building." + String(status.get("definition_id", "")),
				String(status.get("name", ""))
			)
		)
		. replace("{rotation}", str(int(status.get("rotation", 0)) * 90))
		. replace("{validity}", validity)
	)
	if world_manager != null and world_manager.grid != null:
		var biome_id: String = BiomeMap.IDS[clampi(world_manager.get_biome(placement_manager.hover_cell), 0, BiomeMap.IDS.size() - 1)]
		var biome_text: String = localization.translate("biome." + biome_id, String(BiomeMap.NAMES[biome_id]))
		var yield_pct: int = int(round(BiomeMap.FARM_YIELD[BiomeMap.IDS.find(biome_id)] * 100.0))
		placement_status_label.text += "\n" + localization.translate("hud.placement.biome", "Biome: {name} (farms {pct}%)").replace("{name}", biome_text).replace("{pct}", str(yield_pct))


func _update_speed_buttons() -> void:
	var effective: float = SimulationManager.get_effective_speed()
	for value: Variant in speed_buttons.keys():
		var button: Button = speed_buttons[value] as Button
		if button != null:
			button.set_pressed_no_signal(is_equal_approx(float(value), effective))


func set_drag_rect(rect: Rect2, active: bool) -> void:
	if drag_overlay != null:
		drag_overlay.set_rect(rect, active)


## Looks up "msg.<text>"; failing that, tries a number template where each run
## of digits becomes "#" ("msg#.Repaired # building(s) for # stone.") and puts the
## original numbers back into the translation.
func _translate_message(text: String) -> String:
	var direct: String = "msg." + text
	if localization.has_key(direct):
		return localization.translate(direct, text)
	var digits := RegEx.new()
	digits.compile("\\d+")
	var numbers: Array[String] = []
	for found: RegExMatch in digits.search_all(text):
		numbers.append(found.get_string())
	if numbers.is_empty():
		return text
	var template: String = "msg#." + digits.sub(text, "#", true)
	if not localization.has_key(template):
		return text
	var result: String = localization.translate(template, text)
	var parts: PackedStringArray = result.split("#")
	var out: String = parts[0]
	for i: int in range(1, parts.size()):
		out += (numbers[i - 1] if i - 1 < numbers.size() else "#") + parts[i]
	return out


func show_notification(text: String, kind: int = GameEnums.NotificationKind.INFO) -> void:
	if notification_box == null:
		return
	if localization != null:
		text = _translate_message(text)
	if notification_log != null:
		notification_log.add(text, kind, _calendar_label())
		_update_notification_history()
	while notification_box.get_child_count() >= 3:
		var oldest: Node = notification_box.get_child(0)
		notification_box.remove_child(oldest)
		oldest.queue_free()
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", _notification_color(kind))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.modulate.a = 0.0
	notification_box.add_child(label)
	var tween: Tween = create_tween()
	tween.tween_property(label, "modulate:a", 1.0, 0.15)
	await get_tree().create_timer(2.4).timeout
	if not is_instance_valid(label):
		return
	var fade: Tween = create_tween()
	fade.tween_property(label, "modulate:a", 0.0, 0.35)
	await fade.finished
	if is_instance_valid(label):
		label.queue_free()


func _localized_placement_reason(status: Dictionary) -> String:
	var fallback: String = String(status.get("reason", ""))
	var code: String = String(status.get("reason_code", ""))
	if code.is_empty():
		return fallback
	var result: String = localization.translate("placement.reason." + code, fallback)
	var params: Dictionary = status.get("reason_params", {})
	if code == "terrain" and params.has("terrain"):
		var terrain_id: String = String(params["terrain"])
		result = result.replace(
			"{terrain}", localization.translate("terrain." + terrain_id, terrain_id)
		)
	if code == "deposit" and params.has("deposit"):
		var ore_id: String = String(params["deposit"])
		result = result.replace("{deposit}", localization.translate("deposit." + ore_id, ore_id))
	return result


func _update_workplace_panel() -> void:
	if workplace_info_label == null:
		return
	if workplace_system == null or _selected_building_id < 0:
		workplace_info_label.text = localization.translate(
			"hud.workplace.none", "No linked workplace."
		)
		return
	var info: Dictionary = workplace_system.get_workplace_info(_selected_building_id)
	if info.is_empty():
		workplace_info_label.text = localization.translate(
			"hud.workplace.none", "No linked workplace."
		)
		return
	var cycle: float = maxf(0.01, float(info.get("cycle_seconds", 1.0)))
	var percent: int = int(
		round(clampf(float(info.get("progress", 0.0)) / cycle, 0.0, 1.0) * 100.0)
	)
	workplace_info_label.text = (
		(
			(
				localization
				. translate(
					"hud.workplace.details",
					"Profession: %s  ·  Output: %s\nWorkers: %d/%d  ·  Progress: %d%%\nProduced: %d",
				)
			)
			% [
				localization.translate(
					"profession." + String(info.get("profession_id", "")),
					String(info.get("profession_id", ""))
				),
				_localized_resource(String(info.get("output_id", ""))),
				(info.get("workers", []) as Array).size(),
				int(info.get("max_workers", 1)),
				percent,
				int(info.get("produced", 0)),
			]
		)
	)
	var waiting: Array = info.get("waiting_for", [])
	if not waiting.is_empty():
		var names: PackedStringArray = PackedStringArray()
		for needed: Variant in waiting:
			names.append(localization.translate("hud.workplace.limit_reached", "room under the gathering limit") if String(needed) == "limit" else localization.translate("hud.workplace.storage_full", "storage space") if String(needed) == "storage" else (localization.translate("hud.workplace.no_game", "game nearby") if String(needed) == "game" else (localization.translate("hud.workplace.no_deposit", "ore or rock left to dig") if String(needed) == "deposit" else _localized_resource(String(needed)))))
		workplace_info_label.text += "\n" + localization.translate("hud.workplace.waiting", "Waiting for: {items}").replace("{items}", ", ".join(names))
	var shift_status: String = (
		localization.translate("hud.workplace.on_shift", "On shift")
		if bool(info.get("on_shift", false))
		else localization.translate("hud.workplace.off_shift", "Off shift")
	)
	var current_hour: float = (
		calendar_manager.clock.get_day_progress() * 24.0
		if calendar_manager != null and calendar_manager.clock != null
		else 0.0
	)
	workplace_info_label.text += (
		"\n"
		+ (
			localization.translate("hud.workplace.shift", "Shift %s–%s · %s\nTime %s")
			% [
				_format_hour(float(info.get("shift_start_hour", 0.0))),
				_format_hour(float(info.get("shift_end_hour", 24.0))),
				shift_status,
				_format_hour(current_hour)
			]
		)
	)
	var environment: float = float(info.get("environment_rate", 1.0))
	if absf(environment - 1.0) > 0.01:
		workplace_info_label.text += Tx.t("\nGround & weather: ×%.2f") % environment


func _format_hour(hour: float) -> String:
	var minutes: int = int(floor(clampf(hour, 0.0, 24.0) * 60.0))
	return "%02d:%02d" % [int(minutes / 60), minutes % 60]


func set_workplace_system(system: WorkplaceSystem) -> void:
	if building_badges != null:
		building_badges.workplace_system = system
	workplace_system = system
	_update_workplace_panel()


func set_wall_toggle_state(enabled: bool) -> void:
	wall_repeat_on = enabled
	if wall_toggle_button != null:
		wall_toggle_button.set_pressed_no_signal(enabled)


func _on_assign_workers() -> void:
	EventBus.command_assign_workers.emit(_selected_building_id)


func _on_unassign_workers() -> void:
	EventBus.command_unassign_workers.emit(_selected_building_id)


func _on_wall_toggled(enabled: bool) -> void:
	EventBus.command_wall_toggled.emit(enabled)


func _calendar_label() -> String:
	if calendar_manager == null:
		return ""
	var state: Dictionary = calendar_manager.get_snapshot()
	return (
		"Y%d %s D%d"
		% [
			int(state.get("year", 1)),
			String(state.get("season_name", "Spring")).substr(0, 3),
			int(state.get("day", 1)),
		]
	)


func _notification_bbcode_color(kind: int) -> String:
	match kind:
		GameEnums.NotificationKind.SUCCESS:
			return "#8fce7f"
		GameEnums.NotificationKind.WARNING:
			return "#e6b45c"
		GameEnums.NotificationKind.ERROR:
			return "#e07a63"
		_:
			return "#e8d9b0"


func _update_notification_history() -> void:
	if notification_history_label == null or notification_log == null:
		return
	var lines: PackedStringArray = PackedStringArray()
	for entry: Dictionary in notification_log.get_recent(8):
		var color: String = _notification_bbcode_color(int(entry.get("kind", 0)))
		lines.append(
			(
				"[color=%s]%s  %s[/color]"
				% [color, String(entry.get("day", "")), String(entry.get("text", ""))]
			)
		)
	notification_history_label.text = "\n".join(lines)


func _on_toggle_notification_history() -> void:
	notification_history_visible = not notification_history_visible
	if notification_history_label != null:
		notification_history_label.visible = notification_history_visible
	if notification_toggle_button != null:
		notification_toggle_button.text = (
			localization.translate("hud.log.toggle", "Notification Log")
			+ (" ▴" if notification_history_visible else " ▾")
		)


func get_notification_history() -> Array[Dictionary]:
	return notification_log.get_entries() if notification_log != null else []


func is_notification_history_visible() -> bool:
	return notification_history_visible


func _notification_color(kind: int) -> Color:
	match kind:
		GameEnums.NotificationKind.SUCCESS:
			return ThemeFactory.SUCCESS
		GameEnums.NotificationKind.WARNING:
			return ThemeFactory.WARNING
		GameEnums.NotificationKind.ERROR:
			return ThemeFactory.DANGER
		_:
			return ThemeFactory.INK


func _on_inventory_changed(_snapshot: Variant) -> void:
	_update_top_bar()
	_refresh_build_affordability()
	_refresh_build_preview()


func _on_resource_gained(resource_id: String, amount: int, _reason: String) -> void:
	var display: String = _localized_resource(resource_id)
	show_notification("+%d %s" % [amount, display], GameEnums.NotificationKind.SUCCESS)


func _on_season_changed(season_id: String, year: int) -> void:
	if minimap != null and calendar_manager != null and calendar_manager.season_manager != null:
		minimap.set_season_tint(calendar_manager.season_manager.get_tint())
	show_notification(
		(
			localization
			. translate("hud.season.begins", "{season} begins in year {year}.")
			. replace(
				"{season}", localization.translate("season." + season_id, season_id.capitalize())
			)
			. replace("{year}", str(year))
		),
		GameEnums.NotificationKind.INFO
	)
	_update_top_bar()


func _on_day_passed(day: int, _season_id: String, year: int) -> void:
	_record_rates(year * 1000 + day)
	_update_top_bar()


func _on_speed_changed(speed: float, paused: bool) -> void:
	current_speed = 0.0 if paused else speed
	_update_top_bar()


func _on_selection_changed(villager_ids: Array, building_id: int) -> void:
	_selected_villagers = villager_ids.duplicate()
	_selected_villager_ids.clear()
	for id: Variant in villager_ids:
		_selected_villager_ids[int(id)] = true
	if building_id != _selected_building_id and view3d_inspecting >= 0:
		view3d_inspecting = -1
		EventBus.command_inspect_interior.emit(-1)
	_selected_building_id = building_id
	_open_interior_for(building_id)
	_selection_refresh_pending = false
	if not villager_ids.is_empty() or building_id >= 0:
		_hover_id = ""
	_update_selection_panel()
	_update_building_panel()
	_refresh_build_preview()


## Selecting a finished building cuts it open at once (roof fades, furniture and machinery show).
func _open_interior_for(building_id: int) -> void:
	if building_id < 0 or building_manager == null:
		return
	var instance: BuildingInstance = building_manager.get_instance(building_id)
	if instance == null or not instance.is_complete() or not BuildingInteriors.has_interior(instance.definition_id):
		return
	view3d_inspecting = building_id
	EventBus.command_inspect_interior.emit(building_id)


func _on_villager_state_changed(villager_id: int) -> void:
	if _selected_villager_ids.has(villager_id) and not _selection_refresh_pending:
		_selection_refresh_pending = true
		call_deferred("_flush_selection_refresh")


func _flush_selection_refresh() -> void:
	if not _selection_refresh_pending:
		return
	_selection_refresh_pending = false
	_update_selection_panel()


func _on_building_placed(_building_id: int, _definition_id: String) -> void:
	_update_building_panel()
	minimap.refresh()


func _on_building_completed(_building_id: int) -> void:
	_update_building_panel()
	minimap.refresh()


func _on_storage_full(group: String) -> void:
	# Production keeps retrying every cycle, so warn at most once per interval.
	var now: int = Time.get_ticks_msec()
	if now - int(_storage_warned.get(group, -STORAGE_WARN_MS)) < STORAGE_WARN_MS:
		return
	_storage_warned[group] = now
	var fallback: String = "Storage full: build a Storehouse."
	if group == "food":
		fallback = "Food storage full: build a Granary."
	show_notification(
		localization.translate("hud.storage.full." + group, fallback),
		GameEnums.NotificationKind.WARNING
	)


func _on_menu_toggled(open: bool) -> void:
	if menu_panel != null:
		menu_panel.visible = open


## Soldier commands: Movement/Attack (attack-move, patrol, stop), Stance, Formation, Garrison.
func _build_military_panel(theme: Theme, parent: Control) -> void:
	military_panel = VBoxContainer.new()
	military_panel.name = "MilitaryCommands"
	military_panel.visible = false
	military_panel.add_theme_constant_override("separation", 2)
	parent.add_child(military_panel)
	var orders := HFlowContainer.new()
	orders.add_theme_constant_override("h_separation", 3)
	orders.add_theme_constant_override("v_separation", 3)
	military_panel.add_child(orders)
	var entries: Array = [
		["attack_move", "hud.mil.attack_move", "Attack-move", "Advance to a point, fighting anything met on the way.", GameEnums.Tool.ATTACK_MOVE],
		["patrol", "hud.mil.patrol", "Patrol", "Click waypoints, right-click to start. Soldiers walk the route forever and engage per stance.", GameEnums.Tool.PATROL],
	]
	for entry: Array in entries:
		var button := _make_button("", theme, true)
		button.name = "Military_" + String(entry[0])
		_iconize(button, "mil_" + String(entry[0]), localization.translate(String(entry[1]), String(entry[2])) + ": " + localization.translate(String(entry[1]) + ".tip", String(entry[3])))
		var tool_id: int = int(entry[4])
		button.toggled.connect(func(on: bool) -> void:
			EventBus.command_tool_selected.emit(tool_id if on else GameEnums.Tool.SELECT))
		command_buttons[String(entry[0])] = button
		orders.add_child(button)
	for entry: Array in [["garrison", "hud.mil.garrison", "Garrison", "Send the selected soldiers into the nearest tower, gate or keep with room."], ["ungarrison", "hud.mil.ungarrison", "Ungarrison", "Bring garrisoned soldiers out (to their rally point if one is set)."]]:
		var button := _make_button("", theme, false)
		button.name = "Military_" + String(entry[0])
		_iconize(button, "mil_" + String(entry[0]), localization.translate(String(entry[1]), String(entry[2])) + ": " + localization.translate(String(entry[1]) + ".tip", String(entry[3])))
		var signal_name: String = "command_" + String(entry[0]) + "_selected"
		button.pressed.connect(func() -> void: EventBus.get(signal_name).emit())
		orders.add_child(button)
	var stances := HFlowContainer.new()
	stances.name = "Stances"
	stances.add_theme_constant_override("h_separation", 3)
	stances.add_theme_constant_override("v_separation", 3)
	military_panel.add_child(stances)
	for index: int in range(SoldierOrders.NAMES.size()):
		var button := _make_button("", theme, true)
		button.name = "Stance_%d" % index
		_iconize(button, OrderIcons.STANCE_IDS[index], localization.translate("hud.mil.stance.%d" % index, SoldierOrders.NAMES[index]) + ": " + localization.translate("hud.mil.stance.%d.tip" % index, SoldierOrders.HINTS[index]))
		var stance: int = index
		button.pressed.connect(func() -> void: EventBus.command_set_stance.emit(stance))
		stance_buttons.append(button)
		stances.add_child(button)
	formation_row = HFlowContainer.new()
	formation_row.name = "FormationRow"
	formation_row.add_theme_constant_override("h_separation", 3)
	formation_row.add_theme_constant_override("v_separation", 3)
	military_panel.add_child(formation_row)
	for index: int in range(Formation.NAMES.size()):
		var tile := _make_button("", theme, true)
		tile.name = "Formation_%d" % index
		var hint: String = Formation.HINTS[index] if index < Formation.HINTS.size() else ""
		_iconize(tile, OrderIcons.FORMATION_IDS[index], localization.translate("hud.mil.formation.%d" % index, Formation.NAMES[index]) + ((": " + hint) if hint != "" else "") + "  (C)", 38)
		var formation_index: int = index
		tile.pressed.connect(func() -> void: EventBus.command_set_formation.emit(formation_index))
		formation_buttons.append(tile)
		formation_row.add_child(tile)


## Shows the soldier commands when soldiers are selected and highlights the shared stance.
func _refresh_military_panel() -> void:
	if military_panel == null:
		return
	var soldiers: Array = []
	if military_system != null:
		for id: Variant in _selected_villagers:
			if military_system.is_soldier(int(id)):
				soldiers.append(int(id))
	military_panel.visible = not soldiers.is_empty()
	if soldiers.is_empty():
		return
	var shared: int = military_system.stance_of(int(soldiers[0]))
	for id: Variant in soldiers:
		if military_system.stance_of(int(id)) != shared:
			shared = -1
			break
	for index: int in range(stance_buttons.size()):
		(stance_buttons[index] as Button).set_pressed_no_signal(index == shared)
	if population_manager != null:
		for index: int in range(formation_buttons.size()):
			formation_buttons[index].set_pressed_no_signal(index == population_manager.formation)


func _on_stop_command() -> void:
	EventBus.command_stop.emit()


func _on_tool_changed(tool_id: int) -> void:
	if _areas_hidden_for_aim and tool_id != GameEnums.Tool.AREA:
		_areas_hidden_for_aim = false
		if area_panel != null:
			area_panel.visible = true
			area_panel.refresh()
	var tool_commands: Dictionary = {
		"move": GameEnums.Tool.MOVE, "gather": GameEnums.Tool.GATHER, "build": GameEnums.Tool.BUILD,
		"patrol": GameEnums.Tool.PATROL, "attack_move": GameEnums.Tool.ATTACK_MOVE
	}
	for command_id: Variant in tool_commands.keys():
		var command_button: Button = command_buttons.get(command_id, null) as Button
		if command_button != null:
			command_button.set_pressed_no_signal(int(tool_commands[command_id]) == tool_id)
	for value: Variant in tool_buttons.keys():
		var button: Button = tool_buttons[value] as Button
		if button != null:
			button.set_pressed_no_signal(int(value) == tool_id)
	demolish_tool_active = tool_id == GameEnums.Tool.DEMOLISH
	if demolish_button != null:
		demolish_button.set_pressed_no_signal(demolish_tool_active)
	# The hammer cursor stays until the tool is put away (right-click).
	if demolish_tool_active:
		Input.set_custom_mouse_cursor(CommandIcons.demolish_cursor(), Input.CURSOR_ARROW, Vector2(8, 8))
	else:
		CursorStyles.apply()


func _on_build_selected_command(definition_id: String) -> void:
	for value: Variant in build_buttons.keys():
		var button: Button = build_buttons[value] as Button
		if button != null:
			button.set_pressed_no_signal(String(value) == definition_id)


func set_active_building(definition_id: String) -> void:
	active_building_id = definition_id
	_refresh_build_preview()
	for value: Variant in build_buttons.keys():
		var button: Button = build_buttons[value] as Button
		if button != null:
			button.set_pressed_no_signal(String(value) == definition_id)


func _on_tool_button(tool_id: int) -> void:
	EventBus.command_tool_selected.emit(tool_id)


func _on_build_button(definition_id: String) -> void:
	EventBus.command_build_selected.emit(definition_id)


func _on_speed_button(speed: float) -> void:
	# The play button is hidden (as in the design), so clicking the running speed again resumes normal pace.
	if not is_equal_approx(speed, 1.0) and is_equal_approx(SimulationManager.get_effective_speed(), speed):
		speed = 1.0
	EventBus.command_speed_selected.emit(speed)


func _on_assign_builders() -> void:
	EventBus.command_assign_builders.emit()


func _on_cancel() -> void:
	EventBus.command_cancel.emit()


func _open_save_dialog() -> void:
	if save_dialog == null:
		return
	menu_panel.visible = false
	var player: String = String(GameSettings.preferences.get_value("player_name", "Lord"))
	var label: String = _calendar_label().replace(" · ", " ").replace("·", "")
	save_dialog.open_for("save", ("%s - %s" % [player, label]).strip_edges())


func _open_load_dialog() -> void:
	if save_dialog == null:
		return
	menu_panel.visible = false
	save_dialog.open_for("load")


func _open_settings() -> void:
	if settings_dialog == null:
		return
	menu_panel.visible = false
	settings_dialog.open_modal()


func _on_new_game() -> void:
	EventBus.command_new_game.emit()


func _refresh_slot_button() -> void:
	if slot_button == null:
		return
	var stamp: String = SaveManager.slot_stamp()
	slot_button.text = "%s: %s" % [localization.translate("hud.session.slot", "Slot"), SaveManager.slot_label()]
	var summary: String = SaveManager.slot_summary()
	slot_button.tooltip_text = (stamp + "\n" + summary) if not stamp.is_empty() else localization.translate("hud.session.slot_empty", "Empty")


func _on_slot_pressed() -> void:
	SaveManager.cycle_slot()
	_refresh_slot_button()


func _on_save_game() -> void:
	EventBus.command_open_save_dialog.emit()


func _on_load_game() -> void:
	EventBus.command_open_load_dialog.emit()
