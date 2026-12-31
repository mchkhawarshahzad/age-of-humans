class_name ArchitectureKit
extends RefCounted

## Civilization architecture, built from primitives. Every civilization has its own shape language
## (not a recolour): Aldmere frames timber under steep thatch, Skarhold raises long turf-roofed halls
## with dragon-head gables, Sahrabad builds flat-roofed sandstone with domes and minarets, Valmont
## buttressed stone under slate hips with turrets and spires. The stage (0..4, from the age or a rival's
## day count) adds storeys, stone footings, pillars, ornament and finally a landmark.

## Which buildings get a whole civilization-specific shell; the rest keep their working model and
## receive the civilization's trim and signature (`dress`).
const FORMS: Dictionary = {
	"house": "dwelling", "storage": "store", "granary": "store", "warehouse": "store",
	"market": "market", "trading_post": "market", "merchant_house": "market", "tavern": "market",
	"barracks": "barracks", "archery_range": "barracks", "stable": "barracks", "armory": "barracks",
	"siege_workshop": "hall", "smithy": "hall", "bakery": "hall", "mill": "hall", "woodcutter": "hall",
	"quarry": "hall", "iron_mine": "hall", "gold_mine": "hall", "fishing_hut": "hall",
	"hunting_lodge": "hall", "shipyard": "hall", "dock": "hall",
	"chapel": "chapel", "tech_center": "research", "keep": "keep", "tower": "tower", "guard_post": "tower",
	"wall": "wall",
}


## Buildings whose working model (crops, animals, fruit, swinging gate leaves) stays, with the
## civilization's own structures added to it: a farmhouse, a fence in its style, a shed, a gatehouse.
const ANNEXES: Array[String] = ["farm", "orchard", "pasture", "sheep_pen", "gate"]


static func has_annex(definition_id: String) -> bool:
	return ANNEXES.has(definition_id)


## The civilization's part of a farm, orchard, pasture, pen or gate. For a gate it is the whole gatehouse
## (the caller drops the plain posts and keeps the leaves); for the others it is added around the fields.
static func annex(definition_id: String, cells: Vector2i, civ: String, stage: int) -> Node3D:
	var w: float = float(cells.x) * 2.0
	var d: float = float(cells.y) * 2.0
	stage = clampi(stage, 0, Civilizations.STAGES - 1)
	var p := Pal.new(civ, stage)
	var st: SurfaceTool = LowPoly.begin()
	if definition_id == "gate":
		_gate(st, p, w, d)
	else:
		_fence(st, p, w, d)
		# A farmhouse (farm) or a shed (the rest) in the back corner, in the civilization's style.
		var corner := Vector3(-w * 0.5 + 1.1, 0.0, -d * 0.5 + 1.1)
		var scale: float = 0.42 if definition_id == "farm" else 0.3
		var house := LowPoly.begin()
		if definition_id == "farm":
			_dwelling(house, p, w * scale * 2.0, d * scale * 2.0)
		else:
			_store(house, p, w * scale * 2.0, d * scale * 2.0)
		var holder := MeshInstance3D.new()
		holder.mesh = LowPoly.finish(house)
		holder.position = corner
		var node := Node3D.new()
		node.name = "Annex_%s" % definition_id
		node.add_child(holder)
		node.add_child(Models3D.mesh_instance(LowPoly.finish(st)))
		node.set_meta("civilization", civ)
		node.set_meta("stage", stage)
		return node
	var gate_node := Node3D.new()
	gate_node.name = "AnnexGate"
	gate_node.add_child(Models3D.mesh_instance(LowPoly.finish(st)))
	gate_node.set_meta("civilization", civ)
	gate_node.set_meta("stage", stage)
	return gate_node


## A boundary in the civilization's own idiom: rail fence, sharpened stakes, low arched mud wall, dry-stone wall.
static func _fence(st: SurfaceTool, p: Pal, w: float, d: float) -> void:
	var edges: Array = [
		[Vector3(-w * 0.5, 0, d * 0.5), Vector3(w * 0.5, 0, d * 0.5)],
		[Vector3(-w * 0.5, 0, -d * 0.5), Vector3(w * 0.5, 0, -d * 0.5)],
		[Vector3(-w * 0.5, 0, -d * 0.5), Vector3(-w * 0.5, 0, d * 0.5)],
		[Vector3(w * 0.5, 0, -d * 0.5), Vector3(w * 0.5, 0, d * 0.5)],
	]
	for edge: Array in edges:
		var a: Vector3 = edge[0]
		var b: Vector3 = edge[1]
		var length: float = a.distance_to(b)
		var count: int = maxi(2, int(length / 0.9))
		var yaw: float = atan2(b.x - a.x, b.z - a.z) - PI * 0.5
		var along := Transform3D(Basis(Vector3.UP, yaw), (a + b) * 0.5)
		match p.civ:
			"aldmere":
				for i: int in range(count + 1):
					LowPoly.cylinder(st, a.lerp(b, float(i) / float(count)), 0.07, 0.8, 5, p.beam)
				LowPoly.box(st, Vector3.ZERO + Vector3(0, 0.6, 0), Vector3(length, 0.07, 0.06), p.beam.lightened(0.15), along)
				LowPoly.box(st, Vector3(0, 0.35, 0), Vector3(length, 0.07, 0.06), p.beam.lightened(0.15), along)
			"skarhold":
				for i: int in range(count * 2 + 1):
					var at: Vector3 = a.lerp(b, float(i) / float(count * 2))
					LowPoly.cylinder(st, at, 0.07, 0.95, 5, p.beam.lightened(0.1), Transform3D.IDENTITY, 0.03)
			"sahrabad":
				LowPoly.box(st, Vector3(0, 0.3, 0), Vector3(length, 0.6, 0.3), p.wall, along)
				for i: int in range(count):
					LowPoly.box(st, Vector3(((float(i) + 0.5) / float(count) - 0.5) * length, 0.68, 0), Vector3(length / float(count) * 0.5, 0.16, 0.3), p.wall.lightened(0.06), along)
			_:
				LowPoly.box(st, Vector3(0, 0.38, 0), Vector3(length, 0.76, 0.34), p.stone, along)
				LowPoly.box(st, Vector3(0, 0.8, 0), Vector3(length, 0.1, 0.4), p.stone.darkened(0.1), along)


static func has_shell(definition_id: String) -> bool:
	return FORMS.has(definition_id)


static func form_of(definition_id: String) -> String:
	return String(FORMS.get(definition_id, ""))


## The full model for `definition_id` in a civilization at a stage, or null when it only gets `dress`.
static func build(definition_id: String, cells: Vector2i, civ: String, stage: int) -> Node3D:
	var form: String = form_of(definition_id)
	if form == "":
		return null
	var w: float = float(cells.x) * 2.0
	var d: float = float(cells.y) * 2.0
	stage = clampi(stage, 0, Civilizations.STAGES - 1)
	var st: SurfaceTool = LowPoly.begin()
	var p := Pal.new(civ, stage)
	match form:
		"dwelling":
			_dwelling(st, p, w, d)
		"store":
			_store(st, p, w, d)
		"market":
			_market(st, p, w, d, definition_id)
		"barracks":
			_barracks(st, p, w, d, definition_id)
		"hall":
			_hall(st, p, w, d, definition_id)
		"chapel":
			_chapel(st, p, w, d)
		"research":
			_research(st, p, w, d)
		"keep":
			_keep(st, p, w, d)
		"tower":
			_tower(st, p, w, d, definition_id == "guard_post")
		"wall":
			_wall(st, p, w, d)
		"gate":
			_gate(st, p, w, d)
	var root := Node3D.new()
	root.name = "Civ_%s_%d_%s" % [civ, stage, definition_id]
	root.add_child(Models3D.mesh_instance(LowPoly.finish(st)))
	root.set_meta("civilization", civ)
	root.set_meta("stage", stage)
	return root


