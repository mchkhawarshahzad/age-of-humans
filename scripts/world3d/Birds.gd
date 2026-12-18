class_name Birds
extends Node3D

## Ambient birds roaming the whole map in flocks: crows, gulls (only when water is
## near), soaring hawks and small songbirds. They do not follow the camera. Decorative.

# species: body colour, wing colour, wingspan (world units), flap rate, flap amplitude
const SPECIES: Dictionary = {
	"crow": {"body": Color("#25252b"), "wing": Color("#1b1b20"), "span": 0.95, "rate": 9.0, "amp": 0.7},
	"gull": {"body": Color("#f1f1ee"), "wing": Color("#b9bfc7"), "span": 1.2, "rate": 6.0, "amp": 0.55},
	"hawk": {"body": Color("#6e4c30"), "wing": Color("#5a3f28"), "span": 1.7, "rate": 2.2, "amp": 0.3},
	"songbird": {"body": Color("#3f78c0"), "wing": Color("#2f5f9e"), "span": 0.42, "rate": 22.0, "amp": 0.9},
	"finch": {"body": Color("#d0583a"), "wing": Color("#8a4a32"), "span": 0.4, "rate": 22.0, "amp": 0.9},
}

var _birds: Array[Dictionary] = []
var _flocks: Array[Dictionary] = []
var _time: float = 0.0
var _has_gulls: bool = false
var _mesh_cache: Dictionary = {}
var _bounds: Rect2 = Rect2(0.0, 0.0, 200.0, 200.0)
var _start: Vector2 = Vector2(100.0, 100.0)
var _initialised: bool = false


## Flocks roam the whole map (x/z in world units); they do not follow the camera.
func set_bounds(bounds: Rect2, start: Vector2) -> void:
	_bounds = bounds
	_start = start
	if not _initialised:
		_initialised = true
		_spawn("hawk", 1, 7.0, 11.0, 0.35, 1.6, true)
		_spawn("hawk", 1, 9.0, 13.0, -0.28, 1.2, true)
		_spawn("crow", 4, 2.6, 10.0, 0.0, 5.0, false)
		_spawn("crow", 3, 2.2, 11.0, 0.0, 4.2, false)
		_spawn("songbird", 5, 1.2, 6.0, 0.0, 3.4, false)
		_spawn("finch", 4, 1.0, 5.5, 0.0, 3.0, false)


func _random_point() -> Vector2:
	return Vector2(
		_bounds.position.x + randf() * _bounds.size.x,
		_bounds.position.y + randf() * _bounds.size.y
	)


func _spawn(species: String, count: int, spread: float, height: float, orbit_speed: float, travel_speed: float, soar: bool) -> void:
	# The first few flocks start near the settlement, the rest anywhere on the map.
	var origin: Vector2 = _random_point()
	if _flocks.size() < 3:
		origin = _start + Vector2(randf_range(-30.0, 30.0), randf_range(-30.0, 30.0))
	var flock: Dictionary = {
		"centre": Vector3(origin.x, 0.0, origin.y), "heading": randf() * TAU, "speed": travel_speed,
		"target": _random_point(), "soar": soar, "orbit": orbit_speed,
	}
	var flock_index: int = _flocks.size()
	_flocks.append(flock)
	for i: int in range(count):
		var bird := Node3D.new()
		var parts: Dictionary = _parts(species)
		var body := MeshInstance3D.new()
		body.mesh = parts["body"]
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bird.add_child(body)
		var left := Node3D.new()
		var left_mesh := MeshInstance3D.new()
		left_mesh.mesh = parts["wing"]
		left_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		left.add_child(left_mesh)
		bird.add_child(left)
		var right := Node3D.new()
		var right_mesh := MeshInstance3D.new()
		right_mesh.mesh = parts["wing_r"]
		right_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		right.add_child(right_mesh)
		bird.add_child(right)
		bird.scale = Vector3.ONE * 1.0
		bird.visible = species != "gull"
		add_child(bird)
		_birds.append({
			"node": bird, "left": left, "right": right, "species": species, "flock": flock_index,
			"spread": spread, "height": height + (randf() - 0.5) * 1.2,
			"phase": randf() * TAU, "wobble": randf() * TAU,
			"offset": Vector3((randf() - 0.5) * 2.0 * spread, (randf() - 0.5), (randf() - 0.5) * 2.0 * spread),
		})


## Gulls join (as one more roaming flock) once there is water in view.
func set_water(amount: float) -> void:
	var want: bool = amount > 0.08
	if want and not _has_gulls and _initialised:
		_has_gulls = true
		_spawn("gull", 3, 3.0, 10.0, 0.0, 3.8, false)
	for entry: Dictionary in _birds:
		if String(entry["species"]) == "gull":
			(entry["node"] as Node3D).visible = want


