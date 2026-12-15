class_name ThemeFactory
extends RefCounted

## Original, classic-RTS inspired UI styling. No imported UI artwork.

const INK: Color = Color("#e8d9b0")
const GOLD: Color = Color("#d8b45c")
const PANEL: Color = Color("#2a231b")
const PANEL_DARK: Color = Color("#1c1813")
const BORDER: Color = Color("#7c6240")
const BUTTON: Color = Color("#3b3125")
const BUTTON_ACTIVE: Color = Color("#6b5634")
const SUCCESS: Color = Color("#8fce7f")
const WARNING: Color = Color("#e6b45c")
const DANGER: Color = Color("#e07a63")


static func panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.border_color = BORDER
	style.set_border_width_all(2)
	style.set_corner_radius_all(3)
	style.shadow_color = Color(0, 0, 0, 0.45)
	style.shadow_size = 4
	style.shadow_offset = Vector2(0, 2)
	style.content_margin_left = 8.0
	style.content_margin_right = 8.0
	style.content_margin_top = 5.0
	style.content_margin_bottom = 5.0
	return style


static func dark_panel_style() -> StyleBoxFlat:
	var style := panel_style()
	style.bg_color = PANEL_DARK
	return style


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
