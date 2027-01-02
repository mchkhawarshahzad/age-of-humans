class_name Models3D
extends RefCounted

## Procedural low-poly models. Drop a model (.glb, .gltf, .fbx, .obj, .blend) at res://assets/models/<id>.<ext> to
## replace any of them: building ids, "tree_oak/pine/birch/dead" (or "tree"),
## "rock", "grass_tuft", "villager_<profession>" / "villager", "soldier", "raider".

const CELL: float = 2.0
const BAR_WIDTH: float = 0.9
const TREE_KINDS: Array[String] = ["oak", "pine", "birch", "dead", "oak2", "pine2", "twisted"]

# Authored nature pieces (res://assets/models/nature/<id>.gltf): the id and the
# height (or width) they are scaled to, in world units. Missing files fall back
# to the procedural shapes.
const NATURE_DIR: String = "res://assets/models/nature/"
const NATURE_TREES: Dictionary = {
	"oak": ["CommonTree_1", 3.6], "oak2": ["CommonTree_4", 3.3], "birch": ["CommonTree_3", 3.4],
	"pine": ["Pine_1", 4.4], "pine2": ["Pine_3", 3.9], "twisted": ["TwistedTree_2", 3.4],
	"dead": ["DeadTree_2", 3.0],
}

static var _mesh_cache: Dictionary = {}


static func cached(key: String, builder: Callable) -> ArrayMesh:
	if not _mesh_cache.has(key):
		_mesh_cache[key] = builder.call()
	return _mesh_cache[key] as ArrayMesh


static func mesh_instance(mesh: Mesh) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	return instance


const MODEL_EXTENSIONS: Array[String] = ["tscn", "glb", "gltf", "fbx", "blend", "obj"]


# --- authored props (animals, weapons, boats) -------------------------------
# Files live in res://assets/models/props/<Name>.<ext>. Their scale and
# orientation are normalised in code, so any export works; if a file is missing
# the procedural stand-in is used.

const PROP_DIR: String = "res://assets/models/props/"


static func _prop_path(id: String) -> String:
	for extension: String in MODEL_EXTENSIONS:
		var path: String = "%s%s.%s" % [PROP_DIR, id, extension]
		if ResourceLoader.exists(path):
			return path
	return ""


static func prop_exists(id: String) -> bool:
	return not _prop_path(id).is_empty()


static func _prop_scene(id: String) -> Node3D:
	var path: String = _prop_path(id)
	if path.is_empty():
		return null
	var resource: Resource = load(path)
	if resource is PackedScene:
		return (resource as PackedScene).instantiate() as Node3D
	if resource is Mesh:
		var holder := MeshInstance3D.new()
		holder.mesh = resource as Mesh
		return holder
	return null


static func _vertices(node: Node, parent_transform: Transform3D, out: PackedVector3Array) -> void:
	var local: Transform3D = parent_transform
	if node is Node3D:
		local = parent_transform * (node as Node3D).transform
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		for vertex: Vector3 in (node as MeshInstance3D).mesh.get_faces():
			out.append(local * vertex)
	for child: Node in node.get_children():
		_vertices(child, local, out)


static func _bounds(vertices: PackedVector3Array, rotation: Basis) -> AABB:
	var low := Vector3(INF, INF, INF)
	var high := Vector3(-INF, -INF, -INF)
	for vertex: Vector3 in vertices:
		var rotated: Vector3 = rotation * vertex
		low = low.min(rotated)
		high = high.max(rotated)
	return AABB(low, high - low)


static func _wrap(model: Node3D, fit: Transform3D) -> Node3D:
	var holder := Node3D.new()
	model.transform = fit * model.transform
	holder.add_child(model)
	return holder


## An animal or boat scaled so its longest horizontal side is `length`, centred
## on the origin with its lowest point on the ground. Null when not available.
static func prop_fit(id: String, length: float) -> Node3D:
	var model: Node3D = _prop_scene(id)
	if model == null:
		return null
	var vertices := PackedVector3Array()
	_vertices(model, Transform3D.IDENTITY, vertices)
	if vertices.is_empty():
		model.free()
		return null
	var box: AABB = _bounds(vertices, Basis.IDENTITY)
	var factor: float = length / maxf(0.001, maxf(box.size.x, box.size.z))
	var centre := Vector3(box.position.x + box.size.x * 0.5, box.position.y, box.position.z + box.size.z * 0.5)
	return _wrap(model, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * factor), -centre * factor))


## A hand-held weapon or tool. Its long axis is turned to point the head toward
## `head_direction`; the handle end sits at `grip`. `wide_end_is_head` picks the
## head as the end with the larger cross-section (axes, hammers, spears); swords
## use false (the narrow end is the tip). With `centered` the model is simply
## laid along `head_direction` and centred on `grip` (bows).
static func weapon(
	id: String, length: float, head_direction: Vector3, grip: Vector3,
	wide_end_is_head: bool = true, centered: bool = false
) -> Node3D:
	var model: Node3D = _prop_scene(id)
	if model == null:
		return null
	var vertices := PackedVector3Array()
	_vertices(model, Transform3D.IDENTITY, vertices)
	if vertices.is_empty():
		model.free()
		return null
	var box: AABB = _bounds(vertices, Basis.IDENTITY)
	var axis: int = box.size.max_axis_index()
	var along := Vector3.ZERO
	along[axis] = 1.0
	# Cross-section width of each end (the outer 15 % along the long axis).
	var low_end: float = box.position[axis] + box.size[axis] * 0.15
	var high_end: float = box.position[axis] + box.size[axis] * 0.85
	var low_min := Vector3(INF, INF, INF)
	var low_max := Vector3(-INF, -INF, -INF)
	var high_min := Vector3(INF, INF, INF)
	var high_max := Vector3(-INF, -INF, -INF)
	for vertex: Vector3 in vertices:
		if vertex[axis] <= low_end:
			low_min = low_min.min(vertex)
			low_max = low_max.max(vertex)
		elif vertex[axis] >= high_end:
			high_min = high_min.min(vertex)
			high_max = high_max.max(vertex)
	var low_width: float = 0.0
	var high_width: float = 0.0
	for other: int in range(3):
		if other != axis:
			low_width += maxf(0.0, low_max[other] - low_min[other])
			high_width += maxf(0.0, high_max[other] - high_min[other])
	var head_at_high: bool = (high_width >= low_width) == wide_end_is_head
	var toward_head: Vector3 = along if head_at_high else -along
	var rotation := Basis(Quaternion(toward_head, head_direction.normalized()))
	var turned: AABB = _bounds(vertices, rotation)
	var factor: float = length / maxf(0.001, turned.size[turned.size.max_axis_index()])
	var middle: Vector3 = turned.position + turned.size * 0.5
	var handle: Vector3 = middle
	if not centered:
		var down: Vector3 = -head_direction.normalized()
		handle = middle + down * (turned.size[turned.size.max_axis_index()] * 0.5)
	_merge_flat_surfaces(model)
	return _wrap(model, Transform3D(rotation.scaled(Vector3.ONE * factor), grip - handle * factor))


## A flat item such as a shield: thinnest side turned to face +Z, scaled so its
## widest side is `size`, centred on `centre`.
static func flat_prop(id: String, size: float, centre: Vector3) -> Node3D:
	var model: Node3D = _prop_scene(id)
	if model == null:
		return null
	var vertices := PackedVector3Array()
	_vertices(model, Transform3D.IDENTITY, vertices)
	if vertices.is_empty():
		model.free()
		return null
	var box: AABB = _bounds(vertices, Basis.IDENTITY)
	var thin: int = 0
	for i: int in range(1, 3):
		if box.size[i] < box.size[thin]:
			thin = i
	var rotation: Basis = Basis.IDENTITY
	if thin == 0:
		rotation = Basis(Vector3.UP, PI * 0.5)
	elif thin == 1:
		rotation = Basis(Vector3.RIGHT, PI * 0.5)
	var turned: AABB = _bounds(vertices, rotation)
	var factor: float = size / maxf(0.001, maxf(turned.size.x, turned.size.y))
	var middle: Vector3 = turned.position + turned.size * 0.5
	_merge_flat_surfaces(model)
	return _wrap(model, Transform3D(rotation.scaled(Vector3.ONE * factor), centre - middle * factor))


## Starts an idle-like clip on an animated prop.
static func play_any(model: Node, wanted: Array) -> void:
	var player: AnimationPlayer = _find_animation_player(model)
	if player == null:
		return
	var names: PackedStringArray = player.get_animation_list()
	# Whole-word matches first: "eat" must not select "Death".
	for keyword: String in wanted:
		# Clip names look like "HumanArmature|Man_Walk": match the last word first,
		# then a prefix, then any part ("SwordSlash" for "slash").
		for mode: int in range(3):
			for clip: String in names:
				var short: String = clip.get_slice("|", clip.get_slice_count("|") - 1).to_lower()
				var hit: bool = false
				match mode:
					0:
						hit = short == keyword or short.ends_with("_" + keyword)
					1:
						hit = short.begins_with(keyword) or short.contains("_" + keyword)
					_:
						hit = short.contains(keyword)
				if not hit or (short.contains("death") and keyword != "death"):
					continue  # "eat" must never match "Death": cows would keel over in a loop
				var animation: Animation = player.get_animation(clip)
				if animation != null:
					animation.loop_mode = Animation.LOOP_NONE if keyword == "death" else Animation.LOOP_LINEAR
				player.play(clip)
				return
	for clip: String in names:
		if clip != "RESET" and not clip.to_lower().contains("death"):
			player.play(clip)
			return


## Optional authored model, or null. Looks for <id>.glb, .gltf, .fbx, .blend or
## .obj in res://assets/models (first one found wins). Godot imports .blend only
## when Blender is installed and configured in the editor settings.
static func authored(id: String) -> Node3D:
	for extension: String in MODEL_EXTENSIONS:
		var path: String = "res://assets/models/%s.%s" % [id, extension]
		if not ResourceLoader.exists(path):
			continue
		var resource: Resource = load(path)
		if resource is PackedScene:
			var instance: Node3D = (resource as PackedScene).instantiate() as Node3D
			apply_atlas(instance)
			return instance
		if resource is Mesh:
			var holder := MeshInstance3D.new()
			holder.mesh = resource as Mesh
			return holder
	return null


static func authored_exists(id: String) -> bool:
	for extension: String in MODEL_EXTENSIONS:
		if ResourceLoader.exists("res://assets/models/%s.%s" % [id, extension]):
			return true
	return false


## Mesh (with its own materials) of the first mesh inside an authored model, or
## null. Used for trees, rocks and tufts, which are drawn as MultiMesh batches.
static func authored_mesh(ids: Array) -> Mesh:
	for id: Variant in ids:
		var key: String = "glb_" + String(id)
		if _mesh_cache.has(key):
			if _mesh_cache[key] != null:
				return _mesh_cache[key] as Mesh
			continue
		var model: Node3D = authored(String(id))
		var found: Mesh = null
		if model != null:
			found = _first_mesh(model)
			model.free()
		_mesh_cache[key] = found
		if found != null:
			return found
	return null


static func _first_mesh(node: Node) -> Mesh:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		return (node as MeshInstance3D).mesh
	for child: Node in node.get_children():
		var mesh: Mesh = _first_mesh(child)
		if mesh != null:
			return mesh
	return null


static func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child: Node in node.get_children():
		var found: AnimationPlayer = _find_animation_player(child)
		if found != null:
			return found
	return null


# --- trees and rocks --------------------------------------------------------

## An authored nature model baked into one mesh, scaled so its height (or its
## widest side when `by_width`) equals `target`, standing on the ground at the
## origin. Null when the file is not there.
static func nature_mesh(id: String, target: float, by_width: bool = false) -> Mesh:
	var path: String = "%s%s.gltf" % [NATURE_DIR, id]
	if not ResourceLoader.exists(path):
		return null
	return cached("nature_%s_%.2f" % [id, target], func() -> ArrayMesh: return _bake_nature(path, target, by_width))


# --- authored-model atlas ---------------------------------------------------
# Every model from tools/blender uses ONE material: the surface (planks, stone,
# cloth, skin...) is stored in the vertex colour alpha and picks a cell of a packed
# 5x4 albedo / normal atlas (aoh_atlas_*.png); roughness and metallic come from
# aoh_atlas.json. That keeps a building or a villager at one draw call per
# surface group instead of one per material.

const ATLAS_MATERIAL_NAME: String = "aoh_atlas"
const ATLAS_DIR: String = "res://assets/models/aoh_tex/"
static var _aoh_material: ShaderMaterial = null


static func atlas_material() -> ShaderMaterial:
	if _aoh_material != null:
		return _aoh_material
	var albedo: Texture2D = load(ATLAS_DIR + "aoh_atlas_albedo.png") as Texture2D
	var normal: Texture2D = load(ATLAS_DIR + "aoh_atlas_normal.png") as Texture2D
	var table: Dictionary = {}
	var file := FileAccess.open(ATLAS_DIR + "aoh_atlas.json", FileAccess.READ)
	if file != null:
		table = JSON.parse_string(file.get_as_text()) as Dictionary
	var material := ShaderMaterial.new()
	material.resource_name = ATLAS_MATERIAL_NAME
	material.shader = _aoh_shader(int(table.get("columns", 5)), int(table.get("rows", 4)))
	material.set_shader_parameter("albedo_atlas", albedo)
	material.set_shader_parameter("normal_atlas", normal)
	var params := PackedVector4Array()
	params.resize(32)
	var surfaces: Array = table.get("surfaces", []) as Array
	for i: int in range(32):
		if i < surfaces.size():
			var entry: Dictionary = surfaces[i] as Dictionary
			params[i] = Vector4(float(entry["roughness"]), float(entry["metallic"]), 0.0, 0.0)
		else:
			params[i] = Vector4(0.8, 0.0, 0.0, 0.0)
	material.set_shader_parameter("surface_params", params)
	_aoh_material = material
	return material


const PLAYER_COLORS: Array[Dictionary] = [
	{"name": "Blue", "color": "#3f6fb5"}, {"name": "Red", "color": "#b5413a"}, {"name": "Green", "color": "#4f8a46"},
	{"name": "Yellow", "color": "#d2b13a"}, {"name": "Brown", "color": "#8a6238"},
]


## Clothing colour of one villager: the player's colour with a natural spread of shade.
static func clothing_color(color_index: int, seed_value: int) -> Color:
	var base := Color(String(PLAYER_COLORS[clampi(color_index, 0, PLAYER_COLORS.size() - 1)]["color"]))
	var h: float = fposmod(base.h + (float(abs(seed_value * 7) % 21) - 10.0) * 0.003, 1.0)
	var sat: float = clampf(base.s * (0.82 + float(abs(seed_value * 13) % 19) * 0.011), 0.0, 1.0)
	var val: float = clampf(base.v * (0.8 + float(abs(seed_value * 5) % 25) * 0.014), 0.0, 1.0)
	return Color.from_hsv(h, sat, val)


## Dyes the cloth parts of an authored character (tunic, sleeves, trousers) in a colour.
static func dye_cloth(node: Node, color: Color, strength: float = 0.85) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).set_instance_shader_parameter("cloth_tint", color)
		(node as MeshInstance3D).set_instance_shader_parameter("cloth_strength", strength)
	for child: Node in node.get_children():
		dye_cloth(child, color, strength)


## Rows of wheat grown in the game over the bare furrows of the farm model. Row i lies at
## Blender y = -2.1 + 0.7 i (Godot z = 2.1 - 0.7 i). Returns the root and per-row nodes.
static func farm_crops() -> Dictionary:
	var root := Node3D.new()
	root.name = "Crops"
	var rows: Array = []
	var meshes: Dictionary = {}
	for kind: String in ["green", "gold"]:
		meshes[kind] = cached("crop_row_" + kind, func() -> ArrayMesh:
			var st: SurfaceTool = LowPoly.begin()
			var ripe: bool = kind == "gold"
			var stalk_colour := Color("#c9ab4a") if ripe else Color("#7fb04a")
			var ear_colour := Color("#e8c65a") if ripe else Color("#9bbd52")
			var awn_colour := Color("#f2dc8a") if ripe else Color("#b5cf6a")
			for j: int in range(24):
				for twin: int in range(3):
					var jitter: float = sin(float(j * 7 + twin * 3)) * 0.04
					var x: float = -2.4 + float(j) * 0.21 + float(twin) * 0.07
					var z: float = float(twin) * 0.1 - 0.1 + jitter
					var lean: float = 0.1 + 0.07 * sin(float(j * 5 + twin))
					var lean_xf := Transform3D(Basis(Vector3(0, 0, 1), lean * (1.0 if twin % 2 == 0 else -1.0)), Vector3(x, 0, z))
					# a slim stalk, a nodding ear with a spray of awns, and two leaf blades
					LowPoly.cylinder(st, Vector3.ZERO, 0.024, 0.46, 3, stalk_colour, lean_xf, 0.012)
					LowPoly.cylinder(st, Vector3(0, 0.34, 0), 0.05, 0.2, 4, ear_colour, lean_xf, 0.018)
					LowPoly.cone(st, Vector3(0, 0.52, 0), 0.012, 0.1, 3, awn_colour, lean_xf)
					LowPoly.box(st, Vector3(0.04, 0.18, 0), Vector3(0.1, 0.012, 0.03), stalk_colour.darkened(0.05), lean_xf * Transform3D(Basis(Vector3(0, 0, 1), 0.5), Vector3.ZERO))
			return LowPoly.finish(st))
	for i: int in range(7):
		var row := Node3D.new()
		row.position = Vector3(0, 0.26, 2.1 - 0.7 * float(i))
		var green: Node3D = mesh_instance(meshes["green"] as Mesh)
		var gold: Node3D = mesh_instance(meshes["gold"] as Mesh)
		row.add_child(green)
		row.add_child(gold)
		root.add_child(row)
		var sheaves := Node3D.new()
		sheaves.position = Vector3(0, -0.26, 0.28)
		for j: int in range(5):
			var bundle: MeshInstance3D = field_sheaves()
			bundle.position = Vector3(-1.9 + float(j) * 0.95, 0.0, 0.0)
			bundle.rotation.y = float(j * 37 + i * 11)
			bundle.visible = false
			sheaves.add_child(bundle)
		root.add_child(sheaves)
		sheaves.position = Vector3(0, 0.0, 2.1 - 0.7 * float(i) + 0.28)
		rows.append({"row": row, "green": green, "gold": gold, "sheaves": sheaves})
	return {"root": root, "rows": rows}


## Wall material of a building: 0 limestone, 1 sandstone, 2 lime-washed plaster, 3 pale grey stone;
## `level` is the upgrade tier (higher tiers are cleaner, brighter masonry).
static func set_wall_style(node: Node, style: int, level: int = 1) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).set_instance_shader_parameter("wall_style", float(style))
		(node as MeshInstance3D).set_instance_shader_parameter("wall_level", float(level))
	for child: Node in node.get_children():
		set_wall_style(child, style, level)


## Roof damage you can see against the sky: a charred hole with snapped rafters, and past `severity` 0.5 a
## slumped corner with fallen beams. `severity` is 0..1 (steps of 0.25); `top` is the roof height.
## Returns an empty node for 0.
static func damage_geometry(cells: Vector2i, top: float, severity: float, seed_value: int) -> Node3D:
	var holder := Node3D.new()
	holder.name = "RoofDamage"
	if severity <= 0.0:
		return holder
	var w: float = float(cells.x) * 2.0
	var d: float = float(cells.y) * 2.0
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 31 + 7
	var st: SurfaceTool = LowPoly.begin()
	var char := Color("#1b1613")
	var beam := Color("#4a3320")
	var hole_w: float = minf(w, d) * (0.22 + 0.3 * severity)
	var at := Vector3(rng.randf_range(-0.05, 0.05) * w, top + 0.03, rng.randf_range(-0.05, 0.05) * d)
	# The hole: a dark charred slab just above the roof surface.
	LowPoly.box(st, at, Vector3(hole_w, 0.12, hole_w * 0.8), char)
	# Snapped rafters poking up around it.
	var count: int = 3 + int(severity * 6.0)
	for i: int in range(count):
		var a: float = float(i) / float(count) * TAU + rng.randf() * 0.4
		var from: Vector3 = at + Vector3(cos(a) * hole_w * 0.55, 0.0, sin(a) * hole_w * 0.45)
		var tilt := Transform3D(Basis(Vector3(0, 1, 0), a) * Basis(Vector3(0, 0, 1), rng.randf_range(-0.7, 0.7)), from + Vector3(0, 0.35, 0))
		LowPoly.box(st, Vector3.ZERO, Vector3(0.14, rng.randf_range(0.6, 1.2), 0.14), beam, tilt)
	if severity >= 0.5:
		# A slumped corner and beams that fell to the ground.
		var corner := Vector3(w * 0.38 * (1.0 if rng.randf() < 0.5 else -1.0), top * 0.55, d * 0.38 * (1.0 if rng.randf() < 0.5 else -1.0))
		var slump := Transform3D(Basis(Vector3(1, 0, 0), 0.5) * Basis(Vector3(0, 0, 1), 0.35), corner)
		LowPoly.box(st, Vector3.ZERO, Vector3(w * 0.3, 0.25, d * 0.3), char.lightened(0.06), slump)
		for i: int in range(2 + int(severity * 4.0)):
			var fallen := Transform3D(Basis(Vector3(0, 1, 0), rng.randf() * PI) * Basis(Vector3(0, 0, 1), 1.45), Vector3(rng.randf_range(-0.5, 0.5) * w, 0.16, (0.5 + rng.randf() * 0.25) * d * (1.0 if i % 2 == 0 else -1.0)))
			LowPoly.box(st, Vector3.ZERO, Vector3(0.18, rng.randf_range(1.0, 1.8), 0.18), beam.darkened(0.2), fallen)
	holder.add_child(mesh_instance(LowPoly.finish(st)))
	return holder


## Battle damage look: 0 sound .. 1 wrecked (scorch and grime in the building shader).
static func set_damage(node: Node, amount: float) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).set_instance_shader_parameter("damage", clampf(amount, 0.0, 1.0))
	for child: Node in node.get_children():
		set_damage(child, amount)


## Architectural style per building category (and a few individual buildings).
static func wall_style_for(definition_id: String, category: String) -> int:
	match definition_id:
		"keep", "tower", "gate", "wall":
			return 3 if definition_id != "keep" else 0
		"chapel":
			return 0
		"barracks":
			return 3
	match category:
		"housing", "civic":
			return 2 if category == "housing" else 0
		"agriculture", "storage", "commerce":
			return 1
	return 0


## Dissolves (1) or restores (0) the tiled roof of an authored building.
static func set_roof_open(node: Node, amount: float) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).set_instance_shader_parameter("roof_open", amount)
	for child: Node in node.get_children():
		set_roof_open(child, amount)


## Glow, flame light and loaves inside the bakery, shown only while the roof is open.
## Positions follow the authored model (Blender x, y, z -> Godot x, z, -y).
static func bakery_interior() -> Node3D:
	var root := Node3D.new()
	root.name = "BakeryInterior"
	var fire := StandardMaterial3D.new()
	fire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fire.albedo_color = Color(1.0, 0.55, 0.15)
	var glow := MeshInstance3D.new()
	glow.name = "Glow"
	var quad := BoxMesh.new()
	quad.size = Vector3(0.46, 0.34, 0.04)
	glow.mesh = quad
	glow.material_override = fire
	glow.position = Vector3(0.8, 0.71, -0.5)
	root.add_child(glow)
	var light := OmniLight3D.new()
	light.name = "Flame"
	light.light_color = Color(1.0, 0.6, 0.25)
	light.omni_range = 3.2
	light.light_energy = 1.2
	light.position = Vector3(0.8, 0.85, -0.2)
	root.add_child(light)
	var bread := StandardMaterial3D.new()
	bread.albedo_color = Color("#c98a45")
	bread.roughness = 0.9
	for group: Array in [["OvenLoaves", Vector3(0.8, 0.62, -0.58)], ["TableLoaves", Vector3(-0.55, 1.25, -0.3)]]:
		var loaves := Node3D.new()
		loaves.name = String(group[0])
		loaves.position = group[1] as Vector3
		for i: int in range(3):
			var loaf := MeshInstance3D.new()
			var sphere := SphereMesh.new()
			sphere.radius = 0.11
			sphere.height = 0.14
			sphere.radial_segments = 8
			sphere.rings = 4
			loaf.mesh = sphere
			loaf.material_override = bread
			loaf.position = Vector3((float(i) - 1.0) * 0.28, 0.0, 0.0)
			loaves.add_child(loaf)
		root.add_child(loaves)
	return root


## Colours an authored character for a team (enemies look red) without a new material.
static func tint_team(node: Node, tint: Color) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).set_instance_shader_parameter("team_tint", tint)
	for child: Node in node.get_children():
		tint_team(child, tint)


## Swaps the placeholder material of an instantiated authored model for the atlas material.
static func apply_atlas(node: Node) -> void:
	if node is MeshInstance3D:
		var instance: MeshInstance3D = node as MeshInstance3D
		var mesh: Mesh = instance.mesh
		if mesh != null:
			for surface: int in range(mesh.get_surface_count()):
				var material: Material = mesh.surface_get_material(surface)
				if material != null and material.resource_name == ATLAS_MATERIAL_NAME:
					instance.set_surface_override_material(surface, atlas_material())
	for child: Node in node.get_children():
		apply_atlas(child)


static func _aoh_shader(columns: int, rows: int) -> Shader:
	var shader := Shader.new()
	shader.code = """shader_type spatial;
render_mode cull_disabled;
uniform sampler2D albedo_atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_atlas : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 surface_params[32];
instance uniform vec3 team_tint : source_color = vec3(1.0);
instance uniform vec3 cloth_tint : source_color = vec3(1.0);
instance uniform float cloth_strength = 0.0;
instance uniform float roof_open : hint_range(0.0, 1.0) = 0.0;
// 0 limestone, 1 sandstone, 2 lime-washed plaster, 3 pale grey stone; level = upgrade tier (1..3)
instance uniform float wall_style = 0.0;
instance uniform float wall_level = 1.0;
// how far the walls are pulled to the lime/sandstone look above; the civilization models keep their own colours (0)
instance uniform float wall_mix = 0.88;
instance uniform float build_cut = 100000.0;
// 0 sound .. 1 wrecked: scorch blotches and grime spread over the walls and roof
instance uniform float damage : hint_range(0.0, 1.0) = 0.0;
const vec2 CELL = vec2(1.0 / %d.0, 1.0 / %d.0);
const float INSET = 0.0006;
const int COLUMNS = %d;
varying float world_y;
varying vec3 world_at;
void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_y = wp.y;
	world_at = wp;
}
void fragment() {
	if (world_y > build_cut) {
		discard;
	}
	int id = int(floor(COLOR.a * 32.0));
	if (roof_open > 0.0 && id == 6) {
		// cutaway: the tiled roof dissolves in a dither so the room beneath shows
		float n = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
		if (n < roof_open) {
			discard;
		}
	}
	vec2 origin = vec2(float(id %% COLUMNS), float(id / COLUMNS)) * CELL;
	vec2 span = CELL - vec2(2.0 * INSET);
	vec2 uv = origin + vec2(INSET) + fract(UV) * span;
	vec2 gx = dFdx(UV) * span;
	vec2 gy = dFdy(UV) * span;
	vec3 tex = textureGrad(albedo_atlas, uv, gx, gy).rgb;
	vec3 n = textureGrad(normal_atlas, uv, gx, gy).rgb * 2.0 - 1.0;
	if (id == 5) {
		// the shingle relief is deep: at full strength it turns the whole roof away from every light (black at night)
		n = normalize(mix(vec3(0.0, 0.0, 1.0), n, 0.35));
	}
	// tangent frame from screen-space derivatives (the models carry no tangents)
	vec3 dp1 = dFdx(VERTEX);
	vec3 dp2 = dFdy(VERTEX);
	vec2 duv1 = dFdx(UV);
	vec2 duv2 = dFdy(UV);
	vec3 dp2perp = cross(dp2, NORMAL);
	vec3 dp1perp = cross(NORMAL, dp1);
	vec3 t = dp2perp * duv1.x + dp1perp * duv2.x;
	vec3 b = -(dp2perp * duv1.y + dp1perp * duv2.y);
	float invmax = inversesqrt(max(max(dot(t, t), dot(b, b)), 1e-12));
	NORMAL = normalize(mat3(t * invmax, b * invmax, NORMAL) * n);
	// the baked atlas reads dark under the game's filmic grading; lift it to match the terrain
	vec3 base = min(tex * COLOR.rgb * 1.45, vec3(1.0));
	if (id == 8 && cloth_strength > 0.0) {
		// cloth takes the player's colour but keeps its own light and dark (tunic vs trousers)
		float lum = dot(base, vec3(0.3, 0.59, 0.11));
		base = mix(base, min(vec3(lum) * cloth_tint * 1.7, vec3(1.0)), cloth_strength);
	}
	float vl = dot(COLOR.rgb, vec3(0.3, 0.59, 0.11));
	bool is_wall = id == 4 || (id == 2 && vl > 0.08) || (id == 0 && vl > 0.15);
	if (is_wall) {
		// walls read as real masonry: limestone, sandstone or lime wash instead of dark blocks
		vec3 stone_col = vec3(0.86, 0.82, 0.72);
		if (wall_style > 2.5) {
			stone_col = vec3(0.76, 0.76, 0.73);
		} else if (wall_style > 1.5) {
			stone_col = vec3(0.93, 0.91, 0.85);
		} else if (wall_style > 0.5) {
			stone_col = vec3(0.86, 0.72, 0.52);
		}
		float detail = clamp(dot(tex, vec3(0.3, 0.59, 0.11)) / 0.9, 0.55, 1.15);
		float shade = mix(0.78, 1.0, clamp(vl / 0.3, 0.0, 1.0));
		float tier = 0.93 + 0.05 * clamp(wall_level - 1.0, 0.0, 3.0);
		base = mix(base, min(stone_col * detail * shade * tier, vec3(1.0)), wall_mix);
	}
	if (damage > 0.0) {
		vec2 blot = floor(world_at.xz * 2.5 + vec2(world_at.y * 2.0, world_at.y * 1.3));
		float soot = fract(sin(dot(blot, vec2(12.9898, 78.233))) * 43758.5453);
		float scorch = smoothstep(0.5, 0.88, soot) * damage;
		float grime = damage * (0.16 + 0.2 * clamp(world_at.y * 0.12, 0.0, 1.0));
		base = mix(base, base * vec3(0.3, 0.26, 0.24), clamp(scorch * 1.4 + grime, 0.0, 0.85));
	}
	ALBEDO = base * team_tint;
	vec4 p = surface_params[id];
	ROUGHNESS = p.x;
	METALLIC = p.y;
}
""" % [columns, rows, columns]
	return shader


## An authored model from res://assets/models/ (not the nature pack) baked into one
## mesh like nature_mesh; null when the file is missing.
static func authored_baked(id: String, target: float, by_width: bool = false) -> Mesh:
	var path: String = "res://assets/models/%s.gltf" % id
	if not ResourceLoader.exists(path):
		return null
	var baked: Mesh = cached("baked_%s_%.2f" % [id, target], func() -> ArrayMesh: return _bake_nature(path, target, by_width))
	if baked != null:
		for surface: int in range(baked.get_surface_count()):
			var material: Material = baked.surface_get_material(surface)
			if material != null and material.resource_name == ATLAS_MATERIAL_NAME:
				baked.surface_set_material(surface, atlas_material())
	return baked


static func _bake_nature(path: String, target: float, by_width: bool) -> ArrayMesh:
	var scene: Resource = load(path)
	if not (scene is PackedScene):
		return null
	var root: Node3D = (scene as PackedScene).instantiate() as Node3D
	var pieces: Array = []
	_collect_surfaces(root, Transform3D.IDENTITY, pieces)
	root.free()
	if pieces.is_empty():
		return null
	var low := Vector3(INF, INF, INF)
	var high := Vector3(-INF, -INF, -INF)
	for piece: Dictionary in pieces:
		var xf: Transform3D = piece["xf"]
		for vertex: Vector3 in (piece["arrays"] as Array)[Mesh.ARRAY_VERTEX]:
			var v: Vector3 = xf * vertex
			low = low.min(v)
			high = high.max(v)
	var size: Vector3 = high - low
	var reference: float = maxf(size.x, size.z) if by_width else size.y
	var factor: float = target / maxf(0.001, reference)
	var centre := Vector3((low.x + high.x) * 0.5, low.y, (low.z + high.z) * 0.5)
	var importer := ImporterMesh.new()
	var merged: Array = []  # arrays of every surface that could join the atlas
	for piece: Dictionary in pieces:
		var xf: Transform3D = piece["xf"]
		var arrays: Array = (piece["arrays"] as Array).duplicate()
		var positions := PackedVector3Array()
		for vertex: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
			positions.append((xf * vertex - centre) * factor)
		arrays[Mesh.ARRAY_VERTEX] = positions
		if arrays[Mesh.ARRAY_NORMAL] != null:
			var normals := PackedVector3Array()
			for normal: Vector3 in arrays[Mesh.ARRAY_NORMAL]:
				normals.append((xf.basis * normal).normalized())
			arrays[Mesh.ARRAY_NORMAL] = normals
		var cell: Rect2 = _atlas_cell(piece["material"] as Material)
		if cell.size != Vector2.ZERO and _remap_uvs(arrays, cell):
			merged.append(arrays)
		else:
			importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, piece["material"] as Material)
	if not merged.is_empty():
		importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, _merge_arrays(merged), [], {}, _material_for_nature(path))
	# Thousands of trees are drawn at once: let the engine build lower-detail
	# versions that it swaps in with distance.
	importer.generate_lods(25.0, 60.0, [])
	return importer.get_mesh()


# --- nature texture atlas ---------------------------------------------------
# Every nature model (trees, rocks, bushes, grass, flowers) uses a few 1024 px
# textures, one material per texture, so each model needed two or more draw
# calls. All of them are packed into one atlas with one material, and each
# model's surfaces are merged into a single surface (one draw call per model).

const ATLAS_GRID: int = 4
const ATLAS_CELL_PX: int = 512
static var _atlas_cells: Dictionary = {}
static var _atlas_material: ShaderMaterial = null
static var _atlas_built: bool = false
## Surfaces that could not be merged (reported by the benchmark/tests).
static var atlas_fallbacks: int = 0


static func atlas_texture_names() -> Array[String]:
	var names: Array[String] = []
	for file: String in DirAccess.get_files_at(NATURE_DIR):
		if file.ends_with(".png") and not file.ends_with("_Normal.png"):
			names.append(file)
	names.sort()
	return names


static func _build_atlas() -> void:
	_atlas_built = true
	var names: Array[String] = atlas_texture_names()
	if names.is_empty() or names.size() > ATLAS_GRID * ATLAS_GRID:
		return
	var size: int = ATLAS_GRID * ATLAS_CELL_PX
	var atlas: Image = Image.create(size, size, true, Image.FORMAT_RGBA8)
	atlas.fill(Color(0.5, 0.5, 0.5, 1.0))
	var index: int = 0
	for file: String in names:
		var texture: Texture2D = load(NATURE_DIR + file) as Texture2D
		var image: Image = texture.get_image() if texture != null else null
		if image == null or image.is_empty():
			return  # no pixel access (headless renderer): keep the original materials
		if image.is_compressed():
			image.decompress()
		image.convert(Image.FORMAT_RGBA8)
		image.resize(ATLAS_CELL_PX, ATLAS_CELL_PX, Image.INTERPOLATE_LANCZOS)
		var cx: int = index % ATLAS_GRID
		var cy: int = index / ATLAS_GRID
		atlas.blit_rect(image, Rect2i(0, 0, ATLAS_CELL_PX, ATLAS_CELL_PX), Vector2i(cx * ATLAS_CELL_PX, cy * ATLAS_CELL_PX))
		_atlas_cells[NATURE_DIR + file] = Rect2(float(cx) / ATLAS_GRID, float(cy) / ATLAS_GRID, 1.0 / ATLAS_GRID, 1.0 / ATLAS_GRID)
		index += 1
	atlas.generate_mipmaps()
	var material := ShaderMaterial.new()
	material.shader = _atlas_shader()
	material.set_shader_parameter("atlas", ImageTexture.create_from_image(atlas))
	_atlas_material = material


