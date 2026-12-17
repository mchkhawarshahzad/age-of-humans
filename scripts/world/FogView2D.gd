class_name FogView2D
extends Node2D
## Draws the fog-of-war texture over the whole 2D map.

var fog: FogOfWar = null
var world_size: Vector2 = Vector2(4096.0, 4096.0)
var _seen_revision: int = -1


func _ready() -> void:
	z_index = 80


func _process(_delta: float) -> void:
	if fog != null and fog.revision != _seen_revision:
		_seen_revision = fog.revision
		queue_redraw()


func _draw() -> void:
	if fog == null or fog.texture == null or not fog.enabled:
		return
	draw_texture_rect(fog.texture, Rect2(Vector2.ZERO, world_size), false)
