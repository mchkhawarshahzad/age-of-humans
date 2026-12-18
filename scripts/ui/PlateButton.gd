class_name PlateButton
extends Button

## A dark bar with a gold frame and a shield badge on its left, like the heraldic menus of
## classic castle games. The badge glyph is drawn in code ("sword", "scroll", "play", "flag",
## "book", "gear", "door", "folder").

var glyph: String = "sword"
var badge: Control = null


static func create(text: String, glyph_kind: String, big: bool = true) -> PlateButton:
	var button := PlateButton.new()
	button.text = text
	button.glyph = glyph_kind
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(430, 62) if big else Vector2(230, 40)
	button.add_theme_font_override("font", ThemeFactory.serif_font())
	button.add_theme_font_size_override("font_size", 28 if big else 19)
	button.add_theme_color_override("font_color", Color("#f1e6cc"))
	button.add_theme_color_override("font_hover_color", Color("#ffffff"))
	button.add_theme_color_override("font_disabled_color", Color("#7d7566"))
	button.add_theme_stylebox_override("normal", _style(Color("#17130e"), Color("#b8923c")))
	button.add_theme_stylebox_override("hover", _style(Color("#2c2418"), Color("#f0cf74")))
	button.add_theme_stylebox_override("pressed", _style(Color("#3a2f1e"), Color("#f0cf74")))
	button.add_theme_stylebox_override("disabled", _style(Color("#100e0b"), Color("#5a4a2a")))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.badge = ShieldBadge.new()
	(button.badge as ShieldBadge).glyph = glyph_kind
	(button.badge as ShieldBadge).owner_button = button
	var badge_size: Vector2 = Vector2(70, 82) if big else Vector2(44, 52)
	button.badge.custom_minimum_size = badge_size
	button.badge.size = badge_size
	button.badge.position = Vector2(-badge_size.x * 0.5, (button.custom_minimum_size.y - badge_size.y) * 0.5)
	button.badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(button.badge)
	return button


static func _style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(3)
	style.content_margin_left = 44.0
	style.content_margin_right = 16.0
	style.shadow_color = Color(0, 0, 0, 0.6)
	style.shadow_size = 6
	return style


## The round-topped heraldic shield with its glyph.
class ShieldBadge:
	extends Control

	var glyph: String = "sword"
	var owner_button: Button = null

	func _process(_delta: float) -> void:
		if owner_button != null and owner_button.is_hovered():
			queue_redraw()

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var hover: bool = owner_button != null and owner_button.is_hovered() and not owner_button.disabled
		var dim: float = 0.45 if owner_button != null and owner_button.disabled else 1.0
		var shape := PackedVector2Array([
			Vector2(w * 0.04, h * 0.02), Vector2(w * 0.96, h * 0.02), Vector2(w * 0.96, h * 0.55),
			Vector2(w * 0.5, h * 0.98), Vector2(w * 0.04, h * 0.55),
		])
		var fill := Color("#8c8473").lerp(Color("#b9b09a"), 0.6 if hover else 0.0) * Color(dim, dim, dim, 1.0)
		draw_colored_polygon(shape, fill)
		draw_colored_polygon(PackedVector2Array([
			Vector2(w * 0.04, h * 0.02), Vector2(w * 0.5, h * 0.02), Vector2(w * 0.5, h * 0.98), Vector2(w * 0.04, h * 0.55),
		]), fill.darkened(0.12))
		var rim := Color("#d8b45c") * Color(dim, dim, dim, 1.0)
		draw_polyline(PackedVector2Array(Array(shape) + [shape[0]]), rim, 3.0)
		var ink := Color("#2a2118")
		var gold := Color("#e8c15a")
		var c := Vector2(w * 0.5, h * 0.42)
		var u: float = w * 0.5
		match glyph:
			"sword":
				draw_line(c + Vector2(-u * 0.4, u * 0.5), c + Vector2(u * 0.4, -u * 0.55), Color("#e6e9ee"), 4.0)
				draw_line(c + Vector2(-u * 0.5, -u * 0.05), c + Vector2(u * 0.05, u * 0.5), ink, 4.0)
				draw_line(c + Vector2(-u * 0.5, u * 0.55), c + Vector2(-u * 0.25, u * 0.3), gold, 4.0)
			"scroll":
				draw_rect(Rect2(c + Vector2(-u * 0.45, -u * 0.45), Vector2(u * 0.9, u * 0.9)), Color("#e9dcb4"))
				draw_rect(Rect2(c + Vector2(-u * 0.55, -u * 0.5), Vector2(u * 1.1, u * 0.14)), gold)
				draw_rect(Rect2(c + Vector2(-u * 0.55, u * 0.38), Vector2(u * 1.1, u * 0.14)), gold)
				for i: int in range(3):
					draw_line(c + Vector2(-u * 0.3, -u * 0.2 + u * 0.25 * i), c + Vector2(u * 0.3, -u * 0.2 + u * 0.25 * i), ink, 2.0)
			"play":
				draw_colored_polygon(PackedVector2Array([c + Vector2(-u * 0.3, -u * 0.5), c + Vector2(u * 0.5, 0), c + Vector2(-u * 0.3, u * 0.5)]), gold)
			"flag":
				draw_line(c + Vector2(-u * 0.35, u * 0.6), c + Vector2(-u * 0.35, -u * 0.6), ink, 3.0)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-u * 0.35, -u * 0.6), c + Vector2(u * 0.5, -u * 0.3), c + Vector2(-u * 0.35, 0)]), Color("#b5413a"))
			"book":
				draw_rect(Rect2(c + Vector2(-u * 0.5, -u * 0.4), Vector2(u, u * 0.8)), Color("#8a3c2a"))
				draw_rect(Rect2(c + Vector2(-u * 0.4, -u * 0.3), Vector2(u * 0.8, u * 0.6)), Color("#efe2bd"))
				draw_line(c + Vector2(0, -u * 0.3), c + Vector2(0, u * 0.3), ink, 2.0)
			"gear":
				draw_circle(c, u * 0.38, gold)
				for i: int in range(8):
					var a: float = TAU * float(i) / 8.0
					draw_line(c + Vector2(cos(a), sin(a)) * u * 0.38, c + Vector2(cos(a), sin(a)) * u * 0.56, gold, 5.0)
				draw_circle(c, u * 0.16, fill.darkened(0.3))
			"door":
				draw_rect(Rect2(c + Vector2(-u * 0.35, -u * 0.5), Vector2(u * 0.7, u * 1.0)), Color("#5a3a20"))
				draw_arc(c + Vector2(0, -u * 0.5), u * 0.35, PI, TAU, 14, Color("#5a3a20"), u * 0.7)
				draw_rect(Rect2(c + Vector2(-u * 0.22, -u * 0.35), Vector2(u * 0.44, u * 0.85)), Color("#2a1a0e"))
			"folder":
				draw_rect(Rect2(c + Vector2(-u * 0.5, -u * 0.3), Vector2(u, u * 0.7)), gold)
				draw_rect(Rect2(c + Vector2(-u * 0.5, -u * 0.42), Vector2(u * 0.4, u * 0.16)), gold)
				draw_rect(Rect2(c + Vector2(-u * 0.42, -u * 0.18), Vector2(u * 0.84, u * 0.5)), Color("#f0d27a"))