# --- wind ---------------------------------------------------------------------
# Trees, bushes, ferns, flowers and grass bend in the wind in the vertex shader (no per-frame CPU
# work, so thousands of instances cost the same as static ones). Rocks and pebbles use the plain
# atlas material. Plants flutter faster and more lightly than trees.

static var _wind_materials: Array[ShaderMaterial] = []
static var _wind_tree: ShaderMaterial = null
static var _wind_plant: ShaderMaterial = null
static var wind_direction: Vector2 = Vector2(1.0, 0.35).normalized()
static var wind_strength: float = 0.6


static func _is_static_nature(path: String) -> bool:
	var file: String = path.get_file().to_lower()
	return file.begins_with("rock") or file.begins_with("pebble") or file.begins_with("stone")


static func _is_plant(path: String) -> bool:
	var file: String = path.get_file().to_lower()
	for prefix: String in ["grass", "fern", "clover", "flower", "mushroom", "bush", "plant", "wheat"]:
		if file.begins_with(prefix):
			return true
	return false


static func _material_for_nature(path: String) -> ShaderMaterial:
	if _is_static_nature(path):
		return _atlas_material
	var plant: bool = _is_plant(path)
	var existing: ShaderMaterial = _wind_plant if plant else _wind_tree
	if existing != null:
		return existing
	var material := ShaderMaterial.new()
	material.shader = _atlas_shader(true)
	material.set_shader_parameter("atlas", _atlas_material.get_shader_parameter("atlas"))
	material.set_shader_parameter("sway_speed", 1.7 if plant else 0.8)
	material.set_shader_parameter("sway_amp", 1.15 if plant else 1.0)
	material.set_shader_parameter("wind_dir", wind_direction)
	material.set_shader_parameter("wind_strength", wind_strength)
	_wind_materials.append(material)
	if plant:
		_wind_plant = material
	else:
		_wind_tree = material
	return material


# --- Waving flags -----------------------------------------------------------------------------
# Flags are tiny separate meshes whose vertex shader ripples cloth along its length; the ripple
# gets faster and wider with `wind_strength` (set_wind updates every flag material).

const FLAG_SHADER: String = """shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform vec4 albedo : source_color = vec4(0.7, 0.2, 0.17, 1.0);
uniform float flag_len = 1.0;
uniform float hang = 0.0;
uniform float wind_strength = 0.6;
uniform float phase = 0.0;
void vertex() {
	float t = mix(VERTEX.x, -VERTEX.y, hang) / flag_len;
	t = clamp(t, 0.0, 1.0);
	float speed = 2.6 + wind_strength * 3.2;
	float amp = (0.05 + 0.13 * wind_strength) * flag_len * t;
	float wave = sin(t * 7.0 - TIME * speed + phase) + 0.35 * sin(t * 13.0 - TIME * speed * 1.7 + phase);
	VERTEX.z += wave * amp;
	VERTEX.y -= (1.0 - hang) * t * t * flag_len * 0.05 * (0.3 + wind_strength);
}
void fragment() {
	ALBEDO = albedo.rgb;
	ROUGHNESS = 0.9;
}
"""

static var _flag_shader: Shader = null
static var _flag_materials: Array[ShaderMaterial] = []
static var _flag_queue: Array = []


## A cloth flag: `anchor` is the pole-side edge (flags extend along +x; hanging banners hang down
## from it). Returns a MeshInstance3D whose cloth ripples in the wind.
static func make_flag(anchor: Vector3, length: float, height: float, color: Color, hanging: bool = false) -> MeshInstance3D:
	if _flag_shader == null:
		_flag_shader = Shader.new()
		_flag_shader.code = FLAG_SHADER
	var columns: int = 8
	var rows: int = 2
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	# Local frame: x runs along the cloth, y is its width (down from the top edge when hanging).
	var run: float = height if hanging else length
	var across: float = length if hanging else height
	for i: int in range(columns + 1):
		for j: int in range(rows + 1):
			var along: float = run * float(i) / float(columns)
			var cross: float = across * (float(j) / float(rows) - 0.5)
			if hanging:
				vertices.append(Vector3(cross, -along, 0.0))
			else:
				vertices.append(Vector3(along, cross, 0.0))
			normals.append(Vector3(0, 0, 1))
	for i: int in range(columns):
		for j: int in range(rows):
			var a: int = i * (rows + 1) + j
			var b: int = a + 1
			var c: int = a + rows + 1
			var d: int = c + 1
			indices.append_array(PackedInt32Array([a, c, b, b, c, d]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := ShaderMaterial.new()
	material.shader = _flag_shader
	material.set_shader_parameter("albedo", color)
	material.set_shader_parameter("flag_len", run)
	material.set_shader_parameter("hang", 1.0 if hanging else 0.0)
	material.set_shader_parameter("wind_strength", wind_strength)
	material.set_shader_parameter("phase", fmod(anchor.x * 1.7 + anchor.z * 2.3, TAU))
	_flag_materials.append(material)
	var instance := MeshInstance3D.new()
	instance.name = "Flag"
	instance.mesh = mesh
	instance.material_override = material
	instance.position = anchor
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


## Queues a flag for the building being built; `build_building` (or `flush_flags`) attaches it.
static func flag(anchor: Vector3, length: float, height: float, color: Color, hanging: bool = false) -> void:
	_flag_queue.append([anchor, length, height, color, hanging])


## Adds every queued flag to `root`.
static func flush_flags(root: Node3D) -> void:
	for spec: Array in _flag_queue:
		root.add_child(make_flag(spec[0] as Vector3, float(spec[1]), float(spec[2]), spec[3] as Color, bool(spec[4])))
	_flag_queue.clear()


## Sets the wind everywhere: `direction` on the ground plane, `strength` 0 (calm) to about 2 (storm).
static func set_wind(direction: Vector2, strength: float) -> void:
	wind_direction = direction.normalized() if direction.length() > 0.001 else wind_direction
	wind_strength = maxf(0.0, strength)
	for material: ShaderMaterial in _wind_materials:
		material.set_shader_parameter("wind_dir", wind_direction)
		material.set_shader_parameter("wind_strength", wind_strength)
	# Dead flag materials (freed buildings) drop out; live ones follow the wind.
	for material: ShaderMaterial in _flag_materials:
		material.set_shader_parameter("wind_strength", wind_strength)
	if _flag_materials.size() > 400:
		_flag_materials = _flag_materials.slice(_flag_materials.size() - 200)


## Samples the atlas with the model's own UVs repeated inside its cell (the
## bark textures tile along the trunk, which a plain atlas cannot do). UV2
## holds the cell's origin. Explicit gradients keep mipmapping correct across
## the repeat seam.
static func _atlas_shader(wind: bool = false) -> Shader:
	var shader := Shader.new()
	var vertex_code: String = ""
	if wind:
		vertex_code = """uniform vec2 wind_dir = vec2(1.0, 0.3);
uniform float wind_strength = 0.6;
uniform float sway_speed = 1.0;
uniform float sway_amp = 1.0;
void vertex() {
	// Bend grows with height above the root, so trunks and stems stay planted while crowns,
	// leaves and grass tips move. Phase follows the instance's world position, so a gust
	// travels across the forest instead of every tree swaying in step.
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float y = max(VERTEX.y, 0.0);
	float flex = y * (0.045 + 0.2 / (1.0 + y * 3.0)) * sway_amp;
	float along = dot(wp.xz, normalize(wind_dir));
	float gust = 0.55 + 0.45 * sin(TIME * 0.35 * sway_speed + along * 0.12);
	float wave = 0.8 + 0.6 * sin(TIME * 1.6 * sway_speed + along * 0.35);
	float flutter = sin(TIME * 5.0 * sway_speed + wp.x * 1.7 + wp.z * 1.3 + y * 2.0) * 0.02 * y;
	vec2 push = normalize(wind_dir) * wave * gust * wind_strength * flex + vec2(flutter, flutter * 0.7) * wind_strength;
	vec3 local_push = inverse(mat3(MODEL_MATRIX)) * vec3(push.x, 0.0, push.y);
	VERTEX.xz += local_push.xz;
}
"""
	shader.code = """shader_type spatial;
render_mode cull_disabled;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
const float CELL = 0.25;
const float INSET = 0.0005;
""" + vertex_code + """void fragment() {
	vec2 inside = fract(UV) * (CELL - 2.0 * INSET) + vec2(INSET);
	vec2 scale = vec2(CELL - 2.0 * INSET);
	vec4 c = textureGrad(atlas, UV2 + inside, dFdx(UV) * scale, dFdy(UV) * scale);
	ALBEDO = c.rgb * COLOR.rgb;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.2;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
}
"""
	return shader


## Atlas rectangle (UV space) for a glTF material, or an empty Rect2 when the
## material is not part of the atlas.
static func _atlas_cell(material: Material) -> Rect2:
	if not _atlas_built:
		_build_atlas()
	if _atlas_material == null or not (material is BaseMaterial3D):
		return Rect2()
	var texture: Texture2D = (material as BaseMaterial3D).albedo_texture
	if texture == null:
		return Rect2()
	return _atlas_cells.get(texture.resource_path, Rect2()) as Rect2


## Tags every vertex with its atlas cell (UV2). Returns false for a surface
## that cannot be merged (no UVs or no index buffer).
static func _remap_uvs(arrays: Array, cell: Rect2) -> bool:
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array
	if uvs.is_empty() or arrays[Mesh.ARRAY_INDEX] == null:
		atlas_fallbacks += 1
		return false
	var tags := PackedVector2Array()
	tags.resize(uvs.size())
	tags.fill(cell.position)
	arrays[Mesh.ARRAY_TEX_UV2] = tags
	return true


static func _merge_arrays(list: Array) -> Array:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cells := PackedVector2Array()
	var indices := PackedInt32Array()
	for arrays: Array in list:
		var offset: int = vertices.size()
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var count: int = v.size()
		vertices.append_array(v)
		if arrays[Mesh.ARRAY_NORMAL] != null:
			normals.append_array(arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array)
		else:
			normals.resize(normals.size() + count)
		uvs.append_array(arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array)
		cells.append_array(arrays[Mesh.ARRAY_TEX_UV2] as PackedVector2Array)
		for i: int in arrays[Mesh.ARRAY_INDEX] as PackedInt32Array:
			indices.append(i + offset)
	var result: Array = []
	result.resize(Mesh.ARRAY_MAX)
	result[Mesh.ARRAY_VERTEX] = vertices
	result[Mesh.ARRAY_NORMAL] = normals
	result[Mesh.ARRAY_TEX_UV] = uvs
	result[Mesh.ARRAY_TEX_UV2] = cells
	result[Mesh.ARRAY_INDEX] = indices
	return result


static func _collect_surfaces(node: Node, parent_transform: Transform3D, out: Array) -> void:
	var local: Transform3D = parent_transform
	if node is Node3D:
		local = parent_transform * (node as Node3D).transform
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var mesh: Mesh = (node as MeshInstance3D).mesh
		for i: int in range(mesh.get_surface_count()):
			var arrays: Array = mesh.surface_get_arrays(i)
			if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX] == null:
				continue
			out.append({"xf": local, "arrays": arrays, "material": mesh.surface_get_material(i)})
	for child: Node in node.get_children():
		_collect_surfaces(child, local, out)


## Ground cover and small scenery from the nature pack; null when absent.
static func scenery_mesh(kind: String) -> Mesh:
	match kind:
		"bush":
			return nature_mesh("Bush_Common", 1.1)
		"bush_flowers":
			return nature_mesh("Bush_Common_Flowers", 1.1)
		"flowers":
			return nature_mesh("Flower_3_Group", 0.7)
		"flowers2":
			return nature_mesh("Flower_4_Group", 0.7)
		"fern":
			return nature_mesh("Fern_1", 0.8)
		"mushroom":
			return nature_mesh("Mushroom_Common", 0.4)
		"pebbles":
			return nature_mesh("Pebble_Round_3", 0.7, true)
		"boulder":
			return nature_mesh("Rock_Medium_3", 1.5, true)
		"reeds":
			return nature_mesh("Grass_Common_Tall", 1.3)
		"stump":
			var authored_stump: Mesh = authored_baked("stump", 0.42)
			if authored_stump != null:
				return authored_stump
			return cached("stump", func() -> ArrayMesh:
				var st: SurfaceTool = LowPoly.begin()
				LowPoly.cylinder(st, Vector3.ZERO, 0.3, 0.34, 9, Color("#6b4a2f"))
				LowPoly.cylinder(st, Vector3(0.0, 0.34, 0.0), 0.25, 0.02, 9, Color("#c9a672"))
				LowPoly.cylinder(st, Vector3(0.12, 0.0, 0.05), 0.36, 0.1, 7, Color("#5a3d26"))
				return LowPoly.finish(st))
		"lily":
			return cached("lily", func() -> ArrayMesh:
				var st: SurfaceTool = LowPoly.begin()
				LowPoly.cylinder(st, Vector3.ZERO, 0.42, 0.025, 9, Color("#4f9a3c"))
				LowPoly.cylinder(st, Vector3(0.55, 0.0, 0.2), 0.3, 0.025, 8, Color("#438a35"))
				LowPoly.cylinder(st, Vector3(-0.4, 0.0, 0.5), 0.26, 0.025, 8, Color("#5aa844"))
				LowPoly.sphere(st, Vector3(0.1, 0.05, -0.1), 0.09, Color("#f4d9e6"), Vector3.ONE, 3, 5)
				return LowPoly.finish(st))
	return null


static func tree_mesh(kind: String) -> Mesh:
	if NATURE_TREES.has(kind):
		var entry: Array = NATURE_TREES[kind]
		var nature: Mesh = nature_mesh(String(entry[0]), float(entry[1]))
		if nature != null:
			return nature
	var custom: Mesh = authored_mesh(["tree_" + kind, "tree"])
	if custom != null:
		return custom
	return cached("tree_" + kind, func() -> ArrayMesh: return _build_tree(kind))


static func _build_tree(kind: String) -> ArrayMesh:
	var st: SurfaceTool = LowPoly.begin()
	match kind:
		"pine":
			LowPoly.cylinder(st, Vector3.ZERO, 0.17, 0.9, 6, Color("#5a3d26"))
			LowPoly.cone(st, Vector3(0, 0.6, 0), 1.05, 1.25, 8, Color("#2a5a38"))
			LowPoly.cone(st, Vector3(0, 1.4, 0), 0.82, 1.15, 8, Color("#2f6540"))
			LowPoly.cone(st, Vector3(0, 2.15, 0), 0.55, 1.05, 8, Color("#357048"))
		"birch":
			LowPoly.cylinder(st, Vector3.ZERO, 0.11, 1.9, 6, Color("#e6e1d6"))
			LowPoly.cylinder(st, Vector3(0, 0.5, 0), 0.115, 0.08, 6, Color("#3a3a36"))
			LowPoly.cylinder(st, Vector3(0, 1.1, 0), 0.115, 0.08, 6, Color("#3a3a36"))
			LowPoly.sphere(st, Vector3(0, 2.2, 0), 0.7, Color("#9fc55a"), Vector3(0.85, 1.35, 0.85))
			LowPoly.sphere(st, Vector3(0.25, 1.75, 0.1), 0.45, Color("#8db84e"), Vector3(0.9, 1.0, 0.9))
		"dead":
			LowPoly.cylinder(st, Vector3.ZERO, 0.16, 1.5, 6, Color("#6e6558"), Transform3D.IDENTITY, 0.08)
			var lean_a := Transform3D(Basis(Vector3(0, 0, 1), 0.9), Vector3(0, 1.0, 0))
			var lean_b := Transform3D(Basis(Vector3(0, 0, 1), -0.8), Vector3(0, 1.25, 0))
			var lean_c := Transform3D(Basis(Vector3(1, 0, 0), 0.85), Vector3(0, 0.8, 0))
			LowPoly.cylinder(st, Vector3.ZERO, 0.07, 0.8, 5, Color("#5f574c"), lean_a, 0.02)
			LowPoly.cylinder(st, Vector3.ZERO, 0.06, 0.7, 5, Color("#5f574c"), lean_b, 0.02)
			LowPoly.cylinder(st, Vector3.ZERO, 0.06, 0.6, 5, Color("#5f574c"), lean_c, 0.02)
		_:
			LowPoly.cylinder(st, Vector3.ZERO, 0.2, 1.1, 6, Color("#6b4a2e"), Transform3D.IDENTITY, 0.14)
			LowPoly.sphere(st, Vector3(0, 1.9, 0), 1.0, Color("#3f7a3a"), Vector3(1.0, 0.82, 1.0), 5, 8)
			LowPoly.sphere(st, Vector3(0.55, 1.5, 0.2), 0.6, Color("#4a8a42"), Vector3(1.0, 0.85, 1.0), 4, 7)
			LowPoly.sphere(st, Vector3(-0.5, 1.55, -0.2), 0.62, Color("#37703a"), Vector3(1.0, 0.85, 1.0), 4, 7)
	return LowPoly.finish(st)


static func rock_mesh() -> Mesh:
	var nature: Mesh = nature_mesh("Rock_Medium_1", 1.7, true)
	if nature != null:
		return nature
	var custom: Mesh = authored_mesh(["rock"])
	if custom != null:
		return custom
	return cached("rock", func() -> ArrayMesh:
		var st: SurfaceTool = LowPoly.begin()
		LowPoly.sphere(st, Vector3(0, 0.45, 0), 0.9, Color("#9b9a90"), Vector3(1.1, 0.7, 0.95), 4, 7)
		LowPoly.sphere(st, Vector3(0.6, 0.3, 0.4), 0.55, Color("#8a8a80"), Vector3(1.0, 0.75, 1.0), 4, 6)
		LowPoly.sphere(st, Vector3(-0.5, 0.25, -0.45), 0.45, Color("#aaa99f"), Vector3(1.0, 0.8, 1.0), 3, 6)
		return LowPoly.finish(st))


## Craggy mountain peak, one per mountain cell; neighbours overlap into a ridge.
## One of three boulder shapes in a deposit palette: "stone" keeps the natural
## grey, "dark" is a sombre grey host rock, "iron" is rust-red, "gold" glitters.
static func tinted_rock(variant: int, kind: String, size: float = 1.7) -> Mesh:
	if kind == "iron" or kind == "gold" or kind == "granite":
		var authored_deposit: Mesh = authored_baked("deposit_%s_%d" % [kind, clampi(variant, 1, 3)], size, true)
		if authored_deposit != null:
			return authored_deposit
		kind = "stone" if kind == "granite" else kind
	var base: Mesh = nature_mesh("Rock_Medium_%d" % clampi(variant, 1, 3), size, true)
	if base == null or kind == "stone":
		return base if base != null else rock_mesh()
	return cached("rock_%d_%s_%.2f" % [variant, kind, size], func() -> Mesh:
		var copy: Mesh = base.duplicate() as Mesh
		for surface: int in range(copy.get_surface_count()):
			var material: Material = copy.surface_get_material(surface)
			var tinted := StandardMaterial3D.new()
			if material is BaseMaterial3D:
				tinted = (material as BaseMaterial3D).duplicate() as StandardMaterial3D
			match kind:
				"dark":
					tinted.albedo_color = Color("#6d6a64")
				"iron":
					tinted.albedo_color = Color("#b4583a")
					tinted.metallic = 0.25
					tinted.roughness = 0.6
				"gold":
					tinted.albedo_color = Color("#ffcd38")
					tinted.metallic = 0.85
					tinted.roughness = 0.28
					tinted.emission_enabled = true
					tinted.emission = Color("#7a5200")
					tinted.emission_energy_multiplier = 0.7
			copy.surface_set_material(surface, tinted)
		return copy)


## Deposit rock tinted for its ore: rusty iron, glittering gold, plain grey stone.
static func ore_mesh(kind: String) -> Mesh:
	if kind == "stone":
		return rock_mesh()
	return cached("ore_" + kind, func() -> Mesh:
		var base: Mesh = rock_mesh()
		var copy: Mesh = base.duplicate() as Mesh
		var tint: Color = Color("#b8633f") if kind == "iron" else Color("#ffcf3a")
		for surface: int in range(copy.get_surface_count()):
			var material: Material = copy.surface_get_material(surface)
			var tinted := StandardMaterial3D.new()
			if material is BaseMaterial3D:
				tinted = (material as BaseMaterial3D).duplicate() as StandardMaterial3D
			tinted.albedo_color = tint
			if kind == "gold":
				tinted.metallic = 0.85
				tinted.roughness = 0.3
				tinted.emission_enabled = true
				tinted.emission = Color("#6b4a00")
				tinted.emission_energy_multiplier = 0.6
			else:
				tinted.metallic = 0.2
			copy.surface_set_material(surface, tinted)
		return copy)


static func peak_mesh() -> Mesh:
	var custom: Mesh = authored_mesh(["mountain"])
	if custom != null:
		return custom
	return cached("peak", func() -> ArrayMesh:
		var st: SurfaceTool = LowPoly.begin()
		# Broad, craggy massif: wide skirt, several uneven shoulders, a snowy crest.
		LowPoly.cone(st, Vector3.ZERO, 2.5, 2.1, 9, Color("#7b786e"))
		LowPoly.cone(st, Vector3(0.7, 0, -0.5), 1.9, 3.0, 7, Color("#6f6c64"))
		LowPoly.cone(st, Vector3(-0.9, 0, 0.6), 1.7, 2.6, 6, Color("#85827a"))
		LowPoly.cone(st, Vector3(0.1, 0, 0.9), 1.5, 2.0, 6, Color("#625f58"))
		LowPoly.cone(st, Vector3(-0.2, 0, -0.2), 1.6, 3.5, 6, Color("#74716a"))
		LowPoly.cone(st, Vector3(-0.2, 2.45, -0.2), 0.62, 1.05, 6, Color("#eef1f4"))
		LowPoly.cone(st, Vector3(0.7, 2.0, -0.5), 0.45, 1.0, 5, Color("#e4e8ec"))
		LowPoly.sphere(st, Vector3(1.6, 0.2, 1.0), 0.5, Color("#8e8b82"), Vector3(1.3, 0.8, 1.0), 3, 6)
		LowPoly.sphere(st, Vector3(-1.7, 0.2, -0.8), 0.45, Color("#7d7a71"), Vector3(1.2, 0.8, 1.0), 3, 6)
		return LowPoly.finish(st))


## Arrow: shaft, steel head and feather fletching, pointing along -Z.
## A whole tree lying along +Z from its foot, used for the felling animation.
static func falling_tree_mesh() -> Mesh:
	return cached("falling_tree", func() -> ArrayMesh:
		var st: SurfaceTool = LowPoly.begin()
		LowPoly.cylinder(st, Vector3.ZERO, 0.22, 2.6, 6, Color("#6b4a2b"), Transform3D.IDENTITY, 0.14)
		LowPoly.cone(st, Vector3(0, 1.4, 0), 1.0, 2.4, 7, Color("#3f7a3a"))
		LowPoly.cone(st, Vector3(0, 2.4, 0), 0.7, 1.7, 7, Color("#4d8c43"))
		return LowPoly.finish(st))


static func arrow_mesh() -> Mesh:
	return cached("arrow", func() -> ArrayMesh:
		var st: SurfaceTool = LowPoly.begin()
		LowPoly.box(st, Vector3(0, 0, 0), Vector3(0.05, 0.05, 1.1), Color("#c9b48a"))
		LowPoly.box(st, Vector3(0, 0, -0.62), Vector3(0.09, 0.09, 0.16), Color("#d4d6da"))
		LowPoly.box(st, Vector3(0, 0, 0.5), Vector3(0.16, 0.02, 0.2), Color("#e8e2d2"))
		LowPoly.box(st, Vector3(0, 0, 0.5), Vector3(0.02, 0.16, 0.2), Color("#e8e2d2"))
		return LowPoly.finish(st))


static func grass_tuft_mesh() -> Mesh:
	var nature: Mesh = nature_mesh("Grass_Common_Short", 0.55)
	if nature != null:
		return nature
	var custom: Mesh = authored_mesh(["grass_tuft"])
	if custom != null:
		return custom
	return cached("tuft", func() -> ArrayMesh:
		var st: SurfaceTool = LowPoly.begin()
		for i: int in range(4):
			var angle: float = float(i) * 1.6
			var lean := Transform3D(Basis(Vector3.UP, angle) * Basis(Vector3(0, 0, 1), 0.25), Vector3.ZERO)
			LowPoly.cone(st, Vector3.ZERO, 0.045, 0.42 + 0.06 * float(i % 2), 3, Color("#6f9a4a"), lean)
		return LowPoly.finish(st))


# --- people -----------------------------------------------------------------

const COATS: Dictionary = {
	"woodcutter": "#5c7f4d", "builder": "#a4763f", "farmer": "#b59a54", "soldier": "#8c4b45",
	"stone_miner": "#6d6a64", "iron_miner": "#55585c", "gold_miner": "#a38a35",
	"baker": "#e8e2d2", "blacksmith": "#3d3a38", "merchant": "#7a3d6a",
	"shepherd": "#7d8a5a", "orchardist": "#9a6a4a", "fisherman": "#3f6a86", "hunter": "#5a6a3a", "raider": "#7a2a24", "archer": "#4f7a46",
}
const SKIN: Array[String] = ["#e8c3a0", "#d9a982", "#c08a62", "#8f5f40", "#f0d0b0"]
const HAIR: Array[String] = ["#2b2118", "#4a3220", "#7a5a30", "#b08a40", "#8a8a8a", "#1a1a1a"]


## Clothing and headgear are separate pieces, each hung on the bone it should follow (head, chest, hips) when the
## person has a skeleton, so hats nod, robes lean with the body and nothing floats while the figure walks or works.
## Pieces are modelled in the body's own space; on a bone they are offset by the bone's rest pose.
static func _dress_parts(rig: Dictionary, key: String, pieces: Dictionary) -> void:
	for old: Variant in rig.get(key, []) as Array:
		if is_instance_valid(old):
			var attachment: Node = (old as Node).get_parent()
			(old as Node).free()
			if attachment is BoneAttachment3D:
				attachment.free()
	var made: Array = []
	var body: Node3D = rig.get("body") as Node3D
	var skeleton: Skeleton3D = rig.get("skeleton") as Skeleton3D
	for bone: String in pieces.keys():
		var tool: SurfaceTool = pieces[bone] as SurfaceTool
		var piece_mesh: Mesh = LowPoly.finish(tool)
		if piece_mesh == null or piece_mesh.get_surface_count() == 0:
			continue
		var mesh_instance_node := mesh_instance(piece_mesh)
		mesh_instance_node.name = "%s_%s" % [key, bone]
		limit_person_detail(mesh_instance_node)
		var index: int = skeleton.find_bone(bone) if skeleton != null else -1
		if index >= 0:
			var attachment := BoneAttachment3D.new()
			attachment.name = "Attach_%s_%s" % [key, bone]
			skeleton.add_child(attachment)
			attachment.bone_name = bone
			mesh_instance_node.transform = skeleton.get_bone_global_rest(index).affine_inverse()
			attachment.add_child(mesh_instance_node)
		else:
			body.add_child(mesh_instance_node)
		made.append(mesh_instance_node)
	rig[key] = made


## Headgear and a sash that mark a soldier as one civilization's: Chinese a conical helm with a red plume, Mongol a
## fur-brimmed felt cap, Turkish a wound turban with a gem, Indian a saffron turban with an aventail.
static func add_civ_gear(rig: Dictionary, civ: String) -> void:
	if rig.get("body") == null or civ == "":
		return
	if rig.get("authored_outfit", false):
		_authored_outfit(rig, civ, true, "gear_parts")
		return
	var look: Dictionary = Civilizations.info(civ).get("army_look", {}) as Dictionary
	var accent := Color(String(look.get("tunic", "#a02a24")))
	var head: SurfaceTool = LowPoly.begin()
	var chest: SurfaceTool = LowPoly.begin()
	var steel := Color("#9aa0a8")
	match civ:
		"chinese":
			LowPoly.cone(head, Vector3(0, 1.62, 0), 0.25, 0.32, 8, steel)
			LowPoly.cylinder(head, Vector3(0, 1.58, 0), 0.26, 0.06, 8, steel.darkened(0.2))
			LowPoly.sphere(head, Vector3(0, 1.96, 0), 0.05, Color("#b8322a"), Vector3.ONE, 3, 5)
			LowPoly.box(head, Vector3(0, 1.45, -0.2), Vector3(0.34, 0.2, 0.05), steel.darkened(0.15))
		"mongol":
			LowPoly.cylinder(head, Vector3(0, 1.6, 0), 0.25, 0.1, 8, Color("#4a3a2a"))
			LowPoly.cone(head, Vector3(0, 1.68, 0), 0.2, 0.3, 8, Color("#2f5f8a"))
			LowPoly.box(head, Vector3(0, 1.46, -0.2), Vector3(0.3, 0.2, 0.04), Color("#4a3a2a"))
			LowPoly.cylinder(chest, Vector3(0, 1.36, 0), 0.3, 0.1, 8, Color("#6b5a48"))
		"turkish":
			LowPoly.sphere(head, Vector3(0, 1.7, 0), 0.24, Color("#e8e2d2"), Vector3(1, 0.85, 1), 3, 8)
			LowPoly.cylinder(head, Vector3(0, 1.62, 0), 0.25, 0.07, 8, accent.lightened(0.1))
			LowPoly.sphere(head, Vector3(0.0, 1.72, 0.2), 0.045, Color("#1f9aa0"), Vector3.ONE, 3, 5)
		_:
			LowPoly.sphere(head, Vector3(0, 1.7, 0), 0.25, Color("#e2a21f"), Vector3(1, 0.9, 1), 3, 8)
			LowPoly.cylinder(head, Vector3(0, 1.61, 0), 0.26, 0.06, 8, Color("#b9801a"))
			LowPoly.sphere(head, Vector3(0.0, 1.76, 0.22), 0.05, Color("#b8322a"), Vector3.ONE, 3, 5)
			LowPoly.box(head, Vector3(0, 1.46, -0.2), Vector3(0.34, 0.18, 0.05), steel.darkened(0.1))
	# A sash across the chest in the civilization's colour.
	var sash := Transform3D(Basis(Vector3(0, 0, 1), 0.6), Vector3(0, 1.05, 0.0))
	LowPoly.box(chest, Vector3.ZERO, Vector3(0.1, 0.78, 0.34), accent.lightened(0.1), sash)
	_dress_parts(rig, "gear_parts", {"head": head, "chest": chest})


## Fully dressed authored people keep their own clothes: a civilization only adds a sash across the chest, a
## belt and (for civilians) a headband in its colours, each built with a different number of sides.
static func _authored_outfit(rig: Dictionary, civ: String, soldier: bool, key: String = "outfit_parts") -> void:
	var look: Dictionary = Civilizations.info(civ).get("army_look", {}) as Dictionary
	var trim := Color(String(OUTFIT_TRIM.get(civ, "#d6a21e")))
	var accent := Color(String(look.get("tunic", "#a02a24")))
	var sides: int = {"chinese": 8, "mongol": 10, "turkish": 12, "indian": 14}.get(civ, 8)
	var head: SurfaceTool = LowPoly.begin()
	var chest: SurfaceTool = LowPoly.begin()
	var sash := Transform3D(Basis(Vector3(0, 0, 1), 0.6), Vector3(0, 1.12, 0.0))
	LowPoly.box(chest, Vector3.ZERO, Vector3(0.07, 0.62, 0.3), accent.lightened(0.1), sash)
	LowPoly.cylinder(chest, Vector3(0, 0.98, 0), 0.215, 0.07, sides, trim)
	if not soldier:
		LowPoly.cylinder(head, Vector3(0, 1.69, 0), 0.105, 0.035, sides, trim)
	_dress_parts(rig, key, {"Head": head, "spine_02": chest})


const OUTFIT_COLOURS: Dictionary = {
	"chinese": ["#5d7a8a", "#8e4a3a", "#4f6b52", "#9a7a3a", "#6a5a7a"],
	"mongol": ["#2f5f8a", "#8a5a2a", "#5a3a6a", "#2f6a5a", "#7a3a2a"],
	"turkish": ["#8a3a3a", "#3a5a7a", "#6a5a2a", "#4a6a4a", "#7a4a6a"],
	"indian": ["#ece4cc", "#c9702a", "#a8403a", "#3a6a5a", "#e2b04a"],
}
const OUTFIT_TRIM: Dictionary = {"chinese": "#d6a21e", "mongol": "#c8571f", "turkish": "#1f7f9a", "indian": "#e2a21f"}


## Culture clothing for anyone (not just soldiers): Chinese a cross-collared robe with a broad sash, Mongol a blue
## wrapped deel with an orange-trimmed front and a fur hat, Turkish a kaftan over baggy trousers with a fez, Indian a
## dhoti and kurta with a shoulder cloth and turban. Soldiers keep their helm from `add_civ_gear` on top. The pieces
## follow the head, chest and hips of the animated figure (see `_dress_parts`).
static func add_civ_outfit(rig: Dictionary, civ: String, seed_value: int, soldier: bool = false) -> void:
	if rig.get("body") == null or not OUTFIT_COLOURS.has(civ):
		return
	if rig.get("authored_outfit", false):
		_authored_outfit(rig, civ, soldier)
		return
	var pool: Array = OUTFIT_COLOURS[civ] as Array
	var cloth := Color(String(pool[abs(seed_value) % pool.size()]))
	if soldier:
		var look: Dictionary = Civilizations.info(civ).get("army_look", {}) as Dictionary
		cloth = Color(String(look.get("tunic", "#a02a24")))
	var trim := Color(String(OUTFIT_TRIM[civ]))
	var head: SurfaceTool = LowPoly.begin()
	var chest: SurfaceTool = LowPoly.begin()
	var hips: SurfaceTool = LowPoly.begin()
	match civ:
		"chinese":
			LowPoly.cylinder(hips, Vector3(0, 0.3, 0), 0.34, 0.52, 10, cloth, Transform3D.IDENTITY, 0.27)
			LowPoly.box(hips, Vector3(0, 0.3, 0), Vector3(0.5, 0.05, 0.36), trim)
			for side: float in [-1.0, 1.0]:
				LowPoly.box(chest, Vector3(side * 0.07, 1.1, 0.16), Vector3(0.06, 0.5, 0.03), trim, Transform3D(Basis(Vector3(0, 0, 1), -side * 0.5), Vector3.ZERO))
			LowPoly.box(hips, Vector3(0, 0.8, 0), Vector3(0.6, 0.13, 0.36), Color("#8e2a22"))
			if not soldier:
				LowPoly.cylinder(head, Vector3(0, 1.72, 0), 0.19, 0.1, 8, Color("#1f1a17"))
				LowPoly.sphere(head, Vector3(0, 1.84, 0), 0.08, Color("#1f1a17"), Vector3.ONE, 3, 5)
		"mongol":
			LowPoly.cylinder(hips, Vector3(0, 0.22, 0), 0.33, 0.6, 10, cloth, Transform3D.IDENTITY, 0.27)
			LowPoly.box(chest, Vector3(0, 1.05, 0.155), Vector3(0.14, 0.7, 0.03), trim, Transform3D(Basis(Vector3(0, 0, 1), 0.3), Vector3.ZERO))
			LowPoly.box(hips, Vector3(0, 0.78, 0), Vector3(0.58, 0.1, 0.34), Color("#c8a040"))
			LowPoly.box(chest, Vector3(0, 1.33, 0), Vector3(0.36, 0.08, 0.32), Color("#5a4632"))
			if not soldier:
				LowPoly.cylinder(head, Vector3(0, 1.66, 0), 0.23, 0.1, 8, Color("#4a3a2a"))
				LowPoly.cone(head, Vector3(0, 1.74, 0), 0.19, 0.26, 8, cloth.darkened(0.15))
		"turkish":
			LowPoly.cylinder(hips, Vector3(0, 0.3, 0), 0.31, 0.5, 10, cloth, Transform3D.IDENTITY, 0.27)
			for side: float in [-1.0, 1.0]:
				LowPoly.cylinder(hips, Vector3(side * 0.13, 0.12, 0), 0.15, 0.55, 8, cloth.darkened(0.25), Transform3D.IDENTITY, 0.12)
			LowPoly.box(chest, Vector3(0, 1.1, 0.01), Vector3(0.54, 0.5, 0.32), cloth.lightened(0.12))
			LowPoly.box(hips, Vector3(0, 0.8, 0), Vector3(0.6, 0.13, 0.34), trim)
			if not soldier:
				LowPoly.cylinder(head, Vector3(0, 1.71, 0), 0.17, 0.18, 8, Color("#a02a24"), Transform3D.IDENTITY, 0.13)
				LowPoly.sphere(head, Vector3(0.1, 1.9, 0.0), 0.03, Color("#1f1a17"), Vector3.ONE, 3, 5)
		_:
			LowPoly.cylinder(hips, Vector3(0, 0.22, 0), 0.3, 0.5, 10, Color("#ece4cc"), Transform3D.IDENTITY, 0.26)
			LowPoly.box(chest, Vector3(0, 1.08, 0), Vector3(0.56, 0.6, 0.33), cloth)
			LowPoly.box(chest, Vector3(0, 1.1, 0.17), Vector3(0.12, 0.7, 0.03), trim, Transform3D(Basis(Vector3(0, 0, 1), -0.55), Vector3.ZERO))
			LowPoly.box(hips, Vector3(0, 0.76, 0), Vector3(0.58, 0.09, 0.34), trim)
			if not soldier:
				LowPoly.sphere(head, Vector3(0, 1.7, 0), 0.23, Color("#ece4cc") if seed_value % 2 == 0 else Color("#e2a21f"), Vector3(1, 0.85, 1), 3, 8)
	_dress_parts(rig, "outfit_parts", {"head": head, "chest": chest, "hips": hips})


## Builds one person with pivots for animation. Returned dictionary keys:
## root, body, leg_l, leg_r, arm_l, arm_r, ring, sack.
static func build_person(profession: String, seed_value: int) -> Dictionary:
	var rig: Dictionary = {}
	var root := Node3D.new()
	root.name = "Person"
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	var coat := Color(String(COATS.get(profession, "#6b7892")))
	var skin := Color(SKIN[abs(seed_value) % SKIN.size()])
	var hair := Color(HAIR[abs(seed_value / 5) % HAIR.size()])
	var trousers: Color = coat.darkened(0.45)
	# Torso, head and headwear.
	var torso: SurfaceTool = LowPoly.begin()
	LowPoly.box(torso, Vector3(0, 1.05, 0), Vector3(0.52, 0.62, 0.3), coat)
	LowPoly.box(torso, Vector3(0, 0.74, 0), Vector3(0.54, 0.08, 0.32), Color("#4a3524"))
	LowPoly.sphere(torso, Vector3(0, 1.58, 0), 0.19, skin, Vector3.ONE, 4, 7)
	LowPoly.sphere(torso, Vector3(0, 1.64, -0.03), 0.2, hair, Vector3(1.0, 0.7, 1.0), 3, 7)
	_add_headwear(torso, profession)
	body.add_child(mesh_instance(LowPoly.finish(torso)))
	# Legs and arms hang from hip and shoulder pivots so they can swing.
	rig["leg_l"] = _limb(body, Vector3(-0.13, 0.74, 0), 0.7, 0.1, trousers, Color("#3a2c20"))
	rig["leg_r"] = _limb(body, Vector3(0.13, 0.74, 0), 0.7, 0.1, trousers, Color("#3a2c20"))
	rig["arm_l"] = _limb(body, Vector3(-0.34, 1.32, 0), 0.55, 0.08, coat.lightened(0.05), skin)
	rig["arm_r"] = _limb(body, Vector3(0.34, 1.32, 0), 0.55, 0.08, coat.lightened(0.05), skin)
	var gear: Dictionary = _authored_gear(profession, rig)
	if profession == "archer" and not bool(gear.get("bow", false)):
		var bow: SurfaceTool = LowPoly.begin()
		for i: int in range(5):
			var t: float = float(i) / 4.0
			var bend: float = sin(t * PI) * 0.22
			LowPoly.box(bow, Vector3(0.0, -0.1 + t * 0.9, 0.12 + bend), Vector3(0.04, 0.2, 0.04), Color("#6b4a2e"))
		LowPoly.box(bow, Vector3(0.0, 0.35, 0.12), Vector3(0.01, 0.9, 0.01), Color("#d8d0b8"))
		(rig["arm_l"] as Node3D).add_child(mesh_instance(LowPoly.finish(bow)))
	if (profession == "soldier" or profession == "raider") and not bool(gear.get("melee", false)):
		var arm: Node3D = rig["arm_r"]
		var spear: SurfaceTool = LowPoly.begin()
		LowPoly.cylinder(spear, Vector3(0, -0.5, 0.1), 0.025, 1.9, 4, Color("#6b4a2e"))
		LowPoly.cone(spear, Vector3(0, 1.4, 0.1), 0.06, 0.22, 4, Color("#cfd2d6"))
		arm.add_child(mesh_instance(LowPoly.finish(spear)))
	# Goods carried in front of the chest, one model per kind of good.
	var carry := Node3D.new()
	carry.name = "Carry"
	carry.visible = false
	body.add_child(carry)
	var loads: Dictionary = {}
	for kind: String in ["logs", "stone", "iron", "gold", "bread", "meat", "fish", "apples", "food", "wheat", "sack"]:
		var holder: Node3D = mesh_instance(_load_mesh(kind))
		holder.visible = false
		carry.add_child(holder)
		loads[kind] = holder
	# Tools held in the right hand.
	var tools: Dictionary = {}
	for tool_kind: String in TOOL_KINDS:
		var tool_node: Node3D = null
		if tool_kind == "hammer":
			tool_node = weapon("Hammer_Small", 0.9, Vector3.DOWN, Vector3(0, 0.1, 0.02))
		elif tool_kind == "axe":
			tool_node = weapon("Axe", 1.2, Vector3.DOWN, Vector3(0, 0.1, 0.02))
		if tool_node == null:
			tool_node = mesh_instance(_tool_mesh(tool_kind))
		tool_node.visible = false
		(rig["arm_r"] as Node3D).add_child(tool_node)
		tools[tool_kind] = tool_node
	var sack: Node3D = carry
	rig["loads"] = loads
	rig["tools"] = tools
	# Selection ring under the feet.
	var ring := MeshInstance3D.new()
	ring.name = "SelectionRing"
	var ring_mesh := CylinderMesh.new()
	ring_mesh.top_radius = 0.62
	ring_mesh.bottom_radius = 0.62
	ring_mesh.height = 0.03
	ring_mesh.radial_segments = 20
	ring.mesh = ring_mesh
	var ring_material := StandardMaterial3D.new()
	ring_material.albedo_color = Color(0.96, 0.84, 0.48, 0.55)
	ring_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = ring_material
	ring.position = Vector3(0, 0.03, 0)
	ring.visible = false
	root.add_child(ring)
	rig.merge(_health_bar(root, 2.2), true)
	rig["root"] = root
	rig["body"] = body
	rig["sack"] = sack
	rig["ring"] = ring
	if not _apply_pilot_person(rig, profession, seed_value) and not _apply_skinned_person(rig, profession, seed_value):
		_apply_authored_person(rig, profession)
	return rig


# --- animated characters (res://assets/models/chars/<Name>.fbx) -------------------

const CHAR_DIR: String = "res://assets/models/chars/"
const CHAR_HEIGHT: float = 1.78
const CHAR_VARIANTS: Array[String] = [
	"Male_Casual", "Male_Shirt", "Male_LongSleeve", "Smooth_Male_Casual", "Smooth_Male_Shirt", "Male_Suit",
]
const CHAR_RAIDERS: Array[String] = ["Male_LongSleeve", "Smooth_Male_LongSleeve", "Male_Shirt"]


static func skinned_available() -> bool:
	return ResourceLoader.exists(CHAR_DIR + CHAR_VARIANTS[0] + ".fbx")


static func _transform_within(node: Node, ancestor: Node) -> Transform3D:
	var result: Transform3D = Transform3D.IDENTITY
	var current: Node = node
	while current != null and current != ancestor:
		if current is Node3D:
			result = (current as Node3D).transform * result
		current = current.get_parent()
	return result


## Animated character: scaled to CHAR_HEIGHT, feet on the origin, turned so it
## faces +Z. Returns {} when the file is missing.
static func build_skinned(variant: String, tint: Color, tint_strength: float) -> Dictionary:
	var path: String = "%s%s.fbx" % [CHAR_DIR, variant]
	if not ResourceLoader.exists(path):
		return {}
	var resource: Resource = load(path)
	if not (resource is PackedScene):
		return {}
	var model: Node3D = (resource as PackedScene).instantiate() as Node3D
	var vertices := PackedVector3Array()
	_vertices(model, Transform3D.IDENTITY, vertices)
	if vertices.is_empty():
		model.free()
		return {}
	var box: AABB = _bounds(vertices, Basis.IDENTITY)
	var factor: float = CHAR_HEIGHT / maxf(0.001, box.size.y)
	# Which way the toes point tells us where the model faces.
	var yaw: float = 0.0
	var skeleton: Skeleton3D = null
	for found: Node in model.find_children("*", "Skeleton3D", true, false):
		skeleton = found as Skeleton3D
	if skeleton != null:
		var heel: int = skeleton.find_bone("Foot.L")
		var toe: int = skeleton.find_bone("Foot.L_end")
		if heel >= 0 and toe >= 0:
			var skel_xf: Transform3D = _transform_within(skeleton, model)
			var forward: Vector3 = skel_xf.basis * (
				skeleton.get_bone_global_rest(toe).origin - skeleton.get_bone_global_rest(heel).origin
			)
			forward.y = 0.0
			if forward.length() > 0.0001:
				yaw = -atan2(forward.x, forward.z)
	var centre := Vector3(box.position.x + box.size.x * 0.5, box.position.y, box.position.z + box.size.z * 0.5)
	var fit := Transform3D(Basis(Vector3.UP, yaw) * Basis.IDENTITY.scaled(Vector3.ONE * factor), Basis(Vector3.UP, yaw) * (-centre * factor))
	var holder: Node3D = _wrap(model, fit)
	# One surface per character: the surface colours (flat albedo, no textures)
	# are baked into vertex colours, tinted by profession, and every body part
	# is merged into a single skinned surface (one draw call instead of 5-9).
	var variant_key: String = "%s|%s|%.2f" % [variant, tint.to_html(), tint_strength]
	for mesh_node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var instance: MeshInstance3D = mesh_node as MeshInstance3D
		if instance.mesh == null:
			continue
		var merged: Mesh = _merged_character(instance.mesh, variant_key + "|" + String(instance.name), tint, tint_strength)
		if merged != null:
			instance.mesh = merged
	return {"model": holder, "player": _find_animation_player(model), "skeleton": skeleton, "factor": factor}


static var _character_material: StandardMaterial3D = null
static var _flat_cache: Dictionary = {}


## Props (axes, hammers, shields) come with one surface per colour. Untextured
## ones are merged into a single vertex-coloured surface: one draw call each.
static func _merge_flat_surfaces(model: Node) -> void:
	var nodes: Array = model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D:
		nodes.append(model)
	for found: Node in nodes:
		var instance: MeshInstance3D = found as MeshInstance3D
		if instance.mesh == null or instance.mesh.get_surface_count() < 2:
			continue
		var key: int = instance.mesh.get_instance_id()
		if not _flat_cache.has(key):
			_flat_cache[key] = _flat_mesh(instance.mesh)
		var merged: Mesh = _flat_cache[key] as Mesh
		if merged != null:
			instance.mesh = merged


static func _flat_mesh(mesh: Mesh) -> Mesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for i: int in range(mesh.get_surface_count()):
		var arrays: Array = mesh.surface_get_arrays(i)
		var material: Material = mesh.surface_get_material(i)
		if arrays[Mesh.ARRAY_INDEX] == null or arrays[Mesh.ARRAY_NORMAL] == null or not (material is BaseMaterial3D):
			return null
		var base: BaseMaterial3D = material as BaseMaterial3D
		if base.albedo_texture != null or base.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			return null
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var offset: int = vertices.size()
		vertices.append_array(v)
		normals.append_array(arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array)
		var painted := PackedColorArray()
		painted.resize(v.size())
		painted.fill(base.albedo_color)
		colors.append_array(painted)
		for index: int in arrays[Mesh.ARRAY_INDEX] as PackedInt32Array:
			indices.append(index + offset)
	var result: Array = []
	result.resize(Mesh.ARRAY_MAX)
	result[Mesh.ARRAY_VERTEX] = vertices
	result[Mesh.ARRAY_NORMAL] = normals
	result[Mesh.ARRAY_COLOR] = colors
	result[Mesh.ARRAY_INDEX] = indices
	if _flat_material == null:
		_flat_material = StandardMaterial3D.new()
		_flat_material.vertex_color_use_as_albedo = true
		_flat_material.vertex_color_is_srgb = true
		_flat_material.roughness = 0.7
	var merged := ArrayMesh.new()
	merged.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, result)
	merged.surface_set_material(0, _flat_material)
	return merged


