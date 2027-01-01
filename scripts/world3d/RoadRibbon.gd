class_name RoadRibbon
extends RefCounted

## Roads as one continuous, terrain-following surface instead of a flat tile per cell. Every finished road cell joins its
## neighbours (sideways and diagonally) with round-ended segments, so curves, corners and junctions come out smooth; the
## surface is sampled on a fine grid, follows the height of the ground, fades out at its edges into the surrounding soil
## and grass, and is coloured per material: dirt footpath, compacted earth, gravel, flagstone, cobblestone. The material
## follows the civilization's age, and its colours follow the civilization's palette.

const CELL: float = 2.0
const STEP: float = 0.4
const LIFT: float = 0.14
const HALF_WIDTH: float = 0.36
const FEATHER: float = 0.22

const MATERIALS: Array[String] = ["dirt", "compacted", "gravel", "flagstone", "cobble"]

## Per material: base colour, second colour, speck colour, how much each square of the surface varies.
const LOOKS: Dictionary = {
	"dirt": {"a": "#a88d60", "b": "#937a52", "speck": "#c4aa7c", "vary": 0.10, "flat": false},
	"compacted": {"a": "#b49c70", "b": "#9c855d", "speck": "#d0bb92", "vary": 0.08, "flat": false},
	"gravel": {"a": "#bdb39c", "b": "#a29984", "speck": "#ddd5c0", "vary": 0.14, "flat": false},
	"flagstone": {"a": "#bcb7aa", "b": "#a19d92", "speck": "#d6d1c4", "vary": 0.12, "flat": true},
	"cobble": {"a": "#b0a898", "b": "#8f887a", "speck": "#cdc5b2", "vary": 0.20, "flat": true},
}


static func material_for_stage(stage: int) -> String:
	return MATERIALS[clampi(stage, 0, MATERIALS.size() - 1)]


## The mesh of one region of the road network: the squares whose centre lies in the cell rectangle [region_min, region_min +
## region_size). `cells` is the whole set of road cells (Vector2i keys), so roads stay continuous across regions. `ground`
## maps 3D (x, z) to the terrain height; `tint` lets the civilization colour the stone. Returns null when the region is empty.
static func build(cells: Dictionary, ground: Callable, material: String, tint: Color, seed_value: int, region_min: Vector2i, region_size: Vector2i, half_width: float = HALF_WIDTH) -> ArrayMesh:
	if cells.is_empty():
		return null
	var look: Dictionary = LOOKS.get(material, LOOKS["dirt"]) as Dictionary
	var base_a: Color = Color(String(look["a"]))
	var base_b: Color = Color(String(look["b"]))
	var speck: Color = Color(String(look["speck"]))
	var flat: bool = bool(look["flat"])
	if flat:
		base_a = base_a.lerp(tint, 0.22)
		base_b = base_b.lerp(tint, 0.22)
		speck = speck.lerp(tint, 0.18)
	var vary: float = float(look["vary"])
	var segments: Dictionary = _segments(cells)
	_half = half_width * CELL
	var per_cell: int = int(round(CELL / STEP))
	# The field is sampled a few squares beyond the region so that smoothing is right at its border.
	var pad: int = 3
	var gx0: int = region_min.x * per_cell - pad
	var gz0: int = region_min.y * per_cell - pad
	var nx: int = region_size.x * per_cell + 2 * pad + 1
	var nz: int = region_size.y * per_cell + 2 * pad + 1
	var field := PackedFloat32Array()
	field.resize(nx * nz)
	var any_near: bool = false
	for iz: int in range(nz):
		for ix: int in range(nx):
			var d: float = _distance(Vector2(float(gx0 + ix) * STEP, float(gz0 + iz) * STEP), segments)
			field[iz * nx + ix] = d
			if d < FEATHER:
				any_near = true
	if not any_near:
		return null
	# Two box blurs turn the staircase of a hand-drawn line into a smooth curve.
	for pass_index: int in range(2):
		var blurred := PackedFloat32Array()
		blurred.resize(nx * nz)
		for iz: int in range(nz):
			for ix: int in range(nx):
				var total: float = 0.0
				var count: float = 0.0
				for dz: int in range(-1, 2):
					for dx: int in range(-1, 2):
						var jx: int = ix + dx
						var jz: int = iz + dz
						if jx >= 0 and jx < nx and jz >= 0 and jz < nz:
							total += field[jz * nx + jx]
							count += 1.0
				blurred[iz * nx + ix] = total / count
		field = blurred
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var rim: float = FEATHER
	var square_count: int = region_size.x * per_cell
	var square_rows: int = region_size.y * per_cell
	for sz: int in range(square_rows):
		for sx: int in range(square_count):
			var ix: int = sx + pad
			var iz: int = sz + pad
			var d00: float = field[iz * nx + ix]
			var d10: float = field[iz * nx + ix + 1]
			var d01: float = field[(iz + 1) * nx + ix]
			var d11: float = field[(iz + 1) * nx + ix + 1]
			if minf(minf(d00, d10), minf(d01, d11)) > rim:
				continue
			var gx: int = gx0 + ix
			var gz: int = gz0 + iz
			var square_seed: int = (gx * 73856093) ^ (gz * 19349663) ^ seed_value
			var shade: float = float(absi(square_seed) & 1023) / 1023.0
			var flat_colour: Color = base_a.lerp(base_b, shade)
			flat_colour = flat_colour.lightened(vary * (shade - 0.5) * 2.0) if shade > 0.5 else flat_colour.darkened(vary * (0.5 - shade) * 2.0)
			var first: int = vertices.size()
			for corner: int in range(4):
				var cx: int = ix + (corner & 1)
				var cz: int = iz + (corner >> 1)
				var wx: float = float(gx0 + cx) * STEP
				var wz: float = float(gz0 + cz) * STEP
				var distance: float = field[cz * nx + cx]
				var edge: float = clampf(distance / rim, 0.0, 1.0)
				var alpha: float = 1.0 - smoothstep(-0.2, 1.0, edge)
				var colour: Color
				if flat:
					colour = flat_colour
				else:
					colour = base_a.lerp(base_b, _smooth_noise(wx * 1.3, wz * 1.3))
					if ((absi((gx0 + cx) * 7349 + (gz0 + cz) * 1931 + seed_value) >> 3) & 15) == 0:
						colour = speck
				# Towards the edge the surface crumbles into soil and turf.
				colour = colour.lerp(Color("#5d6a3a"), smoothstep(0.3, 1.0, edge) * 0.6).lerp(Color("#3f3424"), smoothstep(-0.1, 0.4, edge) * 0.22)
				colour.a = alpha
				vertices.append(Vector3(wx, float(ground.call(wx, wz)) + LIFT - 0.02 * edge, wz))
				colors.append(colour)
			indices.append_array([first, first + 1, first + 2, first + 1, first + 3, first + 2])
	if vertices.is_empty():
		return null
	var normals := PackedVector3Array()
	normals.resize(vertices.size())
	for i: int in range(vertices.size()):
		var v: Vector3 = vertices[i]
		var dx: float = float(ground.call(v.x + 0.3, v.z)) - float(ground.call(v.x - 0.3, v.z))
		var dz: float = float(ground.call(v.x, v.z + 0.3)) - float(ground.call(v.x, v.z - 0.3))
		normals[i] = Vector3(-dx, 0.6, -dz).normalized()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, shared_material())
	return mesh


