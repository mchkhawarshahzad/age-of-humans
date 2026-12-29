class_name CommandIcons
extends RefCounted

## Code-drawn 64 px icons for the building command buttons and the demolish tool
## (no external art; every icon is original). Cached per id.

const SIZE: int = 64
const GOLD := Color("#e8c868")
const STEEL := Color("#c5ccd6")
const DARK := Color("#2b2118")
const WOOD := Color("#a8743c")
const GREEN := Color("#7cc66a")
const RED := Color("#d85a48")
const SKIN := Color("#e2b48a")

static var _cache: Dictionary = {}


static func make(id: String) -> Texture2D:
	if _cache.has(id):
		return _cache[id] as Texture2D
	var image := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	match id:
		"demolish":
			_hammer(image)
		"assign":
			_person(image, Vector2(26, 34), GREEN)
			_plus(image, Vector2(48, 18), GREEN)
		"unassign":
			_person(image, Vector2(26, 34), RED)
			_minus(image, Vector2(48, 18), RED)
		"repair":
			_wrench(image)
		"upgrade":
			_upgrade(image)
		"train_villager":
			_person(image, Vector2(28, 34), GOLD)
			_plus(image, Vector2(49, 17), GOLD)
		"train_spear":
			_seg(image, Vector2(14, 54), Vector2(50, 10), 3.0, WOOD)
			_poly(image, [Vector2(50, 4), Vector2(56, 14), Vector2(46, 14)], STEEL)
			_person(image, Vector2(24, 40), GOLD, 0.7)
		"train_archer":
			_bow(image)
		"train_ram":
			_poly(image, [Vector2(8, 40), Vector2(8, 30), Vector2(40, 30), Vector2(40, 40)], WOOD)
			_seg(image, Vector2(12, 26), Vector2(56, 26), 5.0, Color("#6a4a2e"))
			_poly(image, [Vector2(54, 20), Vector2(62, 26), Vector2(54, 32)], STEEL)
			_disc(image, Vector2(16, 46), 6.0, DARK)
			_disc(image, Vector2(34, 46), 6.0, DARK)
		"train_catapult":
			_poly(image, [Vector2(8, 44), Vector2(8, 38), Vector2(46, 38), Vector2(46, 44)], WOOD)
			_seg(image, Vector2(24, 40), Vector2(40, 10), 4.0, Color("#6a4a2e"))
			_disc(image, Vector2(42, 9), 6.0, Color("#8a8a8a"))
			_disc(image, Vector2(14, 50), 5.0, DARK)
			_disc(image, Vector2(38, 50), 5.0, DARK)
		"train_horse":
			_poly(image, [Vector2(14, 54), Vector2(18, 30), Vector2(30, 14), Vector2(42, 8), Vector2(50, 16), Vector2(58, 30), Vector2(48, 32), Vector2(44, 26), Vector2(36, 34), Vector2(34, 54)], Color("#c89460"))
			_poly(image, [Vector2(30, 14), Vector2(26, 6), Vector2(36, 10)], Color("#c89460"))
			_disc(image, Vector2(46, 17), 2.0, DARK)
			_poly(image, [Vector2(22, 24), Vector2(32, 14), Vector2(34, 26)], Color("#7a4a28"))
		"ship_fishing_boat", "ship_trade_cog", "ship_transport", "ship_war_galley":
			_ship(image, id)
		"rally":
			_seg(image, Vector2(18, 56), Vector2(18, 8), 3.5, WOOD)
			_poly(image, [Vector2(20, 9), Vector2(54, 18), Vector2(20, 30)], RED)
		"gate":
			_gate(image)
		"garrison":
			_disc(image, Vector2(32, 32), 22.0, Color("#6a5a48"))
			_poly(image, [Vector2(14, 28), Vector2(30, 28), Vector2(30, 20), Vector2(48, 34), Vector2(30, 48), Vector2(30, 40), Vector2(14, 40)], GOLD)
		"recruit":
			_seg(image, Vector2(10, 20), Vector2(54, 20), 4.0, STEEL)
			_seg(image, Vector2(10, 44), Vector2(54, 44), 4.0, STEEL)
			_poly(image, [Vector2(44, 10), Vector2(58, 20), Vector2(44, 30)], GOLD)
			_poly(image, [Vector2(20, 34), Vector2(6, 44), Vector2(20, 54)], GOLD)
		"pause":
			_rect(image, 18, 14, 10, 36, GOLD)
			_rect(image, 36, 14, 10, 36, GOLD)
		"play":
			_poly(image, [Vector2(20, 12), Vector2(52, 32), Vector2(20, 52)], GOLD)
		"fast":
			_poly(image, [Vector2(8, 14), Vector2(32, 32), Vector2(8, 50)], GOLD)
			_poly(image, [Vector2(30, 14), Vector2(54, 32), Vector2(30, 50)], GOLD)
		"faster":
			_poly(image, [Vector2(4, 16), Vector2(24, 32), Vector2(4, 48)], GOLD)
			_poly(image, [Vector2(22, 16), Vector2(42, 32), Vector2(22, 48)], GOLD)
			_poly(image, [Vector2(40, 16), Vector2(60, 32), Vector2(40, 48)], GOLD)
		"gear":
			for i: int in range(8):
				var angle: float = float(i) * TAU / 8.0
				var tip := Vector2(32, 32) + Vector2(cos(angle), sin(angle)) * 24.0
				_seg(image, Vector2(32, 32), tip, 9.0, GOLD)
			_disc(image, Vector2(32, 32), 18.0, GOLD)
			_disc(image, Vector2(32, 32), 8.0, Color(0, 0, 0, 0))
		"shield":
			_poly(image, [Vector2(14, 10), Vector2(50, 10), Vector2(50, 34), Vector2(32, 56), Vector2(14, 34)], GOLD)
			_poly(image, [Vector2(19, 15), Vector2(45, 15), Vector2(45, 33), Vector2(32, 49), Vector2(19, 33)], Color("#2b2118"))
			_seg(image, Vector2(32, 18), Vector2(32, 42), 4.0, GOLD)
			_seg(image, Vector2(23, 26), Vector2(41, 26), 4.0, GOLD)
		"book":
			_rect(image, 10, 12, 44, 40, Color("#7a4a2a"))
			_rect(image, 14, 16, 17, 32, Color("#e8d9b0"))
			_rect(image, 33, 16, 17, 32, Color("#e8d9b0"))
			_rect(image, 31, 12, 2, 40, DARK)
			for i: int in range(4):
				_rect(image, 17, 21 + i * 7, 11, 2, Color("#8a7a5a"))
				_rect(image, 36, 21 + i * 7, 11, 2, Color("#8a7a5a"))
		"coins":
			_disc(image, Vector2(26, 38), 17.0, Color("#b8861f"))
			_disc(image, Vector2(26, 36), 14.0, GOLD)
			_disc(image, Vector2(40, 24), 15.0, Color("#b8861f"))
			_disc(image, Vector2(40, 22), 12.0, Color("#f0cf6a"))
		"help":
			_disc(image, Vector2(32, 32), 24.0, GOLD)
			_disc(image, Vector2(32, 32), 20.0, DARK)
			_seg(image, Vector2(25, 24), Vector2(32, 18), 4.0, GOLD)
			_seg(image, Vector2(32, 18), Vector2(39, 25), 4.0, GOLD)
			_seg(image, Vector2(39, 25), Vector2(32, 34), 4.0, GOLD)
			_seg(image, Vector2(32, 34), Vector2(32, 38), 4.0, GOLD)
			_disc(image, Vector2(32, 46), 3.0, GOLD)
		"heart":
			_disc(image, Vector2(22, 24), 13.0, Color("#d8433a"))
			_disc(image, Vector2(42, 24), 13.0, Color("#d8433a"))
			_poly(image, [Vector2(10, 30), Vector2(54, 30), Vector2(32, 56)], Color("#d8433a"))
			_disc(image, Vector2(19, 20), 4.0, Color("#f08a7e"))
		"eye":
			_poly(image, [Vector2(4, 32), Vector2(32, 14), Vector2(60, 32), Vector2(32, 50)], GOLD)
			_disc(image, Vector2(32, 32), 12.0, DARK)
			_disc(image, Vector2(32, 32), 6.0, GOLD)
		"cat_houses":
			_rect(image, 12, 30, 40, 26, Color("#d9c39a"))
			_rect(image, 12, 30, 40, 3, Color("#b89c6c"))
			_poly(image, [Vector2(6, 32), Vector2(32, 8), Vector2(58, 32)], Color("#b5532f"))
			_poly(image, [Vector2(32, 8), Vector2(58, 32), Vector2(50, 32), Vector2(32, 15)], Color("#8e3d22"))
			_rect(image, 26, 40, 12, 16, Color("#6b4426"))
			_rect(image, 15, 38, 8, 8, Color("#5e8fb0"))
			_rect(image, 42, 38, 8, 8, Color("#5e8fb0"))
			_rect(image, 44, 12, 6, 12, Color("#8a8a86"))
		"cat_farms":
			for stalk: int in range(3):
				var x: float = 18.0 + float(stalk) * 14.0
				_seg(image, Vector2(x, 58), Vector2(x + (float(stalk) - 1.0) * 3.0, 20), 2.5, Color("#9db35a"))
				for k: int in range(5):
					var y: float = 14.0 + float(k) * 7.0
					var tx: float = x + (float(stalk) - 1.0) * 3.0 * (1.0 - (y - 14.0) / 44.0)
					_disc(image, Vector2(tx - 4.0, y + 4.0), 3.2, Color("#e8c24e"))
					_disc(image, Vector2(tx + 4.0, y + 4.0), 3.2, Color("#e8c24e"))
				_disc(image, Vector2(x + (float(stalk) - 1.0) * 3.0, 11.0), 3.4, Color("#e8c24e"))
		"cat_industry":
			for row: int in range(3):
				var count: int = 3 - row if row > 0 else 3
				for k: int in range(count):
					var cx: float = 14.0 + float(k) * 18.0 + (float(row) * 9.0 if row > 0 else 0.0)
					var cy: float = 50.0 - float(row) * 15.0
					_disc(image, Vector2(cx + 4.0, cy), 9.0, Color("#8a5a2c"))
					_disc(image, Vector2(cx + 2.0, cy), 9.0, Color("#c9894a"))
					_disc(image, Vector2(cx, cy), 6.0, Color("#e2b074"))
					_disc(image, Vector2(cx, cy), 2.5, Color("#a8743c"))
		"cat_military":
			_seg(image, Vector2(12, 52), Vector2(50, 10), 5.0, STEEL)
			_seg(image, Vector2(52, 52), Vector2(14, 10), 5.0, STEEL)
			_seg(image, Vector2(8, 44), Vector2(22, 58), 4.0, GOLD)
			_seg(image, Vector2(56, 44), Vector2(42, 58), 4.0, GOLD)
			_seg(image, Vector2(10, 56), Vector2(16, 50), 5.0, Color("#6b4426"))
			_seg(image, Vector2(54, 56), Vector2(48, 50), 5.0, Color("#6b4426"))
		"cat_market":
			_seg(image, Vector2(32, 10), Vector2(32, 54), 3.0, GOLD)
			_rect(image, 20, 52, 24, 5, GOLD)
			_seg(image, Vector2(10, 18), Vector2(54, 18), 3.0, GOLD)
			_disc(image, Vector2(32, 10), 4.0, GOLD)
			for sx: int in [10, 54]:
				_seg(image, Vector2(sx, 18), Vector2(sx - 8, 38), 1.5, Color("#c8b070"))
				_seg(image, Vector2(sx, 18), Vector2(sx + 8, 38), 1.5, Color("#c8b070"))
				_poly(image, [Vector2(sx - 10, 38), Vector2(sx + 10, 38), Vector2(sx + 6, 46), Vector2(sx - 6, 46)], GOLD)
		"cat_other":
			_poly(image, [Vector2(6, 22), Vector2(32, 6), Vector2(58, 22)], Color("#e9dcc0"))
			_rect(image, 8, 22, 48, 5, Color("#cdbd9c"))
			for cx: int in [12, 24, 36, 48]:
				_rect(image, cx, 28, 6, 24, Color("#efe4cc"))
				_rect(image, cx + 4, 28, 2, 24, Color("#cdbd9c"))
			_rect(image, 6, 52, 52, 6, Color("#cdbd9c"))
		"tech_mining":
			_seg(image, Vector2(14, 54), Vector2(46, 16), 5.0, Color("#8a5a2c"))
			_poly(image, [Vector2(8, 22), Vector2(30, 6), Vector2(40, 12), Vector2(22, 24)], STEEL)
			_poly(image, [Vector2(30, 6), Vector2(58, 18), Vector2(52, 26), Vector2(40, 12)], STEEL)
			_seg(image, Vector2(12, 22), Vector2(56, 22), 3.0, STEEL)
		"tech_anchor":
			_seg(image, Vector2(32, 12), Vector2(32, 54), 5.0, GOLD)
			_disc(image, Vector2(32, 12), 6.0, GOLD)
			_disc(image, Vector2(32, 12), 2.5, DARK)
			_seg(image, Vector2(20, 24), Vector2(44, 24), 4.0, GOLD)
			_seg(image, Vector2(10, 40), Vector2(32, 56), 5.0, GOLD)
			_seg(image, Vector2(54, 40), Vector2(32, 56), 5.0, GOLD)
			_seg(image, Vector2(10, 40), Vector2(10, 32), 4.0, GOLD)
			_seg(image, Vector2(54, 40), Vector2(54, 32), 4.0, GOLD)
		"build_menu":
			for gx: int in range(2):
				for gy: int in range(2):
					_rect(image, 10 + gx * 24, 10 + gy * 24, 20, 20, GOLD)
	var texture := ImageTexture.create_from_image(image)
	_cache[id] = texture
	return texture