static var _flat_material: StandardMaterial3D = null


## Merges all surfaces of a skinned character mesh into one, baking each
## surface's flat albedo (blended towards `tint`) into vertex colours. Returns
## null (keeping the original surfaces) for meshes that cannot be merged.
static func _merged_character(mesh: Mesh, key: String, tint: Color, tint_strength: float) -> Mesh:
	return cached("char_" + key, func() -> ArrayMesh:
		var count: int = mesh.get_surface_count()
		if count < 2:
			return null
		var vertices := PackedVector3Array()
		var normals := PackedVector3Array()
		var colors := PackedColorArray()
		var bones := PackedInt32Array()
		var weights := PackedFloat32Array()
		var uvs := PackedVector2Array()
		var indices := PackedInt32Array()
		for i: int in range(count):
			var arrays: Array = mesh.surface_get_arrays(i)
			var material: Material = mesh.surface_get_material(i)
			if arrays[Mesh.ARRAY_INDEX] == null or arrays[Mesh.ARRAY_BONES] == null or not (material is BaseMaterial3D):
				return null
			var base: BaseMaterial3D = material as BaseMaterial3D
			if base.albedo_texture != null:
				return null
			var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var offset: int = vertices.size()
			vertices.append_array(v)
			normals.append_array(arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array)
			var colour: Color = base.albedo_color
			if tint_strength > 0.0:
				colour = colour.lerp(tint, tint_strength)
			colour.a = 1.0
			var painted := PackedColorArray()
			painted.resize(v.size())
			painted.fill(colour)
			colors.append_array(painted)
			bones.append_array(arrays[Mesh.ARRAY_BONES] as PackedInt32Array)
			weights.append_array(arrays[Mesh.ARRAY_WEIGHTS] as PackedFloat32Array)
			if arrays[Mesh.ARRAY_TEX_UV] != null:
				uvs.append_array(arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array)
			else:
				uvs.resize(uvs.size() + v.size())
			for index: int in arrays[Mesh.ARRAY_INDEX] as PackedInt32Array:
				indices.append(index + offset)
		var result: Array = []
		result.resize(Mesh.ARRAY_MAX)
		result[Mesh.ARRAY_VERTEX] = vertices
		result[Mesh.ARRAY_NORMAL] = normals
		result[Mesh.ARRAY_COLOR] = colors
		result[Mesh.ARRAY_BONES] = bones
		result[Mesh.ARRAY_WEIGHTS] = weights
		result[Mesh.ARRAY_TEX_UV] = uvs
		result[Mesh.ARRAY_INDEX] = indices
		if _character_material == null:
			_character_material = StandardMaterial3D.new()
			_character_material.vertex_color_use_as_albedo = true
			_character_material.vertex_color_is_srgb = true
			_character_material.roughness = 0.85
			_character_material.metallic = 0.0
		var importer := ImporterMesh.new()
		importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, result, [], {}, _character_material)
		importer.generate_lods(25.0, 60.0, [])
		return importer.get_mesh())


## Swaps the procedural figure for a skinned, animated character when its
## files exist: the procedural body stays as hidden pivots for the posing code.
static func _apply_skinned_person(rig: Dictionary, profession: String, seed_value: int) -> bool:
	if not skinned_available():
		return false
	var raider: bool = profession == "raider"
	var variant: String = CHAR_RAIDERS[abs(seed_value) % CHAR_RAIDERS.size()] if raider else CHAR_VARIANTS[abs(seed_value) % CHAR_VARIANTS.size()]
	var coat := Color(String(COATS.get(profession, "#6b7892")))
	var built: Dictionary = build_skinned(variant, Color("#8a2b22") if raider else coat, 0.5 if raider else 0.32)
	if built.is_empty():
		return false
	var body: Node3D = rig["body"] as Node3D
	for child: Node in body.get_children():
		if child != rig["sack"]:
			(child as Node3D).visible = false
	body.add_child(built["model"] as Node3D)
	rig["skinned"] = true
	rig["anim"] = built["player"]
	rig["skeleton"] = built["skeleton"]
	rig["clip"] = ""
	# Hand tools ride on the right palm; they are placed from the bone each frame.
	var skeleton: Skeleton3D = built["skeleton"] as Skeleton3D
	if skeleton != null and skeleton.find_bone("Palm.R") >= 0:
		_attach_hand_tools(rig, skeleton, "Palm.R", Vector3.UP, Vector3(0, -0.05, 0))
	var skinned_ik: FootIk = FootIk.attach(skeleton)
	if skinned_ik != null:
		rig["foot_ik"] = skinned_ik
	return true


## Small things held in a hand while eating, drinking or fetching water.
static func _held_mesh(kind: String) -> ArrayMesh:
	return cached("held_" + kind, func() -> ArrayMesh:
		var st: SurfaceTool = LowPoly.begin()
		match kind:
			"bread":
				LowPoly.sphere(st, Vector3(0, 0.05, 0), 0.07, Color("#c98f4d"), Vector3(1.5, 0.8, 1.0))
			"cup":
				LowPoly.cylinder(st, Vector3(0, -0.02, 0), 0.045, 0.1, 7, Color("#8a6a42"), Transform3D.IDENTITY, 0.06)
			"jug":
				LowPoly.cylinder(st, Vector3(0, -0.08, 0), 0.08, 0.2, 7, Color("#a8744a"), Transform3D.IDENTITY, 0.05)
			_:
				LowPoly.cylinder(st, Vector3(0, -0.14, 0), 0.12, 0.2, 8, Color("#6a4a2a"), Transform3D.IDENTITY, 0.15)
				LowPoly.box(st, Vector3(0, 0.12, 0), Vector3(0.3, 0.02, 0.02), Color("#3a2a18"))
		return LowPoly.finish(st))


## Hammer, axe and pick for the right hand of a skinned character. The tools hang
## from a top-level grip node that World3DView re-places from `bone` every frame.
## `head_direction` / `grip` are in the bone's local frame.
static func _attach_hand_tools(rig: Dictionary, skeleton: Skeleton3D, bone: String, head_direction: Vector3, grip_point: Vector3) -> void:
	var attach := BoneAttachment3D.new()
	attach.bone_name = bone
	skeleton.add_child(attach)
	var grip := Node3D.new()
	grip.top_level = true
	(rig["root"] as Node3D).add_child(grip)
	var tools: Dictionary = {}
	for tool_kind: String in TOOL_KINDS:
		var tool_node: Node3D = null
		if tool_kind == "hammer":
			tool_node = weapon("Hammer_Small", 0.9, head_direction, grip_point)
		elif tool_kind == "axe":
			tool_node = weapon("Axe", 1.2, head_direction, grip_point)
		if tool_node == null:
			tool_node = mesh_instance(_tool_mesh(tool_kind))
			if head_direction == Vector3.UP:
				tool_node.rotation.x = PI
		tool_node.visible = false
		grip.add_child(tool_node)
		tools[tool_kind] = tool_node
	var held_items: Dictionary = {}
	for held_kind: String in ["bread", "cup", "jug", "bucket"]:
		var held_node: Node3D = mesh_instance(_held_mesh(held_kind))
		held_node.visible = false
		grip.add_child(held_node)
		held_items[held_kind] = held_node
	rig["held_items"] = held_items
	rig["tools"] = tools
	rig["grip"] = grip
	rig["attach"] = attach


## Authored character file (assets/models/<id>.glb, built by tools/blender) per profession.
## Anything not listed uses the generic villager (male, or female for every third seed).
const PILOT_FILES: Dictionary = {
	"woodcutter": "villager_peasant", "builder": "villager_peasant", "farmer": "villager_peasant",
	"stone_miner": "villager_peasant", "iron_miner": "villager_peasant", "gold_miner": "villager_peasant",
	"soldier": "soldier", "archer": "archer", "raider": "brigand", "knight": "knight", "spearman": "spearman", "horseman": "knight",
}
## Characters whose weapons are part of the model: no hand tools are attached.
const PILOT_ARMED: Array[String] = ["soldier", "archer", "raider", "knight", "spearman", "horseman"]
## Professions that keep the Quaternius character (rival raiders).
const PILOT_EXCLUDED: Array[String] = []


## Authored characters (rigged, with idle, walk, run, gather, chop, mine, build, attack,
## shoot, defend and death clips and a `hand.R` bone). Used when the files are present.
static func _apply_pilot_person(rig: Dictionary, profession: String, seed_value: int) -> bool:
	if PILOT_EXCLUDED.has(profession):
		return false
	var model: Node3D = null
	var female: bool = false
	if PILOT_FILES.has(profession):
		var file_name: String = String(PILOT_FILES[profession])
		# Every third person in a civilian trade is a woman, in the same trade clothes (the fighters stay as they are).
		if abs(seed_value) % 3 == 0 and not PILOT_ARMED.has(profession) and authored_exists(file_name + "_f"):
			file_name += "_f"
			female = true
		model = authored(file_name)
	if model == null:
		model = authored("villager_female") if abs(seed_value) % 3 == 0 and authored_exists("villager_female") else null
		female = model != null
		if model == null:
			model = authored("villager")
	if model == null:
		return false
	var skeleton: Skeleton3D = null
	for found: Node in model.find_children("*", "Skeleton3D", true, false):
		skeleton = found as Skeleton3D
	var player: AnimationPlayer = _find_animation_player(model)
	if skeleton == null or player == null or skeleton.find_bone("hand.R") < 0:
		model.free()
		return false
	var body: Node3D = rig["body"] as Node3D
	for child: Node in body.get_children():
		if child != rig["sack"]:
			(child as Node3D).visible = false
	body.add_child(model)
	rig["skinned"] = true
	rig["pilot"] = true
	# Fully dressed authored people keep their own clothes: no civilization outfit is laid over them.
	rig["authored_outfit"] = profession == "raider" or String(PILOT_FILES.get(profession, "")) in ["villager_peasant", "archer", "soldier", "spearman", "knight"]
	rig["female"] = female
	rig["anim"] = player
	rig["skeleton"] = skeleton
	rig["clip"] = ""
	if not PILOT_ARMED.has(profession):
		_attach_hand_tools(rig, skeleton, "hand.R", Vector3.DOWN, Vector3(0, 0.06, 0))
	var pilot_ik: FootIk = FootIk.attach(skeleton)
	if pilot_ik != null:
		rig["foot_ik"] = pilot_ik
	return true


## Swaps the procedural figure for an authored model when one exists. The
## procedural limbs stay as hidden pivots so posing code keeps working.
static func _apply_authored_person(rig: Dictionary, profession: String) -> void:
	var model: Node3D = null
	for id: String in ["villager_" + profession, profession, "villager"]:
		if profession == "raider" and id == "villager":
			continue
		model = authored(id)
		if model != null:
			break
	if model == null:
		return
	var body: Node3D = rig["body"] as Node3D
	for child: Node in body.get_children():
		if child != rig["sack"]:
			(child as Node3D).visible = false
	body.add_child(model)
	var player: AnimationPlayer = _find_animation_player(model)
	if player != null:
		rig["anim"] = player
	rig["authored"] = true


## A tied bundle of wheat: upright stalks, a fat tied middle and a spray of ears on top.
static func _sheaf(st: SurfaceTool, base: Vector3, scale: float = 1.0) -> void:
	var gold := Color("#e2c352")
	var straw := Color("#c9a73f")
	for k: int in range(6):
		var a: float = float(k) * TAU / 6.0
		var lean := Transform3D(Basis(Vector3(-sin(a), 0, cos(a)), 0.12), base + Vector3(cos(a), 0, sin(a)) * 0.06 * scale)
		LowPoly.cylinder(st, Vector3.ZERO, 0.025 * scale, 0.55 * scale, 4, straw, lean)
		LowPoly.cone(st, Vector3(0, 0.5 * scale, 0), 0.05 * scale, 0.18 * scale, 4, gold, lean)
	LowPoly.cylinder(st, base + Vector3(0, 0.2 * scale, 0), 0.085 * scale, 0.05 * scale, 6, Color("#6b4a2e"))


## Sheaves cut and tied in the field, laid out along a row (see World3DView._animate_farm).
static func field_sheaves() -> MeshInstance3D:
	return mesh_instance(cached("field_sheaves", func() -> ArrayMesh:
		var st: SurfaceTool = LowPoly.begin()
		_sheaf(st, Vector3.ZERO, 1.1)
		return LowPoly.finish(st)))


## Model for goods held in front of the chest (local to the body, +Z is forward).
static func _load_mesh(kind: String) -> ArrayMesh:
	return cached("load_" + kind, func() -> ArrayMesh:
		var st: SurfaceTool = LowPoly.begin()
		var front := Vector3(0, 1.0, 0.42)
		match kind:
			"logs":
				for i: int in range(3):
					var log_centre: Vector3 = front + Vector3(0, float(i % 2) * 0.12, float(i - 1) * 0.14)
					var log_tilt := Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), log_centre)
					LowPoly.cylinder(st, Vector3(0, -0.35, 0), 0.075, 0.7, 6, Color("#7a5632"), log_tilt)
				LowPoly.box(st, front + Vector3(0, -0.16, 0), Vector3(0.5, 0.05, 0.12), Color("#5d4326"))
			"stone", "iron", "gold":
				var tone: Color = {"stone": Color("#a8a79c"), "iron": Color("#6c7076"), "gold": Color("#e0b83c")}[kind]
				LowPoly.box(st, front + Vector3(-0.1, 0, 0), Vector3(0.28, 0.24, 0.26), tone)
				LowPoly.box(st, front + Vector3(0.14, 0.02, 0.02), Vector3(0.24, 0.3, 0.24), tone.darkened(0.12))
				LowPoly.box(st, front + Vector3(0.0, 0.2, 0), Vector3(0.22, 0.18, 0.22), tone.lightened(0.1))
			"fish":
				LowPoly.cylinder(st, front + Vector3(0, -0.12, 0), 0.24, 0.1, 8, Color("#6b5a3e"))
				for j: int in range(3):
					LowPoly.sphere(st, front + Vector3(float(j - 1) * 0.12, 0.0, 0.0), 0.09, Color("#8fa6b4"), Vector3(1.8, 0.8, 0.9), 3, 6)
			"wheat":
				_sheaf(st, front + Vector3(-0.12, -0.2, 0), 0.9)
				_sheaf(st, front + Vector3(0.12, -0.2, 0), 0.9)
			"bread", "meat", "apples", "food":
				LowPoly.cylinder(st, front + Vector3(0, -0.12, 0), 0.24, 0.16, 8, Color("#9a7442"))
				var goods: Color = {"bread": Color("#d9a35a"), "meat": Color("#b0453a"), "apples": Color("#c8372d"), "food": Color("#c7b25a")}[kind]
				for j: int in range(4):
					var a: float = float(j) * 1.57
					LowPoly.sphere(st, front + Vector3(cos(a) * 0.11, 0.08, sin(a) * 0.11), 0.1, goods, Vector3.ONE, 3, 6)
				LowPoly.sphere(st, front + Vector3(0, 0.14, 0), 0.11, goods.lightened(0.1), Vector3.ONE, 3, 6)
			_:
				LowPoly.sphere(st, front, 0.24, Color("#b99a62"), Vector3(1.0, 1.15, 0.9), 4, 7)
				LowPoly.box(st, front + Vector3(0, 0.26, 0), Vector3(0.14, 0.06, 0.14), Color("#7a6238"))
		return LowPoly.finish(st))


## Every hand tool a worker can hold, and which trade holds which while working.
const TOOL_KINDS: Array[String] = ["hammer", "axe", "pick", "hoe", "scythe", "crook", "rod", "basket"]
const TRADE_TOOLS: Dictionary = {
	"builder": "hammer", "woodcutter": "axe", "stone_miner": "pick", "iron_miner": "pick", "gold_miner": "pick",
	"shepherd": "crook", "fisherman": "rod", "orchardist": "basket",
}


## Hand tools. Origin is the hand; the handle continues along the arm (-Y).
static func _tool_mesh(kind: String) -> ArrayMesh:
	return cached("tool_" + kind, func() -> ArrayMesh:
		var st: SurfaceTool = LowPoly.begin()
		var wood := Color("#6b4a2e")
		var steel := Color("#b9bcc0")
		match kind:
			"hammer":
				LowPoly.box(st, Vector3(0, -0.55, 0.02), Vector3(0.05, 0.6, 0.05), wood)
				LowPoly.box(st, Vector3(0, -0.88, 0.02), Vector3(0.12, 0.14, 0.3), Color("#5b5f66"))
			"axe":
				LowPoly.box(st, Vector3(0, -0.7, 0.02), Vector3(0.05, 1.0, 0.05), wood)
				LowPoly.box(st, Vector3(0, -1.12, 0.14), Vector3(0.04, 0.26, 0.3), steel)
				LowPoly.box(st, Vector3(0, -1.12, -0.04), Vector3(0.08, 0.16, 0.1), Color("#5b5f66"))
			"hoe":
				LowPoly.box(st, Vector3(0, -0.7, 0.02), Vector3(0.05, 1.1, 0.05), wood)
				LowPoly.box(st, Vector3(0, -1.28, 0.1), Vector3(0.05, 0.08, 0.26), steel)
			"scythe":
				LowPoly.box(st, Vector3(0, -0.7, 0.02), Vector3(0.05, 1.2, 0.05), wood)
				LowPoly.box(st, Vector3(0, -1.3, 0.22), Vector3(0.03, 0.05, 0.5), steel)
				LowPoly.box(st, Vector3(0, -1.34, 0.5), Vector3(0.03, 0.06, 0.2), steel)
			"crook":
				LowPoly.box(st, Vector3(0, -0.75, 0.02), Vector3(0.045, 1.5, 0.045), wood)
				LowPoly.box(st, Vector3(0, -1.5, 0.1), Vector3(0.045, 0.05, 0.2), wood)
				LowPoly.box(st, Vector3(0, -1.42, 0.2), Vector3(0.045, 0.16, 0.05), wood)
			"rod":
				LowPoly.box(st, Vector3(0, -0.9, 0.02), Vector3(0.025, 1.8, 0.025), wood)
				LowPoly.box(st, Vector3(0, -1.9, 0.3), Vector3(0.012, 0.012, 0.6), Color("#d8d4c0"))
				LowPoly.box(st, Vector3(0, -2.1, 0.58), Vector3(0.05, 0.05, 0.05), Color("#c8322a"))
			"basket":
				LowPoly.box(st, Vector3(0, -0.25, 0.12), Vector3(0.34, 0.22, 0.3), Color("#a8844a"))
				LowPoly.box(st, Vector3(0, -0.14, 0.12), Vector3(0.28, 0.05, 0.24), Color("#c8322a"))
				LowPoly.box(st, Vector3(0, -0.42, 0.12), Vector3(0.3, 0.05, 0.26), Color("#7a5a30"))
			"pick":
				LowPoly.box(st, Vector3(0, -0.7, 0.02), Vector3(0.05, 1.0, 0.05), wood)
				LowPoly.box(st, Vector3(0, -1.14, 0.02), Vector3(0.06, 0.1, 0.62), steel)
		return LowPoly.finish(st))


