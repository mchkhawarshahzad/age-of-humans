class_name TechPanel
extends PanelContainer
## The Technology Center window: category tabs, three tier columns of technology cards and the
## research in progress. It reads the ResearchSystem and asks for research by signal only.

signal start_requested(tech_id: String)
signal close_requested

const CATEGORY_ICONS: Dictionary = {
	"agriculture": "cat_farms", "woodworking": "cat_industry", "mining": "tech_mining",
	"military": "cat_military", "construction": "cat_houses", "economy": "coins", "naval": "tech_anchor", "society": "book",
}
const CATEGORY_NAMES: Dictionary = {
	"agriculture": "Agriculture", "woodworking": "Woodworking", "mining": "Mining", "military": "Military",
	"construction": "Construction", "economy": "Economy", "naval": "Naval", "society": "Society",
}
const TIER_NAMES: Array[String] = ["I", "II", "III"]

var research: ResearchSystem = null
var localization: LocalizationRepository = null
var resources: ResourceManager = null
var current_category: String = "agriculture"
var tab_buttons: Dictionary = {}
var cards: Dictionary = {}
var start_buttons: Dictionary = {}
var status_label: Label = null
var progress_bar: ProgressBar = null
var progress_label: Label = null
var _columns: HBoxContainer = null
var ages: AgeSystem = null
var age_label: Label = null
var age_button: Button = null


func setup(research_system: ResearchSystem, texts: LocalizationRepository, stock: ResourceManager) -> void:
	research = research_system
	localization = texts
	resources = stock
	name = "ResearchPanel"
	set_anchors_preset(Control.PRESET_CENTER)
	custom_minimum_size = Vector2(900, 500)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	add_theme_stylebox_override("panel", ThemeFactory.panel_style())
	mouse_filter = Control.MOUSE_FILTER_STOP
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	# title row
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 10)
	column.add_child(title_row)
	var icon := TextureRect.new()
	icon.texture = CommandIcons.make("book")
	icon.custom_minimum_size = Vector2(30, 30)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	title_row.add_child(icon)
	var title := Label.new()
	title.text = _t("hud.research.window", "Technology Center")
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_font_override("font", ThemeFactory.serif_font())
	title.add_theme_color_override("font_color", ThemeFactory.GOLD)
	title_row.add_child(title)
	status_label = Label.new()
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status_label.add_theme_font_size_override("font_size", 13)
	title_row.add_child(status_label)
	var close := Button.new()
	close.text = "X"
	close.focus_mode = Control.FOCUS_NONE
	close.custom_minimum_size = Vector2(34, 30)
	ThemeFactory.style_tile_button(close)
	close.pressed.connect(func() -> void: close_requested.emit())
	title_row.add_child(close)
	# research in progress
	var progress_row := HBoxContainer.new()
	progress_row.add_theme_constant_override("separation", 10)
	column.add_child(progress_row)
	progress_label = Label.new()
	progress_label.custom_minimum_size = Vector2(300, 0)
	progress_label.add_theme_font_size_override("font_size", 14)
	progress_row.add_child(progress_label)
	progress_bar = ProgressBar.new()
	progress_bar.show_percentage = false
	progress_bar.max_value = 1.0
	progress_bar.custom_minimum_size = Vector2(0, 14)
	progress_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	progress_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fill := StyleBoxFlat.new()
	fill.bg_color = ThemeFactory.GOLD
	progress_bar.add_theme_stylebox_override("fill", fill)
	progress_bar.add_theme_stylebox_override("background", ThemeFactory.inset_style())
	progress_row.add_child(progress_bar)
	# age of the settlement and its next step
	var age_row := HBoxContainer.new()
	age_row.name = "AgeRow"
	age_row.add_theme_constant_override("separation", 10)
	column.add_child(age_row)
	age_label = Label.new()
	age_label.name = "AgeLabel"
	age_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	age_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	age_label.add_theme_font_size_override("font_size", 13)
	age_row.add_child(age_label)
	age_button = Button.new()
	age_button.name = "AdvanceAgeButton"
	age_button.focus_mode = Control.FOCUS_NONE
	age_button.custom_minimum_size = Vector2(150, 34)
	ThemeFactory.style_tile_button(age_button)
	age_button.pressed.connect(func() -> void: EventBus.command_advance_age.emit())
	age_row.add_child(age_button)
	# category tabs
	var tabs := HBoxContainer.new()
	tabs.name = "TechTabs"
	tabs.add_theme_constant_override("separation", 6)
	column.add_child(tabs)
	for category: String in research.categories:
		var tab := Button.new()
		tab.toggle_mode = true
		tab.focus_mode = Control.FOCUS_NONE
		tab.custom_minimum_size = Vector2(112, 52)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ThemeFactory.style_tile_button(tab)
		tab.icon = CommandIcons.make(String(CATEGORY_ICONS.get(category, "book")))
		tab.expand_icon = true
		tab.add_theme_constant_override("icon_max_width", 26)
		tab.add_theme_font_size_override("font_size", 13)
		tab.add_theme_font_override("font", ThemeFactory.serif_font())
		tab.pressed.connect(func() -> void: set_category(category))
		tab_buttons[category] = tab
		tabs.add_child(tab)
	var rule := ColorRect.new()
	rule.color = Color("#7a5e28")
	rule.custom_minimum_size = Vector2(0, 1)
	column.add_child(rule)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_columns = HBoxContainer.new()
	_columns.name = "TierColumns"
	_columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_columns.add_theme_constant_override("separation", 10)
	scroll.add_child(_columns)
	if not research.categories.is_empty():
		current_category = research.categories[0]


