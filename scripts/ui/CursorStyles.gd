class_name CursorStyles
extends RefCounted

## Mouse cursors drawn in code (no image files): the normal arrow, a sword or a spear.

const STYLES: Array[String] = ["default", "pointer", "sword", "spear"]
const LABELS: Dictionary = {"default": "Default arrow", "pointer": "Classic pointer", "sword": "Sword", "spear": "Spear"}
const PREFERENCE: String = "cursor_style"
const SIZE: int = 32
static var _cache: Dictionary = {}


static func current() -> String:
	var value: Variant = GameSettings.preferences.get_value(PREFERENCE, "default")
	return String(value) if STYLES.has(String(value)) else "default"


## Puts the chosen cursor in place (the system arrow for "default").
static func apply(style: String = "") -> void:
	var chosen: String = current() if style.is_empty() else style
	if chosen == "default":
		Input.set_custom_mouse_cursor(null, Input.CURSOR_ARROW)
		return
	Input.set_custom_mouse_cursor(texture(chosen), Input.CURSOR_ARROW, Vector2(2, 2))


static func texture(style: String) -> Texture2D:
	if _cache.has(style):
		return _cache[style] as Texture2D
	var image := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	match style:
		"sword":
			_draw_sword(image)
		"spear":
			_draw_spear(image)
		_:
			_draw_pointer(image)
	var result := ImageTexture.create_from_image(image)
	_cache[style] = result
	return result


static func _disc(image: Image, centre: Vector2, radius: float, colour: Color) -> void:
	for y: int in range(maxi(0, int(centre.y - radius) - 1), mini(SIZE, int(centre.y + radius) + 2)):
		for x: int in range(maxi(0, int(centre.x - radius) - 1), mini(SIZE, int(centre.x + radius) + 2)):
			if Vector2(x + 0.5, y + 0.5).distance_to(centre) <= radius:
				image.set_pixel(x, y, colour)


static func _line(image: Image, from: Vector2, to: Vector2, radius: float, colour: Color) -> void:
	var steps: int = int(from.distance_to(to) * 2.0) + 1
	for i: int in range(steps + 1):
		_disc(image, from.lerp(to, float(i) / float(steps)), radius, colour)


static func _draw_sword(image: Image) -> void:
	var outline := Color("#1b1712")
	var tip := Vector2(3, 3)
	var guard := Vector2(20, 20)
	_line(image, tip, guard, 2.4, outline)
	_line(image, guard + Vector2(-5, 5), guard + Vector2(5, -5), 2.2, outline)
	_line(image, guard, Vector2(28, 28), 2.2, outline)
	_line(image, tip + Vector2(0.5, 0.5), guard, 1.4, Color("#d8dde2"))
	_line(image, guard + Vector2(-4, 4), guard + Vector2(4, -4), 1.1, Color("#d4b04a"))
	_line(image, guard + Vector2(1, 1), Vector2(27, 27), 1.1, Color("#7a4c28"))
	_disc(image, Vector2(28.5, 28.5), 1.8, Color("#d4b04a"))


static func _draw_spear(image: Image) -> void:
	var outline := Color("#1b1712")
	_line(image, Vector2(9, 9), Vector2(29, 29), 2.0, outline)
	_line(image, Vector2(10, 10), Vector2(28, 28), 1.0, Color("#8a5c32"))
	var head: PackedVector2Array = PackedVector2Array([Vector2(1.5, 1.5), Vector2(12, 5), Vector2(14, 14), Vector2(5, 12)])
	for y: int in range(SIZE):
		for x: int in range(SIZE):
			if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), head):
				image.set_pixel(x, y, Color("#d8dde2"))
	for i: int in range(head.size()):
		_line(image, head[i], head[(i + 1) % head.size()], 0.7, outline)


static func _draw_pointer(image: Image) -> void:
	var arrow: PackedVector2Array = PackedVector2Array([
		Vector2(2, 2), Vector2(2, 22), Vector2(8, 17), Vector2(12, 27), Vector2(16, 25), Vector2(12, 16), Vector2(20, 16),
	])
	for y: int in range(SIZE):
		for x: int in range(SIZE):
			if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), arrow):
				image.set_pixel(x, y, Color("#f4efe0"))
	for i: int in range(arrow.size()):
		_line(image, arrow[i], arrow[(i + 1) % arrow.size()], 0.9, Color("#1b1712"))