## Authored weapons for fighters; returns which kinds were attached.
static func _authored_gear(profession: String, rig: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	var arm_r: Node3D = rig["arm_r"] as Node3D
	var arm_l: Node3D = rig["arm_l"] as Node3D
	match profession:
		"soldier":
			var spear: Node3D = weapon("Spear", 2.3, Vector3.UP, Vector3(0, -0.6, 0.04))
			var shield: Node3D = flat_prop("Shield_Round", 0.75, Vector3(-0.1, -0.35, 0.16))
			if spear != null:
				limit_person_detail(spear)
				arm_r.add_child(spear)
				result["melee"] = true
			if shield != null:
				limit_person_detail(shield)
				arm_l.add_child(shield)
		"raider":
			var blade: Node3D = weapon("Sword_Big", 1.35, Vector3.UP, Vector3(0, -0.28, 0.04), false)
			if blade != null:
				limit_person_detail(blade)
				arm_r.add_child(blade)
				result["melee"] = true
		"archer":
			var bow: Node3D = weapon("Bow_Wooden", 1.0, Vector3.BACK, Vector3(0, -0.5, 0.0), true, true)
			if bow != null:
				limit_person_detail(bow)
				arm_l.add_child(bow)
				result["bow"] = true
	return result


## Health bar floating above a unit (shown on hover or selection).
static func _health_bar(root: Node3D, height: float) -> Dictionary:
	var bar := Node3D.new()
	bar.name = "HealthBar"
	bar.position = Vector3(0, height, 0)
	bar.visible = false
	var back_material := StandardMaterial3D.new()
	back_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	back_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	back_material.no_depth_test = true
	back_material.albedo_color = Color(0.05, 0.05, 0.05, 0.85)
	back_material.render_priority = 10
	var fill_material := StandardMaterial3D.new()
	fill_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fill_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fill_material.no_depth_test = true
	fill_material.albedo_color = Color("#6fd06a")
	fill_material.render_priority = 11
	var back := MeshInstance3D.new()
	var back_quad := QuadMesh.new()
	back_quad.size = Vector2(BAR_WIDTH + 0.08, 0.16)
	back.mesh = back_quad
	back.material_override = back_material
	bar.add_child(back)
	var fill_holder := Node3D.new()
	bar.add_child(fill_holder)
	var fill := MeshInstance3D.new()
	var fill_quad := QuadMesh.new()
	fill_quad.size = Vector2(BAR_WIDTH, 0.1)
	fill.mesh = fill_quad
	fill.material_override = fill_material
	fill_holder.add_child(fill)
	root.add_child(bar)
	return {"bar": bar, "bar_fill": fill_holder, "bar_fill_material": fill_material}


## A wolf for the 3D view, or an empty dictionary when the model is missing.
## The rival lord's fortress: a walled keep with two towers and a red banner.
static func build_fort(civ: String = "", stage: int = 0) -> Dictionary:
	var root := Node3D.new()
	root.name = "RivalFort"
	if civ != "":
		# A rival's stronghold is a keep in its own civilization's style, grown with its stage.
		var keep: Node3D = ArchitectureKit.build("keep", Vector2i(3, 3), civ, stage)
		root.add_child(keep)
		var banner: SurfaceTool = LowPoly.begin()
		LowPoly.box(banner, Vector3(0, 7.2, 0), Vector3(0.12, 3.0, 0.12), Color("#3a2a20"))
		flag(Vector3(0.06, 8.3, 0), 1.4, 0.9, Color("#a02a24"))
		root.add_child(mesh_instance(LowPoly.finish(banner)))
		flush_flags(root)
		var civ_rig: Dictionary = {"root": root, "ring": Node3D.new(), "sack": Node3D.new(), "fort": true, "civ_key": "%s:%d" % [civ, stage]}
		root.add_child(civ_rig["ring"] as Node3D)
		root.add_child(civ_rig["sack"] as Node3D)
		civ_rig.merge(_health_bar(root, 9.0), true)
		return civ_rig
	var st: SurfaceTool = LowPoly.begin()
	var stone := Color("#7a7066")
	var dark := Color("#5a524a")
	LowPoly.box(st, Vector3(0, 1.4, 0), Vector3(7.0, 2.8, 5.0), stone)
	LowPoly.box(st, Vector3(0, 3.0, 0), Vector3(7.4, 0.4, 5.4), dark)
	for tower_x: float in [-3.9, 3.9]:
		LowPoly.box(st, Vector3(tower_x, 2.4, 0), Vector3(1.8, 4.8, 1.8), stone)
		LowPoly.box(st, Vector3(tower_x, 5.0, 0), Vector3(2.2, 0.4, 2.2), dark)
	LowPoly.box(st, Vector3(0, 1.0, 2.6), Vector3(1.6, 2.0, 0.2), Color("#3a2a20"))
	LowPoly.box(st, Vector3(0, 5.2, 0), Vector3(0.12, 4.0, 0.12), Color("#3a2a20"))
	flag(Vector3(0.06, 6.6, 0), 1.4, 0.9, Color("#a02a24"))
	root.add_child(mesh_instance(LowPoly.finish(st)))
	flush_flags(root)
	var rig: Dictionary = {"root": root, "ring": Node3D.new(), "sack": Node3D.new(), "fort": true}
	root.add_child(rig["ring"] as Node3D)
	root.add_child(rig["sack"] as Node3D)
	rig.merge(_health_bar(root, 8.0), true)
	return rig


## The crew member of a player's siege engine pushes it: the engine rides in front of the soldier and
## turns with them. Its own health bar stays hidden (the soldier has one).
static func attach_siege(rig: Dictionary, kind: String) -> void:
	var engine: Dictionary = build_siege(kind)
	var node: Node3D = engine["root"] as Node3D
	node.scale = Vector3.ONE * 0.8
	node.position = Vector3(0, 0, 1.5 if kind == "ram" else 1.3)
	(rig["root"] as Node3D).add_child(node)
	rig["engine"] = node
	rig["engine_arm"] = engine.get("moving", null)


## A battering ram or catapult for rival armies.
static func build_siege(kind: String) -> Dictionary:
	var root := Node3D.new()
	root.name = "Siege_" + kind
	var st: SurfaceTool = LowPoly.begin()
	var wood := Color("#a07a4c")
	var dark := Color("#6a4c2e")
	var moving: MeshInstance3D = null
	if kind == "ram":
		LowPoly.box(st, Vector3(0, 0.55, 0), Vector3(0.9, 0.1, 2.2), dark)
		LowPoly.box(st, Vector3(0, 1.3, 0), Vector3(1.0, 0.08, 2.3), wood)
		for side: float in [-0.5, 0.5]:
			LowPoly.box(st, Vector3(side, 0.95, 0.4), Vector3(0.08, 0.8, 0.08), dark)
			LowPoly.box(st, Vector3(side, 0.95, -0.4), Vector3(0.08, 0.8, 0.08), dark)
		var beam_st: SurfaceTool = LowPoly.begin()
		LowPoly.box(beam_st, Vector3(0, 0.0, 0.2), Vector3(0.25, 0.25, 2.6), Color("#6a4a2e"))
		LowPoly.box(beam_st, Vector3(0, 0.0, 1.55), Vector3(0.3, 0.3, 0.3), Color("#9a9ea4"))
		moving = mesh_instance(LowPoly.finish(beam_st))
		moving.position = Vector3(0, 0.8, 0)
	else:
		LowPoly.box(st, Vector3(0, 0.5, 0), Vector3(1.0, 0.18, 1.7), wood)
		LowPoly.box(st, Vector3(0, 1.1, 0), Vector3(0.16, 1.2, 0.16), dark)
		var arm_st: SurfaceTool = LowPoly.begin()
		LowPoly.box(arm_st, Vector3(0, 0.0, 0.45), Vector3(0.14, 0.14, 1.7), dark)
		LowPoly.box(arm_st, Vector3(0, 0.2, 1.25), Vector3(0.4, 0.3, 0.4), Color("#6b6b6b"))
		moving = mesh_instance(LowPoly.finish(arm_st))
		moving.position = Vector3(0, 1.8, 0)
	for wheel_x: float in [-0.6, 0.6]:
		for wheel_z: float in [-0.6, 0.6]:
			LowPoly.box(st, Vector3(wheel_x, 0.3, wheel_z), Vector3(0.1, 0.6, 0.6), dark)
	root.add_child(mesh_instance(LowPoly.finish(st)))
	if moving != null:
		root.add_child(moving)
	root.scale = Vector3.ONE * 1.6
	var rig: Dictionary = {"root": root, "ring": Node3D.new(), "sack": Node3D.new(), "siege": true, "moving": moving}
	root.add_child(rig["ring"] as Node3D)
	root.add_child(rig["sack"] as Node3D)
	rig.merge(_health_bar(root, 3.2), true)
	return rig


## A rival lord's base building: the usual model for its type with a red banner.
## A raiders' camp: three tents round a fire, a stake fence and a red pennant.
static func _build_camp() -> Dictionary:
	var root := Node3D.new()
	root.name = "RivalStructure_camp"
	var st: SurfaceTool = LowPoly.begin()
	var cloth: Array[Color] = [Color("#a58a5c"), Color("#8e7a52"), Color("#b39a6a")]
	for n: int in range(3):
		var angle: float = TAU * float(n) / 3.0 + 0.4
		var spot := Vector3(cos(angle) * 2.0, 0.0, sin(angle) * 2.0)
		LowPoly.cone(st, spot, 1.35, 2.0, 5, cloth[n])
		LowPoly.box(st, spot + Vector3(0, 0.55, 0), Vector3(0.5, 1.1, 0.12), Color("#3a2a1a"), Transform3D(Basis(Vector3.UP, angle + 1.2), Vector3.ZERO))
	LowPoly.cylinder(st, Vector3(0, 0.0, 0), 0.5, 0.18, 7, Color("#4a4540"))
	LowPoly.cone(st, Vector3(0, 0.15, 0), 0.32, 0.6, 5, Color("#e07a2a"))
	for n: int in range(12):
		var angle: float = TAU * float(n) / 12.0
		LowPoly.box(st, Vector3(cos(angle) * 3.5, 0.45, sin(angle) * 3.5), Vector3(0.12, 0.9, 0.12), Color("#5a4228"))
	LowPoly.box(st, Vector3(0.0, 2.2, 0.0), Vector3(0.1, 4.4, 0.1), Color("#3a2a20"))
	flag(Vector3(0.05, 4.0, 0.0), 1.3, 0.9, Color("#a02a24"))
	root.add_child(mesh_instance(LowPoly.finish(st)))
	flush_flags(root)
	var rig: Dictionary = {"root": root, "ring": Node3D.new(), "sack": Node3D.new(), "structure": true, "sails": null}
	root.add_child(rig["ring"] as Node3D)
	root.add_child(rig["sack"] as Node3D)
	rig.merge(_health_bar(root, 5.0), true)
	return rig


static func build_rival_structure(type: String, civ: String = "", stage: int = 0) -> Dictionary:
	if type == "camp":
		return _build_camp()
	var cells: Vector2i = Vector2i(2, 2)
	if ["farm", "quarry", "barracks"].has(type):
		cells = Vector2i(3, 3)
	var wall: bool = ["wall", "wallv", "gate", "gatev"].has(type)
	var vertical: bool = wall and type.ends_with("v")
	var definition: String = type
	if wall:
		definition = type.trim_suffix("v")
		cells = Vector2i(1, 2) if vertical else Vector2i(2, 1)
	if type == "siege":
		definition = "smithy"
		cells = Vector2i(3, 3)
	var built: Dictionary = build_building(definition, cells, 1, 0, false, -1, civ, stage)
	var root := Node3D.new()
	root.name = "RivalStructure_" + type
	var inner: Node3D = built.get("root") as Node3D
	if inner != null:
		root.add_child(inner)
	if not wall or type.begins_with("gate"):
		var st: SurfaceTool = LowPoly.begin()
		var top: float = 4.6 if type == "tower" else 3.4
		if wall:
			top = 2.4
		LowPoly.box(st, Vector3(0.9, top, 0), Vector3(0.1, 2.0, 0.1), Color("#3a2a20"))
		flag(Vector3(0.95, top + 0.6, 0), 1.0, 0.7, Color("#a02a24"))
		root.add_child(mesh_instance(LowPoly.finish(st)))
		flush_flags(root)
	var rig: Dictionary = {"root": root, "ring": Node3D.new(), "sack": Node3D.new(), "structure": true, "sails": built.get("sails"), "civ_key": "%s:%d" % [civ, stage]}
	root.add_child(rig["ring"] as Node3D)
	root.add_child(rig["sack"] as Node3D)
	rig.merge(_health_bar(root, 5.0), true)
	return rig


## Dresses a raider boat so the three naval kinds read apart: a galley bristles with oars and red
## shields along both sides, a transport carries crates under canvas, a sloop is bare with a small
## dark sail. Geometry is added to `holder` (the boat's length runs along z, about 4 units).
static func dress_raider_ship(holder: Node3D, kind: String) -> void:
	var st: SurfaceTool = LowPoly.begin()
	match kind:
		"galley":
			for i: int in range(6):
				var z: float = -1.1 + float(i) * 0.44
				for side: float in [-1.0, 1.0]:
					LowPoly.box(st, Vector3(side * 0.42, 0.5, z), Vector3(0.05, 0.3, 0.3), Color("#8a2a24") if i % 2 == 0 else Color("#e0d8c0"))
					LowPoly.box(st, Vector3(side * 0.7, 0.28, z), Vector3(0.6, 0.04, 0.05), Color("#5a4a30"), _roll(Vector3(side * 0.7, 0.28, z), side * 0.5))
		"transport":
			for i: int in range(3):
				LowPoly.box(st, Vector3(-0.12 + float(i % 2) * 0.24, 0.5, -0.7 + float(i) * 0.6), Vector3(0.42, 0.4, 0.42), Color("#7a5632"))
			LowPoly.box(st, Vector3(0, 0.78, -0.1), Vector3(0.5, 0.16, 0.9), Color("#d8cdb0"))
		_:
			pass
	holder.add_child(mesh_instance(LowPoly.finish(st)))


static func _roll(center: Vector3, angle: float) -> Transform3D:
	var basis := Basis(Vector3(0, 0, 1), angle)
	return Transform3D(basis, center - basis * center)


static func _tilt(center: Vector3, angle: float) -> Transform3D:
	var basis := Basis(Vector3.RIGHT, angle)
	return Transform3D(basis, center - basis * center)


static func mount_horse(rig: Dictionary, coat: Color) -> void:
	var root: Node3D = rig["root"] as Node3D
	var body: Node3D = root.get_node_or_null("Body") as Node3D
	if body == null:
		return
	var horse: Node3D = prop_fit(HORSE_MODEL, HORSE_LENGTH)
	if horse == null:
		return  # no horse model shipped: the rider stays on foot rather than on a made-up horse
	horse.name = "Horse"
	_tint_coat(horse, coat)
	root.add_child(horse)
	rig["horse"] = horse
	rig["horse_player"] = _find_animation_player(horse)
	rig["horse_clip"] = ""
	rig["mounted"] = true
	# The rider sits on the horse's back, a little larger than a walker so the pair reads as one unit.
	body.scale = Vector3.ONE * 1.12
	body.position = Vector3(0.0, HORSE_SEAT_HEIGHT, HORSE_SEAT_Z)
	var skeleton: Skeleton3D = rig.get("skeleton", null) as Skeleton3D
	if skeleton != null:
		var foot_ik: Variant = rig.get("foot_ik", null)
		if foot_ik != null:
			(foot_ik as FootIk).active = false
			rig.erase("foot_ik")
		var seat: RiderPose = RiderPose.attach(skeleton)
		if seat != null:
			seat.active = true
		var skirt: Node = root.find_child("outfit_parts_hips", true, false)
		if skirt != null:
			(skirt as Node3D).visible = false


## The authored horse (Quaternius, CC0: rigged, with idle, walk and gallop clips) that carries every rider.
const HORSE_MODEL: String = "Horse_White"
const HORSE_LENGTH: float = 2.5
const HORSE_SEAT_HEIGHT: float = 0.45
const HORSE_SEAT_Z: float = -0.3


## Tints the horse's coat materials (the body, not hooves, mane, eyes) towards `coat`.
static func _tint_coat(node: Node, coat: Color) -> void:
	if node is MeshInstance3D:
		var mesh_node := node as MeshInstance3D
		for surface: int in range(mesh_node.mesh.get_surface_count()):
			var material: Material = mesh_node.get_active_material(surface)
			if material is StandardMaterial3D and String(material.resource_name).begins_with("Main"):
				var tinted: StandardMaterial3D = (material as StandardMaterial3D).duplicate() as StandardMaterial3D
				tinted.albedo_color = coat.lerp(Color.WHITE, 0.15 if String(material.resource_name) == "Main_Light" else 0.0)
				mesh_node.set_surface_override_material(surface, tinted)
	for child: Node in node.get_children():
		_tint_coat(child, coat)


## Plays the horse's own idle, walk or gallop clip for the pace the unit is moving at.
static func animate_horse(rig: Dictionary, _time: float, speed: float) -> void:
	var player: AnimationPlayer = rig.get("horse_player", null) as AnimationPlayer
	if player == null:
		return
	var wanted: String = "Idle"
	if speed > 55.0:
		wanted = "Gallop"
	elif speed > 6.0:
		wanted = "Walk"
	if String(rig.get("horse_clip", "")) == wanted:
		return
	rig["horse_clip"] = wanted
	if player.has_animation(wanted):
		player.get_animation(wanted).loop_mode = Animation.LOOP_LINEAR
		player.play(wanted, 0.2)


static func build_wolf() -> Dictionary:
	var model: Node3D = prop_fit("Wolf", 1.7)
	if model == null:
		return {}
	var root := Node3D.new()
	root.name = "Wolf"
	root.add_child(model)
	var rig: Dictionary = {"root": root, "model": model, "ring": Node3D.new(), "sack": Node3D.new(), "wolf": true}
	root.add_child(rig["ring"] as Node3D)
	root.add_child(rig["sack"] as Node3D)
	rig.merge(_health_bar(root, 1.6), true)
	play_any(model, ["idle"])
	return rig


static func _limb(
	parent: Node3D, pivot: Vector3, length: float, width: float, color: Color, tip: Color
) -> Node3D:
	var holder := Node3D.new()
	holder.position = pivot
	var st: SurfaceTool = LowPoly.begin()
	LowPoly.box(st, Vector3(0, -length * 0.5, 0), Vector3(width * 1.6, length, width * 1.6), color)
	LowPoly.box(st, Vector3(0, -length + 0.04, 0.02), Vector3(width * 1.7, 0.12, width * 2.2), tip)
	holder.add_child(mesh_instance(LowPoly.finish(st)))
	parent.add_child(holder)
	return holder


static func _add_headwear(st: SurfaceTool, profession: String) -> void:
	match profession:
		"farmer", "shepherd", "orchardist", "fisherman", "hunter":
			LowPoly.cylinder(st, Vector3(0, 1.72, 0), 0.34, 0.03, 8, Color("#d8c27a"))
			LowPoly.cylinder(st, Vector3(0, 1.74, 0), 0.17, 0.12, 8, Color("#d8c27a"))
		"builder":
			LowPoly.sphere(st, Vector3(0, 1.69, 0), 0.22, Color("#e0b83a"), Vector3(1, 0.7, 1), 3, 7)
		"soldier":
			LowPoly.sphere(st, Vector3(0, 1.68, 0), 0.23, Color("#9ea3a8"), Vector3(1, 0.75, 1), 3, 7)
		"raider":
			LowPoly.sphere(st, Vector3(0, 1.68, 0), 0.23, Color("#3a2a28"), Vector3(1, 0.75, 1), 3, 7)
		"baker":
			LowPoly.cylinder(st, Vector3(0, 1.72, 0), 0.19, 0.2, 8, Color("#f4f1e8"))
		"merchant":
			LowPoly.cone(st, Vector3(0, 1.72, 0), 0.24, 0.3, 6, Color("#b0382c"))
		"woodcutter":
			LowPoly.cylinder(st, Vector3(0, 1.72, 0), 0.26, 0.04, 8, Color("#5a4a30"))
			LowPoly.cylinder(st, Vector3(0, 1.74, 0), 0.17, 0.1, 8, Color("#4a3c26"))
		"stone_miner", "iron_miner", "gold_miner":
			LowPoly.sphere(st, Vector3(0, 1.68, 0), 0.23, Color("#6a5a3a"), Vector3(1, 0.75, 1), 3, 7)
			LowPoly.box(st, Vector3(0, 1.74, 0.2), Vector3(0.08, 0.06, 0.06), Color("#f0e08a"))
		_:
			pass


# --- buildings --------------------------------------------------------------

const WALL_STONE: Color = Color("#a39d8e")
const PLASTER: Color = Color("#dccfae")
const TIMBER: Color = Color("#7a5632")
const ROOF_RED: Color = Color("#9a3f2c")
const ROOF_THATCH: Color = Color("#b9964f")


## Chimney tops (Godot model space: x, up, z = -Blender y) of authored buildings that smoke.
## Dust buildings (quarry, mines, market) use the default spot from _smoke().
const AUTHORED_SMOKE: Dictionary = {
	"house": Vector3(-0.9, 4.15, -0.75), "house_stone": Vector3(-1.0, 4.5, -0.6),
	"tavern": Vector3(1.2, 5.5, -0.8), "barracks": Vector3(1.9, 5.1, -0.8),
	"bakery": Vector3(0.5, 3.8, -1.9), "smithy": Vector3(-0.6, 4.6, -0.6),
	"quarry": Vector3.INF, "iron_mine": Vector3.INF, "gold_mine": Vector3.INF, "market": Vector3.INF,
}
## Homes smoke whenever they stand complete (the hearth is lit); workplaces only while working.
const HOME_SMOKE: Array[String] = ["house", "house_stone", "tavern", "barracks"]


## Returns {"root": Node3D, "sails": Node3D or null, "smoke": Node3D or null}.
## Footprints rotate in quarter turns; the model is built for the unrotated footprint and then
## turned, so doors and sides really face the way the player chose. Gates turn themselves.
static func unrotated_cells(definition_id: String, cells: Vector2i, rotation: int) -> Vector2i:
	if definition_id == "gate" or rotation % 2 == 0:
		return cells
	return Vector2i(cells.y, cells.x)


static func orient(model: Node3D, definition_id: String, rotation: int) -> void:
	if model != null and definition_id != "gate" and definition_id != "wall":
		model.rotation.y = -float(rotation % 4) * PI * 0.5


## Culture of the building being built (read by the code-built models that differ per culture).
static var _building_civ: String = ""
## The settlement age (0..4) of the building being built, for models whose masonry follows the age (bridges).
static var _building_stage: int = 0


## `variant` (any non-negative number, normally the building's id) picks one of several looks for the
## buildings that have them (houses); -1 is the standard look.
static func build_building(definition_id: String, cells: Vector2i, level: int = 1, rotation: int = 0, open: bool = false, variant: int = -1, civ: String = "", stage: int = 0) -> Dictionary:
	_flag_queue.clear()
	_variant = variant
	_building_civ = Civilizations.canonical(civ) if civ != "" else ""
	_building_stage = stage
	var result: Dictionary = {}
	var shell: Node3D = null
	if civ != "" and ArchitectureKit.has_shell(definition_id):
		shell = ArchitectureKit.build(definition_id, cells, civ, stage)
		var detailed: Node3D = authored_civ_model(definition_id, civ, stage, cells)
		if detailed != null:
			# Distance LOD: the hand-modelled mesh (thousands of triangles) near the camera, the light code-built shell far away.
			_set_visibility_range(detailed, 0.0, LOD_DETAIL_RANGE)
			_set_visibility_range(shell, LOD_DETAIL_RANGE, 0.0)
			shell.add_child(detailed)
	if shell != null:
		# A civilization-specific building: its own walls, roof and ornament, not a recoloured copy.
		result = {"sails": null, "smoke": null, "root": shell}
		if ["bakery", "smithy"].has(definition_id):
			var shell_smoke := _smoke(float(cells.x) * CELL, float(cells.y) * CELL, definition_id)
			shell.add_child(shell_smoke)
			result["smoke"] = shell_smoke
		if definition_id == "mill":
			# The culture mill tower carries the same turning sails as the plain mill, on a hub at its front face.
			var mill_sails: Node3D = _sails()
			mill_sails.position = Vector3(0.0, MILL_HUB_HEIGHT, MILL_HUB_FRONT)
			shell.add_child(mill_sails)
			result["sails"] = mill_sails
	else:
		result = _build_building_core(definition_id, cells, level, rotation, open)
		var plain_root: Node3D = result.get("root") as Node3D
		if civ != "" and plain_root != null and ArchitectureKit.has_annex(definition_id):
			var extra: Node3D = ArchitectureKit.annex(definition_id, cells, civ, stage)
			if definition_id == "gate":
				# The civilization's gatehouse replaces the plain posts; the swinging leaves stay.
				for child: Node in plain_root.get_children():
					if child is MeshInstance3D:
						child.queue_free()
						break
			plain_root.add_child(extra)
		if civ != "" and plain_root != null and _dressable(definition_id) and not ArchitectureKit.has_annex(definition_id):
			ArchitectureKit.dress(plain_root, definition_id, cells, civ, stage)
	_variant = -1
	var built_root: Node3D = result.get("root") as Node3D
	if built_root != null:
		flush_flags(built_root)
	_flag_queue.clear()
	return result


## Buildings that keep their own working model but still show whose they are (roads, walls of the
## fence kind and 1x1 garden pieces stay plain).
static func _dressable(definition_id: String) -> bool:
	return not ["road", "bridge", "well", "moat", "platform", "flower_bed", "wayside_shrine", "wooden_cross", "heraldic_banners", "burning_stake", "pillory", "stocks", "whipping_post"].has(definition_id)


static var _variant: int = -1


## Distance (metres from the camera) beyond which a building falls back from its authored mesh to the simple shell.
const LOD_DETAIL_RANGE: float = 55.0


static func _set_visibility_range(node: Node, from_range: float, to_range: float) -> void:
	if node is GeometryInstance3D:
		var geometry: GeometryInstance3D = node as GeometryInstance3D
		geometry.visibility_range_begin = from_range
		geometry.visibility_range_end = to_range
		geometry.visibility_range_begin_margin = 4.0 if from_range > 0.0 else 0.0
		geometry.visibility_range_end_margin = 4.0 if to_range > 0.0 else 0.0
		geometry.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	for child: Node in node.get_children():
		_set_visibility_range(child, from_range, to_range)


## Building id -> its culture model (res://assets/models/arch/<kind>_<civ>_<tier>.gltf). Every building in the list has
## its own model per culture; none shares one with another building type.
## Beyond this many metres from the camera a person's fine detail (culture clothing and helmet overlays, weapons and
## shields) is not drawn: at that distance they are a few pixels tall, and each piece is a separate draw call.
const PERSON_DETAIL_RANGE: float = 75.0


## Limits a detail piece (and anything under it) to the camera's near field.
static func limit_person_detail(node: Node) -> void:
	_set_visibility_range(node, 0.0, PERSON_DETAIL_RANGE)


## Where the turning sails of a culture mill sit: height of the hub and how far in front of the tower centre.
const MILL_HUB_HEIGHT: float = 3.0
const MILL_HUB_FRONT: float = 1.45

const CIV_MODEL_KIND: Dictionary = {
	"house": "house", "tower": "tower", "barracks": "barracks", "market": "market", "storage": "storage",
	"woodcutter": "woodcutter", "keep": "keep", "chapel": "temple", "tech_center": "academy",
	"granary": "granary", "warehouse": "warehouse", "bakery": "bakery", "smithy": "smithy", "armory": "armory",
	"fishing_hut": "fishing_hut", "hunting_lodge": "hunting_lodge", "quarry": "quarry", "iron_mine": "iron_mine",
	"gold_mine": "gold_mine", "tavern": "tavern", "trading_post": "trading_post", "merchant_house": "merchant_house",
	"archery_range": "archery_range", "stable": "stable", "siege_workshop": "siege_workshop", "guard_post": "guard_post",
	"shipyard": "shipyard", "dock": "dock", "mill": "mill", "well": "well",
}


## Hand-modelled (Blender) civilization building, or null: res://assets/models/arch/<id>_<civ>_<tier>.gltf, where
## the tier is 0 for stages 0-1, 1 for stages 2-3 and 2 for stage 4. Only fixed footprints can use one.
static func authored_civ_model(definition_id: String, civ: String, stage: int, cells: Vector2i = Vector2i.ZERO) -> Node3D:
	if not CIV_MODEL_KIND.has(definition_id):
		return null
	var tier: int = 0 if stage < 2 else (1 if stage < 4 else 2)
	var model: Node3D = authored("arch/%s_%s_%d" % [CIV_MODEL_KIND[definition_id], civ, tier])
	if model != null:
		_keep_own_colours(model)
		if cells != Vector2i.ZERO:
			_fit_to_footprint(model, cells)
	return model


## Eaves, stairs and yards may reach a little past the footprint, but a model much wider than its cells would run into
## its neighbours: shrink it uniformly so it overhangs by at most ~20 %.
const FOOTPRINT_OVERHANG: float = 1.2

static func _fit_to_footprint(model: Node3D, cells: Vector2i) -> void:
	var bounds: AABB = _model_bounds(model)
	if bounds.size.x <= 0.01 or bounds.size.z <= 0.01:
		return
	var limit_x: float = float(cells.x) * CELL * FOOTPRINT_OVERHANG
	var limit_z: float = float(cells.y) * CELL * FOOTPRINT_OVERHANG
	var factor: float = minf(1.0, minf(limit_x / bounds.size.x, limit_z / bounds.size.z))
	if factor < 0.999:
		model.scale *= factor


static func _model_bounds(node: Node3D) -> AABB:
	var result := AABB()
	var first: bool = true
	for mesh_node: Node in node.find_children("*", "MeshInstance3D", true, false):
		var mi := mesh_node as MeshInstance3D
		if mi.mesh == null:
			continue
		var local: Transform3D = Transform3D.IDENTITY
		var walker: Node = mi
		while walker != null and walker != node:
			local = (walker as Node3D).transform * local
			walker = walker.get_parent()
		var box: AABB = local * mi.mesh.get_aabb()
		result = box if first else result.merge(box)
		first = false
	return result


static func _keep_own_colours(node: Node) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).set_instance_shader_parameter("wall_mix", 0.0)
	for child: Node in node.get_children():
		_keep_own_colours(child)


static func _build_building_core(definition_id: String, cells: Vector2i, level: int = 1, rotation: int = 0, open: bool = false) -> Dictionary:
	var width: float = float(cells.x) * CELL
	var depth: float = float(cells.y) * CELL
	var result: Dictionary = {"sails": null, "smoke": null}
	var custom: Node3D = authored(definition_id)
	if custom != null:
		var holder := Node3D.new()
		holder.add_child(custom)
		# Outside details and house extras go on the authored models too.
		var authored_extra: SurfaceTool = LowPoly.begin()
		var has_authored_extra: bool = _signature(authored_extra, definition_id, width, depth)
		has_authored_extra = _house_extras(authored_extra, definition_id, width, depth, _variant) or has_authored_extra
		if has_authored_extra:
			holder.add_child(mesh_instance(LowPoly.finish(authored_extra)))
		result["root"] = holder
		if definition_id == "tower" and level > 1:
			_upgrade_tower(holder, custom, width, depth, level)
		if AUTHORED_SMOKE.has(definition_id):
			var chimney_smoke := _smoke(width, depth, definition_id)
			if AUTHORED_SMOKE[definition_id] != Vector3.INF:
				chimney_smoke.position = AUTHORED_SMOKE[definition_id]
			holder.add_child(chimney_smoke)
			result["smoke"] = chimney_smoke
		return result
	var root := Node3D.new()
	root.name = "Building_" + definition_id
	if _kit_house(root, definition_id, width, depth):
		if ["bakery", "smithy"].has(definition_id):
			var kit_smoke := _smoke(width, depth, definition_id)
			root.add_child(kit_smoke)
			result["smoke"] = kit_smoke
		if definition_id == "tech_center":
			root.add_child(_tech_emblem(_top_of(root)))
		# The outside details (tavern sign, barracks banners, chapel cross) and the house extras belong
		# on the kit buildings too; before this they were only added to the hand-built ones.
		var kit_extra: SurfaceTool = LowPoly.begin()
		var has_extra: bool = _signature(kit_extra, definition_id, width, depth)
		has_extra = _house_extras(kit_extra, definition_id, width, depth, _variant) or has_extra
		if has_extra:
			root.add_child(mesh_instance(LowPoly.finish(kit_extra)))
		result["root"] = root
		return result
	var st: SurfaceTool = LowPoly.begin()
	match definition_id:
		"keep":
			_keep(st, width, depth)
		"house":
			_cottage(st, width, depth, PLASTER, ROOF_RED)
		"woodcutter":
			_woodcutter(st, width, depth)
		"storage":
			_barn(st, width, depth)
		"granary":
			_granary(st, width, depth)
		"farm":
			_farm(st, width, depth)
		"mill":
			_mill(st, width, depth)
			var sails: Node3D = _sails()
			sails.position = Vector3(0, 3.55, -minf(width, depth) * 0.34 * 1.12)
			root.add_child(sails)
			result["sails"] = sails
		"bakery":
			_cottage(st, width, depth, Color("#e6d9b8"), Color("#a8553a"))
			LowPoly.box(st, Vector3(width * 0.28, 2.35, 0), Vector3(0.45, 1.2, 0.45), Color("#7d756a"))
		"smithy":
			_cottage(st, width, depth, Color("#7d786f"), Color("#4a4540"))
			LowPoly.box(st, Vector3(width * 0.28, 2.4, 0), Vector3(0.5, 1.4, 0.5), Color("#5d5851"))
			LowPoly.box(st, Vector3(-width * 0.42, 0.3, depth * 0.3), Vector3(0.5, 0.45, 0.3), Color("#2f2f33"))
		"market":
			_market(st, width, depth)
		"quarry":
			_quarry(st, width, depth)
		"iron_mine", "gold_mine":
			_mine(st, width, depth, definition_id == "gold_mine")
		"barracks":
			_barracks(st, width, depth)
		"sheep_pen":
			_sheep_pen(st, width, depth)
		"orchard":
			_orchard(st, width, depth)
		"fishing_hut":
			_fishing_hut(st, width, depth)
		"dock":
			_dock(st, width, depth)
		"shipyard":
			_shipyard(st, width, depth)
		"warehouse":
			_warehouse(st, width, depth)
		"trading_post":
			_trading_post(st, width, depth)
		"merchant_house":
			_merchant_house(st, width, depth)
		"archery_range":
			_archery_range(st, width, depth)
		"stable":
			_stable(st, width, depth)
		"armory":
			_armory(st, width, depth)
		"siege_workshop":
			_siege_workshop(st, width, depth)
		"guard_post":
			_guard_post(st, width, depth)
		"platform":
			_platform(st, width, depth, _building_civ)
		"moat":
			_moat(st, width, depth, _building_civ)
		"road":
			_road(st, width, depth, _building_civ)
		"bridge":
			var span_model: Node3D = null
			if _building_civ != "" and cells == Vector2i(2, 2):
				span_model = authored("arch/bridge_%s_%d" % [_building_civ, 0 if _building_stage < 2 else (1 if _building_stage < 4 else 2)])
			if span_model != null:
				_keep_own_colours(span_model)
				root.add_child(span_model)
				result["root"] = root
				return result
			_bridge(st, width, depth, _building_civ)
			_bridge_planks(st, width, depth, _building_civ)
			_bridge_age(st, width, depth, _building_civ, _building_stage)
		"maypole", "flower_bed", "rose_garden", "wayside_shrine", "wooden_cross", "lily_pond", "heraldic_banners", \
		"burning_stake", "pillory", "stocks", "gallows", "whipping_post", "iron_cages", "dungeon":
			_decoration(st, definition_id, width, depth)
		"pasture":
			_pasture(st, width, depth)
		"hunting_lodge":
			_hunting_lodge(st, width, depth)
		"well":
			var well_model: Node3D = null
			if _building_civ != "" and cells == Vector2i(2, 2):
				well_model = authored_civ_model("well", _building_civ, _building_stage)
			if well_model != null:
				root.add_child(well_model)
				result["root"] = root
				return result
			_well(st, width, depth, _building_civ)
		"wall":
			_wall_piece(st, width, depth, level)
		"tower":
			_tower(st, width, depth, level)
		"gate":
			_gate(st, width, depth, level, open)
		_:
			_cottage(st, width, depth, Color("#c8b890"), Color("#7a5a3a"))
	root.add_child(mesh_instance(LowPoly.finish(st)))
	if definition_id == "sheep_pen":
		result["animals"] = _add_pen_animals(root, width, depth)
		result["pen_size"] = Vector2(width, depth)
	elif definition_id == "pasture":
		result["animals"] = _add_pasture_animals(root, width, depth)
		result["pen_size"] = Vector2(width, depth)
	elif definition_id == "orchard":
		var fruit: Node3D = orchard_fruit(width, depth)
		root.add_child(fruit)
		result["fruit"] = fruit
	elif definition_id == "fishing_hut":
		var boat: Node3D = prop_fit("Boat", 2.3)
		if boat != null:
			boat.position = Vector3(width * 0.34, 0.05, -depth * 0.3)
			boat.rotation.y = 0.5
			root.add_child(boat)
	var signature_st: SurfaceTool = LowPoly.begin()
	if _signature(signature_st, definition_id, width, depth):
		root.add_child(mesh_instance(LowPoly.finish(signature_st)))
	if definition_id == "gate":
		var leaves: Node3D = gate_leaves(width, depth, level)
		swing_gate_leaves(leaves, 1.0 if open else 0.0)
		root.add_child(leaves)
		result["leaves"] = leaves
		root.rotation.y = float(rotation % 4) * PI * 0.5
	if ["bakery", "smithy", "mill", "quarry", "iron_mine", "gold_mine", "market"].has(definition_id):
		var smoke := _smoke(width, depth, definition_id)
		root.add_child(smoke)
		result["smoke"] = smoke
	result["root"] = root
	return result