func set_age_system(system: AgeSystem) -> void:
	ages = system


func _refresh_age() -> void:
	if ages == null or age_label == null:
		return
	var text: String = "%s: %s" % [_t("hud.age.title", "Age"), ages.current_name()]
	if ages.is_last():
		age_button.visible = false
		age_label.text = text
		return
	var parts: PackedStringArray = PackedStringArray()
	for row: Dictionary in ages.requirements():
		parts.append(("[x] " if bool(row["met"]) else "[ ] ") + String(row["text"]))
	age_label.text = "%s   >  %s: %s" % [text, ages.name_of(ages.current() + 1), "   ".join(parts)]
	age_button.visible = true
	age_button.text = _t("hud.age.advance", "Advance")
	age_button.disabled = not ages.can_advance()


func _t(key: String, fallback: String) -> String:
	return localization.translate(key, fallback) if localization != null else fallback


func set_category(category: String) -> void:
	if not tab_buttons.has(category):
		return
	current_category = category
	refresh()


func tech_name(tech: Dictionary) -> String:
	return _t("tech.%s.name" % String(tech["id"]), String(tech.get("name", tech["id"])))


func tech_description(tech: Dictionary) -> String:
	return _t("tech.%s.desc" % String(tech["id"]), String(tech.get("description", "")))


## Rebuilds the tab labels, the progress line and the cards of the open category.
func refresh() -> void:
	if research == null or _columns == null:
		return
	_refresh_age()
	var has_center: bool = not research.center_check.is_valid() or bool(research.center_check.call())
	status_label.text = "" if has_center else _t("hud.research.need_center", "Build a Technology Center to research.")
	status_label.add_theme_color_override("font_color", Color("#e0705c"))
	if research.current_id != "":
		var tech: Dictionary = research.get_tech(research.current_id)
		progress_label.text = "%s: %s (%d%% · %s)" % [_t("hud.research.current", "Researching"), tech_name(tech), roundi(research.fraction() * 100.0), _duration_text(research.seconds_left()) + " " + Tx.t("left")]
		progress_bar.value = research.fraction()
	else:
		progress_label.text = _t("hud.research.idle", "No research in progress.")
		progress_bar.value = 0.0
	for category: Variant in tab_buttons.keys():
		var tab: Button = tab_buttons[category] as Button
		var counts: Vector2i = research.tier_progress(String(category))
		tab.text = "%s  %d/%d" % [_t("hud.research.cat." + String(category), String(CATEGORY_NAMES.get(category, category))), counts.x, counts.y]
		tab.set_pressed_no_signal(String(category) == current_category)
	for child: Node in _columns.get_children():
		_columns.remove_child(child)
		child.queue_free()
	cards.clear()
	start_buttons.clear()
	var by_tier: Dictionary = {}
	for tech: Dictionary in research.in_category(current_category):
		var tier: int = clampi(int(tech.get("tier", 1)), 1, 3)
		if not by_tier.has(tier):
			by_tier[tier] = []
		(by_tier[tier] as Array).append(tech)
	for tier: int in range(1, 4):
		var tier_box := VBoxContainer.new()
		tier_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tier_box.add_theme_constant_override("separation", 8)
		var heading := Label.new()
		heading.text = "%s %s" % [_t("hud.research.tier", "Tier"), TIER_NAMES[tier - 1]]
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		heading.add_theme_font_override("font", ThemeFactory.serif_font())
		heading.add_theme_font_size_override("font_size", 15)
		heading.add_theme_color_override("font_color", ThemeFactory.GOLD)
		tier_box.add_child(heading)
		for tech: Dictionary in by_tier.get(tier, []):
			var card: Control = _make_card(tech, has_center)
			cards[String(tech["id"])] = card
			tier_box.add_child(card)
		_columns.add_child(tier_box)


