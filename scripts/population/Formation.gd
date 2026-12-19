class_name Formation
extends RefCounted
## Pure maths for group moves: where each unit stands relative to the destination,
## given the way the group is travelling. Offsets are in world pixels; +y of the
## local frame is "behind" the group (the front rank has the smallest y).

const SQUARE: int = 0
const LINE: int = 1
const COLUMN: int = 2
const WEDGE: int = 3
const BOX: int = 4
const ROWS_2: int = 5
const ROWS_3: int = 6
const ROWS_4: int = 7
const DOUBLE_COLUMN: int = 8
const RECTANGLE: int = 9
const DEFENSIVE: int = 10
const SCATTERED: int = 11
const CIRCLE: int = 12
const NAMES: Array[String] = [
	"Loose", "Single row", "Column", "Wedge", "Square",
	"Double row", "Three rows", "Four rows", "Double column", "Rectangle",
	"Defensive", "Scattered", "Circle",
]
## What each formation is for (shown in tooltips).
const HINTS: Array[String] = [
	"Loose: a relaxed block, the default.",
	"Single row: everyone abreast; the widest front.",
	"Column: two abreast, for narrow roads.",
	"Wedge: a spearhead that punches into a line.",
	"Square: a hollow square, strong on every side.",
	"Double row: two ranks, archers behind spears.",
	"Three rows: deep ranks with a wide front.",
	"Four rows: very deep ranks.",
	"Double column: four abreast, a compromise for roads.",
	"Rectangle: a solid block facing forward.",
	"Defensive: a tight double ring around the middle.",
	"Scattered: spread out against arrows and siege.",
	"Circle: all round defence.",
]


static func next(kind: int) -> int:
	return (kind + 1) % NAMES.size()


## Offsets for `count` units advancing along `facing` (need not be normalised).
static func offsets(kind: int, count: int, facing: Vector2, spacing: float) -> Array[Vector2]:
	var local: Array[Vector2] = _local(kind, count, spacing)
	var forward: Vector2 = facing.normalized() if facing.length() > 0.001 else Vector2.UP
	# Local -y is the front; rotate so the front points along `forward`.
	var angle: float = forward.angle() + PI * 0.5
	var result: Array[Vector2] = []
	for point: Vector2 in local:
		result.append(point.rotated(angle))
	return result


static func _local(kind: int, count: int, spacing: float) -> Array[Vector2]:
	var points: Array[Vector2] = []
	match kind:
		LINE, ROWS_2, ROWS_3, ROWS_4:
			var ranks: int = {LINE: 1, ROWS_2: 2, ROWS_3: 3, ROWS_4: 4}[kind]
			var per_rank: int = maxi(1, int(ceil(float(count) / float(ranks))))
			if kind == LINE:
				per_rank = maxi(1, mini(count, 24))
			for i: int in range(count):
				points.append(Vector2((float(i % per_rank) - float(per_rank - 1) * 0.5) * spacing, float(i / per_rank) * spacing))
		DOUBLE_COLUMN:
			for i: int in range(count):
				points.append(Vector2((float(i % 4) - 1.5) * spacing, float(i / 4) * spacing))
		RECTANGLE:
			var wide: int = maxi(1, int(ceil(sqrt(float(count) * 2.0))))
			for i: int in range(count):
				points.append(Vector2((float(i % wide) - float(wide - 1) * 0.5) * spacing, float(i / wide) * spacing))
		DEFENSIVE:
			# an outer ring and, once there are enough units, an inner one
			var outer: int = count if count <= 8 else int(ceil(float(count) * 0.6))
			for i: int in range(count):
				var in_outer: bool = i < outer
				var ring_count: int = outer if in_outer else count - outer
				var index: int = i if in_outer else i - outer
				var radius: float = maxf(spacing * 0.8, float(ring_count) * spacing / TAU) * (1.0 if in_outer else 0.55)
				var angle: float = TAU * float(index) / float(maxi(1, ring_count))
				points.append(Vector2(cos(angle), sin(angle)) * radius)
		SCATTERED:
			for i: int in range(count):
				var angle: float = float(i) * 2.399963
				var radius: float = spacing * 1.9 * sqrt(float(i) + 0.5)
				points.append(Vector2(cos(angle), sin(angle)) * radius)
		CIRCLE:
			var r: float = maxf(spacing, float(count) * spacing / TAU)
			for i: int in range(count):
				var a: float = TAU * float(i) / float(maxi(1, count))
				points.append(Vector2(cos(a), sin(a)) * r)
		COLUMN:
			var width: int = 2
			for i: int in range(count):
				points.append(Vector2((float(i % width) - 0.5) * spacing, float(i / width) * spacing))
		WEDGE:
			var placed: int = 0
			var row: int = 0
			while placed < count:
				var in_row: int = row + 1
				for k: int in range(in_row):
					if placed >= count:
						break
					points.append(Vector2((float(k) - float(in_row - 1) * 0.5) * spacing, float(row) * spacing))
					placed += 1
				row += 1
		BOX:
			var side: int = maxi(2, int(ceil(float(count + 4) / 4.0)))
			var ring: Array[Vector2] = []
			var half: float = float(side - 1) * 0.5
			for k: int in range(side):
				ring.append(Vector2((float(k) - half) * spacing, -half * spacing))
				ring.append(Vector2((float(k) - half) * spacing, half * spacing))
			for k: int in range(1, side - 1):
				ring.append(Vector2(-half * spacing, (float(k) - half) * spacing))
				ring.append(Vector2(half * spacing, (float(k) - half) * spacing))
			for i: int in range(count):
				points.append(ring[i % ring.size()] if i < ring.size() else Vector2.ZERO + Vector2(float(i - ring.size()) * 2.0, 0.0))
		_:
			var columns: int = maxi(1, int(ceil(sqrt(float(maxi(1, count))))))
			for i: int in range(count):
				points.append(Vector2(float(i % columns) - float(columns - 1) * 0.5, float(i / columns)) * spacing)
	return points
