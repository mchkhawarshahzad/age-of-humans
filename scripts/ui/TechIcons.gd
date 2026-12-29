class_name TechIcons
extends RefCounted
## Code-drawn 64 px icons for every technology, the diplomacy actions and the market buttons. Same
## drawing helpers and palette as `CommandIcons`; everything is original. Cached per id.

const SIZE: int = 64
const GOLD := Color("#e8c868")
const STEEL := Color("#c5ccd6")
const DARK := Color("#2b2118")
const WOOD := Color("#a8743c")
const GREEN := Color("#7cc66a")
const RED := Color("#d85a48")
const BLUE := Color("#5e9bd0")
const PARCH := Color("#e8dcb8")
const WHEAT := Color("#e8c24e")

const TECHS: Array[String] = [
	"crop_rotation", "plough", "scythes", "irrigation", "husbandry", "sharp_axes", "two_man_saw", "forestry",
	"miner_picks", "iron_tools", "quarry_wedges", "deep_shafts", "archery", "padded_armor", "drill",
	"fortification", "steel_weapons", "longbows", "plate_armor", "builders_guild", "masonry",
	"reinforced_gates", "lime_mortar", "storehouses", "trade_agreements", "vaults", "merchant_guild",
	"fishing_nets", "fishing_fleet", "harbour_trade", "deep_sea_nets", "education", "public_administration",
	"healthcare", "population_development", "royal_administration",
]
const ACTIONS: Array[String] = ["gift", "ceasefire", "peace", "alliance", "tribute", "war", "incite", "buy", "sell"]

static var _cache: Dictionary = {}


static func has_icon(id: String) -> bool:
	return TECHS.has(id) or ACTIONS.has(id)


## `id` is a technology id or one of `ACTIONS`.
static func make(id: String) -> Texture2D:
	if _cache.has(id):
		return _cache[id] as Texture2D
	var texture := ImageTexture.create_from_image(image_for(id))
	_cache[id] = texture
	return texture


static func image_for(id: String) -> Image:
	var image := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	_draw(image, id)
	return image


