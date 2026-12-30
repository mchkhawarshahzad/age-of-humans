class_name BuildingInteriors
extends RefCounted
## Cut-away interiors for every building that can be opened by selecting it: low-poly furniture and
## equipment laid out on a floor that matches the footprint. Nodes carrying `spin_axis` / `spin_speed`
## metadata are turned by the view (millstones about y, gear wheels about z) so a working building shows moving machinery.
##
## Houses keep their own bunk-bed interior (Models3D.house_interior).

## Building id -> interior builder name. Anything not listed has no cut-away.
const KINDS: Dictionary = {
	"house": "house", "tavern": "tavern", "barracks": "barracks", "archery_range": "range", "stable": "stable",
	"siege_workshop": "workshop", "mill": "mill", "bakery": "bakery", "smithy": "smithy",
	"storage": "store", "granary": "store", "warehouse": "store", "tower": "tower", "guard_post": "tower",
	"keep": "keep", "chapel": "chapel", "market": "store",
}
## World units per footprint cell in the building models.
const CELL: float = 1.65

const WOOD: Color = Color("#7a5430")
const DARK_WOOD: Color = Color("#5a3d22")
const PLANK: Color = Color("#8a6a42")
const STONE: Color = Color("#8d8a84")
const SACK: Color = Color("#c8b98a")
const FLOUR: Color = Color("#efe9d6")
const HAY: Color = Color("#d4b45a")


static func has_interior(definition_id: String) -> bool:
	return KINDS.has(definition_id)


## The interior node for a building, sized to its footprint (in cells).
static func build(definition_id: String, footprint: Vector2i) -> Node3D:
	var kind: String = String(KINDS.get(definition_id, ""))
	if kind == "" or kind == "house":
		return Models3D.house_interior()
	var width: float = maxf(2.0, float(footprint.x) * CELL - 0.3)
	var depth: float = maxf(2.0, float(footprint.y) * CELL - 0.3)
	var holder := Node3D.new()
	holder.name = "Interior_" + kind
	var st: SurfaceTool = LowPoly.begin()
	LowPoly.box(st, Vector3(0, 0.03, 0), Vector3(width, 0.06, depth), PLANK)
	var spinners: Array[Node3D] = []
	var light_at: Vector3 = Vector3(0, 1.0, 0)
	var light_colour: Color = Color("#ffa24a")
	match kind:
		"tavern":
			_tavern(st, width, depth)
			light_at = Vector3(0, 1.1, 0)
		"barracks":
			_barracks(st, width, depth)
			light_colour = Color("#ffd9a0")
		"range":
			_range(st, width, depth)
		"stable":
			_stable(st, width, depth)
		"workshop":
			_workshop(st, width, depth)
			spinners.append(_gear(holder, Vector3(-width * 0.25, 0.7, -depth * 0.3), 0.55, 1.2))
		"mill":
			_mill(st, width, depth)
			spinners.append(_millstone(holder, Vector3(0, 0.62, 0), 0.62))
			spinners.append(_gear(holder, Vector3(0, 1.45, -depth * 0.28), 0.4, -1.6))
		"bakery":
			_bakery(st, width, depth)
		"smithy":
			_smithy(st, width, depth)
			light_colour = Color("#ff7a2a")
		"store":
			_store(st, width, depth)
		"tower":
			_tower(st, width, depth)
		"keep":
			_keep(st, width, depth)
		"chapel":
			_chapel(st, width, depth)
			light_colour = Color("#ffe6b0")
	holder.add_child(Models3D.mesh_instance(LowPoly.finish(st)))
	holder.set_meta("size", Vector2(width, depth))
	var glow := OmniLight3D.new()
	glow.light_color = light_colour
	glow.omni_range = maxf(width, depth) * 1.6
	glow.light_energy = 1.3
	glow.position = light_at
	holder.add_child(glow)
	return holder


## Where the `index`-th resident of a garrison stands on the floor of an interior of the given size: two
## rows across the room, a little apart so the figures do not overlap. Returns the position and the yaw.
static func garrison_spot(index: int, size: Vector2) -> Dictionary:
	var columns: int = 4
	var col: int = index % columns
	var row: int = index / columns
	var x: float = lerpf(-size.x * 0.34, size.x * 0.34, float(col) / float(columns - 1))
	var z: float = size.y * 0.04 - float(row) * 0.9 + 0.2
	return {"position": Vector3(x, 0.06, z), "yaw": 0.35 * (float(col) - 1.5)}


