class_name OrderIcons
extends RefCounted
## Code-drawn 64 px icons for soldier orders, stances, formations, tower posts, rations and a few
## commands, so the panels show pictures (with tooltips) instead of text buttons, as in other
## medieval strategy games. Original art; cached per id.

const GOLD := Color("#e8c868")
const STEEL := Color("#c5ccd6")
const DARK := Color("#2b2118")
const WOOD := Color("#a8743c")
const GREEN := Color("#7cc66a")
const RED := Color("#d85a48")
const STONE := Color("#9a9fa8")
const CREAM := Color("#efe6cf")
const BLUE := Color("#6aa0d8")

static var _cache: Dictionary = {}

const FORMATION_IDS: Array[String] = [
	"formation_loose", "formation_row", "formation_column", "formation_wedge", "formation_square",
	"formation_rows2", "formation_rows3", "formation_rows4", "formation_columns2", "formation_rect",
	"formation_defensive", "formation_scattered", "formation_circle",
]
const STANCE_IDS: Array[String] = ["stance_aggressive", "stance_defensive", "stance_stand", "stance_passive", "stance_hold"]


static func has(id: String) -> bool:
	return _ids().has(id)


static func _ids() -> Array[String]:
	var all: Array[String] = ["mil_attack_move", "mil_patrol", "mil_garrison", "mil_ungarrison", "post_man", "post_all", "post_release", "post_select", "eat_on", "eat_off", "stop", "ship_recall", "queue_pause", "queue_resume", "queue_repeat", "research", "rally_clear", "release_one", "release_all", "gate_auto", "gate_open", "gate_closed", "rotate", "remove_units", "step_less", "step_more"]
	all.append_array(FORMATION_IDS)
	all.append_array(STANCE_IDS)
	return all