static func _draw(im: Image, id: String) -> void:
	match id:
		# --- agriculture ---
		"crop_rotation":
			_wheat(im, Vector2(32, 54), 0.8)
			_cycle(im, Vector2(32, 32), 24.0, GREEN)
		"plough":
			_seg(im, Vector2(8, 22), Vector2(46, 40), 5.0, WOOD)
			_seg(im, Vector2(40, 30), Vector2(58, 14), 4.0, WOOD)
			_poly(im, [Vector2(30, 36), Vector2(50, 46), Vector2(34, 56)], STEEL)
			_disc(im, Vector2(14, 34), 8.0, Color("#6b4426"))
			_disc(im, Vector2(14, 34), 3.0, STEEL)
		"scythes":
			_seg(im, Vector2(18, 58), Vector2(40, 8), 4.0, WOOD)
			for i: int in range(14):
				var a0: float = lerpf(-0.2, 1.5, float(i) / 14.0)
				var a1: float = lerpf(-0.2, 1.5, float(i + 1) / 14.0)
				_seg(im, Vector2(18, 20) + Vector2(sin(a0), -cos(a0)) * 30.0 + Vector2(0, 14), Vector2(18, 20) + Vector2(sin(a1), -cos(a1)) * 30.0 + Vector2(0, 14), 4.0 - float(i) * 0.15, STEEL)
			_wheat(im, Vector2(50, 60), 0.45)
		"irrigation":
			for k: int in range(3):
				var x: float = 16.0 + float(k) * 16.0
				_poly(im, [Vector2(x, 6 + k * 3), Vector2(x - 6, 20 + k * 3), Vector2(x + 6, 20 + k * 3)], BLUE)
				_disc(im, Vector2(x, 21 + k * 3), 6.0, BLUE)
			for row: int in range(2):
				_wave(im, 44.0 + float(row) * 9.0, BLUE)
		"husbandry":
			for p: Vector2 in [Vector2(24, 30), Vector2(34, 26), Vector2(44, 30), Vector2(30, 36), Vector2(40, 36)]:
				_disc(im, p, 9.0, Color("#f1ede0"))
			_disc(im, Vector2(52, 32), 6.0, DARK)
			for lx: int in [22, 30, 40, 46]:
				_seg(im, Vector2(lx, 40), Vector2(lx, 54), 3.0, DARK)
		# --- woodworking ---
		"sharp_axes":
			_seg(im, Vector2(14, 58), Vector2(44, 14), 5.0, WOOD)
			_poly(im, [Vector2(34, 8), Vector2(58, 14), Vector2(56, 32), Vector2(42, 28)], STEEL)
			_seg(im, Vector2(44, 12), Vector2(56, 28), 2.5, Color("#f4f8fb"))
			_star(im, Vector2(54, 8), 5.0)
		"two_man_saw":
			_poly(im, [Vector2(4, 30), Vector2(60, 24), Vector2(60, 36), Vector2(4, 40)], STEEL)
			for k: int in range(10):
				var x: float = 6.0 + float(k) * 5.4
				_poly(im, [Vector2(x, 40 - float(k) * 0.2), Vector2(x + 5.0, 39 - float(k) * 0.2), Vector2(x + 2.5, 46 - float(k) * 0.2)], STEEL)
			_seg(im, Vector2(6, 22), Vector2(6, 46), 5.0, WOOD)
			_seg(im, Vector2(58, 16), Vector2(58, 42), 5.0, WOOD)
		"forestry":
			_rect(im, 28, 40, 8, 18, Color("#6b4426"))
			for k: int in range(3):
				var y: float = 8.0 + float(k) * 12.0
				_poly(im, [Vector2(32, y), Vector2(14 + k * -3, y + 22), Vector2(50 + k * 3, y + 22)], Color("#4e9a4a").darkened(0.1 * float(2 - k)))
		# --- mining ---
		"miner_picks":
			CommandIcons.make("tech_mining")  # keep the shared cache warm
			_pick(im)
			_star(im, Vector2(52, 50), 6.0)
		"iron_tools":
			_poly(im, [Vector2(10, 38), Vector2(54, 38), Vector2(46, 46), Vector2(40, 46), Vector2(44, 56), Vector2(20, 56), Vector2(24, 46), Vector2(18, 46)], Color("#6e737b"))
			_poly(im, [Vector2(10, 38), Vector2(54, 38), Vector2(60, 32), Vector2(14, 32)], STEEL)
			_seg(im, Vector2(34, 22), Vector2(50, 6), 4.0, WOOD)
			_poly(im, [Vector2(24, 8), Vector2(40, 14), Vector2(36, 24), Vector2(20, 18)], STEEL)
		"quarry_wedges":
			_poly(im, [Vector2(8, 46), Vector2(16, 24), Vector2(44, 20), Vector2(56, 40), Vector2(48, 56), Vector2(14, 56)], Color("#9a968c"))
			_poly(im, [Vector2(16, 24), Vector2(44, 20), Vector2(40, 30), Vector2(20, 34)], Color("#b8b4aa"))
			_poly(im, [Vector2(30, 10), Vector2(38, 10), Vector2(36, 32), Vector2(32, 32)], STEEL)
			_seg(im, Vector2(34, 10), Vector2(34, 32), 1.5, Color("#f4f8fb"))
		"deep_shafts":
			_rect(im, 14, 12, 36, 46, DARK)
			_rect(im, 10, 8, 6, 52, WOOD)
			_rect(im, 48, 8, 6, 52, WOOD)
			_rect(im, 10, 8, 44, 6, Color("#6b4426"))
			for k: int in range(5):
				_seg(im, Vector2(24, 18 + k * 8), Vector2(40, 18 + k * 8), 2.5, WOOD)
			_poly(im, [Vector2(32, 60), Vector2(26, 50), Vector2(38, 50)], GOLD)
		# --- military ---
		"archery":
			CommandIcons._bow(im)
		"padded_armor":
			_poly(im, [Vector2(20, 8), Vector2(44, 8), Vector2(58, 20), Vector2(50, 30), Vector2(46, 26), Vector2(46, 58), Vector2(18, 58), Vector2(18, 26), Vector2(14, 30), Vector2(6, 20)], Color("#d8c08a"))
			for k: int in range(4):
				_seg(im, Vector2(18, 20 + k * 10), Vector2(46, 20 + k * 10), 1.5, Color("#a8905c"))
			_seg(im, Vector2(32, 12), Vector2(32, 58), 1.5, Color("#a8905c"))
		"drill":
			for k: int in range(4):
				var x: float = 12.0 + float(k) * 14.0
				_seg(im, Vector2(x, 58), Vector2(x, 14), 3.0, WOOD)
				_poly(im, [Vector2(x, 4), Vector2(x + 4, 16), Vector2(x - 4, 16)], STEEL)
			_seg(im, Vector2(6, 58), Vector2(58, 58), 3.0, Color("#8a7a5a"))
		"fortification":
			_rect(im, 14, 20, 36, 38, Color("#9a958a"))
			for k: int in range(4):
				_rect(im, 14 + k * 10, 12, 6, 10, Color("#9a958a"))
			_poly(im, [Vector2(26, 58), Vector2(26, 42), Vector2(32, 36), Vector2(38, 42), Vector2(38, 58)], DARK)
			_rect(im, 28, 26, 8, 6, DARK)
		"steel_weapons":
			_seg(im, Vector2(14, 52), Vector2(52, 8), 6.0, STEEL)
			_seg(im, Vector2(18, 50), Vector2(50, 12), 2.0, Color("#f4f8fb"))
			_seg(im, Vector2(8, 38), Vector2(26, 56), 5.0, GOLD)
			_seg(im, Vector2(10, 58), Vector2(16, 52), 5.0, Color("#6b4426"))
			_star(im, Vector2(54, 8), 6.0)
		"longbows":
			for i: int in range(24):
				var a0: float = lerpf(-1.4, 1.4, float(i) / 24.0)
				var a1: float = lerpf(-1.4, 1.4, float(i + 1) / 24.0)
				_seg(im, Vector2(16, 32) + Vector2(cos(a0), sin(a0)) * 30.0, Vector2(16, 32) + Vector2(cos(a1), sin(a1)) * 30.0, 3.5, Color("#8a5a2c"))
			_seg(im, Vector2(21, 5), Vector2(21, 59), 1.2, STEEL)
			_seg(im, Vector2(21, 32), Vector2(60, 32), 2.5, PARCH)
			_poly(im, [Vector2(62, 32), Vector2(54, 27), Vector2(54, 37)], STEEL)
			_poly(im, [Vector2(21, 32), Vector2(27, 27), Vector2(27, 37)], RED)
		"plate_armor":
			_disc(im, Vector2(32, 28), 20.0, STEEL)
			_rect(im, 12, 28, 40, 24, STEEL)
			_rect(im, 18, 26, 28, 6, DARK)
			_seg(im, Vector2(32, 8), Vector2(32, 26), 2.5, Color("#8e97a4"))
			_poly(im, [Vector2(32, 6), Vector2(46, 2), Vector2(40, 14)], RED)
			_seg(im, Vector2(32, 34), Vector2(32, 52), 2.0, Color("#8e97a4"))
		# --- construction ---
		"builders_guild":
			_poly(im, [Vector2(6, 32), Vector2(32, 8), Vector2(58, 32)], Color("#b5532f"))
			_rect(im, 12, 32, 40, 24, Color("#d9c39a"))
			_seg(im, Vector2(18, 58), Vector2(46, 24), 4.0, WOOD)
			_seg(im, Vector2(36, 18), Vector2(56, 30), 10.0, STEEL)
		"masonry":
			for row: int in range(4):
				var off: int = 0 if row % 2 == 0 else 9
				for k: int in range(3):
					_rect(im, 4 + off + k * 18, 8 + row * 13, 16, 11, Color("#b3ada0") if (row + k) % 2 == 0 else Color("#a29c8f"))
		"reinforced_gates":
			CommandIcons._gate(im)
			for y: int in [22, 40]:
				_rect(im, 22, y, 22, 3, Color("#4a4f58"))
			for x: int in [24, 40]:
				_disc(im, Vector2(x, 31), 2.0, GOLD)
		"lime_mortar":
			_poly(im, [Vector2(12, 24), Vector2(52, 24), Vector2(46, 58), Vector2(18, 58)], WOOD)
			_poly(im, [Vector2(12, 24), Vector2(52, 24), Vector2(50, 30), Vector2(14, 30)], Color("#f4f0e4"))
			_seg(im, Vector2(14, 36), Vector2(50, 36), 2.0, Color("#6b4426"))
			_seg(im, Vector2(52, 8), Vector2(40, 26), 3.5, WOOD)
			_poly(im, [Vector2(52, 2), Vector2(62, 12), Vector2(54, 14)], STEEL)
		# --- economy ---
		"storehouses":
			for p: Vector2 in [Vector2(8, 34), Vector2(32, 34), Vector2(20, 12)]:
				_rect(im, int(p.x), int(p.y), 24, 22, WOOD)
				_rect(im, int(p.x), int(p.y), 24, 3, Color("#6b4426"))
				_seg(im, p + Vector2(2, 3), p + Vector2(22, 20), 2.0, Color("#6b4426"))
				_seg(im, p + Vector2(22, 3), p + Vector2(2, 20), 2.0, Color("#6b4426"))
		"trade_agreements":
			_rect(im, 12, 8, 36, 46, PARCH)
			for k: int in range(4):
				_seg(im, Vector2(18, 16 + k * 8), Vector2(42, 16 + k * 8), 2.0, Color("#8a7a5a"))
			_disc(im, Vector2(44, 50), 9.0, RED)
			_disc(im, Vector2(44, 50), 4.0, Color("#a03828"))
			_poly(im, [Vector2(38, 56), Vector2(36, 64), Vector2(43, 60)], RED)
			_poly(im, [Vector2(50, 56), Vector2(52, 64), Vector2(45, 60)], RED)
		"vaults":
			_disc(im, Vector2(32, 32), 26.0, Color("#6e737b"))
			_disc(im, Vector2(32, 32), 21.0, STEEL)
			_disc(im, Vector2(32, 32), 7.0, GOLD)
			for k: int in range(6):
				var a: float = float(k) * TAU / 6.0
				_seg(im, Vector2(32, 32), Vector2(32, 32) + Vector2(cos(a), sin(a)) * 18.0, 3.0, Color("#8e97a4"))
			_disc(im, Vector2(32, 32), 3.0, DARK)
		"merchant_guild":
			_poly(im, [Vector2(22, 22), Vector2(42, 22), Vector2(54, 48), Vector2(46, 58), Vector2(18, 58), Vector2(10, 48)], Color("#9a6a3a"))
			_rect(im, 22, 18, 20, 6, Color("#6b4426"))
			_disc(im, Vector2(32, 42), 9.0, GOLD)
			_seg(im, Vector2(32, 36), Vector2(32, 48), 2.5, Color("#b89a40"))
			for k: int in range(3):
				_disc(im, Vector2(48 + k * 2, 14 - k * 4), 5.0, GOLD)
		# --- naval ---
		"fishing_nets":
			_net(im, Color("#cfd8de"))
			_fish(im, Vector2(34, 38), 0.8, Color("#e8a04a"))
		"fishing_fleet":
			CommandIcons._ship(im, "ship_fishing_boat")
			_wave(im, 56.0, BLUE)
		"harbour_trade":
			CommandIcons.make("tech_anchor")
			_seg(im, Vector2(28, 8), Vector2(28, 52), 5.0, GOLD)
			_disc(im, Vector2(28, 10), 5.0, GOLD)
			_disc(im, Vector2(28, 10), 2.0, DARK)
			_seg(im, Vector2(18, 22), Vector2(38, 22), 4.0, GOLD)
			_seg(im, Vector2(8, 38), Vector2(28, 52), 4.0, GOLD)
			_seg(im, Vector2(48, 38), Vector2(28, 52), 4.0, GOLD)
			_disc(im, Vector2(50, 18), 9.0, GOLD)
			_disc(im, Vector2(50, 18), 6.0, Color("#c8a840"))
		"deep_sea_nets":
			_wave(im, 14.0, BLUE)
			_net(im, Color("#cfd8de"))
			_fish(im, Vector2(30, 42), 1.1, Color("#5e8fb0"))
		# --- society ---
		"education":
			_poly(im, [Vector2(6, 22), Vector2(30, 16), Vector2(30, 54), Vector2(6, 58)], PARCH)
			_poly(im, [Vector2(58, 22), Vector2(34, 16), Vector2(34, 54), Vector2(58, 58)], Color("#d8ccaa"))
			for k: int in range(4):
				_seg(im, Vector2(10, 28 + k * 6), Vector2(26, 26 + k * 6), 1.5, Color("#8a7a5a"))
			_seg(im, Vector2(52, 4), Vector2(36, 34), 3.0, Color("#f4f0e4"))
			_poly(im, [Vector2(36, 34), Vector2(40, 32), Vector2(36, 42)], DARK)
		"public_administration":
			_rect(im, 10, 6, 44, 52, PARCH)
			for k: int in range(2):
				_seg(im, Vector2(32, 12), Vector2(32, 52), 1.5, Color("#8a7a5a"))
			for k: int in range(5):
				_seg(im, Vector2(15, 14 + k * 8), Vector2(28, 14 + k * 8), 2.0, Color("#8a7a5a"))
				_seg(im, Vector2(36, 14 + k * 8), Vector2(49, 14 + k * 8), 2.0, Color("#8a7a5a"))
			_disc(im, Vector2(46, 50), 8.0, GOLD)
			_star(im, Vector2(46, 50), 5.0)
		"healthcare":
			_disc(im, Vector2(32, 32), 27.0, Color("#f4f0e4"))
			_disc(im, Vector2(32, 32), 27.0 - 3.0, Color("#fff9ee"))
			_rect(im, 26, 14, 12, 36, RED)
			_rect(im, 14, 26, 36, 12, RED)
		"population_development":
			CommandIcons._person(im, Vector2(16, 40), GOLD, 0.8)
			CommandIcons._person(im, Vector2(48, 40), GREEN, 0.8)
			CommandIcons._person(im, Vector2(32, 36), BLUE, 1.0)
			_seg(im, Vector2(8, 60), Vector2(56, 60), 3.0, GOLD)
		"royal_administration":
			_poly(im, [Vector2(8, 46), Vector2(8, 18), Vector2(20, 32), Vector2(32, 10), Vector2(44, 32), Vector2(56, 18), Vector2(56, 46)], GOLD)
			_rect(im, 8, 46, 48, 10, Color("#c8a840"))
			for k: int in range(3):
				_disc(im, Vector2(18 + k * 14, 51), 3.0, RED if k != 1 else BLUE)
			for p: Vector2 in [Vector2(8, 16), Vector2(32, 8), Vector2(56, 16)]:
				_disc(im, p, 4.0, Color("#f4f0e4"))
		# --- diplomacy and market ---
		"gift":
			_rect(im, 10, 28, 44, 28, RED)
			_rect(im, 8, 20, 48, 10, Color("#e06a58"))
			_rect(im, 28, 20, 8, 36, GOLD)
			_poly(im, [Vector2(32, 20), Vector2(18, 8), Vector2(10, 16), Vector2(24, 22)], GOLD)
			_poly(im, [Vector2(32, 20), Vector2(46, 8), Vector2(54, 16), Vector2(40, 22)], GOLD)
		"ceasefire":
			_seg(im, Vector2(14, 60), Vector2(14, 6), 4.0, WOOD)
			_poly(im, [Vector2(16, 8), Vector2(58, 14), Vector2(50, 26), Vector2(58, 38), Vector2(16, 34)], Color("#f4f0e4"))
		"peace":
			_disc(im, Vector2(32, 32), 24.0, Color("#f4f0e4"))
			for k: int in range(5):
				_poly(im, [Vector2(14 + k * 7, 40 - k * 3), Vector2(20 + k * 7, 28 - k * 3), Vector2(24 + k * 7, 38 - k * 3)], GREEN)
			_seg(im, Vector2(10, 44), Vector2(48, 22), 3.0, Color("#6b8a3a"))
			_poly(im, [Vector2(46, 14), Vector2(58, 18), Vector2(50, 24)], Color("#f4f0e4"))
		"alliance":
			for sx: int in [-1, 1]:
				var cx: float = 32.0 + float(sx) * 13.0
				_poly(im, [Vector2(cx - 15, 12), Vector2(cx + 15, 12), Vector2(cx + 15, 36), Vector2(cx, 58), Vector2(cx - 15, 36)], BLUE if sx < 0 else RED)
				_seg(im, Vector2(cx, 16), Vector2(cx, 50), 2.5, GOLD)
			_seg(im, Vector2(18, 30), Vector2(46, 30), 4.0, GOLD)
		"tribute":
			_poly(im, [Vector2(22, 22), Vector2(42, 22), Vector2(54, 48), Vector2(46, 58), Vector2(18, 58), Vector2(10, 48)], Color("#9a6a3a"))
			_rect(im, 22, 18, 20, 6, Color("#6b4426"))
			_disc(im, Vector2(32, 42), 9.0, GOLD)
			_seg(im, Vector2(46, 8), Vector2(58, 26), 4.0, STEEL)
			_poly(im, [Vector2(58, 26), Vector2(62, 18), Vector2(52, 22)], STEEL)
		"war":
			_seg(im, Vector2(12, 52), Vector2(50, 10), 5.0, STEEL)
			_seg(im, Vector2(52, 52), Vector2(14, 10), 5.0, STEEL)
			_seg(im, Vector2(8, 44), Vector2(22, 58), 4.0, GOLD)
			_seg(im, Vector2(56, 44), Vector2(42, 58), 4.0, GOLD)
			_star(im, Vector2(32, 32), 8.0)
		"incite":
			_seg(im, Vector2(32, 58), Vector2(32, 34), 6.0, WOOD)
			_poly(im, [Vector2(32, 4), Vector2(46, 22), Vector2(42, 36), Vector2(22, 36), Vector2(18, 22), Vector2(26, 14)], Color("#e8742a"))
			_poly(im, [Vector2(32, 16), Vector2(40, 28), Vector2(36, 36), Vector2(28, 36), Vector2(24, 28)], Color("#f4c84a"))
		"buy":
			_poly(im, [Vector2(14, 34), Vector2(40, 34), Vector2(46, 58), Vector2(8, 58)], Color("#9a6a3a"))
			_disc(im, Vector2(46, 14), 11.0, GOLD)
			_seg(im, Vector2(46, 8), Vector2(46, 20), 3.0, Color("#b89a40"))
			_seg(im, Vector2(40, 26), Vector2(28, 36), 4.0, GREEN)
			_poly(im, [Vector2(22, 34), Vector2(34, 38), Vector2(28, 44)], GREEN)
		"sell":
			_poly(im, [Vector2(14, 34), Vector2(40, 34), Vector2(46, 58), Vector2(8, 58)], Color("#9a6a3a"))
			_disc(im, Vector2(46, 14), 11.0, GOLD)
			_seg(im, Vector2(46, 8), Vector2(46, 20), 3.0, Color("#b89a40"))
			_seg(im, Vector2(28, 36), Vector2(40, 26), 4.0, RED)
			_poly(im, [Vector2(44, 22), Vector2(34, 22), Vector2(42, 32)], RED)
		_:
			CommandIcons._disc(im, Vector2(32, 32), 20.0, GOLD)


