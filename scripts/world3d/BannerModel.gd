class_name BannerModel
extends RefCounted
## Builds the 3D model of a player banner from its design: pole, cloth pieces for the shape and
## pattern, and an emblem. All cloth uses Models3D.make_flag, so it waves in the shared wind.

const POLE_COLOURS: Dictionary = {"wood": Color("#6a4a2a"), "iron": Color("#5d6168"), "gold": Color("#c8a43a")}
const POLE_HEIGHT: float = 3.0
const CLOTH_LENGTH: float = 1.3
const CLOTH_HEIGHT: float = 0.85


static func colour_of(index: int, civ_colour: Color) -> Color:
	return civ_colour if index < 0 else Color(BannerSystem.PALETTE[clampi(index, 0, BannerSystem.PALETTE.size() - 1)])


## Rectangles of cloth in a unit frame: x along the cloth (0 pole side .. 1), y -0.5..0.5, colour.
static func pieces(design: Dictionary, civ_colour: Color) -> Array[Dictionary]:
	var primary: Color = colour_of(int(design["primary"]), civ_colour)
	var secondary: Color = colour_of(int(design["secondary"]), civ_colour)
	var result: Array[Dictionary] = []
	match String(design["pattern"]):
		"stripes":
			result.append({"r": Rect2(0, -0.5, 1, 1.0 / 3.0), "c": primary})
			result.append({"r": Rect2(0, -0.5 + 1.0 / 3.0, 1, 1.0 / 3.0), "c": secondary})
			result.append({"r": Rect2(0, -0.5 + 2.0 / 3.0, 1, 1.0 / 3.0), "c": primary})
		"halves":
			result.append({"r": Rect2(0, -0.5, 1, 0.5), "c": primary})
			result.append({"r": Rect2(0, 0.0, 1, 0.5), "c": secondary})
		"cross":
			result.append({"r": Rect2(0, -0.5, 1, 1.0), "c": primary})
			result.append({"r": Rect2(0.0, -0.09, 1.0, 0.18), "c": secondary, "z": 1})
			result.append({"r": Rect2(0.4, -0.5, 0.18, 1.0), "c": secondary, "z": 1})
		"chevron":
			result.append({"r": Rect2(0, -0.5, 1, 1.0), "c": primary})
			for step: int in range(4):
				var x: float = 0.15 + 0.17 * float(step)
				var half: float = 0.46 - 0.11 * float(step)
				result.append({"r": Rect2(x, -half, 0.12, half * 2.0), "c": secondary, "z": 1})
		_:
			result.append({"r": Rect2(0, -0.5, 1, 1.0), "c": primary})
	return result


static func emblem_pieces(design: Dictionary) -> Array[Dictionary]:
	var colour: Color = Color(BannerSystem.PALETTE[clampi(int(design["emblem_colour"]), 0, BannerSystem.PALETTE.size() - 1)])
	var result: Array[Dictionary] = []
	match String(design["emblem"]):
		"cross":
			result.append({"r": Rect2(0.42, -0.22, 0.14, 0.44), "c": colour, "z": 2})
			result.append({"r": Rect2(0.3, -0.08, 0.38, 0.14), "c": colour, "z": 2})
		"diamond":
			result.append({"r": Rect2(0.46, -0.2, 0.08, 0.4), "c": colour, "z": 2})
			result.append({"r": Rect2(0.38, -0.12, 0.24, 0.24), "c": colour, "z": 2})
			result.append({"r": Rect2(0.42, -0.16, 0.16, 0.32), "c": colour, "z": 2})
		"crown":
			result.append({"r": Rect2(0.3, 0.02, 0.4, 0.12), "c": colour, "z": 2})
			for spike: int in range(3):
				result.append({"r": Rect2(0.3 + 0.14 * float(spike), -0.16, 0.12, 0.2), "c": colour, "z": 2})
		"sword":
			result.append({"r": Rect2(0.3, -0.04, 0.4, 0.08), "c": colour, "z": 2})
			result.append({"r": Rect2(0.3, -0.14, 0.06, 0.28), "c": colour, "z": 2})
	return result


static func build(design: Dictionary, civ_colour: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Banner"
	var scale_factor: float = BannerSystem.SIZE_SCALE[maxi(0, BannerSystem.SIZES.find(String(design["size"])))]
	var height: float = POLE_HEIGHT * (0.8 + 0.2 * scale_factor)
	var st: SurfaceTool = LowPoly.begin()
	LowPoly.cylinder(st, Vector3.ZERO, 0.07, height, 6, POLE_COLOURS.get(String(design["pole"]), POLE_COLOURS["wood"]))
	LowPoly.cylinder(st, Vector3(0, height, 0), 0.1, 0.12, 6, Color("#c8a43a") if String(design["pole"]) == "gold" else POLE_COLOURS["iron"])
	var shape: String = String(design["shape"])
	var length: float = CLOTH_LENGTH * scale_factor
	var cloth_height: float = CLOTH_HEIGHT * scale_factor
	var cloth := Node3D.new()
	cloth.name = "Cloth"
	var all: Array[Dictionary] = pieces(design, civ_colour)
	all.append_array(emblem_pieces(design))
	for piece: Dictionary in all:
		var rect: Rect2 = piece["r"]
		var columns: int = 4 if shape == "pennant" else 1
		for column: int in range(columns):
			var x0: float = rect.position.x + rect.size.x * float(column) / float(columns)
			var x1: float = rect.position.x + rect.size.x * float(column + 1) / float(columns)
			var y0: float = rect.position.y
			var y1: float = rect.position.y + rect.size.y
			if shape == "pennant":
				var limit: float = 0.5 * (1.0 - (x0 + x1) * 0.5)
				y0 = maxf(y0, -limit)
				y1 = minf(y1, limit)
				if y1 - y0 <= 0.001:
					continue
			var depth: float = 0.012 * float(int(piece.get("z", 0)))
			var cloth_piece: MeshInstance3D = Models3D.make_flag(Vector3(x0 * length, -(y0 + y1) * 0.5 * cloth_height, depth), (x1 - x0) * length, (y1 - y0) * cloth_height, piece["c"] as Color)
			cloth.add_child(cloth_piece)
	if shape == "banner":
		# Hangs from a crossbar: the cloth turns so its length runs downward.
		var bar_y: float = height - 0.15
		LowPoly.box(st, Vector3(0, bar_y + 0.035, 0), Vector3(cloth_height + 0.1, 0.07, 0.08), POLE_COLOURS["wood"])
		cloth.rotation.z = -PI * 0.5
		cloth.position = Vector3(0.0, bar_y, 0.0)
	else:
		cloth.position = Vector3(0.05, height - 0.1 - cloth_height * 0.5, 0.0)
	root.add_child(Models3D.mesh_instance(LowPoly.finish(st)))
	root.add_child(cloth)
	return root
