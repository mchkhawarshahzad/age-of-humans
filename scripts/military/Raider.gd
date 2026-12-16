class_name Raider
extends Node2D

## Presentation of one hostile raider. MilitarySystem owns all state changes;
## the node only draws itself. It counter-rotates with the camera like villagers.

var id: int = -1
var health: float = 60.0
var max_health: float = 60.0
## "raider" (human) or "wolf" (winter pack animal).
var kind: String = "raider"


var _walk := WalkCycle.new()


func _process(_delta: float) -> void:
	if _walk.update(global_position, rotation):
		queue_redraw()


func set_camera_rotation(radians: float) -> void:
	rotation = radians
	queue_redraw()


func take_damage(amount: float) -> void:
	health = clampf(health - maxf(0.0, amount), 0.0, max_health)
	queue_redraw()


func is_dead() -> bool:
	return health <= 0.0


func _draw_wolf() -> void:
	draw_circle(Vector2(1.5, 5.0), 9.0, Color(0.05, 0.05, 0.05, 0.35))
	_walk.apply(self)
	draw_rect(Rect2(-9.0, -3.0, 16.0, 8.0), Color("#5d5f66"))
	draw_rect(Rect2(6.0, -6.0, 7.0, 6.0), Color("#6d7078"))
	draw_rect(Rect2(11.0, -4.0, 4.0, 2.5), Color("#3b3d42"))
	draw_rect(Rect2(-12.0, -2.0, 4.0, 2.0), Color("#4b4d54"))
	draw_rect(Rect2(-7.0, 4.0, 2.5, 5.0), Color("#44464c"))
	draw_rect(Rect2(3.0, 4.0, 2.5, 5.0), Color("#44464c"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if health < max_health:
		draw_rect(Rect2(-8.0, -14.0, 16.0, 3.0), Color("#2a1210"))
		draw_rect(Rect2(-8.0, -14.0, 16.0 * (health / maxf(1.0, max_health)), 3.0), Color("#d9534f"))


func _draw_fort() -> void:
	draw_rect(Rect2(-60.0, -34.0, 120.0, 80.0), Color(0.05, 0.05, 0.05, 0.3))
	draw_rect(Rect2(-56.0, -44.0, 112.0, 76.0), Color("#6b625a"))
	draw_rect(Rect2(-56.0, -44.0, 112.0, 10.0), Color("#8a8076"))
	for tower_x: float in [-62.0, 44.0]:
		draw_rect(Rect2(tower_x, -66.0, 18.0, 62.0), Color("#7a7066"))
		draw_rect(Rect2(tower_x - 2.0, -70.0, 22.0, 8.0), Color("#5a524a"))
	draw_rect(Rect2(-14.0, -22.0, 28.0, 54.0), Color("#3a2a20"))
	draw_rect(Rect2(-1.0, -110.0, 2.0, 44.0), Color("#3a2a20"))
	draw_rect(Rect2(1.0, -110.0, 24.0, 14.0), Color("#a02a24"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_rect(Rect2(-50.0, -120.0, 100.0, 7.0), Color("#2a1210"))
	draw_rect(Rect2(-50.0, -120.0, 100.0 * (health / maxf(1.0, max_health)), 7.0), Color("#d9534f"))


func _draw() -> void:
	if kind == "fort":
		_draw_fort()
		return
	if kind == "wolf":
		_draw_wolf()
		return
	draw_circle(Vector2(1.5, 5.0), 8.0, Color(0.05, 0.05, 0.05, 0.35))
	var art: Texture2D = CharacterSprites.sprite("raider")
	_walk.apply(self)
	if art != null:
		draw_texture_rect(art, Rect2(-20.0, -34.0, 40.0, 44.0), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if health < max_health:
			draw_rect(Rect2(-8.0, -40.0, 16.0, 3.0), Color("#2a1210"))
			draw_rect(Rect2(-8.0, -40.0, 16.0 * (health / maxf(1.0, max_health)), 3.0), Color("#d9534f"))
		return
	# Dark red tunic, iron cap and an axe, readable against grass at default zoom.
	draw_rect(Rect2(-5.5, -1.5, 11.0, 9.0), Color("#3a1d1b"))
	draw_rect(Rect2(-4.5, -1.5, 9.0, 7.5), Color("#7a2b25"))
	draw_rect(Rect2(-5.0, 3.5, 10.0, 1.5), Color("#2b2320"))
	draw_rect(Rect2(-4.5, 6.0 + _walk.foot(-1), 3.5, 3.0), Color("#2b2320"))
	draw_rect(Rect2(1.0, 6.0 + _walk.foot(1), 3.5, 3.0), Color("#2b2320"))
	draw_circle(Vector2(0.0, -6.0), 4.5, Color("#c79a78"))
	draw_rect(Rect2(-4.5, -10.5, 9.0, 4.0), Color("#4a4d52"))
	draw_line(Vector2(7.0, -8.0), Vector2(7.0, 8.0), Color("#6b4a2e"), 2.0)
	draw_rect(Rect2(7.0, -9.0, 5.0, 5.0), Color("#b8bcc2"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if health < max_health:
		var width: float = 16.0
		draw_rect(Rect2(-width * 0.5, -17.0, width, 3.0), Color("#2a1210"))
		draw_rect(
			Rect2(-width * 0.5, -17.0, width * (health / maxf(1.0, max_health)), 3.0),
			Color("#d9534f")
		)