# --- shared pieces ---------------------------------------------------------

static func _wheat(im: Image, base: Vector2, k: float) -> void:
	for s: int in range(3):
		var x: float = base.x + (float(s) - 1.0) * 12.0 * k
		_seg(im, Vector2(x, base.y), Vector2(x + (float(s) - 1.0) * 3.0 * k, base.y - 40.0 * k), 2.5 * k + 0.5, Color("#9db35a"))
		for j: int in range(4):
			var y: float = base.y - 40.0 * k + float(j) * 6.0 * k
			_disc(im, Vector2(x - 3.5 * k + (float(s) - 1.0) * 3.0 * k * 0.5, y + 4.0 * k), 3.0 * k + 0.4, WHEAT)
			_disc(im, Vector2(x + 3.5 * k + (float(s) - 1.0) * 3.0 * k * 0.5, y + 4.0 * k), 3.0 * k + 0.4, WHEAT)
		_disc(im, Vector2(x + (float(s) - 1.0) * 3.0 * k, base.y - 43.0 * k), 3.2 * k + 0.4, WHEAT)


static func _cycle(im: Image, centre: Vector2, radius: float, color: Color) -> void:
	for half: int in range(2):
		var start: float = float(half) * PI + 0.35
		for i: int in range(10):
			var a0: float = start + float(i) / 10.0 * (PI - 0.9)
			var a1: float = start + float(i + 1) / 10.0 * (PI - 0.9)
			_seg(im, centre + Vector2(cos(a0), sin(a0)) * radius, centre + Vector2(cos(a1), sin(a1)) * radius, 3.5, color)
		var end: float = start + PI - 0.9
		var tip: Vector2 = centre + Vector2(cos(end), sin(end)) * radius
		var dir: Vector2 = Vector2(-sin(end), cos(end))
		_poly(im, [tip + dir * 7.0, tip - dir * 1.0 + Vector2(cos(end), sin(end)) * 6.0, tip - dir * 1.0 - Vector2(cos(end), sin(end)) * 6.0], color)


