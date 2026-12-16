class_name CorpseMarker
extends Node2D

## A fallen unit lying on the ground for a while before it fades away (2D view).

const LINGER_SECONDS: float = 14.0
const FADE_SECONDS: float = 3.0

var tint: Color = Color("#7a2f2a")
var _age: float = 0.0


func _process(delta: float) -> void:
	_age += delta
	if _age > LINGER_SECONDS + FADE_SECONDS:
		queue_free()
		return
	modulate.a = clampf(1.0 - (_age - LINGER_SECONDS) / FADE_SECONDS, 0.0, 1.0)


func _draw() -> void:
	draw_circle(Vector2(0, 4), 10.0, Color(0, 0, 0, 0.25))
	draw_rect(Rect2(-10, -3, 20, 8), tint.darkened(0.25))
	draw_circle(Vector2(-12, 1), 4.5, Color("#d9b394"))
	draw_line(Vector2(-6, -3), Vector2(8, 8), tint.lightened(0.2), 2.0)
	draw_line(Vector2(-6, 8), Vector2(8, -3), tint.lightened(0.2), 2.0)
