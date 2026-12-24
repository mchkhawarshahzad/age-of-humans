class_name ThemeFactory
extends RefCounted

## Original, classic-RTS inspired UI styling. No imported UI artwork.

const INK: Color = Color("#e8d9b0")
const GOLD: Color = Color("#d8b45c")
const PANEL: Color = Color("#2a1d12")
const PANEL_DARK: Color = Color("#1c130b")
const BORDER: Color = Color("#b8923c")
const BUTTON: Color = Color("#3a2a1a")
const BUTTON_ACTIVE: Color = Color("#7a5a22")
const SUCCESS: Color = Color("#8fce7f")
const WARNING: Color = Color("#e6b45c")
const DANGER: Color = Color("#e07a63")


const FRAME_SIZE: int = 72
const FRAME_MARGIN: float = 24.0

static var _frame_cache: Dictionary = {}


## Dark timber panel with a double gold border and ornate gold corner brackets, drawn in code
## so the HUD needs no imported artwork. Nine-sliced, so it fits any panel size.
static func panel_style() -> StyleBox:
	return _frame_style(false)


static func dark_panel_style() -> StyleBox:
	return _frame_style(true)


## Thin recessed bar background (health bars, progress bars).
static func inset_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#120d08")
	style.border_color = BORDER
	style.set_border_width_all(1)
	style.set_corner_radius_all(2)
	return style


## Dark recessed square used for tiles and buttons: gold edge when `lit`.
static func tile_style(lit: bool, hover: bool = false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#2e2112") if lit else (Color("#241910") if hover else Color("#1a120b"))
	style.border_color = Color("#f0d27a") if lit else (Color("#b8923c") if hover else Color("#5e4824"))
	style.set_border_width_all(2 if lit else 1)
	style.set_corner_radius_all(3)
	style.content_margin_left = 4.0
	style.content_margin_right = 4.0
	style.content_margin_top = 4.0
	style.content_margin_bottom = 3.0
	return style


## Applies the tile look to a button (normal, hover, pressed, disabled).
static func style_tile_button(button: Button) -> void:
	button.add_theme_stylebox_override("normal", tile_style(false))
	button.add_theme_stylebox_override("hover", tile_style(false, true))
	button.add_theme_stylebox_override("pressed", tile_style(true))
	button.add_theme_stylebox_override("hover_pressed", tile_style(true, true))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


## Round icon button (a gold-ringed disc) used for the construction category row.
static func style_round_button(button: Button) -> void:
	button.add_theme_stylebox_override("normal", _round_style(Color("#2a1f14"), Color("#7a5e28"), 1))
	button.add_theme_stylebox_override("hover", _round_style(Color("#3a2c1b"), Color("#c9a24a"), 2))
	button.add_theme_stylebox_override("pressed", _round_style(Color("#5a4220"), Color("#f0d27a"), 2))
	button.add_theme_stylebox_override("hover_pressed", _round_style(Color("#6a4e26"), Color("#f0d27a"), 2))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


static func _round_style(fill: Color, ring: Color, width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = ring
	style.set_border_width_all(width)
	style.set_corner_radius_all(32)
	style.set_content_margin_all(2)
	return style


static func _frame_style(dark: bool) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = _frame_texture(dark)
	style.set_texture_margin_all(FRAME_MARGIN)
	style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	style.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0
	return style


static func _frame_texture(dark: bool) -> ImageTexture:
	var key: String = "dark" if dark else "light"
	if _frame_cache.has(key):
		return _frame_cache[key] as ImageTexture
	var image := Image.create(FRAME_SIZE, FRAME_SIZE, false, Image.FORMAT_RGBA8)
	var base: Color = Color("#1b130c") if dark else Color("#271b11")
	var last: int = FRAME_SIZE - 1
	var margin: int = int(FRAME_MARGIN)
	for y: int in range(FRAME_SIZE):
		for x: int in range(FRAME_SIZE):
			var edge: int = mini(mini(x, y), mini(last - x, last - y))
			var color: Color
			if edge == 0:
				color = Color("#0a0603")
			elif edge == 1:
				color = Color("#f0d27a")
			elif edge == 2:
				color = Color("#b8923c")
			elif edge == 3:
				color = Color("#4a3414")
			elif edge == 4:
				color = Color("#120b05")
			elif edge == 5:
				color = Color("#8a6a26")
			elif edge < 9:
				color = base.darkened(0.4 - 0.08 * float(edge - 6))
			else:
				# Wood grain: faint planks with a little streaking.
				var plank: int = posmod(y, 12)
				var grain: int = (x * 5 + y * 11) % 23
				color = base.darkened(0.22) if plank == 0 else (base.lightened(0.05) if grain < 2 else base)
			image.set_pixel(x, y, color)
	# Gold corner brackets: a thick L along each corner edge with a diamond and a stud.
	for corner_x: int in [0, 1]:
		for corner_y: int in [0, 1]:
			var flip_x: bool = corner_x == 1
			var flip_y: bool = corner_y == 1
			for i: int in range(3, margin - 2):
				for thick: int in range(7, 10):
					var gold: Color = Color("#e8c45e") if thick == 8 else Color("#9c7a2e")
					_put(image, i, thick, gold, flip_x, flip_y, last)
					_put(image, thick, i, gold, flip_x, flip_y, last)
			for dy: int in range(-5, 6):
				for dx: int in range(-5, 6):
					var d: int = absi(dx) + absi(dy)
					if d <= 5:
						var diamond: Color = Color("#f6dc84") if d <= 2 else (Color("#c9a64e") if d <= 4 else Color("#6e5220"))
						_put(image, 12 + dx, 12 + dy, diamond, flip_x, flip_y, last)
	var texture := ImageTexture.create_from_image(image)
	_frame_cache[key] = texture
	return texture


static func _put(image: Image, x: int, y: int, color: Color, flip_x: bool, flip_y: bool, last: int) -> void:
	image.set_pixel(last - x if flip_x else x, last - y if flip_y else y, color)


## Heading font (banner and panel titles); body text keeps the default font
## because a serif face is too wide for the dense top bar.
static func serif_font() -> SystemFont:
	var serif := SystemFont.new()
	serif.font_names = PackedStringArray(
		["Liberation Serif", "Times New Roman", "Georgia", "Palatino", "DejaVu Serif", "serif"]
	)
	return serif


static func button_theme() -> Theme:
	var theme := Theme.new()
	var normal := StyleBoxFlat.new()
	normal.bg_color = BUTTON
	normal.border_color = BORDER
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(3)
	normal.border_width_bottom = 2
	normal.content_margin_left = 8.0
	normal.content_margin_right = 8.0
	normal.content_margin_top = 4.0
	normal.content_margin_bottom = 4.0
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = BUTTON.lightened(0.12)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = BUTTON_ACTIVE
	pressed.border_color = GOLD
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = BUTTON.darkened(0.35)
	theme.set_stylebox("normal", "Button", normal)
	theme.set_stylebox("hover", "Button", hover)
	theme.set_stylebox("pressed", "Button", pressed)
	theme.set_stylebox("disabled", "Button", disabled)
	theme.set_color("font_color", "Button", INK)
	theme.set_color("font_hover_color", "Button", Color.WHITE)
	theme.set_color("font_pressed_color", "Button", Color.WHITE)
	theme.set_font_size("font_size", "Button", 14)
	theme.set_font_size("font_size", "Label", 14)
	theme.set_color("font_color", "Label", INK)
	return theme
