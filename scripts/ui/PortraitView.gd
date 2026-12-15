class_name PortraitView
extends Control

## Procedural bust of the selected villager (or a group marker), tinted by
## profession. Purely visual: it holds no simulation state.

var profession_id: String = ""
var health: float = 100.0
var group_count: int = 0
var has_subject: bool = false


func _init() -> void:
	name = "Portrait"
	custom_minimum_size = Vector2(44, 44)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


static func coat_color(id: String) -> Color:
	match id:
		"woodcutter":
			return Color("#5c7f4d")
		"builder":
			return Color("#a4763f")
		"farmer":
			return Color("#b59a54")
		"soldier":
			return Color("#8c4b45")
		_:
			return Color("#6b7892")


func show_villager(id: String, current_health: float) -> void:
	profession_id = id
	health = current_health
	group_count = 0
	has_subject = true
	queue_redraw()


func show_group(count: int, average_health: float) -> void:
	profession_id = ""
	health = average_health
	group_count = count
	has_subject = count > 0
	queue_redraw()


func clear_subject() -> void:
	has_subject = false
	group_count = 0
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#1c1813"))
	draw_rect(Rect2(Vector2.ZERO, size), ThemeFactory.BORDER, false, 2.0)
	if not has_subject:
		# Dim silhouette so the frame never looks broken.
		var dim: Color = ThemeFactory.BORDER.darkened(0.55)
		draw_circle(Vector2(size.x * 0.5, size.y * 0.4), size.x * 0.2, dim)
		draw_rect(Rect2(size.x * 0.22, size.y * 0.62, size.x * 0.56, size.y * 0.3), dim)
		return
	var w: float = size.x
	var h: float = size.y
	var k: float = size.x / 44.0
	var portrait_art: Texture2D = CharacterSprites.portrait(profession_id) if group_count <= 1 else null
	if portrait_art != null:
		draw_texture_rect(portrait_art, Rect2(Vector2(2, 2), size - Vector2(4, 4)), false)
		if health < 35.0:
			draw_circle(Vector2(w - 7.0 * k, 7.0 * k), 3.0 * k, ThemeFactory.DANGER)
		return
	var coat: Color = coat_color(profession_id)
	if group_count > 1:
		coat = Color("#6b7892")
		for offset: float in [-9.0 * k, 9.0 * k]:
			_draw_bust(Vector2(w * 0.5 + offset, h * 0.62), 0.7, coat.darkened(0.25))
		_draw_bust(Vector2(w * 0.5, h * 0.7), 0.85, coat)
	else:
		_draw_bust(Vector2(w * 0.5, h * 0.72), 1.0, coat)
	if health < 35.0:
		draw_circle(Vector2(w - 7.0 * k, 7.0 * k), 3.0 * k, ThemeFactory.DANGER)


func _draw_bust(base: Vector2, scale_factor: float, coat: Color) -> void:
	# Shapes are authored for a 44 px frame; scale them to the actual size.
	var s: float = scale_factor * size.x / 44.0
	draw_rect(Rect2(base + Vector2(-13, -2) * s, Vector2(26, 16) * s), coat.darkened(0.3))
	draw_rect(Rect2(base + Vector2(-11, -2) * s, Vector2(22, 14) * s), coat)
	draw_circle(base + Vector2(0, -12) * s, 9.0 * s, Color("#d9b08a"))
	# Hood / cap.
	draw_arc(base + Vector2(0, -13) * s, 10.0 * s, PI, TAU, 16, Color("#5b4630"), 5.0 * s)
	draw_circle(base + Vector2(-3, -12) * s, 1.1 * s, Color("#2a231b"))
	draw_circle(base + Vector2(3, -12) * s, 1.1 * s, Color("#2a231b"))
