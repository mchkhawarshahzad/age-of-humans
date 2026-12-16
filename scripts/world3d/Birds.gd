class_name Birds
extends Node3D

## Ambient birds wheeling over the camera's view: crows, gulls (only when water
## is near), soaring hawks and flocks of small songbirds. Purely decorative.

# species: body colour, wing colour, wingspan (world units), flap rate, flap amplitude
const SPECIES: Dictionary = {
	"crow": {"body": Color("#25252b"), "wing": Color("#1b1b20"), "span": 0.95, "rate": 9.0, "amp": 0.7},
	"gull": {"body": Color("#f1f1ee"), "wing": Color("#b9bfc7"), "span": 1.2, "rate": 6.0, "amp": 0.55},
	"hawk": {"body": Color("#6e4c30"), "wing": Color("#5a3f28"), "span": 1.7, "rate": 2.2, "amp": 0.3},
	"songbird": {"body": Color("#3f78c0"), "wing": Color("#2f5f9e"), "span": 0.42, "rate": 22.0, "amp": 0.9},
	"finch": {"body": Color("#d0583a"), "wing": Color("#8a4a32"), "span": 0.4, "rate": 22.0, "amp": 0.9},
}

var _birds: Array[Dictionary] = []
var _time: float = 0.0
var _centre: Vector3 = Vector3.ZERO
var _has_gulls: bool = false
var _mesh_cache: Dictionary = {}


func _ready() -> void:
	_spawn("hawk", 1, 13.0, 9.5, 0.09)
	_spawn("hawk", 1, 19.0, 11.0, -0.07)
	_spawn("crow", 3, 9.0, 6.0, 0.16)
	_spawn("songbird", 4, 7.0, 3.2, 0.3)
	_spawn("finch", 3, 6.0, 2.6, -0.28)


func _spawn(species: String, count: int, radius: float, height: float, speed: float) -> void:
	var group_phase: float = randf() * TAU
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
		bird.scale = Vector3.ONE * 1.4
		bird.visible = species != "gull"
		add_child(bird)
		_birds.append({
			"node": bird, "left": left, "right": right, "species": species,
			"radius": radius * (0.85 + 0.3 * randf()), "height": height + (randf() - 0.5) * 1.2,
			"speed": speed, "phase": group_phase + float(i) * (0.12 if species in ["songbird", "finch"] else 1.7),
			"wobble": randf() * TAU, "offset": Vector3((randf() - 0.5) * 2.0, (randf() - 0.5), (randf() - 0.5) * 2.0),
		})


## Gulls join once there is water in view.
func set_water(amount: float) -> void:
	var want: bool = amount > 0.08
	if want and not _has_gulls:
		_has_gulls = true
		_spawn("gull", 3, 10.0, 7.0, 0.14)
	for entry: Dictionary in _birds:
		if String(entry["species"]) == "gull":
			(entry["node"] as Node3D).visible = want


func update(delta: float, view_centre: Vector3) -> void:
	_time += delta
	_centre = _centre.lerp(view_centre, clampf(delta * 0.6, 0.0, 1.0))
	for entry: Dictionary in _birds:
		var node: Node3D = entry["node"] as Node3D
		if not node.visible:
			continue
		var info: Dictionary = SPECIES[String(entry["species"])]
		var angle: float = _time * float(entry["speed"]) + float(entry["phase"])
		var radius: float = float(entry["radius"]) + 1.5 * sin(_time * 0.3 + float(entry["wobble"]))
		var height: float = float(entry["height"]) + 0.8 * sin(_time * 0.5 + float(entry["wobble"]))
		var offset: Vector3 = entry["offset"]
		node.position = _centre + Vector3(cos(angle) * radius, height, sin(angle) * radius) + offset
		var direction: float = signf(float(entry["speed"]))
		var velocity := Vector3(-sin(angle), 0.0, cos(angle)) * direction
		node.rotation = Vector3(0.0, atan2(velocity.x, velocity.z), -0.25 * direction)
		# Hawks glide between lazy flaps; the rest flap steadily.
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