## Mouse cursor used while the demolish tool is active (hammer on a transparent square).
static func demolish_cursor() -> Texture2D:
	if _cache.has("demolish_cursor"):
		return _cache["demolish_cursor"] as Texture2D
	var image := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	_hammer(image, true)
	var texture := ImageTexture.create_from_image(image)
	_cache["demolish_cursor"] = texture
	return texture


static func _put(image: Image, x: int, y: int, color: Color) -> void:
	if x < 0 or y < 0 or x >= SIZE or y >= SIZE:
		return
	var under: Color = image.get_pixel(x, y)
	image.set_pixel(x, y, under.blend(color) if under.a > 0.0 else color)


static func _rect(image: Image, x: int, y: int, w: int, h: int, color: Color) -> void:
	for py: int in range(y, y + h):
		for px: int in range(x, x + w):
			_put(image, px, py, color)


static func _disc(image: Image, centre: Vector2, radius: float, color: Color) -> void:
	for py: int in range(int(centre.y - radius - 1.0), int(centre.y + radius + 2.0)):
		for px: int in range(int(centre.x - radius - 1.0), int(centre.x + radius + 2.0)):
			var d: float = Vector2(px + 0.5, py + 0.5).distance_to(centre)
			var coverage: float = clampf(radius - d + 0.5, 0.0, 1.0)
			if coverage > 0.0:
				_put(image, px, py, Color(color.r, color.g, color.b, color.a * coverage))