## Adds the civilization's signature to a building that keeps its own model: a trimmed doorway banner
## in the civilization's accent colour, a stage-grown finial and corner posts in its material.
static func dress(root: Node3D, definition_id: String, cells: Vector2i, civ: String, stage: int) -> void:
	var w: float = float(cells.x) * 2.0
	var d: float = float(cells.y) * 2.0
	var p := Pal.new(civ, clampi(stage, 0, Civilizations.STAGES - 1))
	var st: SurfaceTool = LowPoly.begin()
	# Corner posts in the civilization's own material.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var at := Vector3(sx * w * 0.5, 0.0, sz * d * 0.5)
			match civ:
				"sahrabad":
					LowPoly.cylinder(st, at, 0.2, 1.5 + 0.2 * float(p.stage), 8, p.wall.lightened(0.08))
					LowPoly.sphere(st, at + Vector3(0, 1.6 + 0.2 * float(p.stage), 0), 0.22, p.accent, Vector3(1, 1.2, 1), 3, 6)
				"skarhold":
					LowPoly.cylinder(st, at, 0.14, 1.9, 6, p.beam, Transform3D.IDENTITY, 0.08)
					LowPoly.cone(st, at + Vector3(0, 1.9, 0), 0.14, 0.4, 6, p.accent)
				"valmont":
					LowPoly.box(st, at + Vector3(0, 0.7, 0), Vector3(0.42, 1.4, 0.42), p.stone)
					LowPoly.cone(st, at + Vector3(0, 1.4, 0), 0.3, 0.6, 4, p.roof, Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3.ZERO))
				_:
					LowPoly.box(st, at + Vector3(0, 0.8, 0), Vector3(0.2, 1.6, 0.2), p.beam)
	# A pennant on a pole at the front.
	var pole := Vector3(0, 0, d * 0.5 + 0.35)
	LowPoly.cylinder(st, pole, 0.05, 2.6 + 0.2 * float(p.stage), 5, p.beam)
	LowPoly.box(st, pole + Vector3(0.28, 2.3 + 0.2 * float(p.stage), 0), Vector3(0.55, 0.32, 0.04), p.accent)
	root.add_child(Models3D.mesh_instance(LowPoly.finish(st)))


# --- palette ---------------------------------------------------------------------------------

class Pal:
	var civ: String
	var stage: int
	var wall: Color
	var beam: Color
	var roof: Color
	var stone: Color
	var accent: Color
	var glass: Color = Color("#3c4a5c")
	var door: Color = Color("#3b2a1c")

	func _init(civilization: String, st: int) -> void:
		civ = civilization
		stage = st
		wall = Civilizations.color(civ, "wall")
		beam = Civilizations.color(civ, "beam")
		roof = Civilizations.color(civ, "roof")
		stone = Civilizations.color(civ, "stone")
		accent = Civilizations.color(civ, "accent")
		# Early stages are rougher and darker; later ones cleaner and richer.
		var polish: float = float(st) / 4.0
		wall = wall.darkened(0.14 * (1.0 - polish))
		roof = roof.darkened(0.05 * (1.0 - polish))
		if civ == "aldmere" and st >= 2:
			roof = Color("#b4583c")  # thatch gives way to clay tile
		elif civ == "skarhold" and st >= 3:
			roof = Color("#5b4636")  # turf gives way to shingle
		elif civ == "valmont" and st >= 3:
			roof = roof.lightened(0.05)
		# In the game's lighting the grain shader reads darker than a flat preview: lift every material.
		wall = _lift(wall)
		beam = _lift(beam, 1.2)
		roof = _lift(roof)
		stone = _lift(stone)
		accent = _lift(accent, 1.15)
		_tag_materials()

	## Every palette colour carries the material it is made of (the alpha channel picks the atlas cell), so the
	## walls read as plaster, planks or ashlar, the roofs as thatch, turf, clay or slate, and so on.
	func _tag_materials() -> void:
		var wall_surface: int = LowPoly.PLASTER
		var roof_surface: int = LowPoly.SHINGLE
		match civ:
			"aldmere":
				wall_surface = LowPoly.PLASTER
				roof_surface = LowPoly.THATCH if stage < 2 else LowPoly.TILE
			"skarhold":
				wall_surface = LowPoly.PLANKS
				roof_surface = LowPoly.SOIL if stage < 3 else LowPoly.SHINGLE
			"sahrabad":
				wall_surface = LowPoly.PLASTER
				roof_surface = LowPoly.TILE
			"valmont":
				wall_surface = LowPoly.STONE
				roof_surface = LowPoly.SHINGLE
		wall = LowPoly.tag(wall, wall_surface)
		beam = LowPoly.tag(beam, LowPoly.TIMBER)
		roof = LowPoly.tag(roof, roof_surface)
		stone = LowPoly.tag(stone, LowPoly.STONE)
		door = LowPoly.tag(door, LowPoly.PLANKS)

	static func _lift(c: Color, amount: float = 1.45) -> Color:
		return Color(minf(1.0, c.r * amount), minf(1.0, c.g * amount), minf(1.0, c.b * amount), c.a)


# --- shared pieces ---------------------------------------------------------------------------

static func _door(st: SurfaceTool, p: Pal, x: float, z: float, width: float, height: float) -> void:
	match p.civ:
		"sahrabad":
			# Horseshoe arch: dark opening topped by a half disc.
			LowPoly.box(st, Vector3(x, height * 0.4, z), Vector3(width, height * 0.8, 0.1), p.door)
			LowPoly.cylinder(st, Vector3(x, height * 0.8, z), width * 0.5, 0.1, 10, p.door, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, 0.05)))
			LowPoly.box(st, Vector3(x, height * 0.4, z + 0.03), Vector3(width + 0.24, height * 0.84, 0.05), p.accent)
		"valmont":
			# Pointed arch.
			LowPoly.box(st, Vector3(x, height * 0.4, z), Vector3(width, height * 0.8, 0.1), p.door)
			LowPoly.cone(st, Vector3(x, height * 0.8, z), width * 0.5, height * 0.38, 4, p.door, Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, PI * 0.25), Vector3(0, 0, 0.04)))
			LowPoly.box(st, Vector3(x - width * 0.6, height * 0.45, z + 0.02), Vector3(0.14, height * 0.9, 0.1), p.stone)
			LowPoly.box(st, Vector3(x + width * 0.6, height * 0.45, z + 0.02), Vector3(0.14, height * 0.9, 0.1), p.stone)
		"skarhold":
			LowPoly.box(st, Vector3(x, height * 0.45, z), Vector3(width, height * 0.9, 0.1), p.door)
			LowPoly.cylinder(st, Vector3(x - width * 0.6, 0, z + 0.06), 0.09, height * 1.1, 6, p.accent.darkened(0.3))
			LowPoly.cylinder(st, Vector3(x + width * 0.6, 0, z + 0.06), 0.09, height * 1.1, 6, p.accent.darkened(0.3))
		_:
			LowPoly.box(st, Vector3(x, height * 0.45, z), Vector3(width, height * 0.9, 0.1), p.door)
			LowPoly.box(st, Vector3(x, height * 0.95, z + 0.01), Vector3(width + 0.3, 0.12, 0.12), p.beam)


static func _window(st: SurfaceTool, p: Pal, x: float, y: float, z: float, side: float = 0.0) -> void:
	var xf: Transform3D = Transform3D(Basis(Vector3.UP, side), Vector3.ZERO)
	var at: Vector3 = Vector3(x, y, z)
	match p.civ:
		"valmont":
			LowPoly.box(st, at, Vector3(0.26, 0.7, 0.08), p.glass, xf)
		"sahrabad":
			LowPoly.box(st, at, Vector3(0.34, 0.46, 0.08), p.glass.darkened(0.2), xf)
		"skarhold":
			LowPoly.box(st, at, Vector3(0.22, 0.22, 0.08), p.glass.darkened(0.3), xf)
		_:
			LowPoly.box(st, at, Vector3(0.4, 0.4, 0.08), p.glass, xf)
			LowPoly.box(st, at, Vector3(0.5, 0.06, 0.1), p.beam, xf)


## Front windows spaced along a wall of width `w` at height `y`.
static func _front_windows(st: SurfaceTool, p: Pal, w: float, z: float, y: float, count: int, skip_centre: bool = true) -> void:
	for i: int in range(count):
		var x: float = -w * 0.5 + (float(i) + 0.5) * w / float(count)
		if skip_centre and absf(x) < w * 0.12:
			continue
		_window(st, p, x, y, z)


