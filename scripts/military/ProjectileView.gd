class_name ProjectileView
extends Node2D

## Draws flying arrows in the flat 2D view.

var projectiles: ProjectileSystem = null


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if projectiles == null:
		return
	for arrow: Dictionary in projectiles.arrows:
		var pos: Vector2 = arrow["pos"]
		var heading: Vector2 = (Vector2(arrow["target"]) - pos).normalized()
		draw_line(pos - heading * 12.0, pos + heading * 4.0, Color("#e8d9a0"), 2.0)
		draw_line(pos + heading * 4.0, pos + heading * 1.0 + heading.orthogonal() * 2.5, Color("#c9c9c9"), 2.0)