static func _seg(image: Image, a: Vector2, b: Vector2, width: float, color: Color) -> void:
	var low := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(width, width)
	var high := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(width, width)
	var ab: Vector2 = b - a
	var length_sq: float = maxf(0.0001, ab.length_squared())
	for py: int in range(int(low.y), int(high.y) + 1):
		for px: int in range(int(low.x), int(high.x) + 1):
			var p := Vector2(px + 0.5, py + 0.5)
			var t: float = clampf((p - a).dot(ab) / length_sq, 0.0, 1.0)
			var d: float = p.distance_to(a + ab * t)
			var coverage: float = clampf(width * 0.5 - d + 0.5, 0.0, 1.0)
			if coverage > 0.0:
				_put(image, px, py, Color(color.r, color.g, color.b, color.a * coverage))


static func _poly(image: Image, points: Array, color: Color) -> void:
	var polygon := PackedVector2Array()
	for p: Variant in points:
		polygon.append(p as Vector2)
	for py: int in range(SIZE):
		for px: int in range(SIZE):
			if Geometry2D.is_point_in_polygon(Vector2(px + 0.5, py + 0.5), polygon):
				_put(image, px, py, color)


static func _plus(image: Image, c: Vector2, color: Color) -> void:
	_disc(image, c, 11.0, DARK)
	_seg(image, c + Vector2(-6, 0), c + Vector2(6, 0), 3.5, color)
	_seg(image, c + Vector2(0, -6), c + Vector2(0, 6), 3.5, color)