static var _half: float = HALF_WIDTH * CELL
static var _material: StandardMaterial3D = null


static func shared_material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_material.roughness = 1.0
		_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_material.render_priority = 1
		_material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	return _material


## Centre-to-centre segments between every road cell and its neighbours (four sideways, four diagonal), each once.
static func _segments(cells: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for cell: Vector2i in cells.keys():
		var list: Array = []
		for step: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1)]:
			var other: Vector2i = cell + step
			if not cells.has(other):
				continue
			# A diagonal joins only when neither shared sideways neighbour already links the two, else it would bulge.
			if step.x != 0 and step.y != 0:
				if cells.has(cell + Vector2i(step.x, 0)) or cells.has(cell + Vector2i(0, step.y)):
					continue
			list.append(other)
		result[cell] = list
	return result


static func _centre(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * CELL


## Distance from a point to the road (negative inside), from the cells near it.
static func _distance(p: Vector2, segments: Dictionary) -> float:
	var cell := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
	var best: float = 1.0e9
	var half: float = _half
	for dy: int in range(-2, 3):
		for dx: int in range(-2, 3):
			var near := Vector2i(cell.x + dx, cell.y + dy)
			if not segments.has(near):
				continue
			var a: Vector2 = _centre(near)
			best = minf(best, p.distance_to(a) - half)
			for other: Vector2i in segments[near]:
				var b: Vector2 = _centre(other)
				var ab: Vector2 = b - a
				var t: float = clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
				best = minf(best, p.distance_to(a + ab * t) - half)
	return best


static func _smooth_noise(x: float, y: float) -> float:
	var xi: float = floorf(x)
	var yi: float = floorf(y)
	var fx: float = x - xi
	var fy: float = y - yi
	var a: float = _hash(xi, yi)
	var b: float = _hash(xi + 1.0, yi)
	var c: float = _hash(xi, yi + 1.0)
	var d: float = _hash(xi + 1.0, yi + 1.0)
	var u: float = fx * fx * (3.0 - 2.0 * fx)
	var v: float = fy * fy * (3.0 - 2.0 * fy)
	return lerpf(lerpf(a, b, u), lerpf(c, d, u), v)


static func _hash(x: float, y: float) -> float:
	return fposmod(sin(x * 127.1 + y * 311.7) * 43758.5453, 1.0)