## Things only one kind of building has outside its door, so a tavern is never mistaken for a house
## and a barracks never for a barn. Returns false when the building has none.
static func _signature(st: SurfaceTool, definition_id: String, w: float, d: float) -> bool:
	var wood := Color("#6b4a2e")
	match definition_id:
		"tavern":
			# Hanging tankard sign on a bracket, barrels, and a table with benches and mugs.
			LowPoly.box(st, Vector3(-w * 0.46, 1.6, d * 0.52), Vector3(0.1, 3.2, 0.1), wood)
			LowPoly.box(st, Vector3(-w * 0.46, 3.0, d * 0.52 + 0.25), Vector3(0.08, 0.08, 0.6), wood)
			LowPoly.box(st, Vector3(-w * 0.46, 2.55, d * 0.52 + 0.45), Vector3(0.08, 0.6, 0.5), Color("#3a2a1c"))
			LowPoly.box(st, Vector3(-w * 0.46, 2.52, d * 0.52 + 0.45), Vector3(0.1, 0.3, 0.22), Color("#e0b43c"))
			LowPoly.box(st, Vector3(-w * 0.46, 2.52, d * 0.52 + 0.58), Vector3(0.1, 0.16, 0.08), Color("#e0b43c"))
			for k: int in range(3):
				LowPoly.cylinder(st, Vector3(w * 0.5 - float(k % 2) * 0.55, 0.0, d * 0.4 + float(k / 2) * 0.5), 0.26, 0.62, 8, Color("#8a5a2e"), Transform3D.IDENTITY, 0.23)
				LowPoly.box(st, Vector3(w * 0.5 - float(k % 2) * 0.55, 0.4, d * 0.4 + float(k / 2) * 0.5), Vector3(0.54, 0.05, 0.05), Color("#3a3a3e"))
			LowPoly.box(st, Vector3(-w * 0.1, 0.62, d * 0.5), Vector3(1.1, 0.08, 0.55), wood)
			for lx: float in [-0.45, 0.45]:
				LowPoly.box(st, Vector3(-w * 0.1 + lx, 0.3, d * 0.5), Vector3(0.08, 0.6, 0.5), wood)
				LowPoly.box(st, Vector3(-w * 0.1 + lx * 0.2, 0.36, d * 0.5 + 0.4), Vector3(1.0, 0.07, 0.22), wood)
			for k: int in range(2):
				LowPoly.cylinder(st, Vector3(-w * 0.1 - 0.25 + float(k) * 0.5, 0.66, d * 0.5), 0.07, 0.14, 6, Color("#d8b050"), Transform3D.IDENTITY, 0.06)
			return true
		"barracks":
			# Two banner poles at the door, a weapon rack with spears and shields, a straw training dummy.
			for sx: float in [-1.0, 1.0]:
				LowPoly.box(st, Vector3(sx * w * 0.2, 1.9, d * 0.56), Vector3(0.1, 3.8, 0.1), wood)
				LowPoly.box(st, Vector3(sx * w * 0.2 + 0.28, 3.1, d * 0.56), Vector3(0.5, 0.9, 0.04), Color("#a8302a") if sx < 0.0 else Color("#2a4a8a"))
				LowPoly.box(st, Vector3(sx * w * 0.2 + 0.28, 3.1, d * 0.56 + 0.03), Vector3(0.2, 0.2, 0.02), Color("#e8c868"))
			LowPoly.box(st, Vector3(-w * 0.52, 0.55, d * 0.1), Vector3(0.08, 1.1, 1.6), wood)
			LowPoly.box(st, Vector3(-w * 0.52, 0.95, d * 0.1), Vector3(0.08, 0.08, 1.7), wood)
			for k: int in range(4):
				LowPoly.box(st, Vector3(-w * 0.52 - 0.1, 1.15, d * 0.1 - 0.6 + float(k) * 0.4), Vector3(0.05, 2.3, 0.05), Color("#b9bcc0"))
			for k: int in range(2):
				LowPoly.sphere(st, Vector3(-w * 0.52 + 0.12, 0.55, d * 0.1 - 0.3 + float(k) * 0.6), 0.28, Color("#8a2a2a") if k == 0 else Color("#2a3a6a"), Vector3(0.4, 1.0, 1.0), 3, 7)
			LowPoly.box(st, Vector3(w * 0.52, 0.85, d * 0.3), Vector3(0.1, 1.7, 0.1), wood)
			LowPoly.box(st, Vector3(w * 0.52, 1.25, d * 0.3), Vector3(0.9, 0.1, 0.1), wood)
			LowPoly.sphere(st, Vector3(w * 0.52, 1.0, d * 0.3), 0.32, Color("#d8b845"), Vector3(1.0, 1.4, 0.8), 4, 7)
			LowPoly.sphere(st, Vector3(w * 0.52, 1.7, d * 0.3), 0.2, Color("#d8b845"), Vector3.ONE, 3, 6)
			return true
		"chapel":
			# A bell on a small gable frame and a low churchyard cross.
			LowPoly.box(st, Vector3(w * 0.52, 0.6, d * 0.5), Vector3(0.14, 1.2, 0.14), Color("#8c877c"))
			LowPoly.box(st, Vector3(w * 0.52, 0.85, d * 0.5), Vector3(0.6, 0.14, 0.14), Color("#8c877c"))
			return true
		_:
			return false


static func _well(st: SurfaceTool, w: float, d: float, civ: String = "") -> void:
	var stone := Color("#9b968c")
	var wood := Color("#6a4a2a")
	var rim: float = minf(w, d) * 0.3
	var water := Color("#2f6f96")
	match civ:
		"chinese":
			# Whitewashed ring on a stone step, four vermilion posts under a small black-tiled pavilion roof.
			LowPoly.cylinder(st, Vector3.ZERO, rim * 1.35, 0.12, 8, Color("#b8b2a6"))
			LowPoly.cylinder(st, Vector3(0, 0.1, 0), rim * 1.05, 0.55, 8, Color("#e8e2d2"))
			LowPoly.cylinder(st, Vector3(0, 0.56, 0), rim * 0.75, 0.08, 8, water)
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					LowPoly.cylinder(st, Vector3(sx * rim * 0.95, 0.6, sz * rim * 0.95), 0.07, 1.5, 6, Color("#b8322a"))
			LowPoly.box(st, Vector3(0, 2.1, 0), Vector3(rim * 2.3, 0.1, rim * 2.3), Color("#8e2a22"))
			LowPoly.cone(st, Vector3(0, 2.15, 0), rim * 1.95, 0.55, 4, Color("#3a3f44"), Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3.ZERO))
			LowPoly.sphere(st, Vector3(0, 2.75, 0), 0.07, Color("#d6a21e"), Vector3.ONE, 3, 5)
			LowPoly.cylinder(st, Vector3(0, 1.5, 0), 0.05, 0.5, 5, Color("#4a3522"), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO))
		"mongol":
			# Open stone-lined shaft with a tall sweep pole and a leather bucket; no roof, felt trough beside it.
			LowPoly.cylinder(st, Vector3.ZERO, rim * 1.05, 0.5, 9, Color("#8a8478"))
			LowPoly.cylinder(st, Vector3(0, 0.44, 0), rim * 0.75, 0.08, 9, water)
			LowPoly.cylinder(st, Vector3(rim * 1.3, 0.0, 0), 0.09, 2.8, 5, wood)
			LowPoly.box(st, Vector3(0, 2.6, 0), Vector3(rim * 3.0, 0.1, 0.1), wood, Transform3D(Basis(Vector3.BACK, 0.18), Vector3.ZERO))
			LowPoly.cylinder(st, Vector3(-rim * 1.4, 1.4, 0), 0.02, 1.1, 4, Color("#5a4632"))
			LowPoly.cylinder(st, Vector3(-rim * 1.4, 0.85, 0), 0.16, 0.26, 7, Color("#6a4a2e"), Transform3D.IDENTITY, 0.12)
			LowPoly.box(st, Vector3(-rim * 1.6, 0.18, rim * 1.3), Vector3(1.1, 0.3, 0.35), Color("#7a5a36"))
		"turkish":
			# Octagonal dressed-stone well house (sebil-like): slim columns, turquoise band and a lead-grey dome.
			LowPoly.cylinder(st, Vector3.ZERO, rim * 1.3, 0.55, 8, Color("#cfc6b0"))
			LowPoly.cylinder(st, Vector3(0, 0.5, 0), rim * 0.85, 0.08, 8, water)
			for k: int in range(8):
				var ang: float = float(k) * TAU / 8.0
				LowPoly.cylinder(st, Vector3(cos(ang) * rim * 1.15, 0.55, sin(ang) * rim * 1.15), 0.06, 1.35, 6, Color("#e8e2d2"))
			LowPoly.cylinder(st, Vector3(0, 1.9, 0), rim * 1.4, 0.16, 8, Color("#1f8f9a"))
			LowPoly.sphere(st, Vector3(0, 2.05, 0), rim * 1.3, Color("#8a9298"), Vector3(1, 0.7, 1), 4, 8)
			LowPoly.cone(st, Vector3(0, 2.7, 0), 0.05, 0.3, 4, Color("#d6a21e"))
		"indian":
			# Stepped red-sandstone rim with a cream coping and a small chhatri dome on four pillars.
			LowPoly.cylinder(st, Vector3.ZERO, rim * 1.5, 0.14, 8, Color("#b5573c"))
			LowPoly.cylinder(st, Vector3(0, 0.12, 0), rim * 1.25, 0.14, 8, Color("#a54a33"))
			LowPoly.cylinder(st, Vector3(0, 0.24, 0), rim * 1.0, 0.4, 8, Color("#b5573c"))
			LowPoly.cylinder(st, Vector3(0, 0.62, 0), rim * 1.08, 0.07, 8, Color("#e8dcc0"))
			LowPoly.cylinder(st, Vector3(0, 0.6, 0), rim * 0.7, 0.04, 8, water)
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					LowPoly.cylinder(st, Vector3(sx * rim * 0.85, 0.66, sz * rim * 0.85), 0.07, 1.3, 6, Color("#a54a33"))
			LowPoly.box(st, Vector3(0, 1.98, 0), Vector3(rim * 2.1, 0.1, rim * 2.1), Color("#e8dcc0"))
			LowPoly.sphere(st, Vector3(0, 2.05, 0), rim * 1.0, Color("#e8dcc0"), Vector3(1, 0.8, 1), 4, 8)
			LowPoly.cone(st, Vector3(0, 2.7, 0), 0.05, 0.3, 4, Color("#d6a21e"))
		_:
			LowPoly.cylinder(st, Vector3.ZERO, rim * 1.1, 0.7, 10, stone)
			LowPoly.cylinder(st, Vector3(0, 0.62, 0), rim * 0.78, 0.1, 10, water)
			for side: float in [-1.0, 1.0]:
				LowPoly.box(st, Vector3(side * rim * 1.05, 1.3, 0), Vector3(0.14, 1.3, 0.14), wood)
			LowPoly.box(st, Vector3(0, 2.0, 0), Vector3(rim * 2.4, 0.14, 0.16), wood)
			LowPoly.cone(st, Vector3(0, 1.98, 0), rim * 1.5, 0.45, 4, Color("#7a4a2e"), Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3.ZERO))
			LowPoly.cylinder(st, Vector3(0, 1.45, 0), 0.06, 0.5, 5, Color("#b8a27a"), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO))
			LowPoly.cylinder(st, Vector3(0.02, 0.95, 0), 0.17, 0.22, 7, wood, Transform3D.IDENTITY, 0.13)


static func _hunting_lodge(st: SurfaceTool, w: float, d: float) -> void:
	_cottage(st, w, d, Color("#9a7a52"), Color("#6f8f4c"))
	# Antlers over the door, a hide-drying rack and a woodpile.
	for side: float in [-1.0, 1.0]:
		LowPoly.box(st, Vector3(side * 0.25, 2.1, d * 0.5 + 0.05), Vector3(0.07, 0.5, 0.07), Color("#d8cfb4"))
		LowPoly.box(st, Vector3(side * 0.4, 2.35, d * 0.5 + 0.05), Vector3(0.28, 0.06, 0.06), Color("#d8cfb4"))
	for sx: float in [-1.0, 1.0]:
		LowPoly.cylinder(st, Vector3(w * 0.4 + sx * 0.4, 0.0, d * 0.32), 0.05, 1.5, 5, Color("#5a3d22"))
	LowPoly.box(st, Vector3(w * 0.4, 1.1, d * 0.32), Vector3(0.8, 0.8, 0.04), Color("#a8744a"))
	for i: int in range(3):
		LowPoly.cylinder(st, Vector3(-w * 0.4 + float(i) * 0.2, 0.15, d * 0.4), 0.09, 0.5, 5, Color("#7d5a38"))


# --- mega-kit houses --------------------------------------------------------
# Quaternius mega-kit modules are 2 units wide and 3.1 tall (one grid cell wide),
# so a house is simply a ring of modules, corner posts and a tiled roof.

const KIT_STYLES: Dictionary = {
	"house": {"style": "plaster", "roof": "#a8523a", "plaster": "#e2d6b8"},
	"bakery": {"style": "plaster", "roof": "#b8743e", "plaster": "#efe2c0"},
	"smithy": {"style": "brick", "roof": "#4d4943", "plaster": "#cfc8b8"},
	"woodcutter": {"style": "plaster", "roof": "#6b5a3a", "plaster": "#b59a74"},
	"storage": {"style": "plaster", "roof": "#7a4a38", "plaster": "#c9b48e"},
	"granary": {"style": "plaster", "roof": "#b08a48", "plaster": "#e0cf9f"},
	"tavern": {"style": "plaster", "roof": "#8a4a30", "plaster": "#d9c39a"},
	"chapel": {"style": "brick", "roof": "#5d6470", "plaster": "#d8d4c8"},
	"barracks": {"style": "brick", "roof": "#5a4a44", "plaster": "#c8c0b0"},
	"tech_center": {"style": "brick", "roof": "#4f6078", "plaster": "#e6dfcc"},
}
const KIT_PIECES: Dictionary = {
	"plaster": {"straight": "Wall_Plaster_Straight", "door": "Wall_Plaster_Door_Round", "window": "Wall_Plaster_Window_Wide_Round", "corner": "Corner_Exterior_Wood"},
	"brick": {"straight": "Wall_UnevenBrick_Straight", "door": "Wall_UnevenBrick_Door_Round", "window": "Wall_UnevenBrick_Window_Wide_Round", "corner": "Corner_Exterior_Brick"},
}
const KIT_WALL_HEIGHT: float = 3.1
const KIT_COLORS: Dictionary = {
	"woodtrim": "#5b3f26", "rocktrim": "#8c877c", "unevenbrick": "#8f7a66", "redbrick": "#9c4b3c",
	"brick": "#a0705a", "metal": "#3a3a3e", "glass": "#8fb2c0", "vine": "#4f7a3a",
}


static func kit_available() -> bool:
	return prop_exists("Wall_Plaster_Straight") and prop_exists("Roof_RoundTiles_4x4")


static func _kit_tint(node: Node, look: Dictionary) -> void:
	if node is MeshInstance3D:
		var instance: MeshInstance3D = node as MeshInstance3D
		if instance.mesh != null:
			for surface: int in range(instance.mesh.get_surface_count()):
				var source: Material = instance.get_active_material(surface)
				if source is BaseMaterial3D and (source as BaseMaterial3D).albedo_texture != null:
					continue
				var name: String = (source.resource_name if source != null else "").to_lower().replace("mi_", "").replace("_wear", "")
				var color: Color = Color("#c8c0b0")
				if name == "plaster":
					color = Color(String(look["plaster"]))
				elif name == "roundtiles":
					color = Color(String(look["roof"]))
				elif KIT_COLORS.has(name):
					color = Color(String(KIT_COLORS[name]))
				var key: String = "kit_%s_%s" % [name, color.to_html()]
				if not _kit_materials.has(key):
					var material := StandardMaterial3D.new()
					material.albedo_color = color
					material.roughness = 0.9
					_kit_materials[key] = material
				instance.set_surface_override_material(surface, _kit_materials[key] as Material)
	for child: Node in node.get_children():
		_kit_tint(child, look)


static var _kit_materials: Dictionary = {}


static func _kit_piece(root: Node3D, id: String, position: Vector3, yaw: float, look: Dictionary, scale: Vector3 = Vector3.ONE) -> void:
	var piece: Node3D = _prop_scene(id)
	if piece == null:
		return
	_kit_tint(piece, look)
	piece.position = position
	piece.rotation.y = yaw
	piece.scale = scale
	root.add_child(piece)


## Gold armillary sphere on a mast above the Technology Center: rings round a globe.
static func _top_of(node: Node3D) -> float:
	var top: float = 0.0
	var stack: Array = [[node, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var entry: Array = stack.pop_back()
		var n: Node = entry[0]
		var t: Transform3D = entry[1]
		if n is Node3D and n != node:
			t = t * (n as Node3D).transform
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			top = maxf(top, (t * (n as MeshInstance3D).mesh.get_aabb()).end.y)
		for child: Node in n.get_children():
			stack.append([child, t])
	return top


static func _tech_emblem(top: float = 5.0) -> Node3D:
	var st: SurfaceTool = LowPoly.begin()
	var gold := Color("#d6aa3a")
	LowPoly.cylinder(st, Vector3(0, top - 0.3, 0), 0.07, 1.3, 6, Color("#5b4a38"))
	LowPoly.sphere(st, Vector3(0, top + 1.2, 0), 0.38, gold, Vector3.ONE, 5, 8)
	for k: int in range(3):
		var turn := Transform3D(Basis(Vector3.UP, float(k) * PI / 3.0) * Basis(Vector3.RIGHT, PI * 0.5 * float(k % 2)), Vector3(0, top + 1.2, 0))
		for step: int in range(12):
			var a: float = float(step) / 12.0 * TAU
			var b: float = float(step + 1) / 12.0 * TAU
			var p0: Vector3 = turn * Vector3(cos(a) * 0.62, 0.0, sin(a) * 0.62)
			var p1: Vector3 = turn * Vector3(cos(b) * 0.62, 0.0, sin(b) * 0.62)
			LowPoly.box(st, (p0 + p1) * 0.5, Vector3(0.05, 0.05, 0.05) + (p1 - p0).abs(), gold)
	var emblem: Node3D = mesh_instance(LowPoly.finish(st))
	emblem.name = "TechEmblem"
	return emblem


## Looks a house can take: roof tile, wall colour and wall style.
const HOUSE_LOOKS: Array[Dictionary] = [
	{"style": "plaster", "roof": "#a8523a", "plaster": "#e2d6b8"},
	{"style": "plaster", "roof": "#6f5a44", "plaster": "#d9c9a0"},
	{"style": "brick", "roof": "#8a4632", "plaster": "#cfc3ae"},
	{"style": "plaster", "roof": "#5d6470", "plaster": "#eadfc8"},
	{"style": "plaster", "roof": "#b8743e", "plaster": "#c9a97a"},
	{"style": "brick", "roof": "#4d4943", "plaster": "#d6cdb8"},
]


## The look for a kit building: houses vary with `variant`, everything else is fixed.
static func house_look(definition_id: String, variant: int) -> Dictionary:
	if definition_id == "house" and variant >= 0:
		return HOUSE_LOOKS[variant % HOUSE_LOOKS.size()]
	return KIT_STYLES[definition_id]


## Small things that make neighbouring houses different: a woodpile, a flower box, a rain barrel, a
## bench or a washing line, chosen by `variant`. Returns false when nothing was added.
static func _house_extras(st: SurfaceTool, definition_id: String, w: float, d: float, variant: int) -> bool:
	if (definition_id != "house" and definition_id != "house_stone") or variant < 0:
		return false
	var wood := Color("#6b4a2e")
	match (variant + variant / 3) % 4:
		0:
			# Woodpile against the side wall.
			for row: int in range(3):
				for k: int in range(3 - row):
					LowPoly.cylinder(st, Vector3(w * 0.56, 0.12 + float(row) * 0.2, d * 0.1 + float(k) * 0.24 + float(row) * 0.12), 0.1, 0.8, 6, Color("#9a7448"), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))
		1:
			# Window flower box under the front.
			LowPoly.box(st, Vector3(-w * 0.26, 0.85, d * 0.53), Vector3(0.7, 0.2, 0.22), wood)
			for k: int in range(4):
				LowPoly.sphere(st, Vector3(-w * 0.26 - 0.26 + float(k) * 0.17, 1.02, d * 0.53), 0.1, [Color("#d8506a"), Color("#e8c84a"), Color("#e8e0f0"), Color("#d8506a")][k], Vector3.ONE, 3, 5)
		2:
			# Rain barrel at the corner.
			LowPoly.cylinder(st, Vector3(w * 0.5, 0.0, d * 0.5), 0.3, 0.7, 8, Color("#8a5a2e"), Transform3D.IDENTITY, 0.27)
			LowPoly.box(st, Vector3(w * 0.5, 0.45, d * 0.5), Vector3(0.62, 0.05, 0.05), Color("#3a3a3e"))
		_:
			# A bench by the door.
			LowPoly.box(st, Vector3(w * 0.3, 0.42, d * 0.56), Vector3(1.0, 0.08, 0.3), wood)
			for lx: float in [-0.4, 0.4]:
				LowPoly.box(st, Vector3(w * 0.3 + lx, 0.2, d * 0.56), Vector3(0.08, 0.4, 0.26), wood)
	return true


static func _kit_house(root: Node3D, definition_id: String, width: float, depth: float) -> bool:
	if not kit_available() or not KIT_STYLES.has(definition_id):
		return false
	var look: Dictionary = house_look(definition_id, _variant)
	var pieces: Dictionary = KIT_PIECES[String(look["style"])]
	var nx: int = maxi(1, int(round(width / 2.0)))
	var nz: int = maxi(1, int(round(depth / 2.0)))
	var module_x: float = width / float(nx) / 2.0
	var module_z: float = depth / float(nz) / 2.0
	# Floor slab.
	var slab: SurfaceTool = LowPoly.begin()
	LowPoly.box(slab, Vector3(0, 0.05, 0), Vector3(width * 1.04, 0.1, depth * 1.04), Color("#8f8a7e"))
	root.add_child(mesh_instance(LowPoly.finish(slab)))
	for i: int in range(nx):
		var x: float = -width * 0.5 + (float(i) + 0.5) * width / float(nx)
		var front: String = pieces["door"] if i == nx / 2 else pieces["window"]
		var back: String = pieces["window"] if i == 0 and nx > 1 else pieces["straight"]
		_kit_piece(root, front, Vector3(x, 0, depth * 0.5), 0.0, look, Vector3(module_x, 1, 1))
		_kit_piece(root, back, Vector3(x, 0, -depth * 0.5), PI, look, Vector3(module_x, 1, 1))
		if i == nx / 2:
			_kit_piece(root, "Door_1_Round", Vector3(x, 0, depth * 0.5), 0.0, look)
	for j: int in range(nz):
		var z: float = -depth * 0.5 + (float(j) + 0.5) * depth / float(nz)
		var side: String = pieces["window"] if j == 0 else pieces["straight"]
		_kit_piece(root, side, Vector3(-width * 0.5, 0, z), -PI * 0.5, look, Vector3(module_z, 1, 1))
		_kit_piece(root, pieces["straight"] if j == 0 else pieces["window"], Vector3(width * 0.5, 0, z), PI * 0.5, look, Vector3(module_z, 1, 1))
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		_kit_piece(root, pieces["corner"], Vector3(corner.x * width * 0.5, 0, corner.y * depth * 0.5), 0.0, look)
	# Tiled roof: pick the module sized for the footprint, nearest even size.
	var roof_w: int = clampi(int(round(width / 2.0)) * 2, 4, 8)
	var roof_d: int = clampi(int(round(depth / 2.0)) * 2, 4, 14)
	var roof_name: String = "Roof_RoundTiles_%dx%d" % [roof_w, roof_d]
	var turn: float = 0.0
	if not prop_exists(roof_name):
		roof_name = "Roof_RoundTiles_%dx%d" % [roof_d, roof_w]
		turn = PI * 0.5
	if not prop_exists(roof_name):
		roof_name = "Roof_RoundTiles_4x4"
		turn = 0.0
	_kit_piece(root, roof_name, Vector3(0, KIT_WALL_HEIGHT + 0.2, 0), turn, look, Vector3(0.94, 0.58, 0.94))
	return true


static func _pasture(st: SurfaceTool, w: float, d: float) -> void:
	LowPoly.box(st, Vector3(0, 0.03, 0), Vector3(w * 0.96, 0.06, d * 0.96), Color("#5f9a3f"))
	_fence_ring(st, w * 0.96, d * 0.96, 0.9, Color("#7d5c38"))
	# Water trough and a hay stack.
	LowPoly.box(st, Vector3(-w * 0.32, 0.2, d * 0.36), Vector3(1.0, 0.4, 0.4), Color("#6e4a2a"))
	LowPoly.box(st, Vector3(-w * 0.32, 0.38, d * 0.36), Vector3(0.84, 0.06, 0.26), Color("#3f7a96"))
	LowPoly.sphere(st, Vector3(w * 0.34, 0.45, d * 0.34), 0.7, Color("#d8c27a"), Vector3(1.3, 0.8, 1.0), 4, 7)
	_animal_shed(st, w, d)
	if prop_exists("Cow"):
		return
	for spot: Vector2 in [Vector2(-0.2, 0.05), Vector2(0.2, 0.2), Vector2(0.0, -0.15)]:
		var p := Vector3(spot.x * w, 0.0, spot.y * d)
		LowPoly.box(st, p + Vector3(0, 0.6, 0), Vector3(1.3, 0.7, 0.6), Color("#f1ede0"))
		LowPoly.box(st, p + Vector3(0.75, 0.8, 0), Vector3(0.4, 0.4, 0.4), Color("#3a2f2a"))
		for lx: float in [-0.5, 0.5]:
			for lz: float in [-0.2, 0.2]:
				LowPoly.box(st, p + Vector3(lx, 0.12, lz), Vector3(0.12, 0.3, 0.12), Color("#3a2f2a"))


## The open-fronted shelter at the back of a pen: the herd goes in here when it is cold or stormy.
static func _animal_shed(st: SurfaceTool, w: float, d: float) -> void:
	var back: float = -d * 0.46
	var width: float = minf(w * 0.5, 3.0)
	LowPoly.box(st, Vector3(0, 0.5, back), Vector3(width, 1.0, 0.12), Color("#7d5c38"))  # back wall
	for sx: float in [-1.0, 1.0]:
		LowPoly.box(st, Vector3(sx * width * 0.5, 0.5, back + 0.45), Vector3(0.12, 1.0, 0.9), Color("#7d5c38"))  # side walls
	LowPoly.box(st, Vector3(0, 1.05, back + 0.4), Vector3(width + 0.3, 0.1, 1.2), Color("#9a3f2c"))  # roof
	LowPoly.box(st, Vector3(0, 0.07, back + 0.45), Vector3(width - 0.2, 0.06, 0.8), Color("#d4b45a"))  # straw


static func _add_pasture_animals(root: Node3D, w: float, d: float) -> Array:
	var living: Array = []
	if not prop_exists("Cow"):
		return living
	var spots: Array = [
		["Cow", Vector2(-0.2, 0.05), 1.7, 0.3], ["Cow", Vector2(0.2, 0.22), 1.7, 2.4],
		["Horse", Vector2(0.05, -0.18), 1.9, 4.2], ["Cow", Vector2(-0.12, 0.3), 1.6, 5.5],
	]
	for spot: Array in spots:
		var animal: Node3D = prop_fit(String(spot[0]), float(spot[2]))
		if animal == null:
			continue
		var at: Vector2 = spot[1]
		animal.position = Vector3(at.x * w, 0.04, at.y * d)
		animal.rotation.y = float(spot[3])
		root.add_child(animal)
		play_any(animal, ["eat", "idle"])
		living.append(PenLife.make(animal, living.size()))
	return living


static func _add_pen_animals(root: Node3D, w: float, d: float) -> Array:
	var living: Array = []
	if not prop_exists("Sheep"):
		return living
	var spots: Array = [
		["Sheep", Vector2(-0.25, -0.2), 1.1, 0.4], ["Sheep", Vector2(0.2, 0.1), 1.1, 2.1],
		["Sheep", Vector2(-0.05, 0.28), 1.0, 4.0], ["Pig", Vector2(0.28, -0.25), 1.1, 5.2],
	]
	for spot: Array in spots:
		var animal: Node3D = prop_fit(String(spot[0]), float(spot[2]))
		if animal == null:
			continue
		var at: Vector2 = spot[1]
		animal.position = Vector3(at.x * w, 0.04, at.y * d)
		animal.rotation.y = float(spot[3])
		root.add_child(animal)
		play_any(animal, ["eat", "idle"])
		living.append(PenLife.make(animal, living.size()))
	return living


static func _fence_ring(st: SurfaceTool, w: float, d: float, height: float, color: Color) -> void:
	var posts_x: int = maxi(2, int(w / 0.9))
	var posts_z: int = maxi(2, int(d / 0.9))
	for i: int in range(posts_x + 1):
		var x: float = -w * 0.5 + w * float(i) / float(posts_x)
		LowPoly.box(st, Vector3(x, height * 0.5, -d * 0.5), Vector3(0.1, height, 0.1), color)
		LowPoly.box(st, Vector3(x, height * 0.5, d * 0.5), Vector3(0.1, height, 0.1), color)
	for i: int in range(posts_z + 1):
		var z: float = -d * 0.5 + d * float(i) / float(posts_z)
		LowPoly.box(st, Vector3(-w * 0.5, height * 0.5, z), Vector3(0.1, height, 0.1), color)
		LowPoly.box(st, Vector3(w * 0.5, height * 0.5, z), Vector3(0.1, height, 0.1), color)
	for y: float in [height * 0.4, height * 0.8]:
		LowPoly.box(st, Vector3(0, y, -d * 0.5), Vector3(w, 0.06, 0.06), color.darkened(0.1))
		LowPoly.box(st, Vector3(0, y, d * 0.5), Vector3(w, 0.06, 0.06), color.darkened(0.1))
		LowPoly.box(st, Vector3(-w * 0.5, y, 0), Vector3(0.06, 0.06, d), color.darkened(0.1))
		LowPoly.box(st, Vector3(w * 0.5, y, 0), Vector3(0.06, 0.06, d), color.darkened(0.1))


static func _keep(st: SurfaceTool, w: float, d: float) -> void:
	var inner_w: float = w * 0.78
	var inner_d: float = d * 0.78
	LowPoly.box(st, Vector3(0, 1.6, 0), Vector3(inner_w, 3.2, inner_d), Color("#a8a396"))
	LowPoly.box(st, Vector3(0, 3.35, 0), Vector3(inner_w + 0.2, 0.3, inner_d + 0.2), Color("#8f8a7e"))
	var merlon: int = maxi(3, int(inner_w / 0.8))
	for i: int in range(merlon):
		var x: float = -inner_w * 0.5 + (float(i) + 0.5) * inner_w / float(merlon)
		LowPoly.box(st, Vector3(x, 3.7, -inner_d * 0.5), Vector3(0.38, 0.5, 0.3), Color("#a8a396"))
		LowPoly.box(st, Vector3(x, 3.7, inner_d * 0.5), Vector3(0.38, 0.5, 0.3), Color("#a8a396"))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var corner := Vector3(sx * inner_w * 0.5, 0, sz * inner_d * 0.5)
			LowPoly.cylinder(st, corner, 0.85, 4.2, 10, Color("#b3ae9f"))
			LowPoly.cone(st, corner + Vector3(0, 4.2, 0), 1.05, 1.5, 10, Color("#9a3f2c"))
	LowPoly.box(st, Vector3(0, 0.9, inner_d * 0.5 + 0.05), Vector3(1.3, 1.8, 0.2), Color("#3b2a1c"))
	LowPoly.box(st, Vector3(0, 1.9, inner_d * 0.5 + 0.05), Vector3(1.5, 0.25, 0.25), Color("#8f8a7e"))
	LowPoly.cylinder(st, Vector3(0, 3.5, 0), 0.05, 2.6, 4, Color("#4a3524"))
	flag(Vector3(0.0, 5.8, 0), 0.9, 0.55, Color("#b0382c"))
	# Hanging heraldic banners flanking the gate, with gold trim.
	for bx: float in [-1.0, 1.0]:
		flag(Vector3(bx * 1.2, 3.15, inner_d * 0.5 + 0.1), 0.5, 1.5, Color("#a52a22"), true)
		LowPoly.box(st, Vector3(bx * 1.2, 3.2, inner_d * 0.5 + 0.1), Vector3(0.62, 0.08, 0.08), Color("#c9a23a"))
		LowPoly.box(st, Vector3(bx * 1.2, 2.4, inner_d * 0.5 + 0.11), Vector3(0.14, 0.7, 0.02), Color("#c9a23a"))


static func _cottage(st: SurfaceTool, w: float, d: float, wall: Color, roof: Color) -> void:
	var bw: float = w * 0.8
	var bd: float = d * 0.8
	LowPoly.box(st, Vector3(0, 0.8, 0), Vector3(bw, 1.6, bd), wall)
	LowPoly.box(st, Vector3(0, 0.08, 0), Vector3(bw + 0.1, 0.16, bd + 0.1), Color("#8a8478"))
	LowPoly.gable(st, Vector3(0, 1.55, 0), Vector3(bw + 0.5, 1.2, bd + 0.5), roof)
	LowPoly.box(st, Vector3(0, 0.55, bd * 0.5 + 0.02), Vector3(0.5, 1.1, 0.08), Color("#4a3220"))
	LowPoly.box(st, Vector3(bw * 0.28, 0.95, bd * 0.5 + 0.02), Vector3(0.38, 0.38, 0.07), Color("#6f8ca8"))
	LowPoly.box(st, Vector3(-bw * 0.28, 0.95, bd * 0.5 + 0.02), Vector3(0.38, 0.38, 0.07), Color("#6f8ca8"))
	LowPoly.box(st, Vector3(-bw * 0.25, 2.1, 0.0), Vector3(0.35, 0.8, 0.35), Color("#8d8478"))


static func _woodcutter(st: SurfaceTool, w: float, d: float) -> void:
	LowPoly.box(st, Vector3(-w * 0.12, 0.65, 0), Vector3(w * 0.55, 1.3, d * 0.7), Color("#8a6a42"))
	LowPoly.gable(st, Vector3(-w * 0.12, 1.25, 0), Vector3(w * 0.7, 0.9, d * 0.85), Color("#6b4a2e"))
	for i: int in range(3):
		var rotate_z := Transform3D(Basis(Vector3(1, 0, 0), PI * 0.5), Vector3.ZERO)
		for j: int in range(3 - i):
			var pos := Vector3(w * 0.28 + float(j) * 0.34 + float(i) * 0.17, 0.2 + float(i) * 0.3, -0.5)
			LowPoly.cylinder(st, Vector3(pos.x, pos.y, pos.z - 0.6), 0.16, 1.2, 6, Color("#a07a4a"), rotate_z)
	LowPoly.cylinder(st, Vector3(w * 0.1, 0.0, d * 0.32), 0.2, 0.45, 6, Color("#8a6a42"))
	LowPoly.box(st, Vector3(w * 0.1, 0.62, d * 0.32), Vector3(0.14, 0.4, 0.08), Color("#cfcfcf"))


static func _barn(st: SurfaceTool, w: float, d: float) -> void:
	LowPoly.box(st, Vector3(0, 0.95, 0), Vector3(w * 0.86, 1.9, d * 0.8), Color("#a85f3a"))
	LowPoly.gable(st, Vector3(0, 1.85, 0), Vector3(w * 0.96, 1.3, d * 0.9), Color("#5b4636"))
	LowPoly.box(st, Vector3(0, 0.8, d * 0.4 + 0.02), Vector3(w * 0.34, 1.6, 0.08), Color("#3b2a1c"))
	LowPoly.box(st, Vector3(0, 0.8, d * 0.4 + 0.04), Vector3(0.1, 1.6, 0.06), Color("#d9c9a8"))


static func _granary(st: SurfaceTool, w: float, d: float) -> void:
	LowPoly.box(st, Vector3(0, 0.45, 0), Vector3(w * 0.88, 0.9, d * 0.8), Color("#8a6a42"))
	LowPoly.box(st, Vector3(0, 0.1, 0), Vector3(w * 0.92, 0.2, d * 0.84), Color("#6e6a60"))
	LowPoly.box(st, Vector3(0, 1.45, 0), Vector3(w * 0.8, 1.2, d * 0.74), Color("#d6c89a"))
	LowPoly.gable(st, Vector3(0, 2.0, 0), Vector3(w * 0.96, 1.2, d * 0.9), Color("#b9964f"))
	LowPoly.box(st, Vector3(0, 0.5, d * 0.4 + 0.03), Vector3(w * 0.28, 1.0, 0.08), Color("#3b2a1c"))
	for i: int in range(3):
		LowPoly.sphere(st, Vector3(-w * 0.3 + float(i) * 0.5, 0.25, d * 0.5 + 0.35), 0.28, Color("#d8c27a"), Vector3(1, 1.2, 1), 3, 6)


static func _farm(st: SurfaceTool, w: float, d: float) -> void:
	LowPoly.box(st, Vector3(0, 0.04, 0), Vector3(w * 0.96, 0.08, d * 0.96), Color("#6a4b2c"))
	var rows: int = maxi(4, int(d / 0.5))
	for i: int in range(rows):
		var z: float = -d * 0.42 + (d * 0.84) * float(i) / float(rows - 1)
		LowPoly.box(st, Vector3(0, 0.3, z), Vector3(w * 0.84, 0.5, 0.22), Color("#d8b845") if i % 2 == 0 else Color("#c4a23a"))
		var stalks: int = maxi(3, int(w / 0.5))
		for s: int in range(stalks):
			var x: float = -w * 0.38 + (w * 0.76) * float(s) / float(stalks - 1)
			LowPoly.cone(st, Vector3(x, 0.5, z), 0.1, 0.35, 4, Color("#e6c95a"))
	_fence_ring(st, w, d, 0.6, Color("#8a6a42"))
	LowPoly.box(st, Vector3(w * 0.4, 0.8, d * 0.4), Vector3(0.1, 1.6, 0.1), Color("#6b4a2e"))
	LowPoly.box(st, Vector3(w * 0.4, 1.35, d * 0.4), Vector3(0.8, 0.1, 0.1), Color("#6b4a2e"))
	LowPoly.sphere(st, Vector3(w * 0.4, 1.7, d * 0.4), 0.16, Color("#d9a982"), Vector3.ONE, 3, 6)
	LowPoly.cone(st, Vector3(w * 0.4, 1.75, d * 0.4), 0.28, 0.24, 6, Color("#d8c27a"))


static func _mill(st: SurfaceTool, w: float, d: float) -> void:
	var r: float = minf(w, d) * 0.34
	var stone := Color("#d2c8ae")
	var plaster := Color("#e6dcc0")
	var timber := Color("#6b4a2e")
	# Stone footing, whitewashed tapering tower, timber gallery, shingled cap.
	LowPoly.cylinder(st, Vector3.ZERO, r * 1.12, 1.1, 10, stone, Transform3D.IDENTITY, r * 1.0)
	LowPoly.cylinder(st, Vector3(0, 1.1, 0), r * 0.98, 1.9, 10, plaster, Transform3D.IDENTITY, r * 0.74)
	LowPoly.cylinder(st, Vector3(0, 3.0, 0), r * 0.8, 0.14, 10, timber, Transform3D.IDENTITY, r * 0.8)
	LowPoly.cone(st, Vector3(0, 3.14, 0), r * 0.86, 1.15, 10, Color("#8a4a34"))
	for k: int in range(3):  # timber bands
		LowPoly.cylinder(st, Vector3(0, 1.5 + float(k) * 0.55, 0), r * (0.9 - float(k) * 0.07), 0.07, 10, timber, Transform3D.IDENTITY, r * (0.9 - float(k) * 0.07))
	# Arched door with a step, two small windows, a hoist beam and trap door.
	LowPoly.box(st, Vector3(0, 0.45, r * 1.06), Vector3(0.6, 0.9, 0.1), Color("#4a3322"))
	LowPoly.box(st, Vector3(0, 0.95, r * 1.06), Vector3(0.5, 0.16, 0.1), Color("#4a3322"))
	LowPoly.box(st, Vector3(0, 0.04, r * 1.4), Vector3(0.9, 0.08, 0.4), Color("#8a857a"))
	LowPoly.box(st, Vector3(r * 0.6, 1.9, r * 0.72), Vector3(0.22, 0.32, 0.08), Color("#3b2a1c"))
	LowPoly.box(st, Vector3(-r * 0.6, 1.9, r * 0.72), Vector3(0.22, 0.32, 0.08), Color("#3b2a1c"))
	LowPoly.box(st, Vector3(r * 0.85, 2.4, 0), Vector3(0.9, 0.08, 0.08), timber)
	LowPoly.box(st, Vector3(r * 1.25, 2.1, 0), Vector3(0.06, 0.6, 0.06), Color("#c9bfa2"))
	# Wheat in, flour out: a sheaf pile and a loading cart on one side, flour sacks on the other.
	for i: int in range(4):
		LowPoly.box(st, Vector3(-r * 1.5 + float(i % 2) * 0.22, 0.14 + float(i / 2) * 0.2, r * 0.5 + float(i % 2) * 0.12), Vector3(0.18, 0.7, 0.18), Color("#d8b845"), Transform3D(Basis(Vector3(0, 0, 1), 0.25), Vector3.ZERO))
	LowPoly.box(st, Vector3(r * 1.5, 0.32, r * 0.7), Vector3(0.9, 0.2, 0.55), Color("#7a5632"))
	for wx: float in [-0.35, 0.35]:
		LowPoly.cylinder(st, Vector3(r * 1.5 + wx, 0.0, r * 0.7 + 0.32), 0.26, 0.05, 8, Color("#5a3d26"), Transform3D(Basis(Vector3(1, 0, 0), PI * 0.5), Vector3(0, 0.26, 0)), 0.26)
	for i: int in range(3):
		LowPoly.sphere(st, Vector3(r * 1.5 - 0.25 + float(i) * 0.25, 0.55, r * 0.7), 0.17, Color("#f3eee0"), Vector3(1, 1.15, 1), 3, 6)
	for i: int in range(4):
		LowPoly.sphere(st, Vector3(-r + float(i) * 0.4, 0.2, r + 0.8), 0.22, Color("#f0ead8"), Vector3(1, 1.2, 1), 3, 6)


## Four lattice sails on a hub that has to clear the roof and stay inside a 2x2 plot.
static func _sails() -> Node3D:
	var hub := Node3D.new()
	hub.name = "Sails"
	var st: SurfaceTool = LowPoly.begin()
	for i: int in range(4):
		var rot := Transform3D(Basis(Vector3(0, 0, 1), float(i) * PI * 0.5), Vector3.ZERO)
		LowPoly.box(st, Vector3(0, 0.95, 0), Vector3(0.1, 1.9, 0.08), Color("#6b4a2e"), rot)
		LowPoly.box(st, Vector3(0.22, 1.25, 0.03), Vector3(0.38, 1.15, 0.03), Color("#efe7d2"), rot)
	LowPoly.sphere(st, Vector3.ZERO, 0.17, Color("#5a3d26"), Vector3.ONE, 3, 6)
	LowPoly.box(st, Vector3(0, 0, 0.3), Vector3(0.12, 0.12, 0.6), Color("#5a3d26"))  # shaft back to the cap
	hub.add_child(mesh_instance(LowPoly.finish(st)))
	return hub


static func _market(st: SurfaceTool, w: float, d: float) -> void:
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			LowPoly.box(st, Vector3(sx * w * 0.38, 1.0, sz * d * 0.3), Vector3(0.14, 2.0, 0.14), Color("#7a5632"))
	var stripes: int = 6
	for i: int in range(stripes):
		var x: float = -w * 0.4 + (float(i) + 0.5) * (w * 0.8) / float(stripes)
		LowPoly.box(st, Vector3(x, 2.1, 0), Vector3(w * 0.8 / float(stripes), 0.12, d * 0.8), Color("#b0382c") if i % 2 == 0 else Color("#efe7d2"))
	LowPoly.box(st, Vector3(0, 0.5, d * 0.1), Vector3(w * 0.6, 0.9, 0.7), Color("#8a6a42"))
	for i: int in range(4):
		LowPoly.sphere(st, Vector3(-w * 0.2 + float(i) * 0.38, 1.05, d * 0.1), 0.17, [Color("#c8322a"), Color("#d8b845"), Color("#7ab04a"), Color("#c8322a")][i], Vector3.ONE, 3, 6)
	LowPoly.box(st, Vector3(w * 0.4, 0.3, d * 0.42), Vector3(0.5, 0.6, 0.5), Color("#9a7a4a"))
	LowPoly.box(st, Vector3(w * 0.28, 0.2, d * 0.46), Vector3(0.4, 0.4, 0.4), Color("#a88a5a"))


static func _quarry(st: SurfaceTool, w: float, d: float) -> void:
	LowPoly.box(st, Vector3(0, 0.05, 0), Vector3(w * 0.92, 0.1, d * 0.92), Color("#6e695e"))
	LowPoly.box(st, Vector3(-w * 0.12, 0.12, 0), Vector3(w * 0.5, 0.16, d * 0.5), Color("#3d3a34"))
	for i: int in range(5):
		var a: float = float(i) * 1.3
		LowPoly.sphere(st, Vector3(cos(a) * w * 0.3, 0.3, sin(a) * d * 0.3), 0.34 + 0.06 * float(i % 3), Color("#aaa99f"), Vector3(1, 0.8, 1), 3, 6)
	LowPoly.box(st, Vector3(w * 0.3, 0.55, -d * 0.25), Vector3(0.12, 1.1, 0.12), Color("#6b4a2e"))
	LowPoly.box(st, Vector3(w * 0.3, 1.1, -d * 0.25), Vector3(0.9, 0.1, 0.1), Color("#6b4a2e"))
	LowPoly.box(st, Vector3(w * 0.3, 0.3, d * 0.3), Vector3(0.7, 0.4, 0.5), Color("#7a5632"))


static func _mine(st: SurfaceTool, w: float, d: float, gold: bool) -> void:
	var rock := Color("#7a766c")
	LowPoly.sphere(st, Vector3(0, 0.2, -d * 0.1), minf(w, d) * 0.5, rock, Vector3(1.1, 0.9, 1.0), 4, 8)
	LowPoly.box(st, Vector3(-0.55, 0.7, d * 0.28), Vector3(0.14, 1.4, 0.14), Color("#6b4a2e"))
	LowPoly.box(st, Vector3(0.55, 0.7, d * 0.28), Vector3(0.14, 1.4, 0.14), Color("#6b4a2e"))
	LowPoly.box(st, Vector3(0, 1.4, d * 0.28), Vector3(1.4, 0.16, 0.16), Color("#6b4a2e"))
	LowPoly.box(st, Vector3(0, 0.6, d * 0.27), Vector3(0.96, 1.1, 0.08), Color("#15130f"))
	var ore: Color = Color("#f0c63a") if gold else Color("#8a5a48")
	for i: int in range(4):
		LowPoly.sphere(st, Vector3(-w * 0.3 + float(i) * 0.4, 0.2, d * 0.45), 0.16, ore, Vector3.ONE, 3, 5)
	LowPoly.box(st, Vector3(w * 0.32, 0.25, d * 0.38), Vector3(0.7, 0.4, 0.5), Color("#5a4636"))


static func _barracks(st: SurfaceTool, w: float, d: float) -> void:
	LowPoly.box(st, Vector3(0, 1.0, 0), Vector3(w * 0.88, 2.0, d * 0.7), Color("#7d786f"))
	LowPoly.gable(st, Vector3(0, 2.0, 0), Vector3(w * 0.98, 1.4, d * 0.82), Color("#6a2f28"))
	LowPoly.box(st, Vector3(0, 0.8, d * 0.35 + 0.03), Vector3(1.0, 1.6, 0.1), Color("#3b2a1c"))
	LowPoly.cylinder(st, Vector3(w * 0.38, 0, d * 0.4), 0.05, 3.0, 4, Color("#4a3524"))
	LowPoly.box(st, Vector3(w * 0.38 + 0.4, 2.55, d * 0.4), Vector3(0.8, 0.9, 0.05), Color("#8c2a24"))
	for i: int in range(3):
		LowPoly.cylinder(st, Vector3(-w * 0.3 + float(i) * 0.25, 0, d * 0.45), 0.03, 1.5, 4, Color("#6b4a2e"))
		LowPoly.cone(st, Vector3(-w * 0.3 + float(i) * 0.25, 1.5, d * 0.45), 0.05, 0.18, 4, Color("#cfd2d6"))


static func _sheep_pen(st: SurfaceTool, w: float, d: float) -> void:
	LowPoly.box(st, Vector3(0, 0.03, 0), Vector3(w * 0.96, 0.06, d * 0.96), Color("#6a9a4a"))
	_fence_ring(st, w * 0.96, d * 0.96, 0.7, Color("#8a6a42"))
	var spots: Array[Vector2] = [Vector2(-0.25, -0.2), Vector2(0.2, 0.1), Vector2(-0.05, 0.28), Vector2(0.28, -0.25)]
	for spot: Vector2 in spots:
		if prop_exists("Sheep"):
			break
		var p := Vector3(spot.x * w, 0.0, spot.y * d)
		LowPoly.sphere(st, p + Vector3(0, 0.5, 0), 0.38, Color("#f1ede0"), Vector3(1.2, 0.9, 0.9), 4, 7)
		LowPoly.sphere(st, p + Vector3(0.42, 0.62, 0), 0.17, Color("#3a2f2a"), Vector3.ONE, 3, 6)
		for lx: float in [-0.2, 0.2]:
			LowPoly.box(st, p + Vector3(lx, 0.15, 0.12), Vector3(0.07, 0.3, 0.07), Color("#3a2f2a"))
			LowPoly.box(st, p + Vector3(lx, 0.15, -0.12), Vector3(0.07, 0.3, 0.07), Color("#3a2f2a"))
	LowPoly.box(st, Vector3(w * 0.35, 0.25, d * 0.38), Vector3(0.9, 0.5, 0.4), Color("#d8c27a"))
	_animal_shed(st, w, d)
	LowPoly.box(st, Vector3(-w * 0.32, 0.18, d * 0.36), Vector3(0.9, 0.36, 0.36), Color("#6e4a2a"))  # water trough
	LowPoly.box(st, Vector3(-w * 0.32, 0.34, d * 0.36), Vector3(0.76, 0.05, 0.24), Color("#3f7a96"))


static func _dock(st: SurfaceTool, w: float, d: float) -> void:
	# A plank pier on piles, a small storehouse, stacked crates and a mooring post.
	var wood := Color("#8a6b44")
	LowPoly.box(st, Vector3(0, 0.1, 0), Vector3(w * 0.96, 0.2, d * 0.96), wood)
	for i: int in range(5):
		var z: float = -d * 0.42 + float(i) * d * 0.21
		LowPoly.box(st, Vector3(0, 0.215, z), Vector3(w * 0.94, 0.03, 0.05), Color("#6e5233"))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 0.0, 1.0]:
			LowPoly.cylinder(st, Vector3(sx * w * 0.46, 0.2, sz * d * 0.44), 0.07, 0.7, 5, Color("#4f3a22"))
	LowPoly.box(st, Vector3(-w * 0.14, 0.75, -d * 0.3), Vector3(w * 0.55, 1.1, d * 0.3), Color("#a38660"))
	LowPoly.cone(st, Vector3(-w * 0.14, 1.5, -d * 0.3), w * 0.5, 0.7, 4, Color("#7b5a3c"), Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3.ZERO))
	LowPoly.box(st, Vector3(w * 0.28, 0.42, d * 0.05), Vector3(0.45, 0.4, 0.45), Color("#b08a52"))
	LowPoly.box(st, Vector3(w * 0.28, 0.82, d * 0.05), Vector3(0.38, 0.38, 0.38), Color("#9c7a48"))
	LowPoly.cylinder(st, Vector3(w * 0.4, 0.5, d * 0.4), 0.09, 0.6, 6, Color("#4f3a22"))