func _make_card(tech: Dictionary, has_center: bool) -> Control:
	var id: String = String(tech["id"])
	var done: bool = research.is_done(id)
	var active: bool = research.current_id == id
	var unlocked: bool = research.is_unlocked(id)
	var card := PanelContainer.new()
	card.name = "Tech_" + id
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#241a10") if unlocked or done else Color("#17110a")
	style.border_color = ThemeFactory.SUCCESS if done else (ThemeFactory.GOLD if active else (ThemeFactory.BORDER if unlocked else ThemeFactory.BORDER.darkened(0.55)))
	style.set_border_width_all(2 if (done or active) else 1)
	style.set_content_margin_all(8)
	card.add_theme_stylebox_override("panel", style)
	card.modulate = Color.WHITE if (unlocked or done) else Color(0.7, 0.68, 0.64)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	card.add_child(row)
	var icon := TextureRect.new()
	var tech_id: String = String(tech.get("id", ""))
	icon.texture = TechIcons.make(tech_id) if TechIcons.has_icon(tech_id) else CommandIcons.make(String(CATEGORY_ICONS.get(String(tech.get("category", "")), "book")))
	icon.custom_minimum_size = Vector2(38, 38)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(icon)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 3)
	row.add_child(box)
	var title := Label.new()
	title.text = tech_name(tech) + ("  ✓" if done else "")
	title.add_theme_font_override("font", ThemeFactory.serif_font())
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", ThemeFactory.SUCCESS if done else ThemeFactory.INK)
	box.add_child(title)
	var description := Label.new()
	description.text = tech_description(tech)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.add_theme_font_size_override("font_size", 11)
	description.add_theme_color_override("font_color", Color("#cfc2a0"))
	box.add_child(description)
	if not done:
		var costs := HBoxContainer.new()
		costs.name = "Costs"
		costs.add_theme_constant_override("separation", 4)
		var cost: Dictionary = tech.get("cost", {})
		for resource_id: Variant in cost.keys():
			var tiny := ResourceIcon.new(String(resource_id))
			tiny.custom_minimum_size = Vector2(18, 18)
			tiny.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			costs.add_child(tiny)
			var amount := Label.new()
			amount.text = str(int(cost[resource_id]))
			amount.add_theme_font_size_override("font_size", 12)
			var enough: bool = resources == null or resources.get_quantity(String(resource_id)) >= int(cost[resource_id])
			amount.add_theme_color_override("font_color", ThemeFactory.INK if enough else Color("#e0705c"))
			costs.add_child(amount)
		var days := Label.new()
		days.text = "  " + _duration_text(research.seconds_of(String(tech.get("id", ""))))
		days.add_theme_font_size_override("font_size", 12)
		days.add_theme_color_override("font_color", Color("#b89c5a"))
		costs.add_child(days)
		box.add_child(costs)
		if not unlocked:
			var need := Label.new()
			need.name = "Needs"
			var names: Array[String] = []
			for required: Variant in tech.get("requires", []):
				if not research.is_done(String(required)):
					names.append(tech_name(research.get_tech(String(required))))
			need.text = "%s: %s" % [_t("hud.research.requires", "Requires"), ", ".join(names)]
			need.add_theme_font_size_override("font_size", 11)
			need.add_theme_color_override("font_color", Color("#e0a05c"))
			box.add_child(need)
		elif active:
			var bar := ProgressBar.new()
			bar.name = "TechProgress"
			bar.show_percentage = false
			bar.max_value = 1.0
			bar.value = research.fraction()
			bar.custom_minimum_size = Vector2(0, 8)
			var fill := StyleBoxFlat.new()
			fill.bg_color = ThemeFactory.GOLD
			bar.add_theme_stylebox_override("fill", fill)
			bar.add_theme_stylebox_override("background", ThemeFactory.inset_style())
			box.add_child(bar)
		else:
			var start := Button.new()
			start.name = "Start_" + id
			start.text = _t("hud.research.start", "Research")
			start.focus_mode = Control.FOCUS_NONE
			start.custom_minimum_size = Vector2(0, 28)
			ThemeFactory.style_tile_button(start)
			var check: Dictionary = research.can_start(id)
			start.disabled = not bool(check["ok"])
			start.tooltip_text = String(check.get("reason", ""))
			start.pressed.connect(func() -> void: start_requested.emit(id))
			start_buttons[id] = start
			box.add_child(start)
	return card


## "45 s", "2 min 5 s": how long a technology takes or has left.
static func _duration_text(seconds: float) -> String:
	var total: int = int(ceil(seconds))
	if total < 60:
		return "%d s" % total
	return "%d min %d s" % [total / 60, total % 60] if total % 60 != 0 else "%d min" % (total / 60)


var _refresh_timer: float = 0.0


## While a technology is being researched the bars and the time left follow the clock.
func _process(delta: float) -> void:
	if not visible or research == null or research.current_id == "":
		return
	_refresh_timer -= delta
	if _refresh_timer <= 0.0:
		_refresh_timer = 0.4
		refresh()