static func _minus(image: Image, c: Vector2, color: Color) -> void:
	_disc(image, c, 11.0, DARK)
	_seg(image, c + Vector2(-6, 0), c + Vector2(6, 0), 3.5, color)


static func _person(image: Image, base: Vector2, color: Color, scale: float = 1.0) -> void:
	_disc(image, base + Vector2(0, -14) * scale, 8.0 * scale, SKIN)
	_poly(image, [
		base + Vector2(-14, 20) * scale, base + Vector2(-10, -3) * scale,
		base + Vector2(10, -3) * scale, base + Vector2(14, 20) * scale,
	], color)


static func _hammer(image: Image, outlined: bool = false) -> void:
	if outlined:
		_seg(image, Vector2(14, 56), Vector2(40, 22), 9.0, DARK)
		_seg(image, Vector2(22, 12), Vector2(54, 28), 16.0, DARK)
	_seg(image, Vector2(14, 56), Vector2(40, 22), 5.0, WOOD)
	_seg(image, Vector2(24, 14), Vector2(52, 28), 13.0, STEEL)
	_seg(image, Vector2(24, 14), Vector2(26, 15), 12.0, Color("#8e97a4"))
	_seg(image, Vector2(30, 12), Vector2(52, 24), 3.0, Color("#eef2f6"))


