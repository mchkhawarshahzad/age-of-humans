class_name BuildingInstance
extends Resource

## Runtime building state. Static blueprint data lives in BuildingDefinition.

@export var id: int = -1
@export var definition_id: String = ""
@export var origin: Vector2i = Vector2i.ZERO
@export var rotation: int = 0
@export var progress: float = 0.0
@export var health: float = 100.0
@export var state: int = GameEnums.BuildingState.PLANNED
@export var assigned_workers: Array[int] = []
@export var costs_deducted: bool = false
@export var completion_emitted: bool = false
## Gates: 0 auto (opens for friends), 1 held open, 2 held closed. Enemies always force a gate shut.
@export var gate_mode: int = 0
var gate_open: bool = false


func is_complete() -> bool:
	return state == GameEnums.BuildingState.COMPLETE


func get_footprint(definition: BuildingDefinition) -> Vector2i:
	if definition == null:
		return Vector2i.ONE
	return definition.get_rotated_footprint(rotation)


## Which way the front door faces on the grid for each rotation. The model turns by -90 degrees per step, so the door
## that is on the south side (+y) at rotation 0 looks west, north, then east.
const FRONT_DIRS: Array[Vector2i] = [Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 0)]


func front_dir() -> Vector2i:
	return FRONT_DIRS[posmod(rotation, 4)]


## The cell in front of the door: the middle of the front side, `gap` cells out from the footprint (0 = touching it).
func front_cell(footprint: Vector2i, gap: int = 0) -> Vector2i:
	match posmod(rotation, 4):
		1:
			return Vector2i(origin.x - 1 - gap, origin.y + footprint.y / 2)
		2:
			return Vector2i(origin.x + footprint.x / 2, origin.y - 1 - gap)
		3:
			return Vector2i(origin.x + footprint.x + gap, origin.y + footprint.y / 2)
	return Vector2i(origin.x + footprint.x / 2, origin.y + footprint.y + gap)


func serialize() -> Dictionary:
	var workers: Array = []
	for worker_id: int in assigned_workers:
		workers.append(worker_id)
	return {
		"id": id,
		"definition_id": definition_id,
		"origin": [origin.x, origin.y],
		"rotation": rotation,
		"progress": progress,
		"health": health,
		"state": state,
		"assigned_workers": workers,
		"costs_deducted": costs_deducted,
		"completion_emitted": completion_emitted,
		"gate_mode": gate_mode,
	}


static func from_dictionary(data: Dictionary) -> BuildingInstance:
	var instance := BuildingInstance.new()
	instance.id = int(data.get("id", -1))
	instance.definition_id = String(data.get("definition_id", ""))
	var raw_origin: Variant = data.get("origin", [0, 0])
	if typeof(raw_origin) == TYPE_ARRAY:
		var items: Array = raw_origin
		if items.size() >= 2:
			instance.origin = Vector2i(int(items[0]), int(items[1]))
	instance.rotation = clampi(int(data.get("rotation", 0)), 0, 3)
	instance.progress = clampf(float(data.get("progress", 0.0)), 0.0, 1.0)
	instance.health = maxf(0.0, float(data.get("health", 100.0)))
	instance.state = clampi(int(data.get("state", GameEnums.BuildingState.PLANNED)), 0, 2)
	instance.costs_deducted = bool(data.get("costs_deducted", false))
	instance.completion_emitted = bool(data.get("completion_emitted", false))
	instance.gate_mode = clampi(int(data.get("gate_mode", 0)), 0, 2)
	var workers: Variant = data.get("assigned_workers", [])
	if typeof(workers) == TYPE_ARRAY:
		for worker: Variant in workers:
			instance.assigned_workers.append(int(worker))
	return instance