static func _wave(im: Image, y: float, color: Color) -> void:
	for i: int in range(24):
		var x0: float = 4.0 + float(i) * 2.5
		var x1: float = x0 + 2.5
		_seg(im, Vector2(x0, y + sin(x0 * 0.5) * 2.5), Vector2(x1, y + sin(x1 * 0.5) * 2.5), 2.5, color)


static func _star(im: Image, c: Vector2, r: float) -> void:
	_seg(im, c + Vector2(-r, 0), c + Vector2(r, 0), 2.0, Color("#fff4c0"))
	_seg(im, c + Vector2(0, -r), c + Vector2(0, r), 2.0, Color("#fff4c0"))
	_seg(im, c + Vector2(-r, -r) * 0.6, c + Vector2(r, r) * 0.6, 1.5, Color("#fff4c0"))
	_seg(im, c + Vector2(r, -r) * 0.6, c + Vector2(-r, r) * 0.6, 1.5, Color("#fff4c0"))


static func _net(im: Image, color: Color) -> void:
	for k: int in range(7):
		_seg(im, Vector2(6 + k * 9, 20), Vector2(6 + k * 9 - 12, 58), 1.5, color)
		_seg(im, Vector2(6 + k * 9 - 18, 20), Vector2(6 + k * 9 + 6, 58), 1.5, color)
	for k: int in range(4):
		_seg(im, Vector2(4, 28 + k * 9), Vector2(60, 28 + k * 9), 1.5, color)
	for k: int in range(6):
		_disc(im, Vector2(8 + k * 10, 18), 3.5, RED if k % 2 == 0 else Color("#f4f0e4"))
	_seg(im, Vector2(4, 18), Vector2(60, 18), 2.0, Color("#8a7a5a"))