static func _footing(st: SurfaceTool, p: Pal, w: float, d: float, height: float) -> void:
	LowPoly.box(st, Vector3(0, height * 0.5, 0), Vector3(w + 0.1, height, d + 0.1), p.stone)


# --- dwellings ---------------------------------------------------------------------------------

static func _dwelling(st: SurfaceTool, p: Pal, w: float, d: float) -> void:
	var bw: float = w * 0.82
	var bd: float = d * 0.82
	var s: int = p.stage
	match p.civ:
		"aldmere":
			# Wattle hut -> cottage -> jettied half-timber house -> manor with a chimney.
			var wall_h: float = 1.25 + 0.2 * float(mini(s, 2))
			_footing(st, p, bw, bd, 0.2 + 0.1 * float(s))
			LowPoly.box(st, Vector3(0, 0.2 + wall_h * 0.5, 0), Vector3(bw, wall_h, bd), p.wall)
			# Timber frame: posts and a cross brace on the front and sides.
			for sx: float in [-1.0, -0.33, 0.33, 1.0]:
				LowPoly.box(st, Vector3(sx * bw * 0.5, 0.2 + wall_h * 0.5, bd * 0.5 + 0.03), Vector3(0.12, wall_h, 0.08), p.beam)
			LowPoly.box(st, Vector3(0, 0.2 + wall_h, bd * 0.5 + 0.03), Vector3(bw, 0.12, 0.08), p.beam)
			if s >= 1:
				LowPoly.box(st, Vector3(-bw * 0.25, 0.2 + wall_h * 0.5, bd * 0.5 + 0.04), Vector3(0.1, wall_h * 1.15, 0.06), p.beam, Transform3D(Basis(Vector3(0, 0, 1), 0.7), Vector3.ZERO))
			var top: float = 0.2 + wall_h
			if s >= 2:
				# Overhanging upper floor.
				LowPoly.box(st, Vector3(0, top + 0.55, 0), Vector3(bw + 0.4, 1.1, bd + 0.4), p.wall.lightened(0.04))
				LowPoly.box(st, Vector3(0, top + 0.05, 0), Vector3(bw + 0.46, 0.14, bd + 0.46), p.beam)
				for sx: float in [-0.35, 0.0, 0.35]:
					_window(st, p, sx * bw, top + 0.6, (bd + 0.4) * 0.5 + 0.02)
				top += 1.1
			var overhang: float = 0.18 + 0.08 * float(mini(s, 2))
			LowPoly.gable(st, Vector3(0, top, 0), Vector3(bw + overhang * 2.0, 1.5 + 0.3 * float(s), bd + overhang * 2.0), p.roof)
			if s >= 3:
				LowPoly.gable(st, Vector3(0, top + 0.4, 0), Vector3(bd * 0.6, 0.9, bd + 0.6), p.roof.darkened(0.05))
				LowPoly.box(st, Vector3(bw * 0.3, top + 1.0, -bd * 0.2), Vector3(0.4, 1.4, 0.4), p.stone)
			elif s >= 1:
				LowPoly.box(st, Vector3(-bw * 0.28, top + 0.9, 0), Vector3(0.35, 0.9, 0.35), p.stone)
			_door(st, p, 0.0, bd * 0.5 + 0.02, 0.5, 1.1)
			if s <= 1:
				_front_windows(st, p, bw, bd * 0.5 + 0.03, 0.2 + wall_h * 0.6, 2)
		"skarhold":
			# A long low hall: the ridge runs the long way, the roof curves down in steps and each gable
			# ends in crossed dragon-head finials. Stone footing and a porch appear with the stages.
			var long_x: bool = w >= d
			var lw: float = (w if long_x else d) * 0.92
			var sw: float = (d if long_x else w) * 0.66
			var rot := Transform3D(Basis(Vector3.UP, 0.0 if long_x else PI * 0.5), Vector3.ZERO)
			var h: float = 1.2 + 0.15 * float(mini(s, 3))
			LowPoly.box(st, Vector3(0, 0.1 + h * 0.5, 0), Vector3(lw, h, sw), p.wall, rot)
			if s >= 2:
				LowPoly.box(st, Vector3(0, 0.12, 0), Vector3(lw + 0.14, 0.24, sw + 0.14), p.stone, rot)
			# Stepped, bowed roof (three layers read as a curve).
			for layer: int in range(3):
				var shrink: float = float(layer) * 0.22
				var lift: float = 0.1 + h + float(layer) * 0.34
				LowPoly.gable(st, Vector3(0, lift, 0), Vector3(lw + 0.5 - shrink * lw * 0.3, 0.55 - float(layer) * 0.08, sw + 0.6 - float(layer) * 0.36), p.roof.darkened(float(layer) * 0.04), rot)
			# Dragon-head finials at both gable ends.
			for end: float in [-1.0, 1.0]:
				for lean: float in [-0.5, 0.5]:
					var tip := Vector3(end * (lw * 0.5 + 0.22), 0.1 + h + 1.05, 0)
					var basis := Basis(Vector3(0, 0, 1), lean * end)
					LowPoly.box(st, Vector3.ZERO, Vector3(0.1, 0.8, 0.1), p.accent.darkened(0.2), Transform3D(rot.basis * basis, rot * tip))
					LowPoly.cone(st, rot * (tip + Vector3(end * -0.0, 0.35, 0.0)), 0.1, 0.22, 4, p.accent, Transform3D(rot.basis, Vector3.ZERO))
			# Door in the long wall with carved posts.
			var door_pos: Vector3 = rot * Vector3(0, 0, sw * 0.5 + 0.02)
			if long_x:
				_door(st, p, door_pos.x, door_pos.z, 0.55, 1.0)
			else:
				_door_side(st, p, door_pos, 0.55, 1.0)
			if s >= 3:
				LowPoly.cylinder(st, rot * Vector3(lw * 0.36, 0, sw * 0.5 + 0.2), 0.08, h + 0.2, 6, p.beam)
				LowPoly.cylinder(st, rot * Vector3(-lw * 0.36, 0, sw * 0.5 + 0.2), 0.08, h + 0.2, 6, p.beam)
		"sahrabad":
			# Square sandstone block, flat parapet roof, a dome from the second stage, arched door.
			var h2: float = 1.5 + 0.25 * float(mini(s, 3))
			LowPoly.box(st, Vector3(0, h2 * 0.5, 0), Vector3(bw, h2, bd), p.wall)
			LowPoly.box(st, Vector3(0, h2 + 0.1, 0), Vector3(bw + 0.18, 0.2, bd + 0.18), p.wall.lightened(0.08))
			for cx: float in [-1.0, 1.0]:
				LowPoly.box(st, Vector3(cx * bw * 0.5, h2 + 0.32, 0), Vector3(0.14, 0.24, bd + 0.2), p.wall)
			for cz: float in [-1.0, 1.0]:
				LowPoly.box(st, Vector3(0, h2 + 0.32, cz * bd * 0.5), Vector3(bw + 0.2, 0.24, 0.14), p.wall)
			if s >= 1:
				# Roof terrace pavilion / dome.
				var dome_r: float = minf(bw, bd) * (0.28 + 0.03 * float(s))
				LowPoly.cylinder(st, Vector3(-bw * 0.12, h2 + 0.2, -bd * 0.1), dome_r * 0.95, 0.35, 10, p.wall)
				LowPoly.sphere(st, Vector3(-bw * 0.12, h2 + 0.55, -bd * 0.1), dome_r, p.roof if s < 3 else p.accent, Vector3(1, 0.9, 1), 5, 10)
				LowPoly.cylinder(st, Vector3(-bw * 0.12, h2 + 0.55 + dome_r * 0.9, -bd * 0.1), 0.04, 0.35, 5, Color("#e0c070"))
			if s >= 2:
				# Minaret-like corner pillar.
				LowPoly.cylinder(st, Vector3(bw * 0.5, 0, bd * 0.5), 0.2, h2 + 1.0, 8, p.wall.lightened(0.05), Transform3D.IDENTITY, 0.16)
				LowPoly.cone(st, Vector3(bw * 0.5, h2 + 1.0, bd * 0.5), 0.26, 0.55, 8, p.accent)
			_door(st, p, 0.0, bd * 0.5 + 0.02, 0.6, 1.15)
			for sx: float in [-0.3, 0.3]:
				_window(st, p, sx * bw, h2 * 0.65, bd * 0.5 + 0.02)
			# Striped awning over the door.
			var stripe: Color = p.accent
			for k: int in range(4):
				LowPoly.box(st, Vector3(-0.45 + float(k) * 0.3, 1.45, bd * 0.5 + 0.35), Vector3(0.3, 0.07, 0.7), stripe if k % 2 == 0 else Color("#efe6d0"), Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3.ZERO))
		"valmont":
			# Stone block with corner buttresses and a slate hip roof; pointed windows; turret + spire later.
			var h3: float = 1.6 + 0.3 * float(mini(s, 3))
			LowPoly.box(st, Vector3(0, h3 * 0.5, 0), Vector3(bw, h3, bd), p.wall)
			LowPoly.box(st, Vector3(0, 0.12, 0), Vector3(bw + 0.14, 0.24, bd + 0.14), p.stone)
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					LowPoly.box(st, Vector3(sx * bw * 0.5, h3 * 0.5, sz * bd * 0.5), Vector3(0.32, h3 + 0.1, 0.32), p.stone)
			LowPoly.box(st, Vector3(0, h3 + 0.06, 0), Vector3(bw + 0.2, 0.14, bd + 0.2), p.stone.darkened(0.1))
			LowPoly.cone(st, Vector3.ZERO, 0.7071, 1.0 + 0.3 * float(s), 4, p.roof, Transform3D(Basis(Vector3.UP, PI * 0.25).scaled(Vector3(bw + 0.5, 1.0, bd + 0.5)), Vector3(0, h3 + 0.12, 0)))
			_door(st, p, 0.0, bd * 0.5 + 0.02, 0.55, 1.1)
			for sx: float in [-0.3, 0.3]:
				_window(st, p, sx * bw, h3 * 0.62, bd * 0.5 + 0.03)
			if s >= 2:
				LowPoly.cylinder(st, Vector3(-bw * 0.5, 0, -bd * 0.5), 0.34, h3 + 0.9, 8, p.stone.lightened(0.04))
				LowPoly.cone(st, Vector3(-bw * 0.5, h3 + 0.9, -bd * 0.5), 0.42, 0.9 + 0.2 * float(s - 2), 8, p.roof)
			if s >= 4:
				LowPoly.cylinder(st, Vector3(bw * 0.5, 0, -bd * 0.5), 0.3, h3 + 1.3, 8, p.stone.lightened(0.04))
				LowPoly.cone(st, Vector3(bw * 0.5, h3 + 1.3, -bd * 0.5), 0.38, 1.3, 8, p.accent)