# --- Furniture helpers (all take the surface being built) -------------------------------

static func _table(st: SurfaceTool, at: Vector3, size: Vector2, colour: Color = WOOD) -> void:
	LowPoly.box(st, at + Vector3(0, 0.55, 0), Vector3(size.x, 0.08, size.y), colour)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			LowPoly.box(st, at + Vector3(sx * (size.x * 0.5 - 0.06), 0.27, sz * (size.y * 0.5 - 0.06)), Vector3(0.07, 0.54, 0.07), DARK_WOOD)


static func _stool(st: SurfaceTool, at: Vector3) -> void:
	LowPoly.cylinder(st, at, 0.14, 0.34, 6, WOOD)


static func _barrel(st: SurfaceTool, at: Vector3, colour: Color = Color("#6b4a2e")) -> void:
	LowPoly.cylinder(st, at, 0.22, 0.55, 8, colour)
	LowPoly.cylinder(st, at + Vector3(0, 0.18, 0), 0.235, 0.05, 8, Color("#3d3a36"))


static func _crate(st: SurfaceTool, at: Vector3, size: float = 0.5, colour: Color = Color("#8a6a42")) -> void:
	LowPoly.box(st, at + Vector3(0, size * 0.5, 0), Vector3(size, size, size), colour)
	LowPoly.box(st, at + Vector3(0, size * 0.5, 0), Vector3(size * 1.03, size * 0.12, size * 1.03), DARK_WOOD)


static func _sack(st: SurfaceTool, at: Vector3, colour: Color = SACK) -> void:
	LowPoly.cylinder(st, at, 0.2, 0.42, 6, colour, Transform3D.IDENTITY, 0.12)


static func _bunk(st: SurfaceTool, at: Vector3, blanket: Color) -> void:
	LowPoly.box(st, at + Vector3(0, 0.17, 0), Vector3(0.62, 0.22, 1.7), DARK_WOOD)
	LowPoly.box(st, at + Vector3(0, 0.32, 0), Vector3(0.54, 0.1, 1.6), Color("#e6dcc0"))
	LowPoly.box(st, at + Vector3(0, 0.38, 0.35), Vector3(0.56, 0.08, 0.9), blanket)
	LowPoly.box(st, at + Vector3(0, 0.4, -0.7), Vector3(0.4, 0.1, 0.24), Color("#f1ede0"))


static func _rack(st: SurfaceTool, at: Vector3, length: float, spears: bool = true) -> void:
	LowPoly.box(st, at + Vector3(0, 0.3, 0), Vector3(length, 0.06, 0.2), DARK_WOOD)
	LowPoly.box(st, at + Vector3(0, 0.9, 0), Vector3(length, 0.06, 0.2), DARK_WOOD)
	for sx: float in [-1.0, 1.0]:
		LowPoly.box(st, at + Vector3(sx * length * 0.5, 0.6, 0), Vector3(0.06, 1.2, 0.2), DARK_WOOD)
	var count: int = int(length / 0.22)
	for k: int in range(count):
		var x: float = -length * 0.5 + 0.15 + float(k) * (length - 0.3) / maxf(1.0, float(count - 1))
		if spears:
			LowPoly.box(st, at + Vector3(x, 0.75, 0), Vector3(0.035, 1.4, 0.035), Color("#6b4a2e"))
			LowPoly.cone(st, at + Vector3(x, 1.4, 0), 0.05, 0.16, 4, Color("#c9ccd2"))
		else:
			LowPoly.box(st, at + Vector3(x, 0.65, 0.0), Vector3(0.03, 0.7, 0.07), Color("#6b4a2e"))


static func _shield(st: SurfaceTool, at: Vector3, colour: Color) -> void:
	LowPoly.cylinder(st, at, 0.24, 0.06, 8, colour, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))
	LowPoly.cylinder(st, at + Vector3(0, 0.0, 0.03), 0.07, 0.05, 6, Color("#c9a24a"), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))


