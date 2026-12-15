class_name ResourceIcon
extends Control

## Small procedural icon for the top resource bar. Drawn with primitives so no
## imported artwork is required; unknown ids fall back to a plain disc.

var resource_id: String = ""


func _init(id: String = "") -> void:
	resource_id = id
	custom_minimum_size = Vector2(22, 22)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_resource_id(id: String) -> void:
	resource_id = id
	queue_redraw()


func _draw() -> void:
	var c: Vector2 = size * 0.5
	match resource_id:
		"food":
			# Wheat ear: stem plus staggered grains.
			draw_line(Vector2(c.x, size.y - 3.0), Vector2(c.x, 5.0), Color("#8a6b2f"), 2.0)
			for i: int in range(3):
				var y: float = 5.0 + 4.5 * float(i)
				draw_circle(Vector2(c.x - 3.5, y + 1.5), 2.4, Color("#e0b84a"))
				draw_circle(Vector2(c.x + 3.5, y + 1.5), 2.4, Color("#e0b84a"))
			draw_circle(Vector2(c.x, 4.0), 2.6, Color("#f0cc5c"))
		"wood":
			for i: int in range(2):
				var r := Rect2(3.0 + 8.0 * float(i), 11.0, 8.0, 7.0)
				draw_rect(r, Color("#8a5a32"))
				draw_circle(r.position + Vector2(0, 3.5), 3.5, Color("#c28c55"))
			draw_rect(Rect2(7.0, 4.0, 8.0, 7.0), Color("#a06a3a"))
			draw_circle(Vector2(7.0, 7.5), 3.5, Color("#d49c62"))
		"stone":
			draw_colored_polygon(
				PackedVector2Array(
					[Vector2(3, 17), Vector2(5, 8), Vector2(11, 4), Vector2(18, 8), Vector2(19, 17)]
				),
				Color("#9a9a96")
			)
			draw_colored_polygon(
				PackedVector2Array([Vector2(11, 4), Vector2(18, 8), Vector2(19, 17), Vector2(11, 17)]),
				Color("#767672")
			)
		"iron":
			draw_colored_polygon(
				PackedVector2Array(
					[Vector2(3, 16), Vector2(6, 8), Vector2(17, 8), Vector2(19, 16)]
				),
				Color("#6c7b8c")
			)
			draw_rect(Rect2(6.0, 8.0, 11.0, 2.5), Color("#9fb1c4"))
		"gold":
			for i: int in range(3):
				var y: float = 16.0 - 4.5 * float(i)
				draw_circle(Vector2(c.x, y), 6.0, Color("#b8861f"))
				draw_circle(Vector2(c.x, y - 1.0), 5.0, Color("#f0c43c"))
		"population":
			draw_circle(Vector2(c.x - 4.0, 8.0), 3.0, Color("#d9b08a"))
			draw_rect(Rect2(c.x - 8.0, 11.0, 8.0, 8.0), Color("#6b7892"))
			draw_circle(Vector2(c.x + 5.0, 9.0), 3.0, Color("#d9b08a"))
			draw_rect(Rect2(c.x + 1.0, 12.0, 8.0, 7.0), Color("#a4763f"))
		_:
			draw_circle(c, 7.0, ThemeFactory.BORDER)