static func _shipyard(st: SurfaceTool, w: float, d: float) -> void:
	# A plank apron, a slipway with the ribs of a hull on it, a timber shed and a stack of planks.
	var wood := Color("#8a6b44")
	LowPoly.box(st, Vector3(0, 0.08, 0), Vector3(w * 0.96, 0.16, d * 0.96), wood)
	LowPoly.box(st, Vector3(w * 0.12, 0.22, 0), Vector3(w * 0.34, 0.1, d * 0.9), Color("#5a3f26"))
	for i: int in range(5):
		var z: float = -d * 0.36 + float(i) * d * 0.18
		var half: float = 0.5 - absf(float(i) - 2.0) * 0.12
		for sx: float in [-1.0, 1.0]:
			LowPoly.box(st, Vector3(w * 0.12 + sx * half * 0.8, 0.75, z), Vector3(0.1, 1.2 * half + 0.4, 0.1), Color("#b08a52"))
		LowPoly.box(st, Vector3(w * 0.12, 0.3, z), Vector3(half * 1.6, 0.08, 0.1), Color("#b08a52"))
	LowPoly.box(st, Vector3(w * 0.12, 0.32, 0), Vector3(0.12, 0.1, d * 0.8), Color("#7a5a38"))
	LowPoly.box(st, Vector3(-w * 0.32, 1.0, -d * 0.2), Vector3(w * 0.3, 1.8, d * 0.45), Color("#a38660"))
	LowPoly.gable(st, Vector3(-w * 0.32, 1.9, -d * 0.2), Vector3(w * 0.36, 0.7, d * 0.5), Color("#7b5a3c"))
	for k: int in range(4):
		LowPoly.box(st, Vector3(-w * 0.3, 0.3 + float(k) * 0.12, d * 0.3), Vector3(0.9, 0.1, 0.25), Color("#c8a46c"))


static func _warehouse(st: SurfaceTool, w: float, d: float) -> void:
	# A long timber hall with a big gable roof, wide cargo doors and stacked crates outside.
	LowPoly.box(st, Vector3(0, 0.08, 0), Vector3(w * 0.96, 0.16, d * 0.96), Color("#8a8478"))
	LowPoly.box(st, Vector3(0, 1.1, -d * 0.05), Vector3(w * 0.84, 2.2, d * 0.7), Color("#a88a62"))
	LowPoly.gable(st, Vector3(0, 2.1, -d * 0.05), Vector3(w * 0.94, 1.5, d * 0.82), Color("#6b4a38"))
	for sx: float in [-1.0, 1.0]:
		LowPoly.box(st, Vector3(sx * w * 0.2, 0.85, d * 0.31), Vector3(w * 0.3, 1.7, 0.08), Color("#5a3d22"))
	for i: int in range(5):
		LowPoly.box(st, Vector3(-w * 0.36 + float(i % 3) * 0.5, 0.25 + float(i / 3) * 0.5, d * 0.44), Vector3(0.45, 0.45, 0.45), Color("#b08a52"))
	LowPoly.cylinder(st, Vector3(w * 0.38, 0.0, d * 0.42), 0.26, 0.7, 7, Color("#7a5232"))


static func _trading_post(st: SurfaceTool, w: float, d: float) -> void:
	# A plank counter under a striped awning, a scale, and a signpost with a coin.
	LowPoly.box(st, Vector3(0, 0.06, 0), Vector3(w * 0.92, 0.12, d * 0.92), Color("#8a6b44"))
	for sx: float in [-1.0, 1.0]:
		LowPoly.box(st, Vector3(sx * w * 0.38, 1.1, -d * 0.3), Vector3(0.14, 2.2, 0.14), Color("#6b4a2e"))
	LowPoly.box(st, Vector3(0, 0.55, -d * 0.1), Vector3(w * 0.7, 1.0, 0.5), Color("#9c7a52"))
	for i: int in range(6):
		var x: float = -w * 0.4 + (float(i) + 0.5) * (w * 0.8) / 6.0
		LowPoly.box(st, Vector3(x, 2.25, -d * 0.2), Vector3(w * 0.8 / 6.0, 0.1, d * 0.6), Color("#2f6a8a") if i % 2 == 0 else Color("#efe7d2"))
	LowPoly.box(st, Vector3(w * 0.1, 1.15, -d * 0.1), Vector3(0.5, 0.05, 0.05), Color("#3a3a3e"))
	LowPoly.box(st, Vector3(w * 0.1, 1.05, -d * 0.1), Vector3(0.04, 0.2, 0.04), Color("#3a3a3e"))
	LowPoly.cylinder(st, Vector3(w * 0.42, 0.0, d * 0.35), 0.06, 1.7, 5, Color("#5a3d22"))
	LowPoly.cylinder(st, Vector3(w * 0.42, 1.5, d * 0.35 + 0.05), 0.22, 0.05, 8, Color("#d4b25a"), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))


static func _merchant_house(st: SurfaceTool, w: float, d: float) -> void:
	# A tall two-storey town house with an overhanging upper floor and a gilded sign.
	LowPoly.box(st, Vector3(0, 0.08, 0), Vector3(w * 0.9, 0.16, d * 0.9), Color("#8a8478"))
	LowPoly.box(st, Vector3(0, 1.0, 0), Vector3(w * 0.7, 2.0, d * 0.7), Color("#d8c9a2"))
	LowPoly.box(st, Vector3(0, 2.5, 0), Vector3(w * 0.78, 1.0, d * 0.78), Color("#b07a4a"))
	LowPoly.gable(st, Vector3(0, 2.95, 0), Vector3(w * 0.9, 1.4, d * 0.9), Color("#7a2f2a"))
	LowPoly.box(st, Vector3(0, 0.6, d * 0.36), Vector3(0.6, 1.2, 0.08), Color("#4a3220"))
	for sx: float in [-1.0, 1.0]:
		LowPoly.box(st, Vector3(sx * w * 0.24, 1.25, d * 0.36), Vector3(0.4, 0.4, 0.07), Color("#6f8ca8"))
		LowPoly.box(st, Vector3(sx * w * 0.24, 2.5, d * 0.4), Vector3(0.4, 0.42, 0.07), Color("#6f8ca8"))
	LowPoly.box(st, Vector3(w * 0.42, 1.9, d * 0.2), Vector3(0.05, 0.5, 0.5), Color("#d4b25a"))
	LowPoly.box(st, Vector3(-w * 0.2, 3.7, 0), Vector3(0.4, 0.8, 0.4), Color("#8d8478"))


static func _archery_range(st: SurfaceTool, w: float, d: float) -> void:
	# A fenced lane with straw targets, an open rack of bows and a small shed.
	LowPoly.box(st, Vector3(0, 0.04, 0), Vector3(w * 0.96, 0.08, d * 0.96), Color("#9c8f5a"))
	for i: int in range(3):
		var x: float = -w * 0.3 + float(i) * w * 0.3
		LowPoly.cylinder(st, Vector3(x, 0.0, -d * 0.36), 0.05, 1.2, 5, Color("#5a3d22"))
		LowPoly.cylinder(st, Vector3(x, 0.55, -d * 0.36 + 0.1), 0.42, 0.18, 10, Color("#e0cf9f"), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))
		LowPoly.cylinder(st, Vector3(x, 0.55, -d * 0.36 + 0.2), 0.16, 0.06, 8, Color("#b0382c"), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))
	LowPoly.box(st, Vector3(0, 0.45, d * 0.44), Vector3(w * 0.8, 0.9, 0.1), Color("#7a5a3a"))
	LowPoly.box(st, Vector3(-w * 0.36, 0.7, d * 0.1), Vector3(w * 0.22, 1.4, d * 0.3), Color("#a38660"))
	LowPoly.gable(st, Vector3(-w * 0.36, 1.35, d * 0.1), Vector3(w * 0.28, 0.6, d * 0.36), Color("#6b4a2e"))


static func _stable(st: SurfaceTool, w: float, d: float) -> void:
	# A timber stable: plank walls with a plinth, three stalls with half doors, a hay loft with a hoist
	# beam and shutter, a shingled roof with a ridge cap and weathervane, a trough, a hitching rail and hay.
	var plank := Color("#8a6a42")
	var dark := Color("#5a3d22")
	var post := Color("#6b4a2e")
	LowPoly.box(st, Vector3(0, 0.07, 0), Vector3(w * 0.98, 0.14, d * 0.98), Color("#7a7468"))
	LowPoly.box(st, Vector3(0, 1.0, -d * 0.3), Vector3(w * 0.9, 2.0, 0.16), plank)
	for sx: float in [-1.0, 1.0]:
		LowPoly.box(st, Vector3(sx * w * 0.45, 1.0, -d * 0.02), Vector3(0.16, 2.0, d * 0.6), plank)
	for k: int in range(4):
		LowPoly.box(st, Vector3(-w * 0.45 + float(k) * w * 0.3, 1.05, d * 0.28), Vector3(0.16, 2.1, 0.16), post)
	for k: int in range(3):
		var cx: float = -w * 0.3 + float(k) * w * 0.3
		# Stall divider, half door (lower leaf closed) and a nameboard.
		LowPoly.box(st, Vector3(cx + w * 0.15, 0.55, d * 0.05), Vector3(0.08, 1.1, d * 0.46), dark)
		LowPoly.box(st, Vector3(cx, 0.45, d * 0.28), Vector3(w * 0.24, 0.9, 0.07), plank)
		LowPoly.box(st, Vector3(cx, 0.45, d * 0.3), Vector3(w * 0.24, 0.07, 0.04), dark)
		LowPoly.box(st, Vector3(cx, 1.75, d * 0.29), Vector3(0.4, 0.14, 0.05), Color("#3a2a1c"))
		LowPoly.box(st, Vector3(cx, 0.1, d * 0.05), Vector3(w * 0.24, 0.06, d * 0.4), Color("#d8bf62"))
	# Loft: floor, hay door with a hoist beam, and a roof of two shingle slopes.
	LowPoly.box(st, Vector3(0, 2.05, -d * 0.02), Vector3(w * 0.98, 0.12, d * 0.66), dark)
	LowPoly.gable(st, Vector3(0, 2.1, -d * 0.02), Vector3(w * 1.02, 1.5, d * 0.76), Color("#6e4f36"))
	LowPoly.box(st, Vector3(0, 3.62, -d * 0.02), Vector3(w * 1.04, 0.1, 0.16), dark)
	LowPoly.box(st, Vector3(0, 2.75, d * 0.37), Vector3(0.7, 0.8, 0.06), dark)
	LowPoly.box(st, Vector3(0, 2.75, d * 0.4), Vector3(0.62, 0.72, 0.03), Color("#d8bf62"))
	LowPoly.box(st, Vector3(0, 3.28, d * 0.5), Vector3(0.1, 0.1, 0.5), post)
	LowPoly.box(st, Vector3(0, 3.05, d * 0.74), Vector3(0.03, 0.5, 0.03), Color("#c8b890"))
	# Weathervane.
	LowPoly.box(st, Vector3(0, 3.95, -d * 0.02), Vector3(0.05, 0.6, 0.05), Color("#3a3a3e"))
	LowPoly.box(st, Vector3(0.14, 4.15, -d * 0.02), Vector3(0.36, 0.14, 0.03), Color("#3a3a3e"))
	LowPoly.sphere(st, Vector3(-0.1, 4.15, -d * 0.02), 0.07, Color("#c0a030"), Vector3.ONE, 3, 5)
	# Water trough, hitching rail and loose hay.
	LowPoly.box(st, Vector3(w * 0.55, 0.25, d * 0.5), Vector3(1.3, 0.34, 0.45), post)
	LowPoly.box(st, Vector3(w * 0.55, 0.4, d * 0.5), Vector3(1.14, 0.05, 0.3), Color("#3f7a96"))
	for sx: float in [-1.0, 1.0]:
		LowPoly.box(st, Vector3(-w * 0.2 + sx * 0.9, 0.5, d * 0.66), Vector3(0.1, 1.0, 0.1), post)
	LowPoly.box(st, Vector3(-w * 0.2, 0.85, d * 0.66), Vector3(2.1, 0.1, 0.1), post)
	LowPoly.sphere(st, Vector3(-w * 0.52, 0.4, d * 0.55), 0.55, Color("#d8c27a"), Vector3(1.3, 0.8, 1.0), 4, 7)
	for k: int in range(2):
		LowPoly.box(st, Vector3(-w * 0.52 + float(k) * 0.55, 0.2, d * 0.78), Vector3(0.5, 0.36, 0.4), Color("#d8bf62"))


static func _armory(st: SurfaceTool, w: float, d: float) -> void:
	# A squat stone hall with a heavy door, a weapon rack and a stack of shields.
	LowPoly.box(st, Vector3(0, 0.08, 0), Vector3(w * 0.96, 0.16, d * 0.96), Color("#6e695e"))
	LowPoly.box(st, Vector3(0, 1.1, 0), Vector3(w * 0.76, 2.2, d * 0.7), Color("#8c877c"))
	LowPoly.box(st, Vector3(0, 2.3, 0), Vector3(w * 0.82, 0.2, d * 0.76), Color("#5a574f"))
	LowPoly.gable(st, Vector3(0, 2.35, 0), Vector3(w * 0.86, 0.9, d * 0.8), Color("#4d4943"))
	LowPoly.box(st, Vector3(0, 0.6, d * 0.36), Vector3(0.6, 1.2, 0.08), Color("#3a2a20"))
	for i: int in range(3):
		LowPoly.cylinder(st, Vector3(w * 0.42, 0.55 + float(i) * 0.12, d * 0.3), 0.3, 0.06, 9, [Color("#a02a24"), Color("#2f4a7a"), Color("#d4b25a")][i], Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))
	for i: int in range(3):
		LowPoly.box(st, Vector3(-w * 0.42 + float(i) * 0.14, 0.8, d * 0.34), Vector3(0.05, 1.5, 0.05), Color("#b8b8c0"))


static func _siege_workshop(st: SurfaceTool, w: float, d: float) -> void:
	# A big open-sided timber workshop: a plank floor, tall posts with cross-bracing, a shingled roof and a
	# lifting beam; a half-built ram frame, a bolt thrower and stacks of beams, plus a grindstone and anvil.
	var post := Color("#6b4a2e")
	var wood := Color("#8a6a42")
	LowPoly.box(st, Vector3(0, 0.08, 0), Vector3(w * 0.98, 0.16, d * 0.98), Color("#7a6a4a"))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			LowPoly.box(st, Vector3(-w * 0.12 + sx * w * 0.3, 1.5, -d * 0.2 + sz * d * 0.22), Vector3(0.22, 3.0, 0.22), post)
		LowPoly.box(st, Vector3(-w * 0.12 + sx * w * 0.3, 2.2, -d * 0.2), Vector3(0.1, 0.1, d * 0.5), post)
	LowPoly.box(st, Vector3(-w * 0.12, 3.0, -d * 0.2), Vector3(w * 0.66, 0.16, 0.16), post)
	LowPoly.gable(st, Vector3(-w * 0.12, 3.0, -d * 0.2), Vector3(w * 0.8, 1.2, d * 0.62), Color("#6b4a38"))
	LowPoly.box(st, Vector3(-w * 0.12, 4.25, -d * 0.2), Vector3(w * 0.82, 0.1, 0.16), Color("#4a2f20"))
	# Hoist: a rope and hook from the roof beam.
	LowPoly.box(st, Vector3(-w * 0.12, 2.5, -d * 0.2), Vector3(0.03, 1.0, 0.03), Color("#c8b890"))
	LowPoly.box(st, Vector3(-w * 0.12, 1.95, -d * 0.2), Vector3(0.16, 0.06, 0.06), Color("#3a3a3e"))
	# Half-built ram under the roof: two rails, ribs and a log with an iron cap.
	for sx: float in [-1.0, 1.0]:
		LowPoly.box(st, Vector3(-w * 0.12 + sx * 0.45, 0.45, -d * 0.2), Vector3(0.12, 0.12, d * 0.46), wood)
		for k: int in range(3):
			LowPoly.box(st, Vector3(-w * 0.12 + sx * 0.45, 0.28, -d * 0.2 - d * 0.14 + float(k) * d * 0.14), Vector3(0.1, 0.34, 0.1), post)
	for k: int in range(4):
		LowPoly.box(st, Vector3(-w * 0.12, 0.88 + float(k % 2) * 0.0, -d * 0.2 - d * 0.18 + float(k) * d * 0.12), Vector3(1.1, 0.08, 0.08), wood)
	LowPoly.cylinder(st, Vector3(-w * 0.12, 0.7, -d * 0.2), 0.14, d * 0.5, 7, Color("#7a5632"), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))
	LowPoly.cone(st, Vector3(-w * 0.12, 0.7, -d * 0.2 + d * 0.27), 0.16, 0.22, 6, Color("#4a4a52"), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))
	# Bolt thrower on the apron: base, frame, bow arms, string and a bolt.
	LowPoly.box(st, Vector3(w * 0.34, 0.35, d * 0.3), Vector3(0.9, 0.18, 0.3), Color("#7a5632"))
	LowPoly.box(st, Vector3(w * 0.34, 0.7, d * 0.3), Vector3(0.12, 0.6, 0.6), Color("#5a3d22"))
	LowPoly.box(st, Vector3(w * 0.34, 0.95, d * 0.3 + 0.15), Vector3(0.1, 0.1, 1.5), wood)
	LowPoly.box(st, Vector3(w * 0.34, 0.95, d * 0.3 - 0.35), Vector3(1.2, 0.07, 0.07), wood)
	LowPoly.box(st, Vector3(w * 0.34, 1.0, d * 0.3 + 0.2), Vector3(0.03, 0.03, 1.1), Color("#b8b8c0"))
	# Stacks of squared beams and round logs, a grindstone and an anvil on a stump.
	for row: int in range(3):
		for k: int in range(3 - row):
			LowPoly.box(st, Vector3(-w * 0.44, 0.12 + float(row) * 0.2, d * 0.35 + float(k) * 0.24 + float(row) * 0.12), Vector3(1.3, 0.18, 0.2), wood)
	LowPoly.cylinder(st, Vector3(w * 0.4, 0.0, -d * 0.35), 0.4, 0.85, 8, Color("#8a5a2e"), Transform3D.IDENTITY, 0.34)
	LowPoly.cylinder(st, Vector3(w * 0.4, 0.95, -d * 0.35), 0.28, 0.1, 10, Color("#8a8a90"), Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3.ZERO))
	LowPoly.cylinder(st, Vector3(w * 0.12, 0.0, d * 0.45), 0.2, 0.5, 6, Color("#6b4a2e"), Transform3D.IDENTITY, 0.18)
	LowPoly.box(st, Vector3(w * 0.12, 0.62, d * 0.45), Vector3(0.5, 0.16, 0.22), Color("#3a3a3e"))


static func _guard_post(st: SurfaceTool, w: float, d: float) -> void:
	# A small stone lookout with a timber hoarding and a pointed roof.
	LowPoly.box(st, Vector3(0, 0.06, 0), Vector3(w * 0.8, 0.12, d * 0.8), Color("#6e695e"))
	LowPoly.box(st, Vector3(0, 1.4, 0), Vector3(w * 0.5, 2.8, d * 0.5), Color("#9a958a"))
	LowPoly.box(st, Vector3(0, 2.95, 0), Vector3(w * 0.66, 0.4, d * 0.66), Color("#7a5632"))
	LowPoly.cone(st, Vector3(0, 3.15, 0), w * 0.46, 1.1, 4, Color("#7b3b2e"), Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3.ZERO))
	LowPoly.box(st, Vector3(0, 0.5, d * 0.26), Vector3(0.4, 1.0, 0.06), Color("#3a2a20"))