func _move_flocks(delta: float) -> void:
	for flock: Dictionary in _flocks:
		var centre: Vector3 = flock["centre"]
		var target: Vector2 = flock["target"]
		var to_target: Vector2 = target - Vector2(centre.x, centre.z)
		if to_target.length() < 10.0:
			flock["target"] = _random_point()
			to_target = (flock["target"] as Vector2) - Vector2(centre.x, centre.z)
		var wanted: float = atan2(to_target.y, to_target.x)
		var heading: float = float(flock["heading"])
		heading += clampf(wrapf(wanted - heading, -PI, PI), -0.5 * delta, 0.5 * delta)
		flock["heading"] = heading
		var step: float = float(flock["speed"]) * delta
		centre.x += cos(heading) * step
		centre.z += sin(heading) * step
		flock["centre"] = centre


func update(delta: float, _view_centre: Vector3) -> void:
	_time += delta
	_move_flocks(delta)
	for entry: Dictionary in _birds:
		var node: Node3D = entry["node"] as Node3D
		if not node.visible:
			continue
		var flock: Dictionary = _flocks[int(entry["flock"])]
		var info: Dictionary = SPECIES[String(entry["species"])]
		var centre: Vector3 = flock["centre"]
		var height: float = float(entry["height"]) + 0.8 * sin(_time * 0.5 + float(entry["wobble"]))
		var offset: Vector3 = entry["offset"]
		var yaw: float
		var bank: float = 0.0
		if bool(flock["soar"]):
			# Raptors circle on the thermals while the circle itself drifts across the map.
			var orbit_speed: float = float(flock["orbit"])
			var angle: float = _time * orbit_speed + float(entry["phase"])
			var radius: float = float(entry["spread"]) + 1.5 * sin(_time * 0.3 + float(entry["wobble"]))
			node.position = Vector3(centre.x + cos(angle) * radius, height, centre.z + sin(angle) * radius)
			var direction: float = signf(orbit_speed)
			yaw = atan2(-sin(angle) * direction, cos(angle) * direction)
			bank = -0.25 * direction
		else:
			var drift := Vector3(sin(_time * 0.7 + float(entry["wobble"])) * 0.6, 0.0, cos(_time * 0.6 + float(entry["wobble"])) * 0.6)
			node.position = Vector3(centre.x, height, centre.z) + offset + drift
			var heading: float = float(flock["heading"])
			yaw = atan2(cos(heading), sin(heading))
		node.rotation = Vector3(0.0, yaw, bank)
		var flap: float = sin(_time * float(info["rate"]) + float(entry["wobble"]))
		if String(entry["species"]) == "hawk":
			flap *= maxf(0.0, sin(_time * 0.4 + float(entry["wobble"])) + 0.4)
		(entry["left"] as Node3D).rotation.z = flap * float(info["amp"])
		(entry["right"] as Node3D).rotation.z = -flap * float(info["amp"])


func _parts(species: String) -> Dictionary:
	if _mesh_cache.has(species):
		return _mesh_cache[species]
	var info: Dictionary = SPECIES[species]
	var span: float = float(info["span"])
	var body_colour: Color = info["body"]
	var wing_colour: Color = info["wing"]
	var length: float = span * 0.42
	var st: SurfaceTool = LowPoly.begin()
	LowPoly.sphere(st, Vector3.ZERO, length * 0.5, body_colour, Vector3(0.7, 0.62, 1.2), 4, 6)
	LowPoly.sphere(st, Vector3(0.0, length * 0.1, length * 0.55), length * 0.2, body_colour, Vector3.ONE, 3, 5)
	LowPoly.sphere(st, Vector3(0.0, length * 0.07, length * 0.78), length * 0.07, Color("#e0a63a"), Vector3(0.6, 0.6, 1.4), 3, 4)
	LowPoly.sphere(st, Vector3(0.0, 0.0, -length * 0.7), length * 0.22, wing_colour, Vector3(1.2, 0.2, 1.6), 3, 5)
	var body: ArrayMesh = LowPoly.finish(st)
	var wing_st: SurfaceTool = LowPoly.begin()
	LowPoly.sphere(wing_st, Vector3(-span * 0.27, 0.0, 0.0), span * 0.27, wing_colour, Vector3(1.0, 0.07, 0.55), 3, 6)
	var wing: ArrayMesh = LowPoly.finish(wing_st)
	var wing_r_st: SurfaceTool = LowPoly.begin()
	LowPoly.sphere(wing_r_st, Vector3(span * 0.27, 0.0, 0.0), span * 0.27, wing_colour, Vector3(1.0, 0.07, 0.55), 3, 6)
	var result: Dictionary = {"body": body, "wing": wing, "wing_r": LowPoly.finish(wing_r_st)}
	_mesh_cache[species] = result
	return result