static func _door_side(st: SurfaceTool, p: Pal, at: Vector3, width: float, height: float) -> void:
	LowPoly.box(st, Vector3(at.x, height * 0.45, at.z), Vector3(0.1, height * 0.9, width), p.door)


# --- storage -----------------------------------------------------------------------------------

static func _store(st: SurfaceTool, p: Pal, w: float, d: float) -> void:
	var bw: float = w * 0.88
	var bd: float = d * 0.84
	var s: int = p.stage
	match p.civ:
		"aldmere":
			# Raised timber granary on staddle stones with a thatched gable.
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					LowPoly.cylinder(st, Vector3(sx * bw * 0.4, 0, sz * bd * 0.4), 0.16, 0.5, 6, p.stone, Transform3D.IDENTITY, 0.22)
			LowPoly.box(st, Vector3(0, 1.3, 0), Vector3(bw, 1.6 + 0.1 * float(s), bd), p.beam.lightened(0.15))
			LowPoly.gable(st, Vector3(0, 2.1 + 0.1 * float(s), 0), Vector3(bw + 0.5, 1.2, bd + 0.5), p.roof)
			_door(st, p, 0.0, bd * 0.5 + 0.02, 0.6, 1.1)
			LowPoly.box(st, Vector3(0, 0.55, bd * 0.5 + 0.5), Vector3(0.7, 0.1, 0.8), p.beam)
		"skarhold":
			# Stave storehouse on stilts, roof layers like a stave church.
			LowPoly.box(st, Vector3(0, 0.9, 0), Vector3(bw, 1.8, bd), p.wall.darkened(0.1))
			for i: int in range(5):
				LowPoly.box(st, Vector3(-bw * 0.4 + float(i) * bw * 0.2, 0.9, bd * 0.5 + 0.03), Vector3(0.1, 1.8, 0.06), p.beam)
			LowPoly.gable(st, Vector3(0, 1.8, 0), Vector3(bw + 0.4, 0.9, bd + 0.5), p.roof)
			LowPoly.gable(st, Vector3(0, 2.4, 0), Vector3(bw * 0.7, 0.7, bd * 0.85), p.roof.darkened(0.06))
			LowPoly.cone(st, Vector3(0, 3.0, 0), 0.12, 0.5, 4, p.accent)
			_door(st, p, 0.0, bd * 0.5 + 0.02, 0.6, 1.1)
		"sahrabad":
			# Thick-walled domed warehouse with a vault of small domes.
			LowPoly.box(st, Vector3(0, 0.9, 0), Vector3(bw, 1.8, bd), p.wall)
			var n: int = maxi(1, int(round(bw / 1.6)))
			for i: int in range(n):
				var x: float = -bw * 0.5 + (float(i) + 0.5) * bw / float(n)
				LowPoly.sphere(st, Vector3(x, 1.8, 0), minf(bw / float(n), bd) * 0.46, p.roof, Vector3(1, 0.8, 1), 4, 8)
			if s >= 2:
				LowPoly.box(st, Vector3(0, 1.85, 0), Vector3(bw + 0.1, 0.12, bd + 0.1), p.wall.lightened(0.06))
			_door(st, p, 0.0, bd * 0.5 + 0.02, 0.7, 1.2)
		_:
			# Valmont: a stone vault with buttresses and a slate roof.
			LowPoly.box(st, Vector3(0, 0.95, 0), Vector3(bw, 1.9, bd), p.wall)
			for i: int in range(3):
				LowPoly.box(st, Vector3(-bw * 0.5 + float(i) * bw * 0.5, 0.95, bd * 0.5 + 0.1), Vector3(0.3, 1.9, 0.25), p.stone)
			LowPoly.gable(st, Vector3(0, 1.9, 0), Vector3(bw + 0.4, 1.3, bd + 0.4), p.roof)
			_door(st, p, 0.0, bd * 0.5 + 0.12, 0.65, 1.2)


# --- market ------------------------------------------------------------------------------------

