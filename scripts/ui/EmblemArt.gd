class_name EmblemArt
extends Control

## The Age of Humans emblem, drawn in code: a gold ring around a rising sun and a
## three-tower keep. Original artwork; scales to whatever size the control has.


func _draw() -> void:
	var s: float = minf(size.x, size.y)
	var c: Vector2 = size * 0.5
	var gold := Color("#e8b94a")
	var deep := Color("#7a4d12")
	var dark := Color("#120d08")
	draw_circle(c, s * 0.5, deep)
	draw_circle(c, s * 0.47, gold)
	draw_circle(c, s * 0.42, dark)
	# Sun with rays
	var sun_c: Vector2 = c + Vector2(0, s * 0.06)
	for i: int in range(13):
		var a: float = PI + PI * float(i) / 12.0
		draw_line(sun_c + Vector2(cos(a), sin(a)) * s * 0.2, sun_c + Vector2(cos(a), sin(a)) * s * 0.36, Color("#f6d46a"), maxf(1.5, s * 0.018))
	var sun := PackedVector2Array()
	for i: int in range(25):
		var a2: float = PI + PI * float(i) / 24.0
		sun.append(sun_c + Vector2(cos(a2), sin(a2)) * s * 0.17)
	draw_colored_polygon(sun, Color("#ffcf4a"))
	# Keep silhouette
	var base_y: float = c.y + s * 0.3
	var tower := Color("#3a2c1c")
	var lit := Color("#5a4228")
	for part: Array in [[-0.22, 0.12, 0.3], [0.1, 0.12, 0.3], [-0.1, 0.2, 0.42]]:
		var x0: float = c.x + s * float(part[0])
		var w: float = s * float(part[1])
		var h: float = s * float(part[2])
		draw_rect(Rect2(x0, base_y - h, w, h), tower)
		draw_rect(Rect2(x0, base_y - h, w * 0.35, h), lit)
		for k: int in range(3):
			draw_rect(Rect2(x0 + w * float(k) * 0.37, base_y - h - s * 0.04, w * 0.26, s * 0.045), tower)
	draw_rect(Rect2(c.x - s * 0.3, base_y, s * 0.6, s * 0.03), tower)
	draw_rect(Rect2(c.x - s * 0.02, base_y - s * 0.12, s * 0.04, s * 0.1), Color("#1b130b"))