static func _gear(holder: Node3D, at: Vector3, radius: float, speed: float) -> Node3D:
	var st: SurfaceTool = LowPoly.begin()
	LowPoly.cylinder(st, Vector3.ZERO, radius, 0.1, 8, Color("#6b4a2e"), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))
	for k: int in range(8):
		var angle: float = TAU * float(k) / 8.0
		LowPoly.box(st, Vector3(cos(angle), sin(angle), 0.0) * radius, Vector3(0.1, 0.1, 0.1), DARK_WOOD)
	var gear: Node3D = Models3D.mesh_instance(LowPoly.finish(st))
	gear.name = "Spin"
	gear.set_meta("spin_axis", "z")
	gear.set_meta("spin_speed", speed)
	gear.position = at
	holder.add_child(gear)
	return gear


static func _millstone(holder: Node3D, at: Vector3, radius: float) -> Node3D:
	var st: SurfaceTool = LowPoly.begin()
	LowPoly.cylinder(st, Vector3.ZERO, radius, 0.16, 12, Color("#a8a49c"))
	LowPoly.cylinder(st, Vector3(0, 0.16, 0), radius * 0.2, 0.08, 6, Color("#6b6862"))
	for k: int in range(6):
		var angle: float = TAU * float(k) / 6.0
		LowPoly.box(st, Vector3(cos(angle), 0.17, sin(angle)) * radius * 0.6, Vector3(0.05, 0.02, radius * 0.5), Color("#8b877f"), Transform3D(Basis(Vector3.UP, -angle), Vector3.ZERO))
	var stone: Node3D = Models3D.mesh_instance(LowPoly.finish(st))
	stone.name = "Spin"
	stone.set_meta("spin_axis", "y")
	stone.set_meta("spin_speed", 1.4)
	stone.position = at
	holder.add_child(stone)
	return stone


# --- Interiors ---------------------------------------------------------------------------

static func _tavern(st: SurfaceTool, w: float, d: float) -> void:
	# Bar along the back wall with kegs behind it, three tables with stools, a hearth.
	LowPoly.box(st, Vector3(0, 0.5, -d * 0.36), Vector3(w * 0.7, 0.9, 0.35), DARK_WOOD)
	LowPoly.box(st, Vector3(0, 0.98, -d * 0.36), Vector3(w * 0.74, 0.08, 0.42), WOOD)
	for k: int in range(3):
		_barrel(st, Vector3(-w * 0.28 + float(k) * w * 0.28, 0.0, -d * 0.46), Color("#6b4a2e"))
	for spot: Vector2 in [Vector2(-0.3, 0.1), Vector2(0.28, 0.12), Vector2(0.0, 0.38)]:
		var at := Vector3(spot.x * w, 0.0, spot.y * d)
		_table(st, at, Vector2(0.7, 0.7))
		for off: Vector2 in [Vector2(-0.5, 0), Vector2(0.5, 0), Vector2(0, -0.5)]:
			_stool(st, at + Vector3(off.x, 0, off.y))
		LowPoly.cylinder(st, at + Vector3(0.1, 0.59, 0.05), 0.05, 0.13, 6, Color("#b0803a"))  # a tankard
	LowPoly.box(st, Vector3(w * 0.42, 0.45, 0.0), Vector3(0.3, 0.9, 0.9), STONE)  # hearth
	LowPoly.box(st, Vector3(w * 0.42 - 0.17, 0.4, 0.0), Vector3(0.1, 0.4, 0.6), Color("#1c1813"))


static func _barracks(st: SurfaceTool, w: float, d: float) -> void:
	var blankets: Array[Color] = [Color("#9a3f2c"), Color("#2c4f9a")]
	for k: int in range(3):
		var x: float = -w * 0.34 + float(k) * w * 0.17
		_bunk(st, Vector3(x, 0.0, -d * 0.12), blankets[k % 2])
		_bunk(st, Vector3(x, 0.0, d * 0.34), blankets[(k + 1) % 2])
	_rack(st, Vector3(w * 0.36, 0.0, -d * 0.42), w * 0.22)
	_rack(st, Vector3(w * 0.36, 0.0, d * 0.42), w * 0.22, false)
	_table(st, Vector3(w * 0.3, 0.0, 0.0), Vector2(0.9, 0.55))
	for k: int in range(3):
		_shield(st, Vector3(-w * 0.34 + float(k) * w * 0.34, 0.9, -d * 0.48), [Color("#9a3f2c"), Color("#2c4f9a"), Color("#c9a24a")][k])