static func _market(st: SurfaceTool, p: Pal, w: float, d: float, definition_id: String) -> void:
	var s: int = p.stage
	var bw: float = w * 0.9
	var bd: float = d * 0.5
	var back: float = -d * 0.22
	match p.civ:
		"aldmere":
			LowPoly.box(st, Vector3(0, 0.9, back), Vector3(bw, 1.8, bd), p.wall)
			LowPoly.gable(st, Vector3(0, 1.8, back), Vector3(bw + 0.4, 1.0 + 0.1 * float(s), bd + 0.5), p.roof)
			_stalls(st, p, bw, d, 3, Color("#b6372f"))
		"skarhold":
			LowPoly.box(st, Vector3(0, 0.8, back), Vector3(bw, 1.6, bd), p.wall)
			LowPoly.gable(st, Vector3(0, 1.6, back), Vector3(bw + 0.5, 0.8, bd + 0.6), p.roof)
			_stalls(st, p, bw, d, 2, p.accent)
			LowPoly.cylinder(st, Vector3(bw * 0.5, 0, d * 0.3), 0.08, 2.4, 6, p.beam)
			LowPoly.box(st, Vector3(bw * 0.5 + 0.3, 2.1, d * 0.3), Vector3(0.6, 0.4, 0.04), p.accent)
		"sahrabad":
			# Bazaar: arcade columns and a striped canopy over open stalls.
			LowPoly.box(st, Vector3(0, 0.9, back), Vector3(bw, 1.8, bd), p.wall)
			LowPoly.box(st, Vector3(0, 1.95, back), Vector3(bw + 0.2, 0.3, bd + 0.2), p.wall.lightened(0.07))
			if s >= 1:
				LowPoly.sphere(st, Vector3(0, 2.1, back), minf(bw, bd) * 0.4, p.accent, Vector3(1, 0.85, 1), 4, 9)
			for i: int in range(5):
				var x: float = -bw * 0.5 + float(i) * bw * 0.25
				LowPoly.cylinder(st, Vector3(x, 0, d * 0.34), 0.1, 1.5, 7, p.wall.lightened(0.1))
			for k: int in range(6):
				var kx: float = -bw * 0.5 + (float(k) + 0.5) * bw / 6.0
				LowPoly.box(st, Vector3(kx, 1.6, d * 0.2), Vector3(bw / 6.0, 0.06, d * 0.5), p.accent if k % 2 == 0 else Color("#efe6d0"), Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3.ZERO))
		_:
			LowPoly.box(st, Vector3(0, 1.0, back), Vector3(bw, 2.0, bd), p.wall)
			for i: int in range(4):
				LowPoly.box(st, Vector3(-bw * 0.5 + float(i) * bw * 0.33, 1.0, back + bd * 0.5 + 0.1), Vector3(0.26, 2.0, 0.22), p.stone)
			LowPoly.cone(st, Vector3.ZERO, 0.7071, 1.4, 4, p.roof, Transform3D(Basis(Vector3.UP, PI * 0.25).scaled(Vector3(bw + 0.4, 1.0, bd + 0.4)), Vector3(0, 2.0, back)))
			_stalls(st, p, bw, d, 3, p.accent)
	_door(st, p, 0.0, back + bd * 0.5 + 0.02, 0.55, 1.1)
	if definition_id == "tavern" or definition_id == "merchant_house":
		LowPoly.box(st, Vector3(bw * 0.4, 1.75, d * 0.45), Vector3(0.6, 0.45, 0.06), p.accent)


static func _stalls(st: SurfaceTool, p: Pal, w: float, d: float, count: int, awning: Color) -> void:
	for i: int in range(count):
		var x: float = -w * 0.5 + (float(i) + 0.5) * w / float(count)
		LowPoly.box(st, Vector3(x, 0.35, d * 0.38), Vector3(w / float(count) * 0.8, 0.7, 0.5), p.beam.lightened(0.1))
		LowPoly.box(st, Vector3(x, 1.5, d * 0.36), Vector3(w / float(count) * 0.9, 0.08, 0.8), awning, Transform3D(Basis(Vector3.RIGHT, 0.3), Vector3.ZERO))
		for sx: float in [-1.0, 1.0]:
			LowPoly.cylinder(st, Vector3(x + sx * w / float(count) * 0.4, 0, d * 0.62), 0.04, 1.4, 5, p.beam)


# --- military ----------------------------------------------------------------------------------

static func _barracks(st: SurfaceTool, p: Pal, w: float, d: float, definition_id: String) -> void:
	var s: int = p.stage
	var bw: float = w * 0.9
	var bd: float = d * 0.78
	match p.civ:
		"aldmere":
			LowPoly.box(st, Vector3(0, 0.9, 0), Vector3(bw, 1.8, bd), p.wall)
			for i: int in range(5):
				LowPoly.box(st, Vector3(-bw * 0.5 + float(i) * bw * 0.25, 0.9, bd * 0.5 + 0.03), Vector3(0.12, 1.8, 0.08), p.beam)
			LowPoly.gable(st, Vector3(0, 1.8, 0), Vector3(bw + 0.6, 1.5, bd + 0.6), p.roof)
			LowPoly.box(st, Vector3(bw * 0.35, 2.5, 0), Vector3(0.4, 1.0, 0.4), p.stone)
			_rack(st, p, bw, bd)
		"skarhold":
			LowPoly.box(st, Vector3(0, 0.8, 0), Vector3(bw, 1.6, bd), p.wall)
			for layer: int in range(3):
				LowPoly.gable(st, Vector3(0, 1.6 + float(layer) * 0.4, 0), Vector3(bw + 0.6 - float(layer) * 0.5, 0.7, bd + 0.6 - float(layer) * 0.4), p.roof.darkened(float(layer) * 0.05))
			# Shields hung along the front.
			for i: int in range(6):
				LowPoly.cylinder(st, Vector3(-bw * 0.42 + float(i) * bw * 0.17, 0.9, bd * 0.5 + 0.1), 0.26, 0.06, 10, p.accent if i % 2 == 0 else p.beam.lightened(0.2), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.26, 0)))
			for end: float in [-1.0, 1.0]:
				LowPoly.cone(st, Vector3(end * (bw * 0.5 + 0.2), 2.2, 0), 0.14, 0.7, 4, p.accent, Transform3D(Basis(Vector3(0, 0, 1), -end * 0.5), Vector3.ZERO))
		"sahrabad":
			LowPoly.box(st, Vector3(0, 1.0, 0), Vector3(bw, 2.0, bd), p.wall)
			for i: int in range(7):
				LowPoly.box(st, Vector3(-bw * 0.5 + 0.2 + float(i) * (bw - 0.4) / 6.0, 2.2, bd * 0.5), Vector3(0.28, 0.4, 0.2), p.wall)
				LowPoly.box(st, Vector3(-bw * 0.5 + 0.2 + float(i) * (bw - 0.4) / 6.0, 2.2, -bd * 0.5), Vector3(0.28, 0.4, 0.2), p.wall)
			LowPoly.cylinder(st, Vector3(-bw * 0.5, 0, bd * 0.5), 0.36, 3.0, 8, p.wall.lightened(0.05), Transform3D.IDENTITY, 0.3)
			LowPoly.sphere(st, Vector3(-bw * 0.5, 3.1, bd * 0.5), 0.42, p.accent, Vector3(1, 0.9, 1), 4, 8)
			if s >= 2:
				LowPoly.sphere(st, Vector3(bw * 0.2, 2.0, 0), minf(bw, bd) * 0.3, p.roof, Vector3(1, 0.8, 1), 4, 9)
			_rack(st, p, bw, bd)
		_:
			LowPoly.box(st, Vector3(0, 1.1, 0), Vector3(bw, 2.2, bd), p.wall)
			LowPoly.box(st, Vector3(0, 2.3, 0), Vector3(bw + 0.3, 0.2, bd + 0.3), p.stone)
			for i: int in range(6):
				LowPoly.box(st, Vector3(-bw * 0.5 + 0.2 + float(i) * (bw - 0.4) / 5.0, 2.6, bd * 0.5 + 0.1), Vector3(0.3, 0.4, 0.2), p.stone)
			for sx: float in [-1.0, 1.0]:
				LowPoly.cylinder(st, Vector3(sx * bw * 0.5, 0, bd * 0.5), 0.42, 3.0, 8, p.stone.lightened(0.04))
				LowPoly.cone(st, Vector3(sx * bw * 0.5, 3.0, bd * 0.5), 0.52, 1.0, 8, p.roof)
			for k: int in range(3):
				LowPoly.box(st, Vector3(-0.6 + float(k) * 0.6, 1.5, bd * 0.5 + 0.06), Vector3(0.3, 0.7, 0.05), p.accent)
	_door(st, p, 0.0, bd * 0.5 + 0.02, 0.8, 1.3)
	if definition_id == "stable":
		LowPoly.box(st, Vector3(bw * 0.3, 0.55, bd * 0.5 + 0.7), Vector3(bw * 0.4, 0.2, 0.08), p.beam)


static func _rack(st: SurfaceTool, p: Pal, w: float, d: float) -> void:
	LowPoly.box(st, Vector3(-w * 0.3, 0.45, d * 0.5 + 0.35), Vector3(1.0, 0.1, 0.3), p.beam)
	for i: int in range(4):
		LowPoly.cylinder(st, Vector3(-w * 0.3 - 0.4 + float(i) * 0.27, 0.5, d * 0.5 + 0.35), 0.03, 1.2, 5, Color("#8a8a8a"), Transform3D(Basis(Vector3(0, 0, 1), 0.2), Vector3.ZERO))


