class_name ResourceIcon
extends Control

## Procedural icon for the resource bars and cost rows. Drawn with primitives on a 24 x 24
## grid and scaled to the control's size, so no imported artwork is needed.

const GRID: float = 24.0

var resource_id: String = ""


func _init(id: String = "") -> void:
	resource_id = id
	custom_minimum_size = Vector2(22, 22)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_resource_id(id: String) -> void:
	resource_id = id
	queue_redraw()


func _draw() -> void:
	var k: float = minf(size.x, size.y) / GRID
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
	match resource_id:
		"food":
			# A ham: rounded meat, a pale fat cap and the bone end.
			draw_rect(Rect2(16.5, 4.0, 3.0, 5.0), Color("#efe6cf"))
			draw_circle(Vector2(18.0, 4.0), 2.2, Color("#efe6cf"))
			draw_circle(Vector2(20.0, 5.0), 1.8, Color("#efe6cf"))
			draw_circle(Vector2(10.5, 14.0), 8.0, Color("#8c3a2a"))
			draw_circle(Vector2(10.0, 13.0), 7.2, Color("#c4553d"))
			draw_circle(Vector2(8.0, 11.0), 3.2, Color("#e0866c"))
			draw_arc(Vector2(10.0, 13.0), 6.5, 2.4, 4.2, 10, Color("#f0cfae"), 1.6)
		"wood":
			# A pile of three logs seen end-on, with growth rings.
			var logs: Array = [Vector2(7.0, 16.0), Vector2(17.0, 16.0), Vector2(12.0, 8.0)]
			for spot: Vector2 in logs:
				draw_circle(spot, 5.6, Color("#5b3a1c"))
				draw_circle(spot, 4.6, Color("#c8935a"))
				draw_arc(spot, 2.9, 0.0, TAU, 12, Color("#9a6a38"), 1.0)
				draw_circle(spot, 1.1, Color("#8a5a2e"))
		"stone":
			# Three squared blocks with lit tops.
			var blocks: Array = [Rect2(2.0, 14.0, 10.0, 7.0), Rect2(12.0, 14.0, 10.0, 7.0), Rect2(7.0, 6.5, 10.0, 7.5)]
			for block: Rect2 in blocks:
				draw_rect(block, Color("#6c6c68"))
				draw_rect(Rect2(block.position, Vector2(block.size.x, 2.2)), Color("#c3c3bd"))
				draw_rect(Rect2(block.position + Vector2(0, 2.2), Vector2(2.0, block.size.y - 2.2)), Color("#9a9a94"))
				draw_rect(block, Color("#3c3c3a"), false, 0.9)
		"iron":
			# Steel ingots with a blue sheen.
			var ingots: Array = [Rect2(2.0, 14.0, 13.0, 6.0), Rect2(9.0, 7.5, 13.0, 6.0)]
			for ingot: Rect2 in ingots:
				draw_colored_polygon(PackedVector2Array([ingot.position + Vector2(2.0, 0.0), ingot.position + Vector2(ingot.size.x, 0.0), ingot.position + ingot.size, ingot.position + Vector2(0.0, ingot.size.y)]), Color("#6e7f93"))
				draw_rect(Rect2(ingot.position + Vector2(2.5, 0.0), Vector2(ingot.size.x - 3.0, 1.8)), Color("#c4d4e6"))
				draw_rect(ingot, Color("#2e3947"), false, 0.9)
		"gold":
			# A stack of coins.
			for i: int in range(4):
				var cy: float = 18.0 - 4.2 * float(i)
				draw_rect(Rect2(5.0, cy - 2.0, 14.0, 4.0), Color("#a87812"))
				draw_circle(Vector2(5.0, cy), 2.0, Color("#a87812"))
				draw_circle(Vector2(19.0, cy), 2.0, Color("#a87812"))
				draw_rect(Rect2(5.0, cy - 2.0, 14.0, 2.2), Color("#f2c843"))
				draw_circle(Vector2(5.0, cy - 1.0), 2.0, Color("#f2c843"))
				draw_circle(Vector2(19.0, cy - 1.0), 2.0, Color("#f2c843"))
			draw_circle(Vector2(12.0, 4.5), 4.2, Color("#c2901e"))
			draw_circle(Vector2(12.0, 4.0), 3.6, Color("#f6d56a"))
		"population":
			# Two villagers: heads, shoulders and tunics.
			draw_circle(Vector2(8.0, 8.0), 3.4, Color("#e0b88e"))
			draw_circle(Vector2(8.0, 6.8), 3.4, Color("#7a4a2a"), false, 1.6)
			draw_rect(Rect2(2.0, 12.0, 12.0, 10.0), Color("#5a6b8c"))
			draw_circle(Vector2(16.5, 9.0), 3.0, Color("#e0b88e"))
			draw_rect(Rect2(11.5, 13.0, 11.0, 9.0), Color("#a87a44"))
		_:
			draw_circle(Vector2(12.0, 12.0), 8.0, ThemeFactory.BORDER)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
