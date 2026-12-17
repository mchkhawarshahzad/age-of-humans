class_name Effects2D
extends Node2D
## Particle effects for units in the flat 2D view: wood chips, stone sparks and
## hammer dust while working, hit sparks in fights, and a poof when a villager,
## soldier or raider is created. Particles are tiny rectangles and circles
## drawn from one list (capped), so the cost stays small. Nothing is emitted
## while the 3D view is active; Effects3D covers that view.

const MAX_PARTICLES: int = 400
const WORK_INTERVAL: float = 0.9

# kind: colours, count, speed range (px/s), gravity (px/s^2), life (s), size (px), shape, up bias
const KINDS: Dictionary = {
	"chips": {"colors": [Color("#8a5a2b"), Color("#c89a5a")], "count": 7, "speed": [40.0, 95.0], "gravity": 260.0, "life": 0.55, "size": 2.6, "shape": "rect", "up": 0.7},
	"stone": {"colors": [Color("#b8b6ac"), Color("#ffe9a0")], "count": 8, "speed": [50.0, 110.0], "gravity": 280.0, "life": 0.5, "size": 2.4, "shape": "rect", "up": 0.7},
	"spark": {"colors": [Color("#ffd870"), Color("#fff3c0")], "count": 6, "speed": [45.0, 100.0], "gravity": 150.0, "life": 0.35, "size": 2.0, "shape": "rect", "up": 0.5},
	"hit": {"colors": [Color("#fff0d0"), Color("#e86a4a")], "count": 8, "speed": [40.0, 90.0], "gravity": 120.0, "life": 0.4, "size": 2.6, "shape": "rect", "up": 0.3},
	"dust": {"colors": [Color(0.72, 0.64, 0.5, 0.6)], "count": 6, "speed": [8.0, 26.0], "gravity": -12.0, "life": 0.9, "size": 5.0, "shape": "circle", "up": 0.6},
	"poof": {"colors": [Color(0.95, 0.97, 1.0, 0.8), Color(0.7, 0.85, 1.0, 0.7)], "count": 12, "speed": [14.0, 48.0], "gravity": -20.0, "life": 0.8, "size": 4.0, "shape": "circle", "up": 0.5},
}

var population_manager: PopulationManager = null
var military_system: MilitarySystem = null
var world_view: WorldView = null
var burst_count: int = 0
var last_kind: String = ""
## Nothing is emitted before this engine time (new games and loads).
var muted_until_msec: int = 0

var _particles: Array[Dictionary] = []
var _work_timers: Dictionary = {}
var _known_enemies: Dictionary = {}
var _known_people: Dictionary = {}
var _poll: float = 0.0
var _rng := RandomNumberGenerator.new()


func setup(population: PopulationManager, military: MilitarySystem, view: WorldView) -> void:
	population_manager = population
	military_system = military
	world_view = view
	z_index = 20
	_rng.randomize()
	military_system.attack_performed.connect(_on_attack)
	military_system.soldier_trained.connect(_on_soldier_trained)


## Mutes effects briefly and forgets who exists: used on new game and load.
func reset(quiet_seconds: float = 0.6) -> void:
	_particles.clear()
	_work_timers.clear()
	_known_enemies.clear()
	_known_people.clear()
	muted_until_msec = Time.get_ticks_msec() + int(quiet_seconds * 1000.0)
	queue_redraw()


func is_flat_view() -> bool:
	return world_view == null or world_view.view3d == null or not world_view.view3d.is_active()


func _can_emit() -> bool:
	return is_flat_view() and Time.get_ticks_msec() >= muted_until_msec


## Fires a burst of `kind` at a world position.
func burst(kind: String, world_position: Vector2, strength: float = 1.0) -> void:
	if not KINDS.has(kind) or not _can_emit():
		return
	var spec: Dictionary = KINDS[kind]
	var colors: Array = spec["colors"]
	var speed: Array = spec["speed"]
	var count: int = maxi(1, int(round(float(spec["count"]) * clampf(strength, 0.3, 3.0))))
	for i: int in range(count):
		if _particles.size() >= MAX_PARTICLES:
			_particles.pop_front()
		var angle: float = -PI * 0.5 + _rng.randf_range(-PI, PI) * (1.0 - float(spec["up"]) * 0.55)
		var velocity: Vector2 = Vector2.from_angle(angle) * _rng.randf_range(float(speed[0]), float(speed[1]))
		_particles.append({
			"pos": world_position, "vel": velocity, "life": float(spec["life"]), "max": float(spec["life"]),
			"color": colors[_rng.randi() % colors.size()], "size": float(spec["size"]) * _rng.randf_range(0.7, 1.3),
			"gravity": float(spec["gravity"]), "shape": String(spec["shape"]),
		})
	burst_count += 1
	last_kind = kind
	queue_redraw()


