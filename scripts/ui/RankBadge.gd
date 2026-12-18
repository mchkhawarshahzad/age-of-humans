class_name RankBadge
extends Control

## Gold shield with a Roman numeral for the settlement rank (I to IV), like an age badge.

const NUMERALS: Array[String] = ["I", "II", "III", "IV"]

var rank: int = 0:
	set(value):
		rank = clampi(value, 0, NUMERALS.size() - 1)
		queue_redraw()


func _init() -> void:
	custom_minimum_size = Vector2(34, 38)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	var outer := PackedVector2Array([
		Vector2(w * 0.08, h * 0.06), Vector2(w * 0.92, h * 0.06), Vector2(w * 0.92, h * 0.55),
		Vector2(w * 0.5, h * 0.97), Vector2(w * 0.08, h * 0.55),
	])
	var inner := PackedVector2Array([
		Vector2(w * 0.2, h * 0.16), Vector2(w * 0.8, h * 0.16), Vector2(w * 0.8, h * 0.52),
		Vector2(w * 0.5, h * 0.82), Vector2(w * 0.2, h * 0.52),
	])
	draw_colored_polygon(outer, Color("#e8c45e"))
	draw_colored_polygon(inner, Color("#1a120a"))
	draw_polyline(outer + PackedVector2Array([outer[0]]), Color("#8a6a26"), 1.5)
	var font: Font = ThemeFactory.serif_font()
	var text: String = NUMERALS[rank]
	var font_size: int = 16 if text.length() < 3 else 13
	var extent: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	draw_string(font, Vector2((w - extent.x) * 0.5, h * 0.46 + extent.y * 0.4), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("#f0d27a"))