static func _wrench(image: Image) -> void:
	_seg(image, Vector2(16, 50), Vector2(40, 24), 8.0, STEEL)
	_disc(image, Vector2(44, 20), 11.0, STEEL)
	_poly(image, [Vector2(40, 6), Vector2(50, 18), Vector2(56, 8)], Color(0, 0, 0, 0))
	_disc(image, Vector2(48, 16), 4.0, Color(0, 0, 0, 0))
	_disc(image, Vector2(16, 50), 4.5, Color("#8e97a4"))


static func _upgrade(image: Image) -> void:
	_poly(image, [Vector2(32, 6), Vector2(54, 30), Vector2(40, 30), Vector2(40, 52), Vector2(24, 52), Vector2(24, 30), Vector2(10, 30)], GREEN)
	_seg(image, Vector2(14, 58), Vector2(50, 58), 4.0, GOLD)


## A little ship in profile: hull, mast and sail; each kind differs (a net, two sails, a ram, a shield row).
static func _ship(image: Image, id: String) -> void:
	_poly(image, [Vector2(8, 38), Vector2(56, 38), Vector2(48, 52), Vector2(16, 52)], WOOD)
	_rect(image, 8, 36, 48, 3, Color("#7a5430"))
	match id:
		"ship_fishing_boat":
			_seg(image, Vector2(32, 38), Vector2(32, 18), 2.5, DARK)
			_poly(image, [Vector2(32, 18), Vector2(46, 36), Vector2(32, 36)], Color("#e8e0c8"))
			for k: int in range(4):
				_seg(image, Vector2(12 + k * 4, 14), Vector2(12 + k * 4, 28), 1.5, Color("#9fc4d8"))
			_seg(image, Vector2(12, 14), Vector2(24, 14), 1.5, Color("#9fc4d8"))
		"ship_trade_cog":
			_seg(image, Vector2(32, 38), Vector2(32, 8), 3.0, DARK)
			_poly(image, [Vector2(32, 10), Vector2(52, 34), Vector2(32, 34)], Color("#e8e0c8"))
			_poly(image, [Vector2(30, 14), Vector2(14, 34), Vector2(30, 34)], Color("#d8cfb0"))
			_disc(image, Vector2(52, 12), 5.0, GOLD)
		"ship_transport":
			_seg(image, Vector2(32, 38), Vector2(32, 14), 3.0, DARK)
			_poly(image, [Vector2(32, 14), Vector2(50, 36), Vector2(32, 36)], Color("#e8e0c8"))
			for k: int in range(3):
				_person(image, Vector2(14 + k * 9, 30), GOLD, 0.35)
		_:
			_seg(image, Vector2(32, 38), Vector2(32, 12), 3.0, DARK)
			_poly(image, [Vector2(32, 12), Vector2(48, 34), Vector2(32, 34)], RED)
			_poly(image, [Vector2(56, 36), Vector2(62, 42), Vector2(56, 46)], STEEL)
			for k: int in range(4):
				_disc(image, Vector2(16 + k * 9, 44), 3.0, GOLD)


static func _bow(image: Image) -> void:
	for i: int in range(20):
		var a0: float = lerpf(-1.2, 1.2, float(i) / 20.0)
		var a1: float = lerpf(-1.2, 1.2, float(i + 1) / 20.0)
		_seg(image, Vector2(22, 32) + Vector2(cos(a0), sin(a0)) * 24.0, Vector2(22, 32) + Vector2(cos(a1), sin(a1)) * 24.0, 4.0, WOOD)
	_seg(image, Vector2(31, 10), Vector2(31, 54), 1.5, STEEL)
	_seg(image, Vector2(31, 32), Vector2(58, 32), 3.0, Color("#d9c9a0"))
	_poly(image, [Vector2(60, 32), Vector2(52, 27), Vector2(52, 37)], STEEL)


static func _gate(image: Image) -> void:
	_rect(image, 8, 14, 12, 44, Color("#8a8f98"))
	_rect(image, 44, 14, 12, 44, Color("#8a8f98"))
	_rect(image, 8, 8, 48, 8, Color("#6e737b"))
	for x: int in [24, 31, 38]:
		_rect(image, x, 18, 4, 40, WOOD)
	_rect(image, 22, 28, 22, 4, WOOD)