func _on_attack(_kind: String, _attacker_id: int, target_position: Vector2) -> void:
	burst("hit", target_position + Vector2(0.0, -12.0), 1.0)


func _on_soldier_trained(villager_id: int) -> void:
	var node: Villager = population_manager.get_villager_node(villager_id) if population_manager != null else null
	if node != null:
		burst("poof", node.global_position + Vector2(0.0, -8.0), 1.3)


func _process(delta: float) -> void:
	if not is_flat_view():
		if not _particles.is_empty():
			_particles.clear()
			queue_redraw()
		return
	var step: float = delta * SimulationManager.get_effective_speed()
	_poll += delta
	if _poll >= 0.25:
		_poll = 0.0
		_watch_new_units()
	if step > 0.0:
		_work_effects(step)
	if _particles.is_empty():
		return
	var alive: Array[Dictionary] = []
	for particle: Dictionary in _particles:
		particle["life"] = float(particle["life"]) - delta
		if float(particle["life"]) <= 0.0:
			continue
		var velocity: Vector2 = particle["vel"]
		velocity.y += float(particle["gravity"]) * delta
		particle["vel"] = velocity
		particle["pos"] = Vector2(particle["pos"]) + velocity * delta
		alive.append(particle)
	_particles = alive
	queue_redraw()


## New villagers and raiders get a poof / dust cloud (the first scan only learns).
func _watch_new_units() -> void:
	if population_manager != null:
		var seen: Dictionary = {}
		for node: Villager in population_manager.get_all_nodes():
			if node.data == null:
				continue
			seen[node.data.id] = true
			if not _known_people.has(node.data.id) and not _known_people.is_empty():
				burst("poof", node.global_position + Vector2(0.0, -8.0), 1.2)
		_known_people = seen
	if military_system != null:
		var enemies: Dictionary = {}
		for id: Variant in military_system.enemies.keys():
			enemies[id] = true
			var raider: Raider = military_system.enemies[id] as Raider
			if raider != null and not raider.is_structure() and not _known_enemies.has(id) and not _known_enemies.is_empty():
				burst("dust", raider.global_position, 0.9)
		_known_enemies = enemies


## While someone works in view, a swing lands about every WORK_INTERVAL seconds.
func _work_effects(step: float) -> void:
	if population_manager == null or not _can_emit():
		return
	var view_rect: Rect2 = _visible_world_rect()
	for node: Villager in population_manager.get_all_nodes():
		if node.data == null or not node.visible:
			continue
		var activity: int = node.data.activity
		if node.velocity.length() > 4.0 or (activity != GameEnums.Activity.GATHERING and activity != GameEnums.Activity.BUILDING):
			_work_timers.erase(node.data.id)
			continue
		if not view_rect.has_point(node.global_position):
			continue
		var timer: float = float(_work_timers.get(node.data.id, fposmod(float(node.data.id) * 0.37, WORK_INTERVAL))) + step
		if timer < WORK_INTERVAL:
			_work_timers[node.data.id] = timer
			continue
		_work_timers[node.data.id] = timer - WORK_INTERVAL
		var spot: Vector2 = node.global_position + Vector2(10.0, -10.0)
		match node.data.profession_id:
			"woodcutter":
				burst("chips", spot)
			"stone_miner", "iron_miner", "gold_miner":
				burst("stone", spot)
				burst("spark", spot, 0.6)
			_:
				if activity == GameEnums.Activity.BUILDING:
					burst("spark", spot, 0.6)
					burst("dust", node.global_position + Vector2(8.0, 4.0), 0.5)


func _visible_world_rect() -> Rect2:
	var inverse: Transform2D = get_viewport().get_canvas_transform().affine_inverse()
	return inverse * get_viewport_rect()


func _draw() -> void:
	for particle: Dictionary in _particles:
		var fade: float = clampf(float(particle["life"]) / float(particle["max"]), 0.0, 1.0)
		var color: Color = particle["color"]
		color.a *= fade
		var size: float = float(particle["size"])
		var at: Vector2 = particle["pos"]
		if String(particle["shape"]) == "circle":
			draw_circle(at, size * (1.6 - 0.6 * fade), color)
		else:
			draw_rect(Rect2(at - Vector2(size, size) * 0.5, Vector2(size, size)), color)
