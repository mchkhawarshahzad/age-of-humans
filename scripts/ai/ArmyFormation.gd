class_name ArmyFormation
extends RefCounted
## Where each unit of an army stands when it waits to attack. Offsets are local: +x is to the
## right of the army, -y is toward the enemy. Shields and heavy infantry take the front, cavalry
## the wings, archers the rear.

const LINE: String = "line"
const WEDGE: String = "wedge"
const BOX: String = "box"
const STYLES: Array[String] = [LINE, WEDGE, BOX]
const SPACING: float = 30.0
const DEPTH: float = 34.0
const FRONT_ROLES: Array[String] = ["shield", "heavy", "swordsman", "spearman", "militia"]
const WING_ROLES: Array[String] = ["light_cavalry", "heavy_cavalry"]


static func rank_of(role: String) -> int:
	if WING_ROLES.has(role):
		return 1
	if FRONT_ROLES.has(role):
		return 0
	return 2


## One offset per entry of `roles`, in the same order.
static func offsets(roles: Array[String], style: String) -> Array[Vector2]:
	var front: Array[int] = []
	var wings: Array[int] = []
	var rear: Array[int] = []
	for i: int in range(roles.size()):
		match rank_of(roles[i]):
			0:
				front.append(i)
			1:
				wings.append(i)
			_:
				rear.append(i)
	# Tougher troops first within the front rank.
	front.sort_custom(func(a: int, b: int) -> bool: return FRONT_ROLES.find(roles[a]) < FRONT_ROLES.find(roles[b]))
	var result: Array[Vector2] = []
	result.resize(roles.size())
	match style:
		WEDGE:
			_wedge(result, front, rear)
		BOX:
			_box(result, front, rear)
		_:
			_line(result, front, rear)
	var half_width: float = _half_width(result, front)
	for k: int in range(wings.size()):
		var side: float = 1.0 if k % 2 == 0 else -1.0
		result[wings[k]] = Vector2(side * (half_width + 60.0 + float(k / 2) * SPACING), -DEPTH * 0.5)
	return result


static func _half_width(result: Array[Vector2], front: Array[int]) -> float:
	var widest: float = 0.0
	for i: int in front:
		widest = maxf(widest, absf(result[i].x))
	return widest


static func _line(result: Array[Vector2], front: Array[int], rear: Array[int]) -> void:
	_rows(result, front, -DEPTH, 8, DEPTH)
	_rows(result, rear, DEPTH, 10, DEPTH)


## Rows of up to `per_row` units centred on x = 0; row 0 sits at `start_y`, later rows `step` further back.
static func _rows(result: Array[Vector2], members: Array[int], start_y: float, per_row: int, step: float) -> void:
	for n: int in range(members.size()):
		var row: int = n / per_row
		var in_row: int = mini(per_row, members.size() - row * per_row)
		var col: int = n % per_row
		result[members[n]] = Vector2((float(col) - float(in_row - 1) * 0.5) * SPACING, start_y + float(row) * step)


static func _wedge(result: Array[Vector2], front: Array[int], rear: Array[int]) -> void:
	var placed: int = 0
	var row: int = 0
	while placed < front.size():
		var width: int = 1 + 2 * row
		var in_row: int = mini(width, front.size() - placed)
		for col: int in range(in_row):
			result[front[placed + col]] = Vector2((float(col) - float(in_row - 1) * 0.5) * SPACING, -DEPTH * 1.5 + float(row) * DEPTH)
		placed += in_row
		row += 1
	_rows(result, rear, DEPTH * (1.0 + float(row) * 0.4), 8, DEPTH)


static func _box(result: Array[Vector2], front: Array[int], rear: Array[int]) -> void:
	var count: int = maxi(front.size(), 1)
	var radius: float = maxf(60.0, float(count) * SPACING / TAU)
	for n: int in range(front.size()):
		var angle: float = TAU * float(n) / float(count) - PI * 0.5
		result[front[n]] = Vector2.from_angle(angle) * radius
	# Archers shoot from the middle of the square.
	for n: int in range(rear.size()):
		var ring: float = float(n / 6 + 1) * 18.0
		var angle: float = TAU * float(n % 6) / 6.0
		result[rear[n]] = Vector2.from_angle(angle) * minf(ring, radius * 0.6)
