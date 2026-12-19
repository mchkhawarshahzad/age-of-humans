class_name TerritorySystem
extends RefCounted
## The player's territory: every finished building claims a disc of ground around it (a keep a
## wide one, a tower or barracks a medium one, a house a small one; walls and gates claim none).
## The border is the contour of the union of those discs (marching squares), so it is a smooth
## curve that grows when territory buildings are completed and shrinks when they are destroyed.
## Derived from the buildings, so nothing needs saving.

signal changed

## Claim radius in cells by building id; others use DEFAULT_RADIUS, NONE never claim.
const RADII: Dictionary = {
	"keep": 20.0, "tower": 10.0, "barracks": 9.0, "chapel": 9.0, "market": 8.0, "tavern": 7.0, "tech_center": 7.0, "dock": 7.0,
	"granary": 6.0, "storage": 6.0, "mill": 6.0, "house": 5.0, "farm": 5.0,
}
const DEFAULT_RADIUS: float = 4.5
const NONE: Array[String] = ["wall", "gate"]

var building_manager: BuildingManager = null
var grid_size: Vector2i = Vector2i.ZERO
## {"centre": Vector2 (cell units), "radius": float}
var claims: Array[Dictionary] = []
## Contour segments in cell coordinates: [a, b] pairs.
var segments: Array = []
var version: int = 0
var _dirty: bool = true


func setup(buildings: BuildingManager, size: Vector2i) -> void:
	building_manager = buildings
	grid_size = size
	buildings.building_completed.connect(func(_i: Variant) -> void: mark_dirty())
	buildings.building_removed.connect(func(_i: Variant) -> void: mark_dirty())
	buildings.building_added.connect(func(_i: Variant) -> void: mark_dirty())


func mark_dirty() -> void:
	_dirty = true


static func radius_of(definition_id: String) -> float:
	if NONE.has(definition_id):
		return 0.0
	return float(RADII.get(definition_id, DEFAULT_RADIUS))


## Recomputes claims and border when something changed. True when the border changed.
func update() -> bool:
	if not _dirty or building_manager == null:
		return false
	_dirty = false
	claims.clear()
	for instance: BuildingInstance in building_manager.get_all():
		if not instance.is_complete():
			continue
		var radius: float = radius_of(instance.definition_id)
		if radius <= 0.0:
			continue
		var definition: BuildingDefinition = building_manager.get_definition(instance.definition_id)
		var footprint: Vector2i = instance.get_footprint(definition)
		claims.append({"centre": Vector2(instance.origin) + Vector2(footprint) * 0.5, "radius": radius})
	_build_contour()
	version += 1
	changed.emit()
	return true


## How far inside the territory a point is (cells; negative outside).
func depth_at(point: Vector2) -> float:
	var best: float = -1000.0
	for claim: Dictionary in claims:
		best = maxf(best, float(claim["radius"]) - point.distance_to(claim["centre"] as Vector2))
	return best


func owns_cell(cell: Vector2i) -> bool:
	return depth_at(Vector2(cell) + Vector2(0.5, 0.5)) > 0.0


func _build_contour() -> void:
	segments.clear()
	if claims.is_empty():
		return
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	for claim: Dictionary in claims:
		var c: Vector2 = claim["centre"] as Vector2
		var r: float = float(claim["radius"])
		low = low.min(c - Vector2(r, r))
		high = high.max(c + Vector2(r, r))
	var x0: int = maxi(0, int(floor(low.x)) - 1)
	var y0: int = maxi(0, int(floor(low.y)) - 1)
	var x1: int = mini(grid_size.x, int(ceil(high.x)) + 1)
	var y1: int = mini(grid_size.y, int(ceil(high.y)) + 1)
	var width: int = x1 - x0 + 1
	var height: int = y1 - y0 + 1
	var field := PackedFloat32Array()
	field.resize(width * height)
	for j: int in range(height):
		for i: int in range(width):
			field[j * width + i] = depth_at(Vector2(float(x0 + i), float(y0 + j)))
	for j: int in range(height - 1):
		for i: int in range(width - 1):
			var v0: float = field[j * width + i]
			var v1: float = field[j * width + i + 1]
			var v2: float = field[(j + 1) * width + i + 1]
			var v3: float = field[(j + 1) * width + i]
			var mask: int = (1 if v0 > 0.0 else 0) | (2 if v1 > 0.0 else 0) | (4 if v2 > 0.0 else 0) | (8 if v3 > 0.0 else 0)
			if mask == 0 or mask == 15:
				continue
			var p0 := Vector2(float(x0 + i), float(y0 + j))
			var top: Vector2 = p0 + Vector2(_cross(v0, v1), 0.0)
			var right: Vector2 = p0 + Vector2(1.0, _cross(v1, v2))
			var bottom: Vector2 = p0 + Vector2(_cross(v3, v2), 1.0)
			var left: Vector2 = p0 + Vector2(0.0, _cross(v0, v3))
			match mask:
				1, 14:
					segments.append([left, top])
				2, 13:
					segments.append([top, right])
				3, 12:
					segments.append([left, right])
				4, 11:
					segments.append([right, bottom])
				6, 9:
					segments.append([top, bottom])
				7, 8:
					segments.append([bottom, left])
				5:
					segments.append([left, top])
					segments.append([right, bottom])
				10:
					segments.append([top, right])
					segments.append([bottom, left])


## Where along an edge the field crosses zero (0..1).
static func _cross(a: float, b: float) -> float:
	if is_equal_approx(a, b):
		return 0.5
	return clampf(a / (a - b), 0.0, 1.0)
