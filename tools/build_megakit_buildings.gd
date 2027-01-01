extends SceneTree
## Assembles buildings from the Quaternius Medieval Village MegaKit (CC0) into scenes that Models3D.authored()
## picks up ahead of the older generated models. Only authored pieces are placed; nothing is modelled here.
## godot4 --headless --path . --script tools/build_megakit_buildings.gd -- civ=turkish
const KIT := "res://assets/models/megakit/"
var root_node: Node3D

func _piece(name: String, pos: Vector3, yaw_deg: float = 0.0, scl: float = 1.0) -> Node3D:
	var m: Node3D = (load(KIT + name + ".gltf") as PackedScene).instantiate()
	m.position = pos; m.rotation.y = deg_to_rad(yaw_deg); m.scale = Vector3.ONE * scl
	root_node.add_child(m); m.owner = root_node
	return m

## Walls of one storey around a W x D rectangle (metres, multiples of 2). `front` lists the pieces on the +z edge
## left to right, `side` the left/right edges (front to back), `back` the -z edge. Exterior faces outward.
func _glazed(name: String, pos: Vector3, yaw: float) -> void:
	_piece(name, pos, yaw)
	if name.contains("Window_Wide"):
		_piece("Window_Wide_Round1", pos, yaw)
	elif name.contains("Window_Thin"):
		_piece("Window_Thin_Round1", pos, yaw)

func _gables(piece: String, y: float, d: float) -> void:
	_piece(piece, Vector3(0, y, d / 2.0), 0)
	_piece(piece, Vector3(0, y, -d / 2.0), 180)

func _storey(w: float, d: float, y: float, front: Array, side: Array, back: Array) -> void:
	var nx := int(w / 2.0); var nz := int(d / 2.0)
	for i in nx:
		var x := -w / 2.0 + 1.0 + 2.0 * i
		_glazed(front[i % front.size()], Vector3(x, y, d / 2.0), 0)
		_glazed(back[i % back.size()], Vector3(-x, y, -d / 2.0), 180)
	for i in nz:
		var z := d / 2.0 - 1.0 - 2.0 * i
		_glazed(side[i % side.size()], Vector3(w / 2.0, y, z), 90)
		_glazed(side[(i + 1) % side.size()], Vector3(-w / 2.0, y, -z), -90)
	for c in [[1, 1, 0], [1, -1, 90], [-1, -1, 180], [-1, 1, 270]]:
		_piece("Corner_Exterior_Wood", Vector3(c[0] * w / 2.0, y, c[1] * d / 2.0), c[2])

func _save(id: String, civ: String) -> void:
	for tier in 3:
		var scene := PackedScene.new()
		scene.pack(root_node)
		var path := "res://assets/models/arch/%s_%s_%d.tscn" % [id, civ, tier]
		var err := ResourceSaver.save(scene, path)
		print("saved ", path, " ", err)

func _new(name: String) -> void:
	if root_node: root_node.free()
	root_node = Node3D.new(); root_node.name = name

func _init() -> void:
	var civ := "turkish"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("civ="): civ = a.substr(4)
	# House 4 x 4 m: plaster walls, round doorway and windows, red round-tile roof.
	_new("House")
	_storey(4, 4, 0, ["Wall_Plaster_Door_Round", "Wall_Plaster_Window_Wide_Round"], ["Wall_Plaster_Window_Wide_Round", "Wall_Plaster_Straight"], ["Wall_Plaster_Straight", "Wall_Plaster_Window_Wide_Round"])
	_piece("Door_2_Round", Vector3(-1.56, 0, 2.0))
	_piece("Roof_RoundTiles_4x4", Vector3(0, 3.1, 0))
	_gables("Roof_Front_Brick4", 3.12, 4)
	_save("house", civ)
	# Barracks 6 x 6 m: stone ground floor, plaster upper storey, heavy door.
	_new("Barracks")
	_storey(6, 6, 0, ["Wall_UnevenBrick_Window_Wide_Round", "Wall_UnevenBrick_Door_Round", "Wall_UnevenBrick_Window_Wide_Round"], ["Wall_UnevenBrick_Straight", "Wall_UnevenBrick_Window_Thin_Round", "Wall_UnevenBrick_Straight"], ["Wall_UnevenBrick_Straight"])
	_piece("Door_4_Round", Vector3(-0.56, 0, 6.0 / 2.0))
	_piece("Roof_RoundTiles_6x6", Vector3(0, 3.1, 0))
	_gables("Roof_Front_Brick6", 3.12, 6)
	_save("barracks", civ)
	# Town centre (keep) 6 x 6 m: two storeys, stone below and plaster above, big roof.
	_new("Keep")
	_storey(6, 6, 0, ["Wall_UnevenBrick_Window_Wide_Round", "Wall_UnevenBrick_Door_Round", "Wall_UnevenBrick_Window_Wide_Round"], ["Wall_UnevenBrick_Window_Thin_Round", "Wall_UnevenBrick_Straight"], ["Wall_UnevenBrick_Straight"])
	_piece("Door_8_Round", Vector3(-0.56, 0, 3.0))
	_storey(6, 6, 3.1, ["Wall_Plaster_Window_Wide_Round", "Wall_Plaster_Window_Wide_Round", "Wall_Plaster_Window_Wide_Round"], ["Wall_Plaster_Window_Wide_Round", "Wall_Plaster_Straight"], ["Wall_Plaster_Straight"])
	_piece("Roof_RoundTiles_6x6", Vector3(0, 6.2, 0))
	_gables("Roof_Front_Brick6", 6.22, 6)
	_save("keep", civ)
	# Archery range 6 x 4 m: open pavilion under a roof, low fences, crates.
	_new("ArcheryRange")
	for x in [-3.0, 0.0, 3.0]:
		for z in [-2.0, 2.0]:
			_piece("Corner_Exterior_Wood", Vector3(x, 0, z), 0)
	for x in [-2.0, 0.0, 2.0]:
		_piece("Wall_Plaster_Straight", Vector3(-x, 0, -2.0), 180)
	for z in [-1.0, 1.0]:
		_piece("Prop_WoodenFence_Single", Vector3(3.0, 0, z), 90)
		_piece("Prop_WoodenFence_Single", Vector3(-3.0, 0, -z), -90)
	_piece("Prop_Crate", Vector3(-2.2, 0, 1.0))
	_piece("Roof_RoundTiles_6x4", Vector3(0, 3.1, 0))
	_save("archery_range", civ)
	quit()