static func _hall(st: SurfaceTool, p: Pal, w: float, d: float, definition_id: String) -> void:
	var s: int = p.stage
	var bw: float = w * 0.82
	var bd: float = d * 0.8
	var h: float = 1.5 + 0.1 * float(s)
	match p.civ:
		"aldmere":
			LowPoly.box(st, Vector3(0, h * 0.5, 0), Vector3(bw, h, bd), p.wall)
			for sx: float in [-1.0, 0.0, 1.0]:
				LowPoly.box(st, Vector3(sx * bw * 0.5, h * 0.5, bd * 0.5 + 0.03), Vector3(0.12, h, 0.08), p.beam)
			LowPoly.gable(st, Vector3(0, h, 0), Vector3(bw + 0.5, 1.1, bd + 0.5), p.roof)
		"skarhold":
			LowPoly.box(st, Vector3(0, h * 0.5, 0), Vector3(bw, h, bd), p.wall)
			LowPoly.gable(st, Vector3(0, h, 0), Vector3(bw + 0.5, 0.7, bd + 0.6), p.roof)
			LowPoly.gable(st, Vector3(0, h + 0.5, 0), Vector3(bw * 0.7, 0.5, bd + 0.2), p.roof.darkened(0.06))
			LowPoly.cone(st, Vector3(bw * 0.5 + 0.1, h + 0.2, 0), 0.1, 0.55, 4, p.accent)
		"sahrabad":
			LowPoly.box(st, Vector3(0, h * 0.5, 0), Vector3(bw, h, bd), p.wall)
			LowPoly.box(st, Vector3(0, h + 0.1, 0), Vector3(bw + 0.14, 0.2, bd + 0.14), p.wall.lightened(0.08))
			LowPoly.sphere(st, Vector3(bw * 0.15, h + 0.2, 0), minf(bw, bd) * 0.28, p.roof, Vector3(1, 0.85, 1), 4, 8)
		_:
			LowPoly.box(st, Vector3(0, h * 0.5, 0), Vector3(bw, h, bd), p.wall)
			for sx: float in [-1.0, 1.0]:
				LowPoly.box(st, Vector3(sx * bw * 0.5, h * 0.5, bd * 0.5), Vector3(0.28, h, 0.28), p.stone)
			LowPoly.cone(st, Vector3.ZERO, 0.7071, 1.1, 4, p.roof, Transform3D(Basis(Vector3.UP, PI * 0.25).scaled(Vector3(bw + 0.4, 1.0, bd + 0.4)), Vector3(0, h, 0)))
	_door(st, p, 0.0, bd * 0.5 + 0.02, 0.6, 1.1)
	if definition_id == "smithy" or definition_id == "bakery":
		LowPoly.box(st, Vector3(-bw * 0.3, h + 0.9, -bd * 0.2), Vector3(0.45, 1.5, 0.45), p.stone)


# --- landmarks ---------------------------------------------------------------------------------

static func _chapel(st: SurfaceTool, p: Pal, w: float, d: float) -> void:
	var s: int = p.stage
	var bw: float = w * 0.62
	var bd: float = d * 0.9
	match p.civ:
		"aldmere":
			LowPoly.box(st, Vector3(0, 1.0, 0), Vector3(bw, 2.0, bd), p.wall)
			LowPoly.gable(st, Vector3(0, 2.0, 0), Vector3(bw + 0.5, 1.4, bd + 0.5), p.roof)
			LowPoly.box(st, Vector3(0, 2.6, bd * 0.5 - 0.1), Vector3(0.9, 1.9, 0.9), p.wall)
			LowPoly.cone(st, Vector3(0, 3.5, bd * 0.5 - 0.1), 0.65, 1.5 + 0.2 * float(s), 4, p.roof.darkened(0.1), Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3.ZERO))
		"skarhold":
			# Stave church: tiered roofs rising to a spike, dragon heads on the ridges.
			LowPoly.box(st, Vector3(0, 0.9, 0), Vector3(bw, 1.8, bd), p.wall.darkened(0.12))
			for tier: int in range(3):
				LowPoly.gable(st, Vector3(0, 1.8 + float(tier) * 0.8, 0), Vector3(bw + 0.5 - float(tier) * 0.35, 0.9, bd + 0.5 - float(tier) * 0.5), p.roof.darkened(float(tier) * 0.05))
			LowPoly.cylinder(st, Vector3(0, 3.8, 0), 0.08, 1.3, 5, p.accent.darkened(0.2))
			LowPoly.cone(st, Vector3(0, 5.0, 0), 0.14, 0.5, 4, p.accent)
		"sahrabad":
			LowPoly.box(st, Vector3(0, 1.0, 0), Vector3(bw, 2.0, bd), p.wall)
			LowPoly.sphere(st, Vector3(0, 2.1, 0), minf(bw, bd) * 0.52, p.accent, Vector3(1, 1.0, 1), 5, 10)
			LowPoly.cylinder(st, Vector3(0, 2.1 + minf(bw, bd) * 0.5, 0), 0.04, 0.5, 5, Color("#e0c070"))
			for sx: float in [-1.0, 1.0]:
				LowPoly.cylinder(st, Vector3(sx * (bw * 0.5 + 0.2), 0, bd * 0.5), 0.2, 3.6 + 0.3 * float(s), 8, p.wall.lightened(0.06), Transform3D.IDENTITY, 0.15)
				LowPoly.cone(st, Vector3(sx * (bw * 0.5 + 0.2), 3.6 + 0.3 * float(s), bd * 0.5), 0.26, 0.6, 8, p.accent)
		_:
			LowPoly.box(st, Vector3(0, 1.2, 0), Vector3(bw, 2.4, bd), p.wall)
			for i: int in range(3):
				LowPoly.box(st, Vector3(bw * 0.5 + 0.1, 1.2, -bd * 0.35 + float(i) * bd * 0.35), Vector3(0.22, 2.4, 0.2), p.stone)
				LowPoly.box(st, Vector3(-bw * 0.5 - 0.1, 1.2, -bd * 0.35 + float(i) * bd * 0.35), Vector3(0.22, 2.4, 0.2), p.stone)
			LowPoly.gable(st, Vector3(0, 2.4, 0), Vector3(bw + 0.3, 1.6, bd + 0.3), p.roof)
			LowPoly.box(st, Vector3(0, 3.2, bd * 0.5 - 0.1), Vector3(0.9, 2.2, 0.9), p.wall)
			LowPoly.cone(st, Vector3(0, 4.2, bd * 0.5 - 0.1), 0.62, 2.4 + 0.3 * float(s), 4, p.roof, Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3.ZERO))
			for k: int in range(3):
				LowPoly.box(st, Vector3(-0.4 + float(k) * 0.4, 1.4, bd * 0.5 + 0.02), Vector3(0.22, 0.9, 0.06), Color("#4b6aa0"))
	_door(st, p, 0.0, bd * 0.5 + 0.02, 0.55, 1.1)


