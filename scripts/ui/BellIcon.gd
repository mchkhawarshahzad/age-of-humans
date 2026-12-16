class_name BellIcon
extends Control

## A small procedural bell drawn with primitives (no imported art).


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var c: Vector2 = size * 0.5
	var gold := Color("#e0b84a")
	var shade := Color("#a8832a")
	# Handle loop, bell body, rim and clapper.
	draw_arc(Vector2(c.x, c.y - 8.0), 2.6, PI, TAU, 8, shade, 1.6)
	var body := PackedVector2Array([
		Vector2(c.x - 2.5, c.y - 7.0), Vector2(c.x + 2.5, c.y - 7.0),
		Vector2(c.x + 5.5, c.y - 2.0), Vector2(c.x + 7.5, c.y + 5.0),
		Vector2(c.x - 7.5, c.y + 5.0), Vector2(c.x - 5.5, c.y - 2.0),
	])
	draw_colored_polygon(body, gold)
	draw_colored_polygon(PackedVector2Array([
		Vector2(c.x + 1.0, c.y - 7.0), Vector2(c.x + 2.5, c.y - 7.0),
		Vector2(c.x + 5.5, c.y - 2.0), Vector2(c.x + 7.5, c.y + 5.0), Vector2(c.x + 2.0, c.y + 5.0),
	]), shade)
	draw_rect(Rect2(c.x - 8.5, c.y + 5.0, 17.0, 2.2), shade)
	draw_circle(Vector2(c.x, c.y + 9.0), 2.2, shade)
