class_name Villager
extends CharacterBody2D

## Presentation and movement for one villager.
## The node counter-rotates with the camera so character art always stays upright.

signal destination_reached

var data: VillagerData = null
var move_speed: float = 96.0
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
	arrival_distance = maxf(1.0, config.get_float("population.arrival_distance", 8.0))
	world_bounds = bounds
	global_position = data.position
	velocity = Vector2.ZERO
	queue_redraw()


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


func set_path(points: PackedVector2Array) -> void:
	path = points.duplicate()
	_path_index = 0
	if path.is_empty():
		velocity = Vector2.ZERO


func has_reached_destination() -> bool:
	return path.is_empty()


func set_camera_rotation(radians: float) -> void:
	rotation = radians
	queue_redraw()


func set_selected(value: bool) -> void:
	if _selected == value:
		return
	_selected = value
	queue_redraw()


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

var _walk := WalkCycle.new()


func _process(_delta: float) -> void:
	if _walk.update(global_position, rotation) and visible:
		queue_redraw()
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
		direction.normalized() * minf(move_speed * simulation_speed, direction.length() / delta)
	)
	move_and_slide()
	global_position = Vector2(
		clampf(global_position.x, world_bounds.position.x, world_bounds.end.x),
		clampf(global_position.y, world_bounds.position.y, world_bounds.end.y)
	)
	if data != null:
		data.position = global_position


func _finish_path() -> void:
	path = PackedVector2Array()
	_path_index = 0
	velocity = Vector2.ZERO
	if data != null:
		data.position = global_position
	destination_reached.emit()


func _draw() -> void:
	var profession: String = data.profession_id if data != null else "woodcutter"
	var coat: Color = _coat_color(profession)
	if _selected:
		draw_arc(Vector2.ZERO, 13.0, 0.0, TAU, 24, Color("#f4d67a"), 2.0)
	draw_circle(Vector2(1.5, 5.0), 8.0, Color(0.05, 0.08, 0.05, 0.35))
	var art: Texture2D = CharacterSprites.sprite(profession)
	_walk.apply(self)
	if art != null:
		var k: float = 0.68 if data != null and data.life_stage == GameEnums.LifeStage.CHILD else 1.0
		draw_texture_rect(art, Rect2(-20.0 * k, 10.0 - 44.0 * k, 40.0 * k, 44.0 * k), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if data != null and data.health < 35.0:
			draw_circle(Vector2(12, -30), 2.5, Color("#d9534f"))
		return
	# Readable silhouette, coat, belt and boots at the default camera zoom.
	draw_rect(Rect2(-5.5, -1.5, 11.0, 9.0), coat.darkened(0.28))
	draw_rect(Rect2(-4.5, -1.5, 9.0, 7.5), coat)
	draw_rect(Rect2(-5.0, 3.5, 10.0, 1.5), Color("#593e2a"))
	draw_rect(Rect2(-4.5, 6.0 + _walk.foot(-1), 3.5, 3.0), Color("#40352a"))
	draw_rect(Rect2(1.0, 6.0 + _walk.foot(1), 3.5, 3.0), Color("#40352a"))
	draw_circle(Vector2(0.0, -6.0), 4.5, Color("#d9b08a"))
	draw_rect(Rect2(-4.5, -10.0, 9.0, 3.0), Color("#5b4630"))
	draw_line(Vector2(-3.0, -9.0), Vector2(3.0, -9.0), Color("#9b7b52"), 1.0)
	if profession == "soldier":
		# Iron cap and a spear so soldiers stand out from civilians.
		draw_rect(Rect2(-4.5, -10.5, 9.0, 4.0), Color("#6c7076"))
		draw_line(Vector2(7.0, -12.0), Vector2(7.0, 9.0), Color("#6b4a2e"), 2.0)
		draw_rect(Rect2(6.0, -15.0, 2.0, 4.0), Color("#c9ccd1"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if data != null and data.health < 35.0:
		draw_circle(Vector2(7, -8), 2.0, Color("#d9534f"))


func _coat_color(profession: String) -> Color:
	match profession:
		"woodcutter":
			return Color("#5c7f4d")
		"builder":
			return Color("#a4763f")
		"farmer":
			return Color("#b59a54")
		"soldier":
			return Color("#8c4b45")
		_:
			return Color("#6b7892")