static func _range(st: SurfaceTool, w: float, d: float) -> void:
	# A bow rack, quivers in a barrel, a straw target and a bench to string bows on.
	_rack(st, Vector3(-w * 0.3, 0.0, -d * 0.4), w * 0.3, false)
	_barrel(st, Vector3(w * 0.3, 0.0, -d * 0.38))
	for k: int in range(6):
		LowPoly.box(st, Vector3(w * 0.3 - 0.1 + float(k) * 0.04, 0.78, -d * 0.38 + float(k % 2) * 0.05), Vector3(0.025, 0.4, 0.025), Color("#d8d0b8"))
	LowPoly.cylinder(st, Vector3(w * 0.3, 0.0, d * 0.25), 0.4, 0.14, 10, HAY)
	LowPoly.cylinder(st, Vector3(w * 0.3, 0.14, d * 0.25), 0.28, 0.05, 10, Color("#a8321f"))
	LowPoly.cylinder(st, Vector3(w * 0.3, 0.19, d * 0.25), 0.14, 0.05, 10, Color("#e6dcc0"))
	_table(st, Vector3(-w * 0.15, 0.0, d * 0.2), Vector2(1.0, 0.45))
	for k: int in range(3):
		LowPoly.box(st, Vector3(-w * 0.15 - 0.3 + float(k) * 0.3, 0.62, d * 0.2), Vector3(0.55, 0.03, 0.05), Color("#6b4a2e"), Transform3D(Basis(Vector3.UP, 0.4 * float(k - 1)), Vector3.ZERO))


static func _stable(st: SurfaceTool, w: float, d: float) -> void:
	for k: int in range(3):
		var x: float = -w * 0.32 + float(k) * w * 0.32
		LowPoly.box(st, Vector3(x + w * 0.16, 0.5, -d * 0.1), Vector3(0.07, 1.0, d * 0.7), DARK_WOOD)  # stall divider
		LowPoly.box(st, Vector3(x, 0.07, -d * 0.12), Vector3(w * 0.26, 0.14, d * 0.5), HAY)  # straw bed
		LowPoly.box(st, Vector3(x, 0.4, -d * 0.44), Vector3(w * 0.2, 0.18, 0.3), WOOD)  # feeding trough
		LowPoly.box(st, Vector3(x, 0.52, -d * 0.44), Vector3(w * 0.18, 0.05, 0.22), HAY)
	for k: int in range(3):  # saddles on a rail
		LowPoly.box(st, Vector3(w * 0.4, 0.85, -d * 0.1 + float(k) * 0.5), Vector3(0.3, 0.1, 0.4), Color("#6b3d22"))
	LowPoly.box(st, Vector3(w * 0.45, 0.4, d * 0.3), Vector3(0.3, 0.8, 1.1), DARK_WOOD)
	LowPoly.cylinder(st, Vector3(-w * 0.3, 0.0, d * 0.38), 0.35, 0.5, 8, HAY)
	LowPoly.cylinder(st, Vector3(-w * 0.1, 0.0, d * 0.4), 0.3, 0.4, 8, HAY)


