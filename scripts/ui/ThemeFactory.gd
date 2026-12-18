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


const FRAME_SIZE: int = 56
const FRAME_MARGIN: float = 14.0
const PATTERN_PERIOD: int = 7

static var _frame_cache: Dictionary = {}


## Dark timber panel with a gold trim line and corner rivets, drawn in code so
## the HUD needs no imported artwork. Nine-sliced, so it fits any panel size.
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


static func _frame_style(dark: bool) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = _frame_texture(dark)
	style.set_texture_margin_all(FRAME_MARGIN)
	style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	style.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 9.0
	style.content_margin_bottom = 9.0
	return style


static func _frame_texture(dark: bool) -> ImageTexture:
	var key: String = "dark" if dark else "light"
	if _frame_cache.has(key):
		return _frame_cache[key] as ImageTexture
	var image := Image.create(FRAME_SIZE, FRAME_SIZE, false, Image.FORMAT_RGBA8)
	# Dark timber panel: a wood-grain ground, an antique-gold border and
	# eight-point star ornaments in the corners.
	var base: Color = Color("#1b120b") if dark else Color("#2a1c11")
	var lattice: Color = base.lightened(0.09)
	var last: int = FRAME_SIZE - 1
	for y: int in range(FRAME_SIZE):
		for x: int in range(FRAME_SIZE):
			var edge: int = mini(mini(x, y), mini(last - x, last - y))
			var color: Color
			if edge == 0:
				color = Color("#0d0803")
			elif edge == 1:
				color = Color("#9c7a2e")
			elif edge == 2:
				color = Color("#e8c96c")
			elif edge == 3:
				color = Color("#8a6a26")
			elif edge == 4:
				color = Color("#150e07")
			elif edge == 5:
				color = Color("#5a4220")
			elif edge == 6:
				color = Color("#3a2813")
			elif edge == 7:
				color = Color("#c9a64e")
			elif edge < 10:
				color = base.darkened(0.35 - 0.12 * float(edge - 8))
			else:
				# Horizontal planks with a faint grain, so the panel reads as timber.
				var plank: int = posmod(y - 10, 11)
				var grain: int = (x * 7 + y * 13) % 17
				color = base.darkened(0.25) if plank == 0 else (lattice if grain < 2 else base)
			image.set_pixel(x, y, color)
	# Eight-point star ornaments in the corners.
	var corner_centers: Array[Vector2i] = [
		Vector2i(7, 7), Vector2i(last - 7, 7), Vector2i(7, last - 7), Vector2i(last - 7, last - 7)
	]
	for center: Vector2i in corner_centers:
		for dy: int in range(-5, 6):
			for dx: int in range(-5, 6):
				var manhattan: int = absi(dx) + absi(dy)
				var chebyshev: int = maxi(absi(dx), absi(dy))
				var star: bool = (manhattan == 5 and chebyshev <= 4) or (chebyshev == 3 and manhattan <= 6 and manhattan >= 5)
				var pixel: Vector2i = center + Vector2i(dx, dy)
				if star:
					image.set_pixelv(pixel, Color("#f0d27a"))
				elif manhattan <= 2:
					image.set_pixelv(pixel, Color("#8a6a26") if manhattan <= 1 else Color("#3a2813"))
	var texture := ImageTexture.create_from_image(image)
	_frame_cache[key] = texture
	return texture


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
