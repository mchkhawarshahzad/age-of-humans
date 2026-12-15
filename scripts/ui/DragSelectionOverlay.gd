class_name DragSelectionOverlay
extends Control

## Screen-space drag rectangle; intentionally not rotated with the world camera.

var drag_rect: Rect2 = Rect2()
var active: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


func set_rect(rect: Rect2, is_active: bool) -> void:
	drag_rect = rect
	active = is_active
	queue_redraw()


func _draw() -> void:
	if not active:
		return
	draw_rect(drag_rect, Color(0.55, 0.85, 0.45, 0.12), true)
	draw_rect(drag_rect, Color("#cfe39a"), false, 1.5)
