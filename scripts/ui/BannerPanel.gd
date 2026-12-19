class_name BannerPanel
extends PanelContainer
## Banner designer: pick shape, pattern, emblem, colours, pole and size, then plant it on the map.
## Lists planted banners so they can be restyled with the current design or removed.

signal close_requested

var banners: BannerSystem = null
var localization: LocalizationRepository = null
var design: Dictionary = BannerSystem.default_design()
var _list: VBoxContainer = null
var _options: Dictionary = {}


func setup(system: BannerSystem, texts: LocalizationRepository) -> void:
	banners = system
	localization = texts
	name = "BannerPanel"
	set_anchors_preset(Control.PRESET_CENTER)
	custom_minimum_size = Vector2(640, 420)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH
	add_theme_stylebox_override("panel", ThemeFactory.panel_style())
	mouse_filter = Control.MOUSE_FILTER_STOP
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	var head := HBoxContainer.new()
	column.add_child(head)
	var title := Label.new()
	title.text = _t("hud.banners.title", "Banners and flags")
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_font_override("font", ThemeFactory.serif_font())
	title.add_theme_color_override("font_color", ThemeFactory.GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close := Button.new()
	close.text = "X"
	close.focus_mode = Control.FOCUS_NONE
	close.custom_minimum_size = Vector2(34, 30)
	ThemeFactory.style_tile_button(close)
	close.pressed.connect(func() -> void: close_requested.emit())
	head.add_child(close)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	column.add_child(grid)
	_add_option(grid, "shape", "Shape", BannerSystem.SHAPES)
	_add_option(grid, "pattern", "Pattern", BannerSystem.PATTERNS)
	_add_option(grid, "emblem", "Emblem", BannerSystem.EMBLEMS)
	_add_option(grid, "pole", "Pole", BannerSystem.POLES)
	_add_option(grid, "size", "Size", BannerSystem.SIZES)
	_add_colour(grid, "primary", "Main colour", true)
	_add_colour(grid, "secondary", "Second colour", false)
	_add_colour(grid, "emblem_colour", "Emblem colour", false)
	var buttons := HBoxContainer.new()
	column.add_child(buttons)
	var place := Button.new()
	place.name = "PlaceBanner"
	place.text = _t("hud.banners.place", "Plant banner")
	place.focus_mode = Control.FOCUS_NONE
	place.pressed.connect(func() -> void: EventBus.command_banner_place.emit(design.duplicate()))
	buttons.add_child(place)
	var hint := Label.new()
	hint.text = _t("hud.banners.hint", "Click beside a building to fix the banner to it; it is lost with the building. R turns it.")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.add_theme_font_size_override("font_size", 12)
	buttons.add_child(hint)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)
	refresh()


func _t(key: String, fallback: String) -> String:
	return localization.translate(key, fallback) if localization != null else fallback


func _add_option(grid: GridContainer, key: String, caption: String, values: Array[String]) -> void:
	var label := Label.new()
	label.text = _t("hud.banners." + key, caption)
	grid.add_child(label)
	var picker := OptionButton.new()
	picker.name = "Pick_" + key
	picker.focus_mode = Control.FOCUS_NONE
	for index: int in range(values.size()):
		picker.add_item(_t("hud.banners.%s.%s" % [key, values[index]], values[index].capitalize()), index)
	picker.select(maxi(0, values.find(String(design[key]))))
	picker.item_selected.connect(func(index: int) -> void: design[key] = values[index])
	grid.add_child(picker)
	_options[key] = picker


func _add_colour(grid: GridContainer, key: String, caption: String, allow_civ: bool) -> void:
	var label := Label.new()
	label.text = _t("hud.banners." + key, caption)
	grid.add_child(label)
	var picker := OptionButton.new()
	picker.name = "Pick_" + key
	picker.focus_mode = Control.FOCUS_NONE
	var offset: int = 0
	if allow_civ:
		picker.add_item(_t("hud.banners.civ_colour", "Civilisation colour"), 0)
		offset = 1
	for index: int in range(BannerSystem.PALETTE.size()):
		picker.add_item(_t("hud.banners.colour.%d" % index, ["Red", "Blue", "Green", "Gold", "Brown", "White", "Black", "Purple"][index]), index + offset)
		picker.set_item_icon(index + offset, _swatch(Color(BannerSystem.PALETTE[index])))
	picker.select(int(design[key]) + offset)
	picker.item_selected.connect(func(index: int) -> void: design[key] = index - offset)
	grid.add_child(picker)
	_options[key] = picker


func _swatch(colour: Color) -> Texture2D:
	var image := Image.create(14, 14, false, Image.FORMAT_RGBA8)
	image.fill(colour)
	return ImageTexture.create_from_image(image)


func refresh() -> void:
	if banners == null or _list == null:
		return
	for child: Node in _list.get_children():
		child.queue_free()
	for banner: Dictionary in banners.banners:
		var row := HBoxContainer.new()
		var banner_id: int = int(banner["id"])
		var label := Label.new()
		var design_data: Dictionary = banner["design"]
		label.text = "#%d  %s / %s  %s" % [banner_id, String(design_data["shape"]), String(design_data["pattern"]), _t("hud.banners.on_building", "(on a building)") if int(banner["socket"]) >= 0 else ""]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var restyle := Button.new()
		restyle.text = _t("hud.banners.apply", "Use current design")
		restyle.focus_mode = Control.FOCUS_NONE
		restyle.pressed.connect(func() -> void: banners.redesign(banner_id, design))
		row.add_child(restyle)
		var remove := Button.new()
		remove.text = _t("hud.banners.remove", "Remove")
		remove.focus_mode = Control.FOCUS_NONE
		remove.pressed.connect(func() -> void:
			banners.remove(banner_id)
			refresh())
		row.add_child(remove)
		_list.add_child(row)
