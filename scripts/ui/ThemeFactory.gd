class_name ThemeFactory
extends RefCounted

## Original, classic-RTS inspired UI styling. No imported UI artwork.

const INK: Color = Color("#e8d9b0")
const GOLD: Color = Color("#d8b45c")
const PANEL: Color = Color("#2a231b")
const PANEL_DARK: Color = Color("#1c1813")
const BORDER: Color = Color("#8a6a2e")
const BUTTON: Color = Color("#2b2118")
const BUTTON_ACTIVE: Color = Color("#6b5634")
const SUCCESS: Color = Color("#8fce7f")
const WARNING: Color = Color("#e6b45c")
const DANGER: Color = Color("#e07a63")


const FRAME_SIZE: int = 48
const FRAME_MARGIN: float = 8.0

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
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 7.0
	style.content_margin_bottom = 7.0
	return style


static func _frame_texture(dark: bool) -> ImageTexture:
	var key: String = "dark" if dark else "light"
	if _frame_cache.has(key):
		return _frame_cache[key] as ImageTexture
	var image := Image.create(FRAME_SIZE, FRAME_SIZE, false, Image.FORMAT_RGBA8)
	var base: Color = Color("#241b13") if dark else Color("#33271b")
	var last: int = FRAME_SIZE - 1
	for y: int in range(FRAME_SIZE):
		for x: int in range(FRAME_SIZE):
			var edge: int = mini(mini(x, y), mini(last - x, last - y))
			var color: Color
			if edge == 0:
				color = Color("#100b07")
			elif edge == 1:
				color = Color("#7a5c28")
			elif edge == 2:
				color = Color("#d8b45c")
			elif edge == 3:
				color = Color("#6b5030")
			elif edge == 4:
				color = Color("#150f09")
			else:
				# Faint vertical wood grain with a soft top-down light.
				var grain: float = fposmod(sin(float(x) * 12.9898) * 43758.5453, 1.0) * 0.06
				var light: float = (1.0 - float(y) / float(FRAME_SIZE)) * 0.05
				color = base.lightened(grain + light)
			image.set_pixel(x, y, color)
	# Gold rivets in the four corners.
	var rivet_centers: Array[Vector2] = [
		Vector2(6.5, 6.5),
		Vector2(last - 6.5, 6.5),
		Vector2(6.5, last - 6.5),
		Vector2(last - 6.5, last - 6.5),
	]
	for center: Vector2 in rivet_centers:
		for dy: int in range(-2, 3):
			for dx: int in range(-2, 3):
				var pixel := Vector2i(int(center.x) + dx, int(center.y) + dy)
				var distance: float = Vector2(pixel).distance_to(center - Vector2(0.5, 0.5))
				if distance <= 1.6:
					image.set_pixelv(pixel, Color("#e6c970") if dx <= 0 and dy <= 0 else Color("#9a7a35"))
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