static func _workshop(st: SurfaceTool, w: float, d: float) -> void:
	_table(st, Vector3(w * 0.28, 0.0, -d * 0.3), Vector2(1.6, 0.7), PLANK)
	for k: int in range(3):  # saws and mallets on the bench
		LowPoly.box(st, Vector3(w * 0.28 - 0.5 + float(k) * 0.5, 0.62, -d * 0.3), Vector3(0.4, 0.03, 0.08), Color("#b8bcc4"))
	for k: int in range(4):  # timber stack
		LowPoly.box(st, Vector3(-w * 0.36, 0.1 + float(k) * 0.2, d * 0.25), Vector3(0.22, 0.2, 1.8), Color("#a07a48") if k % 2 == 0 else Color("#8a6a42"))
	# A half-built ram: two long beams on a frame with a head.
	LowPoly.box(st, Vector3(w * 0.12, 0.45, d * 0.28), Vector3(1.6, 0.2, 0.2), DARK_WOOD)
	LowPoly.box(st, Vector3(w * 0.12, 0.7, d * 0.28), Vector3(1.9, 0.22, 0.22), Color("#5a4630"))
	LowPoly.cone(st, Vector3(w * 0.12 + 1.1, 0.7, d * 0.28), 0.18, 0.3, 6, Color("#5f646b"), Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(0.45, 0.0, 0.0)))
	for sx: float in [-0.6, 0.6]:
		LowPoly.cylinder(st, Vector3(w * 0.12 + sx, 0.0, d * 0.28 + 0.2), 0.25, 0.1, 8, DARK_WOOD, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.25, 0)))


static func _mill(st: SurfaceTool, w: float, d: float) -> void:
	LowPoly.box(st, Vector3(0, 0.3, 0), Vector3(1.5, 0.6, 1.5), Color("#7d776c"))  # stone bed under the millstone
	LowPoly.box(st, Vector3(0, 1.25, -d * 0.1), Vector3(0.7, 0.08, 0.7), WOOD)  # hopper rim
	LowPoly.cone(st, Vector3(0, 0.95, -d * 0.1), 0.5, 0.3, 4, WOOD)
	for k: int in range(3):  # grain sacks waiting (left) and flour sacks done (right)
		_sack(st, Vector3(-w * 0.38 + float(k % 2) * 0.35, 0.0 + float(k / 2) * 0.4, d * 0.3 + float(k % 2) * 0.2), Color("#d6c27a"))
		_sack(st, Vector3(w * 0.36 - float(k % 2) * 0.35, 0.0 + float(k / 2) * 0.4, d * 0.3 - float(k % 2) * 0.1), FLOUR)
	LowPoly.box(st, Vector3(-w * 0.4, 0.2, -d * 0.35), Vector3(0.6, 0.4, 0.6), Color("#d6c27a"))  # grain bin
	LowPoly.box(st, Vector3(0.0, 1.0, -d * 0.4), Vector3(0.14, 0.14, d * 0.3), DARK_WOOD)  # drive shaft


static func _bakery(st: SurfaceTool, w: float, d: float) -> void:
	LowPoly.box(st, Vector3(0, 0.45, -d * 0.36), Vector3(w * 0.5, 0.9, 0.7), STONE)  # brick oven
	LowPoly.box(st, Vector3(0, 0.4, -d * 0.36 + 0.4), Vector3(0.45, 0.4, 0.1), Color("#ff7a2a"))
	_table(st, Vector3(w * 0.1, 0.0, d * 0.2), Vector2(1.2, 0.6), Color("#d6c9a8"))
	for k: int in range(4):
		LowPoly.cylinder(st, Vector3(w * 0.1 - 0.4 + float(k) * 0.26, 0.59, d * 0.2), 0.11, 0.08, 6, Color("#c98a3a"))
	_sack(st, Vector3(-w * 0.38, 0.0, d * 0.3), FLOUR)
	_sack(st, Vector3(-w * 0.38 + 0.3, 0.0, d * 0.4), FLOUR)


static func _smithy(st: SurfaceTool, w: float, d: float) -> void:
	LowPoly.box(st, Vector3(-w * 0.28, 0.4, -d * 0.3), Vector3(0.9, 0.8, 0.8), STONE)  # forge
	LowPoly.box(st, Vector3(-w * 0.28, 0.82, -d * 0.3), Vector3(0.7, 0.06, 0.6), Color("#ff6a1f"))  # glowing coals
	LowPoly.box(st, Vector3(w * 0.15, 0.3, d * 0.05), Vector3(0.3, 0.6, 0.5), DARK_WOOD)  # anvil block
	LowPoly.box(st, Vector3(w * 0.15, 0.66, d * 0.05), Vector3(0.7, 0.14, 0.26), Color("#4a4d54"))
	_barrel(st, Vector3(w * 0.38, 0.0, -d * 0.2), Color("#3a5a78"))  # quenching water
	_rack(st, Vector3(w * 0.3, 0.0, d * 0.4), w * 0.3, false)


