class_name BuildingIcons
extends RefCounted

## Small code-drawn build-menu icons for buildings that ship no PNG art.

const SIZE: int = 48

static var _cache: Dictionary = {}


static func has_icon(definition_id: String) -> bool:
	return ["farm", "wall", "mill", "granary", "barracks", "sheep_pen", "orchard", "gold_mine", "tower", "gate", "fishing_hut", "well", "road", "bridge"].has(definition_id)


static func make(definition_id: String) -> Texture2D:
	if not has_icon(definition_id):
		return null
	if _cache.has(definition_id):
		return _cache[definition_id] as Texture2D
	var image := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	match definition_id:
		"farm":
			_farm(image)
		"wall":
			_wall(image)
		"mill":
			_mill(image)
		"granary":
			_granary(image)
		"barracks":
			_barracks(image)
		"sheep_pen":
			_sheep_pen(image)
		"orchard":
			_orchard(image)
		"fishing_hut":
			_fishing_hut(image)
		"well":
			_well(image)
		"road":
			_road(image)
		"bridge":
			_bridge(image)
		"gold_mine":
			_gold_mine(image)
		"tower":
			_tower(image)
		"gate":
			_gate(image)
	var texture := ImageTexture.create_from_image(image)
	_cache[definition_id] = texture
	return texture


static func _rect(image: Image, x: int, y: int, w: int, h: int, color: Color) -> void:
	image.fill_rect(Rect2i(x, y, w, h), color)


static func _line(image: Image, from: Vector2i, to: Vector2i, color: Color) -> void:
	var steps: int = maxi(absi(to.x - from.x), absi(to.y - from.y))
	for i: int in range(steps + 1):
		var t: float = float(i) / float(maxi(1, steps))
		var p := Vector2i(roundi(lerpf(from.x, to.x, t)), roundi(lerpf(from.y, to.y, t)))
		if p.x >= 0 and p.y >= 0 and p.x < SIZE and p.y < SIZE:
			image.set_pixelv(p, color)


static func _sheep_pen(image: Image) -> void:
	_rect(image, 4, 10, 40, 32, Color("#587a38"))
	_rect(image, 4, 10, 40, 2, Color("#8a6a3c"))
	_rect(image, 4, 40, 40, 2, Color("#8a6a3c"))
	_rect(image, 4, 10, 2, 32, Color("#8a6a3c"))
	_rect(image, 42, 10, 2, 32, Color("#8a6a3c"))
	for p: Vector2i in [Vector2i(14, 22), Vector2i(30, 18), Vector2i(26, 32)]:
		_rect(image, p.x, p.y, 10, 7, Color("#f1ede0"))
		_rect(image, p.x + 8, p.y + 1, 4, 4, Color("#3a2f2a"))


static func _fishing_hut(image: Image) -> void:
	_rect(image, 2, 26, 44, 20, Color("#2f6a8a"))
	_rect(image, 4, 30, 14, 2, Color("#6fa6c0"))
	_rect(image, 10, 14, 20, 14, Color("#9c7a52"))
	_rect(image, 8, 8, 24, 7, Color("#c9ad68"))
	_rect(image, 16, 20, 5, 8, Color("#4a3320"))
	_rect(image, 28, 34, 16, 5, Color("#6e4a2a"))
	_rect(image, 33, 28, 2, 8, Color("#d8cfa8"))


static func _well(image: Image) -> void:
	_rect(image, 4, 40, 40, 4, Color("#547a38"))
	_rect(image, 12, 28, 24, 14, Color("#9b968c"))
	_rect(image, 14, 28, 20, 4, Color("#2f6f96"))
	_rect(image, 12, 12, 3, 18, Color("#6a4a2a"))
	_rect(image, 33, 12, 3, 18, Color("#6a4a2a"))
	_rect(image, 8, 8, 32, 6, Color("#7a4a2e"))
	_rect(image, 22, 14, 2, 10, Color("#d8cfa8"))
	_rect(image, 20, 22, 6, 5, Color("#8a6a42"))


static func _road(image: Image) -> void:
	_rect(image, 4, 4, 40, 40, Color("#547a38"))
	_rect(image, 14, 2, 20, 44, Color("#8a8070"))
	var tones: Array[Color] = [Color("#a09787"), Color("#8f8678"), Color("#b0a894")]
	for row: int in range(6):
		for col: int in range(2):
			_rect(image, 16 + col * 9 + (row % 2) * 3, 4 + row * 7, 7, 5, tones[(row + col) % 3])


static func _bridge(image: Image) -> void:
	_rect(image, 2, 2, 44, 44, Color("#2f6f96"))
	_rect(image, 2, 2, 8, 44, Color("#547a38"))
	_rect(image, 38, 2, 8, 44, Color("#547a38"))
	_rect(image, 8, 14, 32, 20, Color("#8a6b44"))
	for i: int in range(5):
		_rect(image, 10 + i * 6, 14, 2, 20, Color("#6e4a2a"))
	_rect(image, 8, 12, 32, 3, Color("#5a3d22"))
	_rect(image, 8, 33, 32, 3, Color("#5a3d22"))


