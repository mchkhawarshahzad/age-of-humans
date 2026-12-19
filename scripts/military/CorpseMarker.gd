class_name CorpseMarker
extends Node2D

## A fallen unit lying on the ground for a while before it fades away .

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