static func _platform(st: SurfaceTool, w: float, d: float, civ: String) -> void:
	match civ:
		"chinese":
			# Whitewashed rammed base with a vermilion-posted watch deck under a small tiled roof.
			LowPoly.box(st, Vector3(0, 1.4, 0), Vector3(w * 0.96, 2.8, d * 0.96), Color("#e8e2d2"))
			LowPoly.box(st, Vector3(0, 0.15, 0), Vector3(w, 0.3, d), Color("#b8b2a6"))
			LowPoly.box(st, Vector3(0, 2.85, 0), Vector3(w, 0.16, d), Color("#3a3f44"))
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					LowPoly.box(st, Vector3(sx * w * 0.4, 3.5, sz * d * 0.4), Vector3(0.18, 1.3, 0.18), Color("#b8322a"))
			LowPoly.box(st, Vector3(0, 4.2, 0), Vector3(w * 0.95, 0.12, d * 0.95), Color("#8e2a22"))
			LowPoly.cone(st, Vector3(0, 4.25, 0), w * 0.78, 0.6, 4, Color("#3a3f44"), Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3.ZERO))
		"mongol":
			# Log deck on lashed posts with a sharpened log screen and a felt-hung ladder.
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					LowPoly.cylinder(st, Vector3(sx * w * 0.42, 0.0, sz * d * 0.42), 0.14, 3.4, 6, Color("#6b4a2e"))
			LowPoly.box(st, Vector3(0, 3.4, 0), Vector3(w * 0.98, 0.2, d * 0.98), Color("#7a5a3a"))
			for i: int in range(7):
				var x: float = (float(i) - 3.0) * w * 0.15
				LowPoly.cone(st, Vector3(x, 3.5, d * 0.47), 0.1, 0.9, 5, Color("#8a6a44"))
				LowPoly.cone(st, Vector3(x, 3.5, -d * 0.47), 0.1, 0.9, 5, Color("#8a6a44"))
			LowPoly.box(st, Vector3(w * 0.2, 1.7, d * 0.5), Vector3(w * 0.16, 3.4, 0.06), Color("#a38660"))
			LowPoly.box(st, Vector3(-w * 0.2, 4.2, 0), Vector3(0.05, 1.4, 0.05), Color("#4a3322"))
			LowPoly.box(st, Vector3(-w * 0.2 + 0.25, 4.6, 0), Vector3(0.5, 0.35, 0.03), Color("#c8571f"))
		"turkish":
			# Dressed-stone tower base with a crenellated parapet and a turquoise course.
			LowPoly.box(st, Vector3(0, 1.7, 0), Vector3(w * 0.96, 3.4, d * 0.96), Color("#cfc6b0"))
			LowPoly.box(st, Vector3(0, 3.0, 0), Vector3(w, 0.16, d), Color("#1f8f9a"))
			LowPoly.box(st, Vector3(0, 3.45, 0), Vector3(w, 0.2, d), Color("#b8ae98"))
			for i: int in range(5):
				var x: float = (float(i) - 2.0) * w * 0.2
				LowPoly.box(st, Vector3(x, 3.85, d * 0.46), Vector3(0.4, 0.6, 0.18), Color("#cfc6b0"))
				LowPoly.box(st, Vector3(x, 3.85, -d * 0.46), Vector3(0.4, 0.6, 0.18), Color("#cfc6b0"))
			for sx: float in [-1.0, 1.0]:
				LowPoly.box(st, Vector3(sx * w * 0.46, 3.85, 0), Vector3(0.18, 0.6, d * 0.4), Color("#cfc6b0"))
			LowPoly.box(st, Vector3(0, 1.2, d * 0.49), Vector3(0.16, 0.7, 0.05), Color("#3a2a20"))
		"indian":
			# Red-sandstone bastion terrace with a cream coping, pointed merlons and corner chhatris.
			LowPoly.box(st, Vector3(0, 1.7, 0), Vector3(w * 0.96, 3.4, d * 0.96), Color("#b5573c"))
			LowPoly.box(st, Vector3(0, 2.2, 0), Vector3(w, 0.14, d), Color("#e8dcc0"))
			LowPoly.box(st, Vector3(0, 3.45, 0), Vector3(w, 0.2, d), Color("#e8dcc0"))
			for i: int in range(5):
				var x: float = (float(i) - 2.0) * w * 0.2
				LowPoly.cone(st, Vector3(x, 3.55, d * 0.46), 0.2, 0.6, 4, Color("#a54a33"))
				LowPoly.cone(st, Vector3(x, 3.55, -d * 0.46), 0.2, 0.6, 4, Color("#a54a33"))
			for sx: float in [-1.0, 1.0]:
				LowPoly.cylinder(st, Vector3(sx * w * 0.42, 3.55, 0), 0.07, 1.1, 6, Color("#a54a33"))
				LowPoly.sphere(st, Vector3(sx * w * 0.42, 4.75, 0), 0.32, Color("#e8dcc0"), Vector3(1, 0.8, 1), 3, 6)
		_:
			_platform_plain(st, w, d)


static func _moat(st: SurfaceTool, w: float, d: float, civ: String) -> void:
	var lip: Color = {"chinese": Color("#b8b2a6"), "mongol": Color("#6e5a3e"), "turkish": Color("#cfc6b0"), "indian": Color("#b5573c")}.get(civ, Color("#8c877c"))
	LowPoly.box(st, Vector3(0, 0.06, 0), Vector3(w, 0.12, d), lip)
	LowPoly.box(st, Vector3(0, 0.15, 0), Vector3(w * 0.78, 0.06, d * 0.78), Color("#2f5f86"))
	match civ:
		"chinese":
			LowPoly.box(st, Vector3(0, 0.22, 0), Vector3(w * 0.98, 0.1, 0.07), Color("#e8e2d2"))
		"mongol":
			for i: int in range(5):
				LowPoly.cone(st, Vector3((float(i) - 2.0) * w * 0.2, 0.12, d * 0.46), 0.06, 0.5, 4, Color("#7a5a3a"))
		"turkish":
			for sz: float in [-1.0, 1.0]:
				LowPoly.box(st, Vector3(0, 0.2, sz * d * 0.47), Vector3(w * 0.98, 0.08, 0.06), Color("#1f8f9a"))
		"indian":
			for sz: float in [-1.0, 1.0]:
				LowPoly.box(st, Vector3(0, 0.2, sz * d * 0.47), Vector3(w * 0.98, 0.08, 0.06), Color("#e8dcc0"))
			for sx: float in [-1.0, 1.0]:
				LowPoly.box(st, Vector3(sx * w * 0.47, 0.2, 0), Vector3(0.06, 0.08, d * 0.98), Color("#e8dcc0"))


static func _road(st: SurfaceTool, w: float, d: float, civ: String) -> void:
	match civ:
		"chinese":
			# Large grey flagstones with pale joints and a darker edge course.
			LowPoly.box(st, Vector3(0, 0.03, 0), Vector3(w * 0.98, 0.06, d * 0.98), Color("#d8d2c4"))
			for i: int in range(4):
				var gx: float = (float(i % 2) - 0.5) * w * 0.48
				var gz: float = (float(i / 2) - 0.5) * d * 0.48
				LowPoly.box(st, Vector3(gx, 0.075, gz), Vector3(w * 0.44, 0.05, d * 0.44), Color("#8f9296") if (i + i / 2) % 2 == 0 else Color("#7d8084"))
		"mongol":
			# Packed earth with two wheel ruts and scattered pebbles.
			LowPoly.box(st, Vector3(0, 0.03, 0), Vector3(w * 0.98, 0.06, d * 0.98), Color("#8a7350"))
			for sx: float in [-1.0, 1.0]:
				LowPoly.box(st, Vector3(sx * w * 0.24, 0.065, 0), Vector3(w * 0.12, 0.02, d * 0.98), Color("#6e5a3e"))
			for i: int in range(6):
				LowPoly.box(st, Vector3((float(i % 3) - 1.0) * w * 0.3, 0.08, (float(i / 3) - 0.5) * d * 0.5 + 0.05 * float(i)), Vector3(0.1, 0.05, 0.1), Color("#a09787"))
		"turkish":
			# Tight dressed cobbles in rows with a pale kerb.
			LowPoly.box(st, Vector3(0, 0.03, 0), Vector3(w * 0.98, 0.06, d * 0.98), Color("#b8ae98"))
			for i: int in range(12):
				var gx: float = (float(i % 4) - 1.5) * w * 0.24
				var gz: float = (float(i / 4) - 1.0) * d * 0.3
				LowPoly.box(st, Vector3(gx, 0.075, gz), Vector3(w * 0.2, 0.05, d * 0.25), Color("#cfc6b0") if i % 2 == 0 else Color("#a89e88"))
		"indian":
			# Red sandstone slabs with cream joints.
			LowPoly.box(st, Vector3(0, 0.03, 0), Vector3(w * 0.98, 0.06, d * 0.98), Color("#e8dcc0"))
			for i: int in range(4):
				var gx: float = (float(i % 2) - 0.5) * w * 0.48
				var gz: float = (float(i / 2) - 0.5) * d * 0.48
				LowPoly.box(st, Vector3(gx, 0.075, gz), Vector3(w * 0.44, 0.05, d * 0.44), Color("#b5573c") if i % 3 == 0 else Color("#a54a33"))
			LowPoly.box(st, Vector3(0, 0.1, 0), Vector3(w * 0.12, 0.03, d * 0.12), Color("#e8dcc0"))
		_:
			_road_plain(st, w, d)


static func _bridge(st: SurfaceTool, w: float, d: float, civ: String) -> void:
	match civ:
		"chinese":
			# Arched deck with vermilion rails and black caps.
			LowPoly.box(st, Vector3(0, 0.34, 0), Vector3(w * 0.96, 0.09, d * 0.96), Color("#8a6b44"))
			LowPoly.box(st, Vector3(0, 0.44, 0), Vector3(w * 0.9, 0.09, d * 0.5), Color("#9c7a52"))
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					LowPoly.cylinder(st, Vector3(sx * w * 0.42, -0.35, sz * d * 0.42), 0.07, 0.85, 5, Color("#5a3d22"))
					LowPoly.cylinder(st, Vector3(sx * w * 0.46, 0.4, sz * d * 0.44), 0.05, 0.6, 6, Color("#b8322a"))
					LowPoly.sphere(st, Vector3(sx * w * 0.46, 1.02, sz * d * 0.44), 0.07, Color("#d6a21e"), Vector3.ONE, 3, 5)
				LowPoly.box(st, Vector3(sx * w * 0.46, 0.82, 0), Vector3(0.06, 0.06, d * 0.96), Color("#b8322a"))
		"mongol":
			# Lashed round logs laid across, with rope-bound rail logs.
			for i: int in range(6):
				var z: float = (float(i) - 2.5) * d * 0.17
				LowPoly.box(st, Vector3(0, 0.34, z), Vector3(w * 0.96, 0.17, d * 0.17), Color("#7a5a3a") if i % 2 == 0 else Color("#6b4a2e"))
			for sx: float in [-1.0, 1.0]:
				LowPoly.box(st, Vector3(sx * w * 0.44, 0.62, 0), Vector3(0.12, 0.12, d * 0.96), Color("#4a3322"))
				for sz: float in [-1.0, 1.0]:
					LowPoly.cylinder(st, Vector3(sx * w * 0.42, -0.35, sz * d * 0.42), 0.09, 0.85, 5, Color("#5a3d22"))
					LowPoly.cone(st, Vector3(sx * w * 0.44, 0.4, sz * d * 0.44), 0.07, 0.5, 4, Color("#8a6a44"))
		"turkish":
			# Stone deck with low dressed parapets and a turquoise cap line.
			LowPoly.box(st, Vector3(0, 0.3, 0), Vector3(w * 0.96, 0.2, d * 0.96), Color("#cfc6b0"))
			for sx: float in [-1.0, 1.0]:
				LowPoly.box(st, Vector3(sx * w * 0.46, 0.62, 0), Vector3(0.14, 0.42, d * 0.96), Color("#b8ae98"))
				LowPoly.box(st, Vector3(sx * w * 0.46, 0.86, 0), Vector3(0.18, 0.06, d * 0.96), Color("#1f8f9a"))
				for sz: float in [-1.0, 1.0]:
					LowPoly.box(st, Vector3(sx * w * 0.42, -0.3, sz * d * 0.4), Vector3(0.3, 0.9, 0.3), Color("#a89e88"))
		"indian":
			# Red sandstone slab deck, cream parapet and four corner pillars with small domes.
			LowPoly.box(st, Vector3(0, 0.3, 0), Vector3(w * 0.96, 0.2, d * 0.96), Color("#b5573c"))
			for sx: float in [-1.0, 1.0]:
				LowPoly.box(st, Vector3(sx * w * 0.46, 0.6, 0), Vector3(0.12, 0.36, d * 0.96), Color("#e8dcc0"))
				for sz: float in [-1.0, 1.0]:
					LowPoly.box(st, Vector3(sx * w * 0.42, -0.3, sz * d * 0.4), Vector3(0.3, 0.9, 0.3), Color("#a54a33"))
					LowPoly.cylinder(st, Vector3(sx * w * 0.46, 0.6, sz * d * 0.46), 0.07, 0.6, 6, Color("#a54a33"))
					LowPoly.sphere(st, Vector3(sx * w * 0.46, 1.25, sz * d * 0.46), 0.11, Color("#e8dcc0"), Vector3(1, 0.8, 1), 3, 5)
		_:
			_bridge_plain(st, w, d)


## Seams between the deck boards (or the stone slabs) across the roadway, so a deck is not one smooth slab.
static func _bridge_planks(st: SurfaceTool, w: float, d: float, civ: String) -> void:
	if civ == "mongol":
		return
	var top: float = {"chinese": 0.49, "turkish": 0.4, "indian": 0.4}.get(civ, 0.0)
	if top <= 0.0:
		return
	var seam: Color = {"chinese": Color("#5a4228"), "turkish": Color("#9c9178"), "indian": Color("#7a3a28")}.get(civ, Color("#4a3a2a"))
	var step: float = 0.34 if civ == "chinese" else 0.62
	var z: float = -d * 0.46 + step * 0.5
	while z < d * 0.46:
		LowPoly.box(st, Vector3(0, top + 0.004, z), Vector3(w * (0.9 if civ == "chinese" else 0.94), 0.012, 0.035), seam)
		z += step
	if civ != "chinese":
		LowPoly.box(st, Vector3(0, top + 0.004, 0), Vector3(0.035, 0.012, d * 0.94), seam)


static func _platform_plain(st: SurfaceTool, w: float, d: float) -> void:
	# A raised timber deck on posts with a parapet, a ladder and a crenellated front.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			LowPoly.box(st, Vector3(sx * w * 0.4, 1.7, sz * d * 0.4), Vector3(0.24, 3.4, 0.24), Color("#6b4a2e"))
	LowPoly.box(st, Vector3(0, 3.4, 0), Vector3(w * 0.96, 0.24, d * 0.96), Color("#8a6a42"))
	for sx: float in [-1.0, 0.0, 1.0]:
		LowPoly.box(st, Vector3(sx * w * 0.4, 3.9, d * 0.46), Vector3(0.36, 0.7, 0.14), Color("#7a5a3a"))
		LowPoly.box(st, Vector3(sx * w * 0.4, 3.9, -d * 0.46), Vector3(0.36, 0.7, 0.14), Color("#7a5a3a"))
	for sx: float in [-1.0, 1.0]:
		LowPoly.box(st, Vector3(sx * w * 0.46, 3.9, 0), Vector3(0.14, 0.7, d * 0.7), Color("#7a5a3a"))
	LowPoly.box(st, Vector3(0, 1.7, d * 0.42), Vector3(w * 0.2, 3.4, 0.08), Color("#a38660"))
	for i: int in range(6):
		LowPoly.box(st, Vector3(0, 0.3 + float(i) * 0.55, d * 0.46), Vector3(w * 0.2, 0.06, 0.1), Color("#5a3d22"))


static func _decoration(st: SurfaceTool, id: String, w: float, d: float) -> void:
	var wood := Color("#7a5a3a")
	var dark_wood := Color("#4a3322")
	var iron := Color("#3b3f46")
	var stone := Color("#a8a396")
	var grass := Color("#6a9a4a")
	var m: float = minf(w, d)
	match id:
		"maypole":
			LowPoly.cylinder(st, Vector3(0, 0, 0), m * 0.34, 0.2, 8, Color("#7fa656"))
			LowPoly.cylinder(st, Vector3.ZERO, 0.13, 5.0, 6, Color("#e8dfc8"))
			for k: int in range(5):
				LowPoly.box(st, Vector3(0, 0.7 + float(k) * 0.85, 0), Vector3(0.28, 0.4, 0.28), Color("#b8322a") if k % 2 == 0 else Color("#e8dfc8"))
			LowPoly.cylinder(st, Vector3(0, 4.7, 0), 0.5, 0.1, 10, Color("#4f8a3a"))
			var ribbons: Array[Color] = [Color("#c9382c"), Color("#2f6fb0"), Color("#e0b33a"), Color("#4a9a52")]
			for k: int in range(4):
				var a: float = float(k) * TAU / 4.0
				LowPoly.box(st, Vector3(cos(a) * 0.55, 3.2, sin(a) * 0.55), Vector3(0.07, 3.0, 0.07), ribbons[k], Transform3D(Basis(Vector3(-sin(a), 0, cos(a)), 0.28), Vector3.ZERO))
		"flower_bed":
			LowPoly.box(st, Vector3(0, 0.12, 0), Vector3(w * 0.92, 0.24, d * 0.92), Color("#8c877c"))
			LowPoly.box(st, Vector3(0, 0.22, 0), Vector3(w * 0.8, 0.12, d * 0.8), Color("#5a3d22"))
			var hues: Array[Color] = [Color("#e24a6a"), Color("#f2d23a"), Color("#8a5ad0"), Color("#f5f0e6")]
			for gx: int in range(3):
				for gz: int in range(3):
					LowPoly.cone(st, Vector3((float(gx) - 1.0) * w * 0.25, 0.26, (float(gz) - 1.0) * d * 0.25), 0.16, 0.34, 5, hues[(gx + gz * 2) % 4])
		"rose_garden":
			LowPoly.box(st, Vector3(0, 0.03, 0), Vector3(w * 0.96, 0.06, d * 0.96), grass)
			for side: float in [-1.0, 1.0]:
				LowPoly.box(st, Vector3(0, 0.3, side * d * 0.44), Vector3(w * 0.9, 0.6, 0.3), Color("#3f7a34"))
				LowPoly.box(st, Vector3(side * w * 0.44, 0.3, 0), Vector3(0.3, 0.6, d * 0.9), Color("#3f7a34"))
			for gx: int in range(4):
				for gz: int in range(4):
					var p := Vector3((float(gx) - 1.5) * w * 0.2, 0.0, (float(gz) - 1.5) * d * 0.2)
					LowPoly.sphere(st, p + Vector3(0, 0.42, 0), 0.26, Color("#2f6a2c"), Vector3(1, 0.8, 1))
					LowPoly.sphere(st, p + Vector3(0, 0.62, 0), 0.12, Color("#d6354a") if (gx + gz) % 2 == 0 else Color("#f0a3b4"))
			LowPoly.cylinder(st, Vector3.ZERO, 0.4, 0.5, 8, stone)
			LowPoly.sphere(st, Vector3(0, 0.75, 0), 0.3, Color("#d6354a"))
			for side: float in [-1.0, 1.0]:
				LowPoly.box(st, Vector3(side * 0.7, 1.0, d * 0.46), Vector3(0.12, 2.0, 0.12), wood)
			LowPoly.box(st, Vector3(0, 2.0, d * 0.46), Vector3(1.5, 0.14, 0.14), wood)
		"wayside_shrine":
			LowPoly.box(st, Vector3(0, 0.15, 0), Vector3(m * 0.8, 0.3, m * 0.8), stone.darkened(0.12))
			LowPoly.box(st, Vector3(0, 0.75, 0), Vector3(m * 0.5, 0.9, m * 0.5), stone)
			LowPoly.box(st, Vector3(0, 0.85, m * 0.26), Vector3(m * 0.28, 0.5, 0.05), Color("#1c1813"))
			LowPoly.cone(st, Vector3(0, 1.2, 0), m * 0.46, 0.6, 4, Color("#9a3f2c"), Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3.ZERO))
			LowPoly.box(st, Vector3(0, 1.95, 0), Vector3(0.06, 0.42, 0.06), Color("#d4b25a"))
			LowPoly.box(st, Vector3(0, 2.0, 0), Vector3(0.26, 0.06, 0.06), Color("#d4b25a"))
		"wooden_cross":
			LowPoly.cylinder(st, Vector3.ZERO, m * 0.34, 0.18, 7, Color("#7fa656"))
			LowPoly.box(st, Vector3(0, 1.1, 0), Vector3(0.18, 2.2, 0.18), wood)
			LowPoly.box(st, Vector3(0, 1.65, 0), Vector3(1.0, 0.16, 0.16), wood)
		"lily_pond":
			LowPoly.cylinder(st, Vector3.ZERO, m * 0.46, 0.22, 12, stone)
			LowPoly.cylinder(st, Vector3(0, 0.1, 0), m * 0.38, 0.14, 12, Color("#2f6f96"))
			for k: int in range(6):
				var a: float = float(k) * 1.1
				var r: float = m * (0.1 + 0.07 * float(k % 3))
				LowPoly.cylinder(st, Vector3(cos(a) * r, 0.24, sin(a) * r), 0.17, 0.03, 7, Color("#3f8f3e"))
				if k % 2 == 0:
					LowPoly.cone(st, Vector3(cos(a) * r, 0.26, sin(a) * r), 0.07, 0.12, 5, Color("#f4a6c0"))
		"heraldic_banners":
			for side: float in [-1.0, 1.0]:
				LowPoly.cylinder(st, Vector3(side * 0.45, 0, 0), 0.05, 3.9, 5, dark_wood)
				LowPoly.sphere(st, Vector3(side * 0.45, 3.95, 0), 0.09, Color("#d4b25a"))
				LowPoly.box(st, Vector3(side * 0.45, 0.15, 0), Vector3(0.3, 0.3, 0.3), stone)
				flag(Vector3(side * 0.45, 3.7, 0.0), 0.5, 1.8, Color("#2c4f9a"), true)
				flag(Vector3(side * 0.45 + 0.17, 3.7, 0.02), 0.16, 1.8, Color("#f1ede0"), true)
		"burning_stake":
			LowPoly.cylinder(st, Vector3.ZERO, 0.8, 0.12, 8, Color("#5a5148"))
			for k: int in range(8):
				var a: float = float(k) * TAU / 8.0
				LowPoly.box(st, Vector3(cos(a) * 0.4, 0.38, sin(a) * 0.4), Vector3(0.1, 0.8, 0.1), wood, Transform3D(Basis(Vector3(-sin(a), 0, cos(a)), 0.55), Vector3.ZERO))
			LowPoly.cylinder(st, Vector3.ZERO, 0.1, 3.2, 6, dark_wood)
			LowPoly.cone(st, Vector3(0, 0.3, 0), 0.5, 1.5, 6, Color("#e8622a"))
			LowPoly.cone(st, Vector3(0.05, 0.55, 0), 0.3, 1.1, 6, Color("#f6b43a"))
			LowPoly.cone(st, Vector3(0, 0.9, 0), 0.14, 0.7, 5, Color("#fbe48a"))
			LowPoly.box(st, Vector3(0, 1.8, 0.14), Vector3(0.7, 0.05, 0.05), iron)
		"pillory":
			LowPoly.box(st, Vector3(0, 0.15, 0), Vector3(m * 0.9, 0.3, m * 0.9), Color("#8a6b44"))
			LowPoly.box(st, Vector3(0, 1.1, 0), Vector3(0.2, 1.8, 0.2), wood)
			LowPoly.box(st, Vector3(0, 1.45, 0), Vector3(0.9, 0.12, 0.28), dark_wood)
			LowPoly.box(st, Vector3(0, 1.2, 0), Vector3(0.9, 0.12, 0.28), dark_wood)
			LowPoly.box(st, Vector3(0.38, 1.1, 0), Vector3(0.1, 0.9, 0.2), wood)
			LowPoly.box(st, Vector3(-0.38, 1.1, 0), Vector3(0.1, 0.9, 0.2), wood)
		"stocks":
			for side: float in [-1.0, 1.0]:
				LowPoly.box(st, Vector3(side * 0.5, 0.4, 0), Vector3(0.14, 0.8, 0.5), wood)
			LowPoly.box(st, Vector3(0, 0.62, 0), Vector3(1.0, 0.1, 0.4), dark_wood)
			LowPoly.box(st, Vector3(0, 0.32, 0), Vector3(1.0, 0.1, 0.4), dark_wood)
			LowPoly.box(st, Vector3(0, 0.12, 0.7), Vector3(0.8, 0.24, 0.3), Color("#8a6b44"))
		"gallows":
			LowPoly.box(st, Vector3(0, 0.35, 0), Vector3(w * 0.9, 0.7, d * 0.7), Color("#8a6b44"))
			LowPoly.box(st, Vector3(-w * 0.3, 2.4, 0), Vector3(0.24, 4.0, 0.24), dark_wood)
			LowPoly.box(st, Vector3(0, 4.2, 0), Vector3(w * 0.9, 0.22, 0.22), dark_wood)
			LowPoly.box(st, Vector3(-w * 0.15, 3.85, 0), Vector3(0.1, 0.5, 0.1), wood, Transform3D(Basis(Vector3.BACK, 0.7), Vector3.ZERO))
			LowPoly.cylinder(st, Vector3(w * 0.2, 2.8, 0), 0.025, 1.4, 4, Color("#cdbf95"))
			LowPoly.box(st, Vector3(w * 0.2, 2.78, 0), Vector3(0.28, 0.06, 0.06), Color("#cdbf95"))
			LowPoly.box(st, Vector3(w * 0.4, 0.5, 0), Vector3(0.5, 0.14, 0.6), Color("#6a4c2e"))
		"whipping_post":
			LowPoly.cylinder(st, Vector3.ZERO, m * 0.4, 0.24, 8, Color("#8a6b44"))
			LowPoly.cylinder(st, Vector3(0, 0.24, 0), 0.12, 2.2, 6, dark_wood)
			LowPoly.box(st, Vector3(0, 2.0, 0), Vector3(0.5, 0.07, 0.07), iron)
			LowPoly.box(st, Vector3(0, 1.0, 0.13), Vector3(0.16, 0.16, 0.05), iron)
		"iron_cages":
			LowPoly.box(st, Vector3(0, 0.1, 0), Vector3(w * 0.9, 0.2, d * 0.9), Color("#5a5148"))
			LowPoly.box(st, Vector3(0, 1.9, 0), Vector3(0.2, 3.6, 0.2), dark_wood)
			LowPoly.box(st, Vector3(0, 3.6, 0), Vector3(w * 0.8, 0.16, 0.16), dark_wood)
			for side: float in [-1.0, 1.0]:
				var cx: float = side * w * 0.3
				LowPoly.box(st, Vector3(cx, 3.3, 0), Vector3(0.04, 0.6, 0.04), iron)
				for bx: int in range(3):
					for bz: int in range(3):
						if bx != 1 or bz != 1:
							LowPoly.box(st, Vector3(cx + (float(bx) - 1.0) * 0.28, 2.45, (float(bz) - 1.0) * 0.28), Vector3(0.05, 1.0, 0.05), iron)
				LowPoly.box(st, Vector3(cx, 2.95, 0), Vector3(0.7, 0.06, 0.7), iron)
				LowPoly.box(st, Vector3(cx, 1.95, 0), Vector3(0.7, 0.06, 0.7), iron)
		"dungeon":
			LowPoly.box(st, Vector3(0, 0.6, 0), Vector3(w * 0.9, 1.2, d * 0.9), Color("#8a8578"))
			LowPoly.cylinder(st, Vector3(0, 0.9, 0), minf(w, d) * 0.4, 0.6, 8, grass, Transform3D(Basis.IDENTITY, Vector3.ZERO), minf(w, d) * 0.22)
			LowPoly.box(st, Vector3(0, 0.55, d * 0.46), Vector3(1.1, 1.1, 0.2), Color("#15110e"))
			LowPoly.box(st, Vector3(0, 1.2, d * 0.46), Vector3(1.4, 0.24, 0.3), stone.darkened(0.1))
			for k: int in range(4):
				LowPoly.box(st, Vector3((float(k) - 1.5) * 0.24, 0.55, d * 0.49), Vector3(0.05, 1.0, 0.05), iron)


static func _moat_plain(st: SurfaceTool, w: float, d: float) -> void:
	# A stone-lipped ditch filled with dark water.
	LowPoly.box(st, Vector3(0, 0.06, 0), Vector3(w, 0.12, d), Color("#8c877c"))
	LowPoly.box(st, Vector3(0, 0.15, 0), Vector3(w * 0.78, 0.06, d * 0.78), Color("#2f5f86"))


static func _road_plain(st: SurfaceTool, w: float, d: float) -> void:
	# Cobbles: a low bed with a few irregular stones in three greys.
	LowPoly.box(st, Vector3(0, 0.03, 0), Vector3(w * 0.98, 0.06, d * 0.98), Color("#8a8070"))
	var tones: Array[Color] = [Color("#a09787"), Color("#8f8678"), Color("#b0a894")]
	for i: int in range(9):
		var gx: float = (float(i % 3) - 1.0) * w * 0.3
		var gz: float = (float(i / 3) - 1.0) * d * 0.3
		var wobble: float = 0.05 * float((i * 7) % 5 - 2)
		LowPoly.box(st, Vector3(gx + wobble, 0.075, gz - wobble), Vector3(w * 0.26, 0.05, d * 0.26), tones[i % 3])


## The age's masonry on top of the culture's bridge: stone piers from age 2, a dressed-stone parapet from age 3 and
## gilded end posts with a lantern from age 4, so the same crossing is a timber trestle early and a fine stone bridge late.
static func _bridge_age(st: SurfaceTool, w: float, d: float, civ: String, stage: int) -> void:
	if stage < 2:
		return
	var stone: Color = Color("#b9b3a4")
	var dark: Color = Color("#8f8a7d")
	match civ:
		"turkish":
			stone = Color("#d6cdb6")
			dark = Color("#b8ae98")
		"indian":
			stone = Color("#d9a877")
			dark = Color("#b98556")
		"chinese":
			stone = Color("#c9c4b8")
			dark = Color("#9e998c")
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			LowPoly.box(st, Vector3(sx * w * 0.42, -0.18, sz * d * 0.4), Vector3(0.32, 1.1, 0.32), stone)
			LowPoly.box(st, Vector3(sx * w * 0.42, 0.38, sz * d * 0.4), Vector3(0.38, 0.08, 0.38), dark)
	if stage >= 3:
		for sx: float in [-1.0, 1.0]:
			LowPoly.box(st, Vector3(sx * w * 0.47, 0.6, 0), Vector3(0.12, 0.34, d * 0.96), stone)
			LowPoly.box(st, Vector3(sx * w * 0.47, 0.8, 0), Vector3(0.17, 0.06, d * 0.98), dark)
		LowPoly.box(st, Vector3(0, 0.2, 0), Vector3(w * 0.9, 0.08, d * 0.9), dark)
	if stage == 3:
		# Stone arch: a springing course on each pier and a keystone band under the deck.
		for sz: float in [-1.0, 1.0]:
			LowPoly.box(st, Vector3(0, 0.06, sz * d * 0.4), Vector3(w * 0.7, 0.14, 0.3), dark)
			LowPoly.box(st, Vector3(0, -0.06, sz * d * 0.4), Vector3(w * 0.42, 0.12, 0.3), dark)
	if stage >= 4:
		# Fortified: a crenellated parapet and a stone gate-block at each end of the piece.
		for sx: float in [-1.0, 1.0]:
			for i: int in range(4):
				LowPoly.box(st, Vector3(sx * w * 0.47, 0.93, (float(i) - 1.5) * d * 0.26), Vector3(0.14, 0.14, d * 0.13), stone)
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				LowPoly.box(st, Vector3(sx * w * 0.47, 0.98, sz * d * 0.46), Vector3(0.2, 0.42, 0.2), stone)
				LowPoly.sphere(st, Vector3(sx * w * 0.47, 1.3, sz * d * 0.46), 0.11, Color("#e2b23a"), Vector3.ONE, 3, 5)


static func _bridge_plain(st: SurfaceTool, w: float, d: float) -> void:
	# Plank deck on piles with low rails; the holder sits at the waterline.
	LowPoly.box(st, Vector3(0, 0.34, 0), Vector3(w * 0.96, 0.09, d * 0.96), Color("#8a6b44"))
	for i: int in range(4):
		var z: float = (float(i) - 1.5) * d * 0.24
		LowPoly.box(st, Vector3(0, 0.395, z), Vector3(w * 0.96, 0.02, d * 0.2), Color("#9c7a52") if i % 2 == 0 else Color("#7d5f3c"))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			LowPoly.cylinder(st, Vector3(sx * w * 0.42, -0.35, sz * d * 0.42), 0.07, 0.85, 5, Color("#5a3d22"))
		LowPoly.box(st, Vector3(sx * w * 0.46, 0.62, 0), Vector3(0.05, 0.05, d * 0.96), Color("#6e4a2a"))
		for sz: float in [-1.0, 1.0]:
			LowPoly.box(st, Vector3(sx * w * 0.46, 0.5, sz * d * 0.44), Vector3(0.06, 0.32, 0.06), Color("#5a3d22"))


static func _fishing_hut(st: SurfaceTool, w: float, d: float) -> void:
	# A plank jetty, a small timber hut with a thatch roof, drying nets and a rowing boat.
	LowPoly.box(st, Vector3(0, 0.08, 0), Vector3(w * 0.96, 0.16, d * 0.96), Color("#8a6b44"))
	LowPoly.box(st, Vector3(-w * 0.12, 0.7, -d * 0.12), Vector3(w * 0.5, 1.1, d * 0.46), Color("#9c7a52"))
	LowPoly.cone(st, Vector3(-w * 0.12, 1.25, -d * 0.12), w * 0.46, 0.8, 4, Color("#c9ad68"), Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3.ZERO))
	LowPoly.box(st, Vector3(-w * 0.12, 0.45, d * 0.12), Vector3(0.28, 0.6, 0.05), Color("#4a3320"))
	# Drying net on posts.
	for sx: float in [-1.0, 1.0]:
		LowPoly.cylinder(st, Vector3(w * 0.3 + sx * 0.4, 0.15, d * 0.36), 0.05, 1.1, 5, Color("#5a3d22"))
	LowPoly.box(st, Vector3(w * 0.3, 0.7, d * 0.36), Vector3(0.8, 0.5, 0.03), Color("#cdbf95"))
	# Boat (an authored one is added by build_building when available).
	if prop_exists("Boat"):
		return
	LowPoly.box(st, Vector3(w * 0.34, 0.12, -d * 0.35), Vector3(0.55, 0.22, 1.2), Color("#6e4a2a"))
	LowPoly.cone(st, Vector3(w * 0.34, 0.1, -d * 0.35 - 0.7), 0.27, 0.5, 4, Color("#6e4a2a"), Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO))


## Orchard tree spots (local x, z) in tidy rows, with a little natural jitter, shared by the trees and the fruit.
static func _orchard_trees(w: float, d: float) -> Array[Dictionary]:
	var trees: Array[Dictionary] = []
	var cols: int = maxi(2, int(w / 1.5))
	var rows: int = maxi(2, int(d / 1.5))
	for gx: int in range(cols):
		for gz: int in range(rows):
			var seed_value: int = gx * 31 + gz * 17
			var jitter := Vector2(float(seed_value % 7 - 3) * 0.03, float((seed_value * 5) % 7 - 3) * 0.03)
			trees.append({
				"pos": Vector3(-w * 0.36 + float(gx) * (w * 0.72 / float(cols - 1)) + jitter.x, 0.0, -d * 0.34 + float(gz) * (d * 0.62 / float(rows - 1)) + jitter.y),
				"scale": 0.85 + float(seed_value % 5) * 0.07, "tone": float(seed_value % 4) / 4.0,
			})
	return trees