static func _research(st: SurfaceTool, p: Pal, w: float, d: float) -> void:
	var s: int = p.stage
	var bw: float = w * 0.82
	var bd: float = d * 0.82
	match p.civ:
		"aldmere":
			LowPoly.box(st, Vector3(0, 1.1, 0), Vector3(bw, 2.2, bd), p.wall)
			LowPoly.gable(st, Vector3(0, 2.2, 0), Vector3(bw + 0.5, 1.4, bd + 0.5), p.roof)
			LowPoly.cylinder(st, Vector3(bw * 0.3, 2.9, 0), 0.3, 1.0, 8, p.wall)
			LowPoly.cone(st, Vector3(bw * 0.3, 3.9, 0), 0.4, 0.7, 8, p.roof.darkened(0.1))
		"skarhold":
			LowPoly.box(st, Vector3(0, 1.0, 0), Vector3(bw, 2.0, bd), p.wall)
			LowPoly.gable(st, Vector3(0, 2.0, 0), Vector3(bw + 0.5, 1.0, bd + 0.6), p.roof)
			# A rune stone beside the door.
			LowPoly.box(st, Vector3(bw * 0.5 + 0.4, 0.8, bd * 0.5), Vector3(0.4, 1.6, 0.25), p.stone, Transform3D(Basis(Vector3(0, 0, 1), 0.08), Vector3.ZERO))
			LowPoly.box(st, Vector3(bw * 0.5 + 0.4, 1.0, bd * 0.5 + 0.14), Vector3(0.18, 0.5, 0.03), p.accent)
		"sahrabad":
			# Observatory: a tall round tower topped by a dome, beside a low wing.
			LowPoly.box(st, Vector3(-bw * 0.15, 1.0, 0), Vector3(bw * 0.7, 2.0, bd), p.wall)
			LowPoly.cylinder(st, Vector3(bw * 0.3, 0, 0), 0.8, 3.6 + 0.2 * float(s), 12, p.wall.lightened(0.05))
			LowPoly.sphere(st, Vector3(bw * 0.3, 3.6 + 0.2 * float(s), 0), 0.9, p.accent, Vector3(1, 0.9, 1), 5, 10)
			LowPoly.sphere(st, Vector3(-bw * 0.15, 2.1, 0), minf(bw, bd) * 0.3, p.roof, Vector3(1, 0.8, 1), 4, 9)
		_:
			LowPoly.box(st, Vector3(0, 1.3, 0), Vector3(bw, 2.6, bd), p.wall)
			for sx: float in [-1.0, 1.0]:
				LowPoly.box(st, Vector3(sx * bw * 0.5, 1.3, bd * 0.5), Vector3(0.3, 2.6, 0.3), p.stone)
			LowPoly.cone(st, Vector3.ZERO, 0.7071, 1.4, 4, p.roof, Transform3D(Basis(Vector3.UP, PI * 0.25).scaled(Vector3(bw + 0.4, 1.0, bd + 0.4)), Vector3(0, 2.6, 0)))
			LowPoly.cylinder(st, Vector3(0, 2.6, -bd * 0.2), 0.4, 1.8, 8, p.stone)
			LowPoly.cone(st, Vector3(0, 4.4, -bd * 0.2), 0.5, 1.4 + 0.2 * float(s), 8, p.accent)
	_door(st, p, 0.0, bd * 0.5 + 0.02, 0.55, 1.1)
	# The research emblem: a small glowing book on a lectern at the door.
	LowPoly.box(st, Vector3(-bw * 0.35, 0.9, bd * 0.5 + 0.4), Vector3(0.5, 0.06, 0.4), p.accent.lightened(0.3), Transform3D(Basis(Vector3.RIGHT, -0.3), Vector3.ZERO))
	LowPoly.cylinder(st, Vector3(-bw * 0.35, 0, bd * 0.5 + 0.4), 0.06, 0.88, 5, p.beam)


static func _keep(st: SurfaceTool, p: Pal, w: float, d: float) -> void:
	var s: int = p.stage
	var bw: float = w * 0.74
	var bd: float = d * 0.74
	match p.civ:
		"aldmere":
			# Timber great hall on a stone plinth with a thatched hall roof and a watchtower.
			LowPoly.box(st, Vector3(0, 0.4, 0), Vector3(bw + 0.3, 0.8, bd + 0.3), p.stone)
			LowPoly.box(st, Vector3(0, 2.0, 0), Vector3(bw, 2.4, bd), p.wall)
			for i: int in range(6):
				LowPoly.box(st, Vector3(-bw * 0.5 + float(i) * bw * 0.2, 2.0, bd * 0.5 + 0.03), Vector3(0.14, 2.4, 0.08), p.beam)
			LowPoly.gable(st, Vector3(0, 3.2, 0), Vector3(bw + 0.8, 2.2 + 0.2 * float(s), bd + 0.8), p.roof)
			LowPoly.box(st, Vector3(-bw * 0.4, 3.4, -bd * 0.3), Vector3(1.3, 3.6, 1.3), p.wall)
			LowPoly.gable(st, Vector3(-bw * 0.4, 5.2, -bd * 0.3), Vector3(1.9, 1.3, 1.9), p.roof.darkened(0.08))
		"skarhold":
			# A mighty longhall with a high stepped roof and a dragon-prow gable; log palisade tower.
			LowPoly.box(st, Vector3(0, 1.6, 0), Vector3(bw, 2.8, bd), p.wall)
			LowPoly.box(st, Vector3(0, 0.3, 0), Vector3(bw + 0.3, 0.6, bd + 0.3), p.stone)
			for layer: int in range(4):
				LowPoly.gable(st, Vector3(0, 3.0 + float(layer) * 0.75, 0), Vector3(bw + 0.8 - float(layer) * 0.5, 1.0, bd + 0.9 - float(layer) * 0.55), p.roof.darkened(float(layer) * 0.04))
			for end: float in [-1.0, 1.0]:
				for lean: float in [-0.45, 0.45]:
					LowPoly.box(st, Vector3.ZERO, Vector3(0.14, 1.4, 0.14), p.accent.darkened(0.15), Transform3D(Basis(Vector3(0, 0, 1), lean * end), Vector3(end * (bw * 0.5 + 0.35), 6.0, 0)))
			for tx: float in [-1.0, 1.0]:
				LowPoly.cylinder(st, Vector3(tx * (bw * 0.5 + 0.9), 0, bd * 0.5 + 0.6), 0.5, 3.5, 7, p.beam.lightened(0.1))
				LowPoly.cone(st, Vector3(tx * (bw * 0.5 + 0.9), 3.5, bd * 0.5 + 0.6), 0.6, 1.2, 7, p.roof)
		"sahrabad":
			# Palace-fortress: a flat-topped stepped block under a great dome, four minarets.
			LowPoly.box(st, Vector3(0, 1.6, 0), Vector3(bw, 3.2, bd), p.wall)
			LowPoly.box(st, Vector3(0, 3.4, 0), Vector3(bw + 0.3, 0.3, bd + 0.3), p.wall.lightened(0.08))
			LowPoly.cylinder(st, Vector3(0, 3.5, 0), minf(bw, bd) * 0.36, 1.2, 12, p.wall.lightened(0.05))
			LowPoly.sphere(st, Vector3(0, 4.7, 0), minf(bw, bd) * 0.4, p.accent, Vector3(1, 1.05, 1), 6, 12)
			LowPoly.cylinder(st, Vector3(0, 4.7 + minf(bw, bd) * 0.4, 0), 0.05, 0.8, 5, Color("#e0c070"))
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					LowPoly.cylinder(st, Vector3(sx * (bw * 0.5 + 0.1), 0, sz * (bd * 0.5 + 0.1)), 0.34, 4.6 + 0.2 * float(s), 10, p.wall.lightened(0.05), Transform3D.IDENTITY, 0.26)
					LowPoly.cone(st, Vector3(sx * (bw * 0.5 + 0.1), 4.6 + 0.2 * float(s), sz * (bd * 0.5 + 0.1)), 0.4, 1.0, 10, p.accent)
		_:
			# Castle keep: crenellated block, four round corner towers with spires, a great central tower.
			LowPoly.box(st, Vector3(0, 1.8, 0), Vector3(bw, 3.6, bd), p.wall)
			LowPoly.box(st, Vector3(0, 3.7, 0), Vector3(bw + 0.4, 0.3, bd + 0.4), p.stone)
			for i: int in range(6):
				var cx: float = -bw * 0.5 + 0.2 + float(i) * (bw - 0.4) / 5.0
				LowPoly.box(st, Vector3(cx, 4.0, bd * 0.5 + 0.1), Vector3(0.34, 0.45, 0.25), p.stone)
				LowPoly.box(st, Vector3(cx, 4.0, -bd * 0.5 - 0.1), Vector3(0.34, 0.45, 0.25), p.stone)
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					LowPoly.cylinder(st, Vector3(sx * bw * 0.5, 0, sz * bd * 0.5), 0.6, 4.8, 10, p.stone.lightened(0.04))
					LowPoly.cone(st, Vector3(sx * bw * 0.5, 4.8, sz * bd * 0.5), 0.75, 1.6 + 0.3 * float(s), 10, p.roof)
			LowPoly.box(st, Vector3(0, 5.2, 0), Vector3(bw * 0.4, 3.0, bd * 0.4), p.wall.lightened(0.04))
			LowPoly.cone(st, Vector3.ZERO, 0.7071, 2.2, 4, p.accent, Transform3D(Basis(Vector3.UP, PI * 0.25).scaled(Vector3(bw * 0.5, 1.0, bd * 0.5)), Vector3(0, 6.7, 0)))
	_door(st, p, 0.0, bd * 0.5 + 0.02, 0.9, 1.5)


