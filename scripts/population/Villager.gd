class_name Villager
extends CharacterBody2D

## Presentation and movement for one villager.
## The node counter-rotates with the camera so character art always stays upright.

signal destination_reached

var data: VillagerData = null
var move_speed: float = 96.0
## The walking speed before any mount bonus.
var config_move_speed: float = 96.0
## Combined terrain and weather factor for a world position, set by the session.
static var speed_provider: Callable = Callable()
var arrival_distance: float = 8.0
var world_bounds: Rect2 = Rect2()
var path: PackedVector2Array = PackedVector2Array()
var _path_index: int = 0
var _selected: bool = false


func setup(villager_data: VillagerData, config: ConfigRepository, bounds: Rect2) -> void:
	data = villager_data
	move_speed = maxf(1.0, config.get_float("population.move_speed", 96.0))
	config_move_speed = move_speed
	arrival_distance = maxf(1.0, config.get_float("population.arrival_distance", 8.0))
	world_bounds = bounds
	global_position = data.position
	velocity = Vector2.ZERO


func _ready() -> void:
	var shape_node: CollisionShape2D = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape_node == null:
		shape_node = CollisionShape2D.new()
		shape_node.name = "CollisionShape2D"
		add_child(shape_node)
	if shape_node.shape == null:
		var circle := CircleShape2D.new()
		circle.radius = 7.0
		shape_node.shape = circle
	collision_layer = 1
	collision_mask = 2
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING


## Set after a double right-click: the unit runs (RUN_FACTOR x speed) until its path ends or a new one is set.
const RUN_FACTOR: float = 1.8
var running: bool = false


func set_path(points: PackedVector2Array) -> void:
	running = false
	path = points.duplicate()
	_path_index = 0
	if path.is_empty():
		velocity = Vector2.ZERO


## The points still to walk, starting with the next waypoint.
func remaining_path() -> PackedVector2Array:
	if path.is_empty() or _path_index >= path.size():
		return PackedVector2Array()
	return path.slice(_path_index)


func has_reached_destination() -> bool:
	return path.is_empty()


func set_camera_rotation(radians: float) -> void:
	rotation = radians


func set_selected(value: bool) -> void:
	if _selected == value:
		return
	_selected = value


func is_selected() -> bool:
	return _selected


func get_movement_status() -> String:
	if not path.is_empty():
		return "Moving"
	if data == null:
		return "Idle"
	match data.activity:
		GameEnums.Activity.GATHERING:
			return "Working"
		GameEnums.Activity.BUILDING:
			return "Building"
		GameEnums.Activity.MOVING:
			return "Moving"
		GameEnums.Activity.GARRISONED:
			return "Sheltering"
		_:
			return "Idle"


## Workers of these professions tend open fields in plain sight instead of hiding indoors.
const OPEN_AIR_PROFESSIONS: Array[String] = ["farmer", "woodcutter", "stone_miner"]



func _process(_delta: float) -> void:
	# Workers stay out of sight while they work inside their building.
	var inside: bool = (
		data != null
		and data.workplace_id >= 0
		and not OPEN_AIR_PROFESSIONS.has(data.profession_id)
		and data.activity == GameEnums.Activity.IDLE
		and path.is_empty()
		and not _selected
	) or (data != null and data.activity == GameEnums.Activity.GARRISONED)
	if visible == inside:
		visible = not inside


func _physics_process(delta: float) -> void:
	if path.is_empty():
		if velocity != Vector2.ZERO:
			velocity = Vector2.ZERO
		return
	# Movement follows the same pause/speed controls as scheduled simulation.
	# Keep the path intact while paused so a queued order resumes correctly.
	var simulation_speed: float = SimulationManager.get_effective_speed()
	if speed_provider.is_valid():
		simulation_speed *= maxf(0.1, float(speed_provider.call(global_position)))
	if simulation_speed <= 0.0 or delta <= 0.0:
		velocity = Vector2.ZERO
		return
	while (
		_path_index < path.size()
		and global_position.distance_to(path[_path_index]) <= arrival_distance
	):
		_path_index += 1
	if _path_index >= path.size():
		_finish_path()
		return
	var target: Vector2 = path[_path_index]
	var direction: Vector2 = target - global_position
	# Bound displacement to this waypoint to avoid oscillation at high speeds.
	velocity = (
		direction.normalized() * minf(move_speed * simulation_speed * (RUN_FACTOR if running else 1.0), direction.length() / delta)
	)
	move_and_slide()
	global_position = Vector2(
		clampf(global_position.x, world_bounds.position.x, world_bounds.end.x),
		clampf(global_position.y, world_bounds.position.y, world_bounds.end.y)
	)
	if data != null:
		data.position = global_position


func _finish_path() -> void:
	running = false
	path = PackedVector2Array()
	_path_index = 0
	velocity = Vector2.ZERO
	if data != null:
		data.position = global_position
	destination_reached.emit()