static func make(id: String) -> Texture2D:
	if _cache.has(id):
		return _cache[id] as Texture2D
	var image := Image.create(CommandIcons.SIZE, CommandIcons.SIZE, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	match id:
		"mil_attack_move":
			_sword(image, Vector2(14, 52), Vector2(50, 14))
			CommandIcons._poly(image, [Vector2(40, 40), Vector2(58, 46), Vector2(40, 52)], GOLD)
			CommandIcons._seg(image, Vector2(14, 46), Vector2(42, 46), 3.0, GOLD)
		"mil_patrol":
			_loop_arrows(image)
		"mil_garrison":
			_tower(image)
			_arrow_down(image, Vector2(32, 18), GREEN)
		"mil_ungarrison":
			_tower(image)
			_arrow_up(image, Vector2(32, 40), GOLD)
		"post_man":
			_tower(image, 0.8)
			CommandIcons._person(image, Vector2(22, 40), GOLD, 0.8)
			CommandIcons._plus(image, Vector2(50, 16), GREEN)
		"post_all":
			for k: int in range(3):
				CommandIcons._person(image, Vector2(14 + k * 18, 38 + (k % 2) * 4), GOLD, 0.65)
			CommandIcons._plus(image, Vector2(50, 14), GREEN)
		"post_release":
			CommandIcons._person(image, Vector2(22, 38), GOLD, 0.9)
			CommandIcons._seg(image, Vector2(36, 32), Vector2(58, 32), 4.0, RED)
			CommandIcons._poly(image, [Vector2(60, 32), Vector2(50, 24), Vector2(50, 40)], RED)
		"post_select":
			CommandIcons._person(image, Vector2(32, 36), GOLD, 0.9)
			_corners(image, GREEN)
		"eat_on":
			_loaf(image, false)
		"eat_off":
			_loaf(image, true)
		"stop":
			CommandIcons._poly(image, _octagon(Vector2(32, 32), 26.0), RED)
			CommandIcons._rect(image, 22, 22, 20, 20, CREAM)
		"ship_recall":
			CommandIcons._poly(image, [Vector2(8, 40), Vector2(56, 40), Vector2(48, 54), Vector2(16, 54)], WOOD)
			CommandIcons._seg(image, Vector2(32, 40), Vector2(32, 12), 3.0, DARK)
			CommandIcons._poly(image, [Vector2(32, 12), Vector2(50, 36), Vector2(32, 36)], CREAM)
			CommandIcons._seg(image, Vector2(52, 12), Vector2(24, 12), 3.5, GREEN)
			CommandIcons._poly(image, [Vector2(18, 12), Vector2(28, 5), Vector2(28, 19)], GREEN)
		"queue_pause":
			CommandIcons._rect(image, 16, 12, 12, 40, GOLD)
			CommandIcons._rect(image, 36, 12, 12, 40, GOLD)
		"queue_resume":
			CommandIcons._poly(image, [Vector2(16, 10), Vector2(54, 32), Vector2(16, 54)], GREEN)
		"queue_repeat":
			_loop_arrows(image)
			CommandIcons._person(image, Vector2(32, 36), GOLD, 0.45)
		"research":
			CommandIcons._poly(image, [Vector2(8, 14), Vector2(30, 18), Vector2(30, 56), Vector2(8, 52)], CREAM)
			CommandIcons._poly(image, [Vector2(56, 14), Vector2(34, 18), Vector2(34, 56), Vector2(56, 52)], CREAM.darkened(0.08))
			for k: int in range(4):
				CommandIcons._seg(image, Vector2(12, 24 + k * 8), Vector2(26, 26 + k * 8), 2.0, DARK)
				CommandIcons._seg(image, Vector2(38, 26 + k * 8), Vector2(52, 24 + k * 8), 2.0, DARK)
			CommandIcons._disc(image, Vector2(32, 8), 5.0, GOLD)
		"rally_clear":
			CommandIcons._seg(image, Vector2(18, 56), Vector2(18, 8), 3.5, WOOD)
			CommandIcons._poly(image, [Vector2(20, 9), Vector2(54, 18), Vector2(20, 30)], RED)
			CommandIcons._seg(image, Vector2(36, 38), Vector2(58, 60), 5.0, DARK)
			CommandIcons._seg(image, Vector2(58, 38), Vector2(36, 60), 5.0, DARK)
			CommandIcons._seg(image, Vector2(37, 39), Vector2(57, 59), 3.0, CREAM)
			CommandIcons._seg(image, Vector2(57, 39), Vector2(37, 59), 3.0, CREAM)
		"release_one":
			_tower(image, 0.8)
			CommandIcons._person(image, Vector2(48, 44), GOLD, 0.75)
		"release_all":
			_tower(image, 0.8)
			for k: int in range(3):
				CommandIcons._person(image, Vector2(34 + k * 10, 42 + (k % 2) * 4), GOLD, 0.5)
		"gate_auto":
			_gate_frame(image)
			CommandIcons._poly(image, [Vector2(32, 18), Vector2(44, 30), Vector2(32, 42), Vector2(20, 30)], GOLD)
		"gate_open":
			_gate_frame(image)
			CommandIcons._rect(image, 18, 20, 5, 34, WOOD)
			CommandIcons._rect(image, 41, 20, 5, 34, WOOD)
		"gate_closed":
			_gate_frame(image)
			CommandIcons._rect(image, 18, 20, 28, 34, WOOD)
			for k: int in range(3):
				CommandIcons._rect(image, 18, 26 + k * 10, 28, 3, DARK)
		"rotate":
			CommandIcons._poly(image, [Vector2(10, 40), Vector2(32, 28), Vector2(54, 40), Vector2(32, 52)], STONE)
			CommandIcons._poly(image, [Vector2(10, 40), Vector2(32, 52), Vector2(32, 58), Vector2(10, 46)], STONE.darkened(0.3))
			CommandIcons._poly(image, [Vector2(54, 40), Vector2(32, 52), Vector2(32, 58), Vector2(54, 46)], STONE.darkened(0.15))
			CommandIcons._seg(image, Vector2(14, 22), Vector2(40, 10), 4.5, GOLD)
			CommandIcons._poly(image, [Vector2(38, 2), Vector2(52, 14), Vector2(34, 20)], GOLD)
		"remove_units":
			CommandIcons._person(image, Vector2(28, 38), GOLD, 0.95)
			CommandIcons._disc(image, Vector2(50, 16), 11.0, DARK)
			CommandIcons._seg(image, Vector2(44, 10), Vector2(56, 22), 4.0, RED)
			CommandIcons._seg(image, Vector2(56, 10), Vector2(44, 22), 4.0, RED)
		"step_less":
			CommandIcons._poly(image, [Vector2(46, 8), Vector2(46, 56), Vector2(14, 32)], GOLD)
		"step_more":
			CommandIcons._poly(image, [Vector2(18, 8), Vector2(18, 56), Vector2(50, 32)], GOLD)
		"stance_aggressive":
			_sword(image, Vector2(10, 54), Vector2(50, 12))
			_sword(image, Vector2(54, 54), Vector2(14, 12))
		"stance_defensive":
			_shield(image, BLUE)
		"stance_stand":
			CommandIcons._seg(image, Vector2(32, 6), Vector2(32, 52), 4.0, WOOD)
			CommandIcons._poly(image, [Vector2(32, 0), Vector2(38, 12), Vector2(26, 12)], STEEL)
			CommandIcons._poly(image, [Vector2(14, 58), Vector2(22, 48), Vector2(42, 48), Vector2(50, 58)], STONE)
		"stance_passive":
			CommandIcons._seg(image, Vector2(16, 58), Vector2(16, 8), 3.5, WOOD)
			CommandIcons._poly(image, [Vector2(17, 9), Vector2(56, 14), Vector2(50, 26), Vector2(56, 38), Vector2(17, 32)], CREAM)
		"stance_hold":
			CommandIcons._disc(image, Vector2(32, 24), 16.0, RED)
			CommandIcons._poly(image, [Vector2(19, 31), Vector2(45, 31), Vector2(32, 58)], RED)
			CommandIcons._disc(image, Vector2(32, 24), 6.0, DARK)
		_:
			if id.begins_with("formation_"):
				_formation(image, id)
	var texture := ImageTexture.create_from_image(image)
	_cache[id] = texture
	return texture


static func _gate_frame(image: Image) -> void:
	CommandIcons._rect(image, 8, 8, 48, 8, STONE)
	CommandIcons._rect(image, 8, 8, 8, 48, STONE)
	CommandIcons._rect(image, 48, 8, 8, 48, STONE)
	CommandIcons._poly(image, [Vector2(16, 16), Vector2(48, 16), Vector2(48, 56), Vector2(16, 56)], DARK)


static func _sword(image: Image, hilt: Vector2, tip: Vector2) -> void:
	var dir: Vector2 = (tip - hilt).normalized()
	var side := Vector2(-dir.y, dir.x)
	CommandIcons._seg(image, hilt, hilt + dir * 12.0, 4.0, WOOD)
	CommandIcons._seg(image, hilt + dir * 12.0 - side * 8.0, hilt + dir * 12.0 + side * 8.0, 3.5, GOLD)
	CommandIcons._seg(image, hilt + dir * 12.0, tip, 5.0, STEEL)
	CommandIcons._seg(image, hilt + dir * 14.0, tip - dir * 2.0, 1.5, Color("#f2f6fa"))


static func _shield(image: Image, colour: Color) -> void:
	CommandIcons._poly(image, [Vector2(10, 8), Vector2(54, 8), Vector2(54, 30), Vector2(32, 58), Vector2(10, 30)], DARK)
	CommandIcons._poly(image, [Vector2(14, 12), Vector2(50, 12), Vector2(50, 29), Vector2(32, 52), Vector2(14, 29)], colour)
	CommandIcons._seg(image, Vector2(32, 12), Vector2(32, 50), 4.0, GOLD)
	CommandIcons._seg(image, Vector2(14, 26), Vector2(50, 26), 4.0, GOLD)


static func _tower(image: Image, scale: float = 1.0) -> void:
	var s: float = scale
	CommandIcons._rect(image, int(18 * s) + (0 if s >= 1.0 else 8), int(22 * s) + (0 if s >= 1.0 else 6), int(28 * s), int(34 * s), STONE)
	for k: int in range(3):
		CommandIcons._rect(image, int(18 * s) + (0 if s >= 1.0 else 8) + k * int(10 * s), int(12 * s) + (0 if s >= 1.0 else 6), int(8 * s), int(10 * s), STONE)
	CommandIcons._rect(image, int(28 * s) + (0 if s >= 1.0 else 8), int(40 * s) + (0 if s >= 1.0 else 6), int(8 * s), int(16 * s), DARK)


static func _arrow_down(image: Image, at: Vector2, colour: Color) -> void:
	CommandIcons._disc(image, at + Vector2(0, 4), 12.0, DARK)
	CommandIcons._seg(image, at + Vector2(0, -3), at + Vector2(0, 8), 4.0, colour)
	CommandIcons._poly(image, [at + Vector2(-7, 6), at + Vector2(7, 6), at + Vector2(0, 14)], colour)


static func _arrow_up(image: Image, at: Vector2, colour: Color) -> void:
	CommandIcons._disc(image, at + Vector2(0, 4), 12.0, DARK)
	CommandIcons._seg(image, at + Vector2(0, 12), at + Vector2(0, 1), 4.0, colour)
	CommandIcons._poly(image, [at + Vector2(-7, 2), at + Vector2(7, 2), at + Vector2(0, -6)], colour)


static func _loop_arrows(image: Image) -> void:
	var points: Array[Vector2] = [Vector2(14, 22), Vector2(50, 22), Vector2(50, 42), Vector2(14, 42)]
	for k: int in range(4):
		CommandIcons._seg(image, points[k], points[(k + 1) % 4], 5.0, GOLD)
	CommandIcons._poly(image, [Vector2(36, 12), Vector2(36, 32), Vector2(48, 22)], GOLD)
	CommandIcons._poly(image, [Vector2(28, 32), Vector2(28, 52), Vector2(16, 42)], GOLD)


static func _corners(image: Image, colour: Color) -> void:
	for corner: Vector2 in [Vector2(8, 8), Vector2(56, 8), Vector2(8, 56), Vector2(56, 56)]:
		var dx: float = 1.0 if corner.x < 32.0 else -1.0
		var dy: float = 1.0 if corner.y < 32.0 else -1.0
		CommandIcons._seg(image, corner, corner + Vector2(14.0 * dx, 0), 4.0, colour)
		CommandIcons._seg(image, corner, corner + Vector2(0, 14.0 * dy), 4.0, colour)


static func _octagon(centre: Vector2, radius: float) -> Array:
	var points: Array = []
	for k: int in range(8):
		var a: float = TAU * (float(k) + 0.5) / 8.0
		points.append(centre + Vector2(cos(a), sin(a)) * radius)
	return points


static func _loaf(image: Image, crossed: bool) -> void:
	var crust: Color = Color("#c98f4d") if not crossed else Color("#8a7660")
	CommandIcons._poly(image, [Vector2(8, 44), Vector2(10, 28), Vector2(22, 20), Vector2(42, 20), Vector2(54, 28), Vector2(56, 44), Vector2(48, 50), Vector2(16, 50)], crust)
	for k: int in range(3):
		CommandIcons._seg(image, Vector2(18 + k * 11, 24), Vector2(24 + k * 11, 40), 3.0, crust.lightened(0.25))
	if crossed:
		CommandIcons._seg(image, Vector2(10, 8), Vector2(54, 56), 6.0, DARK)
		CommandIcons._seg(image, Vector2(10, 8), Vector2(54, 56), 3.5, RED)


## A small block of figures laid out the way the formation draws them.
static func _formation(image: Image, id: String) -> void:
	var dots: Array[Vector2] = []
	match id:
		"formation_loose":
			dots = [Vector2(14, 16), Vector2(34, 12), Vector2(52, 20), Vector2(22, 34), Vector2(44, 38), Vector2(12, 50), Vector2(32, 52), Vector2(54, 52)]
		"formation_row":
			for k: int in range(6): dots.append(Vector2(9 + k * 9.2, 32))
		"formation_column":
			for k: int in range(4):
				dots.append(Vector2(25, 10 + k * 14))
				dots.append(Vector2(39, 10 + k * 14))
		"formation_wedge":
			dots = [Vector2(32, 8), Vector2(24, 22), Vector2(40, 22), Vector2(16, 36), Vector2(32, 36), Vector2(48, 36), Vector2(8, 50), Vector2(24, 50), Vector2(40, 50), Vector2(56, 50)]
		"formation_square":
			for x: int in range(4):
				for y: int in range(4):
					if x == 0 or y == 0 or x == 3 or y == 3: dots.append(Vector2(14 + x * 12, 14 + y * 12))
		"formation_rows2", "formation_rows3", "formation_rows4":
			var rows: int = int(id.substr(id.length() - 1))
			for r: int in range(rows):
				for k: int in range(5): dots.append(Vector2(10 + k * 11, 32 - (rows - 1) * 6 + r * 12))
		"formation_columns2":
			for k: int in range(4):
				for c: int in range(2): dots.append(Vector2(14 + c * 10, 10 + k * 14))
				for c: int in range(2): dots.append(Vector2(40 + c * 10, 10 + k * 14))
		"formation_rect":
			for x: int in range(5):
				for y: int in range(3): dots.append(Vector2(10 + x * 11, 20 + y * 12))
		"formation_defensive":
			for k: int in range(5): dots.append(Vector2(10 + k * 11, 14))
			for k: int in range(3): dots.append(Vector2(21 + k * 11, 34))
			dots.append(Vector2(32, 52))
		"formation_scattered":
			dots = [Vector2(10, 12), Vector2(50, 10), Vector2(30, 24), Vector2(54, 38), Vector2(14, 44), Vector2(36, 54)]
		"formation_circle":
			for k: int in range(9):
				var a: float = TAU * float(k) / 9.0
				dots.append(Vector2(32, 32) + Vector2(cos(a), sin(a)) * 21.0)
	for point: Vector2 in dots:
		CommandIcons._disc(image, point, 5.2, DARK)
		CommandIcons._disc(image, point, 4.0, GOLD)