static func _tower(st: SurfaceTool, p: Pal, w: float, d: float, small: bool) -> void:
	var s: int = p.stage
	var r: float = minf(w, d) * (0.3 if small else 0.36)
	var h: float = (3.2 if small else 4.4) + 0.3 * float(s)
	match p.civ:
		"aldmere":
			# Square timber watchtower on legs, a gabled lookout, rope ladder.
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					LowPoly.box(st, Vector3(sx * r * 0.8, h * 0.4, sz * r * 0.8), Vector3(0.22, h * 0.8, 0.22), p.beam)
			LowPoly.box(st, Vector3(0, h * 0.5, 0), Vector3(r * 1.4, 0.12, r * 1.4), p.beam)
			LowPoly.box(st, Vector3(0, h * 0.8 + 0.5, 0), Vector3(r * 2.2, 1.0, r * 2.2), p.wall)
			LowPoly.gable(st, Vector3(0, h * 0.8 + 1.0, 0), Vector3(r * 2.8, 1.2, r * 2.8), p.roof)
			LowPoly.box(st, Vector3(0, h * 0.4, r * 0.9), Vector3(0.16, h * 0.8, 0.06), p.beam.lightened(0.2))
		"skarhold":
			# Log tower: tapering pine trunks bound in a ring, pointed palisade top.
			for i: int in range(9):
				var a: float = TAU * float(i) / 9.0
				LowPoly.cylinder(st, Vector3(cos(a) * r, 0, sin(a) * r), 0.2, h, 6, p.beam.lightened(0.18), Transform3D.IDENTITY, 0.12)
				LowPoly.cone(st, Vector3(cos(a) * r, h, sin(a) * r), 0.13, 0.5, 5, p.beam.lightened(0.1))
			LowPoly.cylinder(st, Vector3(0, h * 0.62, 0), r + 0.18, 0.18, 10, p.accent.darkened(0.2))
			LowPoly.cone(st, Vector3(0, h - 0.4, 0), r + 0.2, 1.0, 9, p.roof)
		"sahrabad":
			# Slender minaret-tower: round shaft, balcony ring, onion dome.
			LowPoly.cylinder(st, Vector3.ZERO, r * 1.1, h, 12, p.wall, Transform3D.IDENTITY, r * 0.85)
			LowPoly.cylinder(st, Vector3(0, h * 0.85, 0), r * 1.2, 0.2, 12, p.wall.lightened(0.1))
			LowPoly.cylinder(st, Vector3(0, h * 0.85 + 0.2, 0), r * 0.8, 0.7, 10, p.wall)
			LowPoly.sphere(st, Vector3(0, h * 0.85 + 1.1, 0), r * 0.95, p.accent, Vector3(1, 1.3, 1), 5, 10)
			LowPoly.cylinder(st, Vector3(0, h * 0.85 + 1.1 + r * 1.2, 0), 0.04, 0.6, 5, Color("#e0c070"))
		_:
			# Round stone tower with a corbelled, crenellated top and a conical slate roof.
			LowPoly.cylinder(st, Vector3.ZERO, r * 1.15, h, 12, p.stone.lightened(0.04), Transform3D.IDENTITY, r)
			LowPoly.cylinder(st, Vector3(0, h, 0), r * 1.35, 0.35, 12, p.stone)
			for i: int in range(8):
				var a2: float = TAU * float(i) / 8.0
				LowPoly.box(st, Vector3(cos(a2) * r * 1.25, h + 0.55, sin(a2) * r * 1.25), Vector3(0.3, 0.4, 0.3), p.stone)
			LowPoly.cone(st, Vector3(0, h + 0.3, 0), r * 1.1, 1.3 + 0.3 * float(s), 12, p.roof)
	LowPoly.box(st, Vector3(0, 0.5, r * 1.05), Vector3(0.45, 0.9, 0.08), p.door)


static func _wall(st: SurfaceTool, p: Pal, w: float, d: float) -> void:
	var s: int = p.stage
	match p.civ:
		"aldmere":
			# Palisade of pointed oak stakes with a rail.
			for i: int in range(5):
				var x: float = -w * 0.4 + float(i) * w * 0.2
				LowPoly.cylinder(st, Vector3(x, 0, 0), 0.14, 1.6 + 0.1 * float(s), 6, p.beam.lightened(0.15))
				LowPoly.cone(st, Vector3(x, 1.6 + 0.1 * float(s), 0), 0.15, 0.3, 6, p.beam.lightened(0.1))
			LowPoly.box(st, Vector3(0, 0.9, 0.12), Vector3(w, 0.1, 0.08), p.beam)
		"skarhold":
			# Sharpened log stakes leaning outward, close-set.
			for i: int in range(8):
				var x2: float = -w * 0.45 + float(i) * w * 0.128
				LowPoly.cylinder(st, Vector3(x2, 0, 0), 0.12, 1.9, 5, p.beam.lightened(0.12 + 0.02 * float(i % 3)), Transform3D(Basis(Vector3(1, 0, 0), 0.12), Vector3.ZERO), 0.06)
		"sahrabad":
			# Thick mud-brick wall with a stepped crenel top.
			LowPoly.box(st, Vector3(0, 0.9, 0), Vector3(w, 1.8, d * 0.55), p.wall)
			for i: int in range(4):
				LowPoly.box(st, Vector3(-w * 0.375 + float(i) * w * 0.25, 2.0, 0), Vector3(w * 0.14, 0.4, d * 0.6), p.wall.lightened(0.06))
		_:
			LowPoly.box(st, Vector3(0, 1.1, 0), Vector3(w, 2.2, d * 0.5), p.wall)
			LowPoly.box(st, Vector3(0, 2.3, 0), Vector3(w, 0.2, d * 0.62), p.stone)
			for i: int in range(3):
				LowPoly.box(st, Vector3(-w * 0.33 + float(i) * w * 0.33, 2.6, 0), Vector3(w * 0.18, 0.4, d * 0.6), p.stone)


static func _gate(st: SurfaceTool, p: Pal, w: float, d: float) -> void:
	var s: int = p.stage
	var along_x: bool = w >= d
	var span: float = maxf(w, d)
	var depth: float = minf(w, d)
	var rot := Transform3D(Basis(Vector3.UP, 0.0 if along_x else PI * 0.5), Vector3.ZERO)
	var post_h: float = 3.2 + 0.2 * float(s)
	for side: float in [-1.0, 1.0]:
		var at: Vector3 = rot * Vector3(side * span * 0.42, 0, 0)
		match p.civ:
			"aldmere":
				LowPoly.box(st, at + Vector3(0, post_h * 0.5, 0), Vector3(0.5, post_h, depth * 0.6), p.beam, rot)
				LowPoly.gable(st, at + Vector3(0, post_h, 0), Vector3(0.9, 0.7, depth * 0.8), p.roof, rot)
			"skarhold":
				LowPoly.cylinder(st, at, 0.28, post_h + 0.4, 7, p.beam.lightened(0.1), Transform3D.IDENTITY, 0.2)
				LowPoly.cone(st, at + Vector3(0, post_h + 0.4, 0), 0.3, 0.8, 5, p.accent)
			"sahrabad":
				LowPoly.cylinder(st, at, 0.42, post_h + 0.4, 10, p.wall.lightened(0.05), Transform3D.IDENTITY, 0.34)
				LowPoly.sphere(st, at + Vector3(0, post_h + 0.6, 0), 0.42, p.accent, Vector3(1, 1.1, 1), 4, 8)
			_:
				LowPoly.cylinder(st, at, 0.55, post_h + 0.6, 10, p.stone.lightened(0.04), Transform3D.IDENTITY, 0.5)
				LowPoly.cone(st, at + Vector3(0, post_h + 0.6, 0), 0.65, 1.2, 10, p.roof)
	# Lintel over the opening.
	LowPoly.box(st, Vector3(0, post_h - 0.2, 0), Vector3(span * 0.9 if along_x else depth * 0.5, 0.45, depth * 0.5 if along_x else span * 0.9), p.beam if p.civ != "valmont" else p.stone)