static func _store(st: SurfaceTool, w: float, d: float) -> void:
	for row: int in range(2):
		for k: int in range(maxi(2, int(w / 0.8))):
			var x: float = -w * 0.4 + float(k) * 0.75
			_crate(st, Vector3(x, 0.0, -d * 0.3 + float(row) * 0.55), 0.5)
			if k % 2 == 0:
				_crate(st, Vector3(x, 0.5, -d * 0.3 + float(row) * 0.55), 0.4, Color("#9a7a4a"))
	for k: int in range(4):
		_sack(st, Vector3(-w * 0.3 + float(k) * 0.32, 0.0, d * 0.32))
	_barrel(st, Vector3(w * 0.38, 0.0, d * 0.3))
	_barrel(st, Vector3(w * 0.38 - 0.4, 0.0, d * 0.35))


static func _tower(st: SurfaceTool, w: float, d: float) -> void:
	# Spiral ladder, crates of arrows, a spear rack and a watch platform with a parapet.
	for k: int in range(6):
		LowPoly.box(st, Vector3(-w * 0.28 + float(k) * 0.02, 0.15 + float(k) * 0.22, -d * 0.3 + float(k) * 0.13), Vector3(0.5, 0.06, 0.18), WOOD)
	_crate(st, Vector3(w * 0.3, 0.0, -d * 0.3), 0.45)
	_crate(st, Vector3(w * 0.3, 0.0, -d * 0.0), 0.45)
	_rack(st, Vector3(w * 0.34, 0.0, d * 0.32), w * 0.3)
	_barrel(st, Vector3(-w * 0.34, 0.0, d * 0.3))
	for k: int in range(5):
		LowPoly.box(st, Vector3(-w * 0.12 + float(k) * 0.09, 0.62, d * 0.28), Vector3(0.025, 0.5, 0.025), Color("#d8d0b8"))


static func _keep(st: SurfaceTool, w: float, d: float) -> void:
	LowPoly.box(st, Vector3(0, 0.45, -d * 0.4), Vector3(1.4, 0.06, 0.8), Color("#9a2d2d"))  # carpet
	LowPoly.box(st, Vector3(0, 0.3, -d * 0.4), Vector3(0.7, 0.6, 0.6), DARK_WOOD)
	LowPoly.box(st, Vector3(0, 0.95, -d * 0.45), Vector3(0.7, 0.9, 0.12), DARK_WOOD)  # throne back
	_table(st, Vector3(0.0, 0.0, d * 0.12), Vector2(w * 0.5, 0.8), DARK_WOOD)
	for sx: float in [-0.3, 0.3]:
		for k: int in range(3):
			_stool(st, Vector3(sx * w + (float(k) - 1.0) * 0.5, 0.0, d * 0.12 + (0.6 if sx > 0.0 else -0.6)))
	_rack(st, Vector3(-w * 0.4, 0.0, d * 0.36), w * 0.22)
	for k: int in range(3):
		_shield(st, Vector3(-w * 0.3 + float(k) * w * 0.3, 1.1, -d * 0.49), [Color("#2c4f9a"), Color("#c9a24a"), Color("#9a3f2c")][k])


static func _chapel(st: SurfaceTool, w: float, d: float) -> void:
	for row: int in range(3):
		for sx: float in [-1.0, 1.0]:
			LowPoly.box(st, Vector3(sx * w * 0.22, 0.28, d * 0.05 + float(row) * 0.6), Vector3(w * 0.3, 0.08, 0.3), WOOD)
			LowPoly.box(st, Vector3(sx * w * 0.22, 0.45, d * 0.05 + float(row) * 0.6 + 0.16), Vector3(w * 0.3, 0.3, 0.05), WOOD)
	LowPoly.box(st, Vector3(0, 0.3, -d * 0.4), Vector3(1.0, 0.6, 0.5), Color("#cfc8b8"))  # altar
	LowPoly.box(st, Vector3(0, 1.0, -d * 0.45), Vector3(0.1, 0.7, 0.1), Color("#c9a24a"))
	LowPoly.box(st, Vector3(0, 1.1, -d * 0.45), Vector3(0.4, 0.1, 0.1), Color("#c9a24a"))