static func _fish(im: Image, c: Vector2, k: float, color: Color) -> void:
	_poly(im, [c + Vector2(-14, 0) * k, c + Vector2(0, -8) * k, c + Vector2(12, 0) * k, c + Vector2(0, 8) * k], color)
	_poly(im, [c + Vector2(10, 0) * k, c + Vector2(20, -8) * k, c + Vector2(20, 8) * k], color.darkened(0.15))
	_disc(im, c + Vector2(-8, -2) * k, 1.8 * k, DARK)


static func _pick(im: Image) -> void:
	_seg(im, Vector2(14, 56), Vector2(44, 18), 5.0, Color("#8a5a2c"))
	_seg(im, Vector2(10, 24), Vector2(58, 20), 5.0, STEEL)
	_poly(im, [Vector2(6, 28), Vector2(14, 20), Vector2(14, 28)], STEEL)
	_poly(im, [Vector2(62, 24), Vector2(54, 16), Vector2(54, 24)], STEEL)


# Thin wrappers so the drawing code reads the same as CommandIcons.
static func _seg(im: Image, a: Vector2, b: Vector2, w: float, c: Color) -> void:
	CommandIcons._seg(im, a, b, w, c)


static func _disc(im: Image, c: Vector2, r: float, color: Color) -> void:
	CommandIcons._disc(im, c, r, color)


static func _rect(im: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	CommandIcons._rect(im, x, y, w, h, c)


static func _poly(im: Image, points: Array, c: Color) -> void:
	CommandIcons._poly(im, points, c)
