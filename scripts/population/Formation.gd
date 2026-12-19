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
const NAMES: Array[String] = ["Loose", "Line", "Column", "Wedge", "Hollow square"]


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
		LINE:
			var per_rank: int = maxi(1, mini(count, 10))
			for i: int in range(count):
				points.append(Vector2((float(i % per_rank) - float(per_rank - 1) * 0.5) * spacing, float(i / per_rank) * spacing))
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
