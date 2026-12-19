class_name Effects3D
extends Node3D
## Short particle bursts for the 3D view: wood chips and stone sparks while
## working, hit sparks in fights, dust and debris when buildings are placed,
## finished or demolished, and a poof when a person is created. Each kind has a
## small pool of one-shot CPU particle emitters that are reused round-robin.

const POOL_SIZE: int = 8

var _pools: Dictionary = {}
var _next: Dictionary = {}
## Bursts requested since creation (used by tests).
var burst_count: int = 0
var last_kind: String = ""

# kind: amount, lifetime, speed range, gravity, size, colours, spread (degrees), kind of mesh
const KINDS: Dictionary = {
	"chips": {"amount": 14, "life": 0.8, "speed": [2.0, 4.5], "gravity": 9.0, "size": 0.14, "colors": [Color("#8a5a2b"), Color("#c89a5a")], "spread": 70.0, "mesh": "box"},
	"stone": {"amount": 14, "life": 0.6, "speed": [2.5, 5.0], "gravity": 10.0, "size": 0.12, "colors": [Color("#b8b6ac"), Color("#ffe9a0")], "spread": 80.0, "mesh": "box"},
	"spark": {"amount": 8, "life": 0.35, "speed": [2.0, 4.5], "gravity": 6.0, "size": 0.06, "colors": [Color("#ffd870"), Color("#fff3c0")], "spread": 90.0, "mesh": "box"},
	"hit": {"amount": 10, "life": 0.45, "speed": [1.8, 3.6], "gravity": 5.0, "size": 0.12, "colors": [Color("#fff0d0"), Color("#e86a4a")], "spread": 90.0, "mesh": "box"},
	"dust": {"amount": 12, "life": 1.1, "speed": [0.5, 1.4], "gravity": -0.4, "size": 0.7, "colors": [Color(0.72, 0.64, 0.5, 0.55)], "spread": 85.0, "mesh": "puff"},
	"poof": {"amount": 14, "life": 0.9, "speed": [0.8, 2.2], "gravity": -0.5, "size": 0.35, "colors": [Color(0.95, 0.97, 1.0, 0.8), Color(0.7, 0.85, 1.0, 0.7)], "spread": 90.0, "mesh": "puff"},
	"build": {"amount": 16, "life": 1.0, "speed": [1.5, 3.5], "gravity": 2.0, "size": 0.09, "colors": [Color("#ffe27a"), Color("#fff6c8")], "spread": 80.0, "mesh": "box"},
	"splash": {"amount": 16, "life": 0.7, "speed": [1.8, 4.0], "gravity": 9.0, "size": 0.1, "colors": [Color("#d8f0ff"), Color("#9cc8e8")], "spread": 40.0, "mesh": "box"},
	"foam": {"amount": 6, "life": 1.4, "speed": [0.2, 0.6], "gravity": 0.0, "size": 0.3, "colors": [Color(0.95, 0.98, 1.0, 0.7)], "spread": 85.0, "mesh": "puff"},
	"sparkle": {"amount": 24, "life": 1.3, "speed": [1.5, 3.5], "gravity": -1.0, "size": 0.09, "colors": [Color("#fff2a8"), Color("#9fd8ff")], "spread": 90.0, "mesh": "box"},
	"leaves": {"amount": 14, "life": 1.4, "speed": [1.0, 3.0], "gravity": 2.5, "size": 0.14, "colors": [Color("#4f8a3a"), Color("#8fb84a")], "spread": 80.0, "mesh": "box"},
	"trail": {"amount": 3, "life": 0.5, "speed": [0.0, 0.15], "gravity": 0.0, "size": 0.12, "colors": [Color(0.9, 0.9, 0.9, 0.5)], "spread": 90.0, "mesh": "puff"},
	"debris": {"amount": 22, "life": 1.0, "speed": [2.5, 6.0], "gravity": 11.0, "size": 0.16, "colors": [Color("#6e5535"), Color("#8c8a84"), Color("#a07a4a")], "spread": 75.0, "mesh": "box"},
}


func _ready() -> void:
	for kind: String in KINDS.keys():
		_make_pool(kind)


func _make_pool(kind: String) -> void:
	var spec: Dictionary = KINDS[kind]
	var list: Array[CPUParticles3D] = []
	for i: int in range(POOL_SIZE):
		var emitter := CPUParticles3D.new()
		emitter.emitting = false
		emitter.one_shot = true
		emitter.explosiveness = 1.0
		emitter.amount = int(spec["amount"])
		emitter.lifetime = float(spec["life"])
		emitter.direction = Vector3.UP
		emitter.spread = float(spec["spread"])
		var speed: Array = spec["speed"]
		emitter.initial_velocity_min = float(speed[0])
		emitter.initial_velocity_max = float(speed[1])
		emitter.gravity = Vector3(0.0, -float(spec["gravity"]), 0.0)
		emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var colors: Array = spec["colors"]
		var ramp := Gradient.new()
		ramp.set_color(0, colors[0])
		ramp.set_color(1, Color(colors[colors.size() - 1].r, colors[colors.size() - 1].g, colors[colors.size() - 1].b, 0.0))
		emitter.color_ramp = ramp
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var size: float = float(spec["size"])
		if String(spec["mesh"]) == "puff":
			var sphere := SphereMesh.new()
			sphere.radius = size
			sphere.height = size * 2.0
			sphere.radial_segments = 6
			sphere.rings = 3
			emitter.mesh = sphere
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			emitter.scale_amount_min = 0.5
			emitter.scale_amount_max = 1.3
			var grow := Curve.new()
			grow.add_point(Vector2(0.0, 0.4))
			grow.add_point(Vector2(1.0, 1.6))
			emitter.scale_amount_curve = grow
		else:
			var box := BoxMesh.new()
			box.size = Vector3(size, size, size) * Vector3(1.0, 0.7, 1.4)
			emitter.mesh = box
			emitter.angular_velocity_min = -360.0
			emitter.angular_velocity_max = 360.0
			emitter.scale_amount_min = 0.6
			emitter.scale_amount_max = 1.4
			# Spread the palette over the particles with the colour ramp's start.
			var multi := Gradient.new()
			multi.set_color(0, colors[0])
			multi.set_color(1, colors[colors.size() - 1])
			emitter.color_initial_ramp = multi
			ramp.set_color(0, Color.WHITE)
			ramp.set_color(1, Color(1, 1, 1, 0))
		(emitter.mesh as PrimitiveMesh).material = material
		add_child(emitter)
		list.append(emitter)
	_pools[kind] = list
	_next[kind] = 0


## Fires a burst of `kind` at a world position. `strength` scales the cloud.
func burst(kind: String, position_3d: Vector3, strength: float = 1.0) -> void:
	if not _pools.has(kind):
		return
	var list: Array = _pools[kind]
	var index: int = int(_next[kind])
	_next[kind] = (index + 1) % list.size()
	var emitter: CPUParticles3D = list[index]
	emitter.position = position_3d
	emitter.scale = Vector3.ONE * clampf(strength, 0.3, 4.0)
	emitter.restart()
	emitter.emitting = true
	burst_count += 1
	last_kind = kind


## A ring of bursts over a footprint, e.g. for a collapsing building.
func burst_area(kind: String, centre: Vector3, half_size: float, count: int, strength: float = 1.0) -> void:
	for i: int in range(count):
		var angle: float = TAU * float(i) / float(maxi(1, count))
		var reach: float = half_size * (0.3 if i % 2 == 0 else 0.85)
		burst(kind, centre + Vector3(cos(angle) * reach, 0.1, sin(angle) * reach), strength)