static func _orchard(image: Image) -> void:
	_rect(image, 4, 10, 40, 32, Color("#547a38"))
	for p: Vector2i in [Vector2i(8, 14), Vector2i(26, 14), Vector2i(8, 28), Vector2i(26, 28)]:
		_rect(image, p.x + 6, p.y + 8, 3, 6, Color("#5a3d22"))
		_rect(image, p.x, p.y, 15, 10, Color("#2f6b2a"))
		_rect(image, p.x + 3, p.y + 3, 2, 2, Color("#c8322a"))
		_rect(image, p.x + 10, p.y + 5, 2, 2, Color("#c8322a"))


static func _gold_mine(image: Image) -> void:
	_rect(image, 4, 14, 40, 28, Color("#6b6a62"))
	_rect(image, 12, 22, 24, 20, Color("#1d1a16"))
	_rect(image, 10, 20, 28, 3, Color("#8a6a3c"))
	for p: Vector2i in [Vector2i(6, 16), Vector2i(36, 18), Vector2i(20, 34), Vector2i(28, 28)]:
		_rect(image, p.x, p.y, 4, 4, Color("#f0c63a"))


static func _farm(image: Image) -> void:
	_rect(image, 4, 10, 40, 32, Color("#5c4126"))
	for row: int in range(5):
		var color: Color = Color("#d9b84e") if row % 2 == 0 else Color("#8fb04a")
		_rect(image, 6, 12 + row * 6, 36, 4, color)
	_rect(image, 4, 10, 40, 1, Color("#7a5a38"))
	_rect(image, 4, 41, 40, 1, Color("#3a2a18"))


static func _tower(image: Image) -> void:
	_rect(image, 14, 12, 20, 32, Color("#3d3a33"))
	_rect(image, 15, 13, 18, 30, Color("#9a958a"))
	_rect(image, 11, 8, 26, 6, Color("#3d3a33"))
	for x: int in range(11, 37, 6):
		_rect(image, x, 3, 4, 6, Color("#b3ad9f"))
	_rect(image, 22, 20, 4, 9, Color("#1c1813"))
	_rect(image, 21, 36, 6, 8, Color("#3a2c20"))
	for y: int in range(17, 43, 7):
		_rect(image, 15, y, 18, 1, Color("#6f6a5c"))


static func _gate(image: Image) -> void:
	_rect(image, 4, 10, 10, 34, Color("#4b473c"))
	_rect(image, 5, 11, 8, 32, Color("#a29b88"))
	_rect(image, 34, 10, 10, 34, Color("#4b473c"))
	_rect(image, 35, 11, 8, 32, Color("#a29b88"))
	_rect(image, 14, 16, 20, 28, Color("#3a2c20"))
	_rect(image, 15, 17, 18, 27, Color("#7a5632"))
	for x: int in range(19, 33, 5):
		_rect(image, x, 17, 1, 27, Color("#3a2c20"))
	_rect(image, 14, 22, 20, 2, Color("#2a2018"))
	_rect(image, 14, 34, 20, 2, Color("#2a2018"))


static func _wall(image: Image) -> void:
	_rect(image, 4, 18, 40, 20, Color("#4b473c"))
	_rect(image, 5, 19, 38, 18, Color("#a29b88"))
	for x: int in range(4, 44, 10):
		_rect(image, x, 12, 6, 7, Color("#a29b88"))
		_rect(image, x, 12, 6, 1, Color("#4b473c"))
	for x: int in range(10, 44, 10):
		_rect(image, x, 19, 1, 18, Color("#6f6a5c"))


static func _mill(image: Image) -> void:
	_rect(image, 17, 20, 14, 24, Color("#4b473c"))
	_rect(image, 18, 21, 12, 22, Color("#b3aa91"))
	_rect(image, 15, 16, 18, 6, Color("#8d5e45"))
	var hub := Vector2i(24, 18)
	for tip: Vector2i in [Vector2i(6, 2), Vector2i(42, 2), Vector2i(6, 34), Vector2i(42, 34)]:
		_line(image, hub, tip, Color("#6b4a2e"))
		_line(image, hub + Vector2i(1, 0), tip + Vector2i(1, 0), Color("#e3d7b3"))
	_rect(image, 23, 17, 3, 3, Color("#3a2c20"))


static func _granary(image: Image) -> void:
	_rect(image, 6, 22, 36, 20, Color("#3a2c20"))
	_rect(image, 7, 23, 34, 18, Color("#a07a4a"))
	for x: int in range(10, 40, 6):
		_rect(image, x, 23, 1, 18, Color("#7a5a38"))
	for i: int in range(12):
		_rect(image, 4 + i, 10 + i, 40 - i * 2, 1, Color("#8d5e45") if i % 2 == 0 else Color("#6e4631"))
	_rect(image, 20, 30, 8, 12, Color("#3a2c20"))


static func _barracks(image: Image) -> void:
	_rect(image, 5, 22, 38, 20, Color("#2f2a26"))
	_rect(image, 6, 23, 36, 18, Color("#8f8a7c"))
	for i: int in range(11):
		_rect(image, 4 + i, 10 + i, 40 - i * 2, 1, Color("#9c4a42") if i % 2 == 0 else Color("#7a3730"))
	_rect(image, 20, 30, 8, 12, Color("#3a2c20"))
	_line(image, Vector2i(36, 40), Vector2i(31, 28), Color("#6b4a2e"))
	_line(image, Vector2i(31, 40), Vector2i(36, 28), Color("#6b4a2e"))