static func _orchard(st: SurfaceTool, w: float, d: float) -> void:
	LowPoly.box(st, Vector3(0, 0.03, 0), Vector3(w * 0.96, 0.06, d * 0.96), Color("#6a9a4a"))
	# Mown strips between the tree rows.
	for k: int in range(3):
		LowPoly.box(st, Vector3(0, 0.07, -d * 0.2 + float(k) * d * 0.3), Vector3(w * 0.9, 0.02, 0.35), Color("#5c8c40"))
	for tree: Dictionary in _orchard_trees(w, d):
		var p: Vector3 = tree["pos"]
		var k: float = tree["scale"]
		var tone: float = tree["tone"]
		LowPoly.cylinder(st, p, 0.13 * k, 0.95 * k, 6, Color("#5f4126"), Transform3D.IDENTITY, 0.09 * k)
		LowPoly.box(st, p + Vector3(0.0, 0.95 * k, 0.0), Vector3(0.45 * k, 0.1, 0.1), Color("#5f4126"), Transform3D(Basis(Vector3.UP, tone * 2.0), Vector3.ZERO))
		var leaf: Color = Color("#3f7a3a").lerp(Color("#5a9a3c"), tone)
		LowPoly.sphere(st, p + Vector3(0, 1.45 * k, 0), 0.78 * k, leaf, Vector3(1.0, 0.8, 1.0), 4, 8)
		LowPoly.sphere(st, p + Vector3(0.38 * k, 1.25 * k, 0.12), 0.5 * k, leaf.darkened(0.08), Vector3(1, 0.85, 1), 3, 7)
		LowPoly.sphere(st, p + Vector3(-0.32 * k, 1.7 * k, -0.15), 0.45 * k, leaf.lightened(0.08), Vector3(1, 0.85, 1), 3, 7)
	# Harvest baskets and a crate of apples by the gate.
	for k: int in range(2):
		var at := Vector3(w * 0.4 - float(k) * 0.55, 0.0, d * 0.43)
		LowPoly.cylinder(st, at, 0.22, 0.3, 8, Color("#a8844a"), Transform3D.IDENTITY, 0.28)
		for i: int in range(3):
			LowPoly.sphere(st, at + Vector3(-0.1 + float(i) * 0.1, 0.32, float(i % 2) * 0.06), 0.085, Color("#c8322a"), Vector3.ONE, 3, 5)
	LowPoly.box(st, Vector3(-w * 0.4, 0.17, d * 0.43), Vector3(0.55, 0.34, 0.4), Color("#9a7a4a"))
	LowPoly.box(st, Vector3(-w * 0.4, 0.36, d * 0.43), Vector3(0.5, 0.05, 0.34), Color("#c8322a"))


## The fruit on the orchard trees as three sets so the seasons can show them: pink blossom (spring), small
## green apples (summer), ripe red and a few green apples (autumn). Winter shows none.
static func orchard_fruit(w: float, d: float) -> Node3D:
	var holder := Node3D.new()
	holder.name = "Fruit"
	var stages: Dictionary = {"blossom": LowPoly.begin(), "green": LowPoly.begin(), "ripe": LowPoly.begin()}
	for tree: Dictionary in _orchard_trees(w, d):
		var p: Vector3 = tree["pos"]
		var k: float = tree["scale"]
		for i: int in range(11):
			var ang: float = float(i) * 2.399 + float(tree["tone"]) * 3.0  # golden angle: an even scatter
			var radius: float = (0.55 + 0.2 * float(i % 3)) * k
			var height: float = (1.3 + 0.5 * sin(float(i) * 1.7)) * k
			var at: Vector3 = p + Vector3(cos(ang) * radius, height, sin(ang) * radius)
			LowPoly.sphere(stages["blossom"], at, 0.06 * k, Color("#f4c6d6"), Vector3.ONE, 3, 5)
			LowPoly.sphere(stages["green"], at, 0.065 * k, Color("#8fbf3a"), Vector3.ONE, 3, 5)
			var ripe: Color = Color("#d1352b") if i % 5 != 4 else Color("#a9c73a")
			LowPoly.sphere(stages["ripe"], at, 0.11 * k, ripe, Vector3.ONE, 3, 5)
	for stage_name: String in stages.keys():
		var fruit: Node3D = mesh_instance(LowPoly.finish(stages[stage_name]))
		fruit.name = stage_name
		fruit.visible = false
		holder.add_child(fruit)
	return holder


## Shows the fruit stage that belongs to the season.
static func set_fruit_season(fruit: Node3D, season_id: String) -> void:
	var stage: String = {"spring": "blossom", "summer": "green", "autumn": "ripe"}.get(season_id, "")
	for child: Node in fruit.get_children():
		(child as Node3D).visible = String(child.name) == stage


## Stone colours by upgrade level: grey rubble, blue-grey ashlar, dark with gold trim.
static func _stone_for(level: int) -> Color:
	return [Color("#a39d8e"), Color("#8e9aa8"), Color("#6f7683")][clampi(level, 1, 3) - 1]


static func _trim_for(level: int) -> Color:
	return [Color("#8f8a7e"), Color("#78838f"), Color("#b8a064")][clampi(level, 1, 3) - 1]


static func _tower(st: SurfaceTool, w: float, d: float, level: int = 1) -> void:
	var stone: Color = _stone_for(level)
	var trim: Color = _trim_for(level)
	var radius: float = minf(w, d) * 0.38
	LowPoly.cylinder(st, Vector3.ZERO, radius * 1.08, 0.6, 10, stone.darkened(0.12))
	LowPoly.cylinder(st, Vector3(0, 0.6, 0), radius, 5.2, 10, stone, Transform3D.IDENTITY, radius * 0.9)
	LowPoly.cylinder(st, Vector3(0, 5.8, 0), radius * 1.18, 0.5, 10, trim)
	for i: int in range(8):
		var angle: float = float(i) * TAU / 8.0
		LowPoly.box(st, Vector3(cos(angle) * radius * 1.05, 6.6, sin(angle) * radius * 1.05), Vector3(0.45, 0.8, 0.45), stone)
	LowPoly.cone(st, Vector3(0, 6.3, 0), radius * 0.95, 1.5 + 0.4 * float(level - 1), 10, Color("#8a3b2b") if level < 3 else Color("#2f4a6a"))
	if level >= 2:
		LowPoly.box(st, Vector3(0, 2.4, 0), Vector3(radius * 2.15, 0.18, radius * 2.15), trim)
	if level >= 3:
		LowPoly.cylinder(st, Vector3(0, 7.7, 0), 0.04, 1.0, 4, Color("#6b4a2e"))
		LowPoly.box(st, Vector3(0.35, 8.4, 0), Vector3(0.7, 0.4, 0.04), Color("#c9a13a"))
	LowPoly.box(st, Vector3(0, 3.2, radius * 0.9), Vector3(0.22, 0.9, 0.12), Color("#1c1813"))
	LowPoly.box(st, Vector3(0, 0.9, radius * 0.95), Vector3(0.9, 1.6, 0.12), Color("#4a3524"))


## Upgraded watchtowers grow taller and gain stonework: level 2 a stone skirt,
## iron-grey bands and corner turrets; level 3 gold trim, taller turrets and a banner.
static func _upgrade_tower(holder: Node3D, model: Node3D, width: float, depth: float, level: int) -> void:
	var lift: float = 1.0 + 0.16 * float(level - 1)
	model.scale = Vector3(1.0 + 0.04 * float(level - 1), lift, 1.0 + 0.04 * float(level - 1))
	var st: SurfaceTool = LowPoly.begin()
	var stone: Color = _stone_for(level)
	var trim: Color = _trim_for(level)
	var half: float = minf(width, depth) * 0.5
	var height: float = 6.95 * lift
	# Stone skirt around the foot.
	LowPoly.box(st, Vector3(0, 0.45, 0), Vector3(half * 2.3, 0.9, half * 2.3), stone.darkened(0.1))
	LowPoly.box(st, Vector3(0, 0.95, 0), Vector3(half * 2.2, 0.16, half * 2.2), trim)
	# Banding at mid height.
	LowPoly.box(st, Vector3(0, height * 0.45, 0), Vector3(half * 1.72, 0.2, half * 1.72), trim)
	# Corner turrets with crenellated caps.
	var turret_height: float = 2.4 + 1.2 * float(level - 1)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var corner := Vector3(sx * half * 1.08, 0.0, sz * half * 1.08)
			LowPoly.cylinder(st, corner, 0.42, turret_height, 8, stone)
			LowPoly.cylinder(st, corner + Vector3(0, turret_height, 0), 0.5, 0.22, 8, trim)
			for i: int in range(4):
				var a: float = float(i) * TAU / 4.0 + PI * 0.25
				LowPoly.box(st, corner + Vector3(cos(a) * 0.38, turret_height + 0.4, sin(a) * 0.38), Vector3(0.2, 0.3, 0.2), stone)
	if level >= 3:
		LowPoly.box(st, Vector3(0, height * 0.7, 0), Vector3(half * 1.62, 0.16, half * 1.62), Color("#d4b25a"))
		LowPoly.cylinder(st, Vector3(0, height - 0.1, 0), 0.05, 2.2, 5, Color("#6b4a2e"))
		flag(Vector3(0.05, height + 1.7, 0), 1.0, 0.6, Color("#b8322a"))
	holder.add_child(mesh_instance(LowPoly.finish(st)))


static func _gate(st: SurfaceTool, w: float, d: float, level: int = 1, open: bool = false) -> void:
	var length: float = maxf(w, d)
	var thick: float = minf(w, d) * 0.9
	var timber := Color("#7a5a3a")
	var dark_wood := Color("#5a3d22")
	var iron := Color("#3b3f46")
	var stone: Color = Color("#8e9aa8")
	var span: float = length * 0.5
	# Built along X; the caller rotates it for north-south walls.
	if level <= 2:
		# Timber posts and a lintel; level 2 adds iron straps and a stronger frame.
		var post_h: float = 3.6 if level == 1 else 4.2
		for side: float in [-1.0, 1.0]:
			LowPoly.box(st, Vector3(side * span * 0.93, post_h * 0.5, 0), Vector3(0.7, post_h, thick * 0.8), timber)
			if level == 2:
				LowPoly.box(st, Vector3(side * span * 0.93, post_h * 0.5, 0), Vector3(0.78, 0.2, thick * 0.9), iron)
				LowPoly.box(st, Vector3(side * span * 0.93, post_h * 0.2, 0), Vector3(0.78, 0.2, thick * 0.9), iron)
				LowPoly.box(st, Vector3(side * span * 0.93, post_h * 0.8, 0), Vector3(0.78, 0.2, thick * 0.9), iron)
				for brace: float in [-1.0, 1.0]:
					var tilt := Transform3D(Basis(Vector3(0, 0, 1), brace * side * 0.7), Vector3(side * span * 0.7, post_h - 0.5, 0))
					LowPoly.box(st, Vector3.ZERO, Vector3(0.18, 1.1, thick * 0.5), dark_wood, tilt)
		LowPoly.box(st, Vector3(0, post_h + 0.1, 0), Vector3(span * 2.0, 0.5, thick * 0.9), dark_wood)
		LowPoly.box(st, Vector3(0, post_h + 0.5, 0), Vector3(span * 2.05, 0.2, thick), timber.lightened(0.05))
		LowPoly.box(st, Vector3(0, 0.03, 0), Vector3(span * 1.7, 0.06, thick), Color("#6f6556"))
		return
	# Levels 3 and 4: stone gatehouse with flanking towers.
	var tower_h: float = 5.2 if level == 3 else 6.4
	var tower_w: float = length * 0.24
	for side: float in [-1.0, 1.0]:
		LowPoly.box(st, Vector3(side * length * 0.38, tower_h * 0.5, 0), Vector3(tower_w, tower_h, thick * 1.05), stone)
		LowPoly.box(st, Vector3(side * length * 0.38, tower_h + 0.15, 0), Vector3(tower_w * 1.12, 0.3, thick * 1.15), stone.darkened(0.15))
		for k: int in range(3):
			LowPoly.box(st, Vector3(side * length * 0.38 + (float(k) - 1.0) * tower_w * 0.4, tower_h + 0.6, 0), Vector3(0.4, 0.55, thick * 1.1), stone)
		LowPoly.box(st, Vector3(side * length * 0.38, tower_h * 0.6, thick * 0.53), Vector3(0.18, 0.7, 0.1), Color("#1c1813"))
	LowPoly.box(st, Vector3(0, tower_h * 0.78, 0), Vector3(length * 0.62, tower_h * 0.44, thick), stone.lightened(0.04))
	LowPoly.box(st, Vector3(0, tower_h * 1.0 + 0.15, 0), Vector3(length * 0.66, 0.3, thick * 1.1), stone.darkened(0.15))
	for k: int in range(5):
		LowPoly.box(st, Vector3((float(k) - 2.0) * length * 0.13, tower_h + 0.6, 0), Vector3(0.45, 0.55, thick), stone)
	if level >= 4:
		# Fortified castle gate: gilded banding, banners and a portcullis.
		for side: float in [-1.0, 1.0]:
			LowPoly.box(st, Vector3(side * length * 0.38, tower_h * 0.45, 0), Vector3(tower_w * 1.06, 0.22, thick * 1.1), Color("#b8a064"))
			LowPoly.box(st, Vector3(side * length * 0.38, tower_h + 1.9, 0), Vector3(0.05, 2.2, 0.05), dark_wood)
			flag(Vector3(side * length * 0.38 + 0.03, tower_h + 2.3, 0), 0.8, 0.55, Color("#b8322a"))
	LowPoly.box(st, Vector3(0, 0.03, 0), Vector3(span, 0.06, thick), Color("#6f6556"))


## The two swinging leaves of a gate, as hinged pivots ("LeafL"/"LeafR"). Each pivot sits on its
## hinge post; rotating it about Y swings the leaf outward (`swing_gate_leaves`).
static func gate_leaves(w: float, d: float, level: int) -> Node3D:
	var length: float = maxf(w, d)
	var span: float = length * 0.5
	var holder := Node3D.new()
	holder.name = "GateLeaves"
	var dark_wood := Color("#5a3d22")
	var iron := Color("#3b3f46")
	var timber := Color("#7a5a3a")
	var hinge: float
	var leaf_h: float
	var colour: Color
	var bar_colour: Color
	var bars: int
	if _building_civ != "" and authored("arch/gate_%s_0" % _building_civ) != null:
		# The leaves of a hand-modelled gatehouse hang in its 4.8 m opening.
		hinge = 2.4
		leaf_h = 2.9
		colour = dark_wood if level <= 2 else iron
		bar_colour = iron
		bars = 3
	elif level <= 2:
		hinge = span * 0.85
		leaf_h = (3.6 if level == 1 else 4.2) - 0.7
		colour = timber if level == 1 else timber.darkened(0.1)
		bar_colour = dark_wood if level == 1 else iron
		bars = 2 if level == 1 else 4
	else:
		var tower_h: float = 5.2 if level == 3 else 6.4
		hinge = span * 0.475
		leaf_h = tower_h * 0.5
		colour = dark_wood if level == 3 else iron
		bar_colour = iron if level == 3 else Color("#25282d")
		bars = 3
	for side: float in [-1.0, 1.0]:
		var st: SurfaceTool = LowPoly.begin()
		var half: float = hinge * 0.5
		var centre_x: float = -side * half
		LowPoly.box(st, Vector3(centre_x, leaf_h * 0.5, 0), Vector3(hinge, leaf_h, 0.2), colour)
		for i: int in range(3):
			LowPoly.box(st, Vector3(centre_x + (float(i) - 1.0) * hinge * 0.3, leaf_h * 0.5, 0.0), Vector3(0.05, leaf_h, 0.24), dark_wood)
		for j: int in range(bars):
			var y: float = leaf_h * (float(j) + 1.0) / float(bars + 1)
			LowPoly.box(st, Vector3(centre_x, y, 0), Vector3(hinge, 0.14, 0.26), bar_colour)
		if level >= 4:
			LowPoly.box(st, Vector3(centre_x, leaf_h * 0.5, 0.15), Vector3(0.1, leaf_h * 0.96, 0.08), Color("#b8a064"))
		var pivot := Node3D.new()
		pivot.name = "LeafL" if side < 0.0 else "LeafR"
		pivot.position = Vector3(side * hinge, 0.0, 0.0)
		pivot.set_meta("side", side)
		pivot.add_child(mesh_instance(LowPoly.finish(st)))
		holder.add_child(pivot)
	return holder


## Opens (1) or closes (0) the leaves made by `gate_leaves`.
static func swing_gate_leaves(holder: Node3D, amount: float) -> void:
	for child: Node in holder.get_children():
		var pivot: Node3D = child as Node3D
		if pivot != null:
			pivot.rotation.y = float(pivot.get_meta("side", 1.0)) * clampf(amount, 0.0, 1.0) * PI * 0.5 * 0.94


## Which neighbouring cells carry a wall, gate or tower, as bits: 0 N, 1 E, 2 S, 3 W, 4 NE, 5 SE, 6 SW, 7 NW
## (north is -z). Set by the view before it builds a wall cell, so the cell draws arms towards them and the run is
## one continuous wall: corners, T and cross junctions and diagonals included.
static var _wall_links: int = 0
const WALL_DIRS: Array[Vector2] = [
	Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0),
	Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1),
]


static func set_wall_links(mask: int) -> void:
	_wall_links = mask


## The arms of this wall cell as unit directions: one per linked neighbour; an unlinked cell keeps an east-west stub.
static func _wall_arms() -> Array[Vector2]:
	var arms: Array[Vector2] = []
	var orthogonal: int = _wall_links & 15
	for i: int in range(8):
		if (_wall_links >> i) & 1 == 0:
			continue
		# A diagonal neighbour that is already reached through two orthogonal arms needs no diagonal arm.
		if i >= 4:
			var a: int = [0, 1, 1, 2, 2, 3, 3, 0][(i - 4) * 2]
			var b: int = [0, 1, 1, 2, 2, 3, 3, 0][(i - 4) * 2 + 1]
			if (orthogonal >> a) & 1 == 1 and (orthogonal >> b) & 1 == 1:
				continue
		arms.append(WALL_DIRS[i].normalized())
	if arms.is_empty():
		arms = [Vector2(1, 0), Vector2(-1, 0)]
	return arms


static func _wall_piece(st: SurfaceTool, w: float, d: float, level: int = 1) -> void:
	var arms: Array[Vector2] = _wall_arms()
	var half: float = w * 0.5
	var stone: Color = _stone_for(level)
	var trim: Color = _trim_for(level)
	if level <= 1:
		# Level 1: a timber palisade. Logs stand shoulder to shoulder along every arm, with a rail tying them.
		var wood: Color = Color("#7a5a3a")
		LowPoly.cylinder(st, Vector3.ZERO, 0.32, 3.05, 8, wood.darkened(0.1))
		LowPoly.cone(st, Vector3(0, 3.05, 0), 0.32, 0.6, 8, wood.lightened(0.1))
		for arm: Vector2 in arms:
			var length: float = half * (1.0 if absf(arm.x) < 0.01 or absf(arm.y) < 0.01 else 1.4142)
			var steps: int = int(ceil(length / 0.26))
			for k: int in range(1, steps + 1):
				var t: float = float(k) / float(steps) * length
				var at := Vector3(arm.x * t, 0.0, arm.y * t)
				var tall: float = 2.55 + 0.3 * float((k * 3 + int(arm.x * 5.0)) % 3)
				LowPoly.cylinder(st, at, 0.2, tall, 6, wood.darkened(0.05 * float(k % 2)))
				LowPoly.cone(st, at + Vector3(0, tall, 0), 0.2, 0.5, 6, wood.lightened(0.1))
			var yaw: float = atan2(arm.x, arm.y)
			var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO)
			LowPoly.box(st, Vector3(0, 1.0, length * 0.5), Vector3(0.14, 0.16, length), Color("#5a3d22"), xf)
			LowPoly.box(st, Vector3(0, 1.9, length * 0.5), Vector3(0.14, 0.14, length), Color("#5a3d22"), xf)
		return
	var height: float = 3.2 if level == 2 else 4.2
	var thick: float = 0.9 if level == 2 else 1.0
	var run: float = d * thick
	var civ_tint: Color = WALL_CIV_STONE.get(_building_civ, stone)
	stone = stone.lerp(civ_tint, 0.6)
	trim = trim.lerp(civ_tint.lightened(0.12), 0.5)
	# Hub: a pier where the arms meet, so corners and junctions close up.
	LowPoly.box(st, Vector3(0, 0.3, 0), Vector3(run * 1.02, 0.6, run * 1.02), stone.darkened(0.12))
	LowPoly.box(st, Vector3(0, height * 0.5, 0), Vector3(run * 0.92, height, run * 0.92), stone)
	LowPoly.box(st, Vector3(0, height + 0.15, 0), Vector3(run * 1.04, 0.25, run * 1.04), trim if level == 2 else stone.lightened(0.15))
	for arm: Vector2 in arms:
		var length: float = half * (1.0 if absf(arm.x) < 0.01 or absf(arm.y) < 0.01 else 1.4142)
		var yaw: float = atan2(arm.x, arm.y)
		var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO)
		var mid: float = length * 0.5
		LowPoly.box(st, Vector3(0, 0.3, mid), Vector3(run * 1.0, 0.6, length), stone.darkened(0.12), xf)
		LowPoly.box(st, Vector3(0, height * 0.5, mid), Vector3(run * 0.88, height, length), stone, xf)
		LowPoly.box(st, Vector3(0, height + 0.15, mid), Vector3(run * 1.0, 0.25, length), trim if level == 2 else stone.lightened(0.15), xf)
		_block_courses(st, xf, length, height, run, stone, int(arm.x * 7.0 + arm.y * 13.0) + level)
		# Crenels along the top.
		var merlons: int = 2 if length < 1.2 else 3
		for m: int in range(merlons):
			var z: float = (float(m) + 0.5) / float(merlons) * length
			LowPoly.box(st, Vector3(0, height + 0.55, z), Vector3(run * 0.9, 0.55, length / float(merlons) * 0.5), stone, xf)
		if level >= 3:
			LowPoly.box(st, Vector3(0, height * 0.55, mid), Vector3(run * 1.06, 0.14, length), stone.darkened(0.15), xf)
	if level >= 3:
		LowPoly.box(st, Vector3(0, height * 1.12, 0), Vector3(run * 1.2, 0.2, run * 1.2), Color("#d4b25a"))


const WALL_CIV_STONE: Dictionary = {"chinese": Color("#9a9c98"), "mongol": Color("#8a8072"), "turkish": Color("#cdbf9e"), "indian": Color("#b9775a")}


## Cut blocks laid in staggered courses on both faces of a wall arm, each a little proud of the core and slightly
## different in tone, so the wall reads as masonry rather than one flat slab. Built along the arm's local z.
static func _block_courses(st: SurfaceTool, xf: Transform3D, length: float, height: float, run: float, stone: Color, seed_value: int) -> void:
	var course: float = 0.44
	var courses: int = int(floor((height - 0.7) / course))
	var per: int = maxi(2, int(round(length / 0.55)))
	var block: float = length / float(per)
	for c: int in range(courses):
		var z_off: float = 0.5 * block if c % 2 == 1 else 0.0
		for i: int in range(per + (1 if c % 2 == 1 else 0)):
			var z0: float = maxf(0.0, float(i) * block - z_off)
			var z1: float = minf(length, float(i + 1) * block - z_off)
			if z1 - z0 < 0.08:
				continue
			var tone: float = float((seed_value + c * 5 + i * 3) % 7) / 7.0
			var colour: Color = stone.darkened(0.05 + tone * 0.12) if tone > 0.3 else stone.lightened(0.04)
			for side: float in [-1.0, 1.0]:
				LowPoly.box(st, Vector3(side * run * 0.445, 0.7 + (float(c) + 0.5) * course, (z0 + z1) * 0.5), Vector3(0.07, course * 0.88, (z1 - z0) * 0.94), colour, xf)


static func _smoke(w: float, d: float, id: String) -> Node3D:
	var holder := Node3D.new()
	holder.name = "Smoke"
	var puff_mesh := SphereMesh.new()
	puff_mesh.radius = 0.28
	puff_mesh.height = 0.56
	puff_mesh.radial_segments = 8
	puff_mesh.rings = 4
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.85, 0.85, 0.85, 0.55)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i: int in range(4):
		var puff := MeshInstance3D.new()
		puff.mesh = puff_mesh
		puff.material_override = material.duplicate()
		holder.add_child(puff)
	var base_y: float = 3.0
	var base_x: float = w * 0.28
	match id:
		"mill":
			base_y = 4.6
			base_x = 0.0
		"quarry", "iron_mine", "gold_mine":
			base_y = 0.8
			base_x = 0.0
		"market":
			base_y = 2.4
			base_x = 0.0
	holder.position = Vector3(base_x, base_y, 0)
	holder.visible = false
	return holder


## Rising puffs; phase advances with time.
static func animate_smoke(smoke: Node3D, time_value: float, dusty: bool, strength: float = 1.0, lean: Vector2 = Vector2.ZERO) -> void:
	var count: int = smoke.get_child_count()
	for i: int in range(count):
		var puff: MeshInstance3D = smoke.get_child(i) as MeshInstance3D
		var t: float = fposmod(time_value * 0.35 + float(i) / float(count), 1.0)
		var rise: float = t * (0.9 if dusty else 2.2)
		puff.position = Vector3(sin(float(i) * 2.0 + time_value) * 0.15 * t + lean.x * t * t * 3.2, rise, lean.y * t * t * 3.2)
		puff.scale = Vector3.ONE * (0.5 + t * (1.0 if dusty else 1.6)) * clampf(strength, 0.4, 1.3)
		var material: StandardMaterial3D = puff.material_override as StandardMaterial3D
		if material != null:
			material.albedo_color.a = (1.0 - t) * 0.5 * clampf(strength, 0.3, 1.3)


## What a cut-away house shows: four beds with blankets, a table and stools, a hearth with a glow.
static func house_interior() -> Node3D:
	var holder := Node3D.new()
	holder.name = "HouseInterior"
	var st: SurfaceTool = LowPoly.begin()
	LowPoly.box(st, Vector3(0, 0.03, 0), Vector3(3.3, 0.06, 3.3), Color("#8a6a42"))  # plank floor
	var blankets: Array[Color] = [Color("#9a3f2c"), Color("#2c4f9a"), Color("#4f7a3a"), Color("#c9a24a")]
	for k: int in range(4):
		var x: float = -1.2 + float(k) * 0.8
		LowPoly.box(st, Vector3(x, 0.17, -0.6), Vector3(0.66, 0.22, 2.4), Color("#5a3d22"))
		LowPoly.box(st, Vector3(x, 0.32, -0.55), Vector3(0.58, 0.1, 2.25), Color("#e6dcc0"))
		LowPoly.box(st, Vector3(x, 0.38, 0.2), Vector3(0.6, 0.1, 1.0), blankets[k])
		LowPoly.box(st, Vector3(x, 0.4, -1.55), Vector3(0.44, 0.12, 0.26), Color("#f1ede0"))
	LowPoly.box(st, Vector3(0.0, 0.55, 1.05), Vector3(1.1, 0.08, 0.6), Color("#7a5430"))
	for lx: float in [-0.45, 0.45]:
		for lz: float in [0.8, 1.3]:
			LowPoly.box(st, Vector3(lx, 0.26, lz), Vector3(0.07, 0.52, 0.07), Color("#5a3d22"))
	for sx: float in [-0.9, 0.9]:
		LowPoly.cylinder(st, Vector3(sx, 0.0, 1.05), 0.17, 0.32, 6, Color("#7a5430"))
	LowPoly.box(st, Vector3(1.45, 0.45, 0.2), Vector3(0.3, 0.9, 0.9), Color("#8d8a84"))  # hearth
	LowPoly.box(st, Vector3(1.28, 0.4, 0.2), Vector3(0.1, 0.4, 0.6), Color("#1c1813"))
	holder.add_child(mesh_instance(LowPoly.finish(st)))
	var glow := OmniLight3D.new()
	glow.light_color = Color("#ffa24a")
	glow.omni_range = 5.0
	glow.light_energy = 1.4
	glow.position = Vector3(1.1, 0.6, 0.2)
	holder.add_child(glow)
	var flame_mesh := BoxMesh.new()
	flame_mesh.size = Vector3(0.12, 0.2, 0.3)
	var flame := MeshInstance3D.new()
	flame.mesh = flame_mesh
	var flame_material := StandardMaterial3D.new()
	flame_material.albedo_color = Color("#ffb347")
	flame_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame.material_override = flame_material
	flame.position = Vector3(1.28, 0.32, 0.2)
	holder.add_child(flame)
	return holder


## The settlement fire pit: ring of stones, crossed logs, a flame cone and a light.
static func fire_pit() -> Node3D:
	var holder := Node3D.new()
	holder.name = "FirePit"
	var st: SurfaceTool = LowPoly.begin()
	for k: int in range(10):
		var angle: float = float(k) / 10.0 * TAU
		LowPoly.box(st, Vector3(cos(angle) * 1.05, 0.14, sin(angle) * 1.05), Vector3(0.42, 0.28, 0.34), Color("#8d8a84").darkened(0.05 * float(k % 3)), Transform3D(Basis(Vector3.UP, -angle), Vector3.ZERO))
	LowPoly.cylinder(st, Vector3(0, 0.02, 0), 0.9, 0.08, 10, Color("#2a2420"))
	for k: int in range(3):
		var rotation := Basis(Vector3.UP, float(k) / 3.0 * PI)
		LowPoly.box(st, Vector3(0, 0.2, 0), Vector3(1.3, 0.16, 0.16), Color("#5a3d22"), Transform3D(rotation, Vector3.ZERO))
	# Four log benches where the sitting places are (DailyLifeSystem.slot_position).
	for k: int in range(4):
		var bench_angle: float = TAU * float(k) / 4.0 + 0.78
		var at := Vector3(cos(bench_angle) * 3.4, 0.0, sin(bench_angle) * 3.4)
		var turn := Basis(Vector3.UP, -bench_angle + PI * 0.5)
		var about := Transform3D(turn, at - turn * at)
		LowPoly.box(st, at + Vector3(0, 0.22, 0), Vector3(1.5, 0.44, 0.46), Color("#7a5430"), about)
		LowPoly.box(st, at + Vector3(0, 0.22, 0), Vector3(1.56, 0.1, 0.5), Color("#8d6538"), about)
	holder.add_child(mesh_instance(LowPoly.finish(st)))
	var flame_material := StandardMaterial3D.new()
	flame_material.albedo_color = Color("#ffb347")
	flame_material.emission_enabled = true
	flame_material.emission = Color("#ff8a1f")
	flame_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var flame_mesh := CylinderMesh.new()
	flame_mesh.top_radius = 0.0
	flame_mesh.bottom_radius = 0.38
	flame_mesh.height = 0.9
	flame_mesh.radial_segments = 6
	var flame := MeshInstance3D.new()
	flame.name = "Flame"
	flame.mesh = flame_mesh
	flame.material_override = flame_material
	flame.position = Vector3(0, 0.62, 0)
	holder.add_child(flame)
	var light := OmniLight3D.new()
	light.name = "Light"
	light.light_color = Color("#ffa24a")
	light.omni_range = 11.0
	light.position = Vector3(0, 1.2, 0)
	light.shadow_enabled = false
	holder.add_child(light)
	var smoke: Node3D = _smoke(1.0, 1.0, "fire_pit")
	smoke.position = Vector3(0, 1.0, 0)
	smoke.visible = true
	holder.add_child(smoke)
	return holder


static func animate_fire_pit(pit: Node3D, time_value: float, night: float) -> void:
	var flicker: float = 0.85 + 0.15 * sin(time_value * 13.0) * sin(time_value * 7.3 + 1.0)
	var flame: Node3D = pit.get_node("Flame") as Node3D
	flame.scale = Vector3(1.0 + 0.12 * sin(time_value * 11.0), flicker * 1.1, 1.0 + 0.12 * cos(time_value * 9.0))
	(pit.get_node("Light") as OmniLight3D).light_energy = (0.8 + 1.8 * night) * flicker
	animate_smoke(pit.get_node("Smoke") as Node3D, time_value, false, 0.5 + 0.4 * night, Vector2(0.15, 0.0))


## A paddle wheel that turns about its x axis (rotate the returned node's rotation.x).
static func water_wheel() -> Node3D:
	var holder := Node3D.new()
	holder.name = "WaterWheel"
	var st: SurfaceTool = LowPoly.begin()
	var radius: float = 1.25
	LowPoly.cylinder(st, Vector3.ZERO, 0.14, 0.9, 6, Color("#4f3a22"), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO))
	for k: int in range(10):
		var angle: float = float(k) / 10.0 * TAU
		var spoke := Basis(Vector3.RIGHT, angle)
		for side: float in [-0.38, 0.38]:
			LowPoly.box(st, Vector3(side, radius * 0.5, 0), Vector3(0.07, radius, 0.09), Color("#6e5233"), Transform3D(spoke, Vector3.ZERO))
		LowPoly.box(st, Vector3(0, radius, 0), Vector3(0.85, 0.12, 0.34), Color("#8a6b44"), Transform3D(spoke, Vector3.ZERO))
	holder.add_child(mesh_instance(LowPoly.finish(st)))
	return holder


## Building-site extras that grow with `progress`: a stone footing, then stacks of timber
## and cut stone beside it that shrink as the walls go up.
static func site_materials(cells: Vector2i, progress: float) -> Node3D:
	var w: float = float(cells.x) * CELL
	var d: float = float(cells.y) * CELL
	var holder := Node3D.new()
	holder.name = "SiteMaterials"
	var st: SurfaceTool = LowPoly.begin()
	LowPoly.box(st, Vector3(0, 0.07, 0), Vector3(w * 1.02, 0.14, d * 1.02), Color("#8d887c"))
	var left: float = clampf(1.0 - progress, 0.0, 1.0)
	var logs: int = 1 + int(round(left * 4.0))
	for i: int in range(logs):
		LowPoly.cylinder(st, Vector3(w * 0.5 + 0.35, 0.14 + float(i % 2) * 0.22, -d * 0.3 + float(i) * 0.16), 0.1, 1.0, 6, Color("#8a6238"), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO))
	var blocks: int = 1 + int(round(left * 5.0))
	for i: int in range(blocks):
		LowPoly.box(st, Vector3(-w * 0.5 - 0.4, 0.14 + float(i / 3) * 0.26, d * 0.2 - float(i % 3) * 0.34), Vector3(0.5, 0.26, 0.3), Color("#a8a396"))
	holder.add_child(mesh_instance(LowPoly.finish(st)))
	return holder


static func scaffold(cells: Vector2i) -> Node3D:
	var w: float = float(cells.x) * CELL
	var d: float = float(cells.y) * CELL
	var holder := Node3D.new()
	holder.name = "Scaffold"
	var st: SurfaceTool = LowPoly.begin()
	var h: float = 3.2
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			LowPoly.box(st, Vector3(sx * w * 0.5, h * 0.5, sz * d * 0.5), Vector3(0.12, h, 0.12), Color("#9a7a4a"))
	for y: float in [1.0, 2.2, 3.2]:
		LowPoly.box(st, Vector3(0, y, -d * 0.5), Vector3(w, 0.08, 0.08), Color("#8a6a3a"))
		LowPoly.box(st, Vector3(0, y, d * 0.5), Vector3(w, 0.08, 0.08), Color("#8a6a3a"))
		LowPoly.box(st, Vector3(-w * 0.5, y, 0), Vector3(0.08, 0.08, d), Color("#8a6a3a"))
		LowPoly.box(st, Vector3(w * 0.5, y, 0), Vector3(0.08, 0.08, d), Color("#8a6a3a"))
	holder.add_child(mesh_instance(LowPoly.finish(st)))
	return holder
