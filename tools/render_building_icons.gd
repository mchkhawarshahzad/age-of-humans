extends SceneTree

## Renders build-menu icons from the authored building models into assets/buildings/<id>.png.
##   xvfb-run -a godot4 --rendering-method gl_compatibility --path . --resolution 256x256 \
##     --script tools/render_building_icons.gd -- [--out=res://assets/buildings]

var IDS: Array[String] = [
	"house", "house_stone", "tower", "bakery", "smithy", "tavern", "chapel", "storage", "woodcutter",
	"granary", "market", "keep", "farm", "quarry", "iron_mine", "gold_mine", "barracks", "tech_center",
]
const SIZE: int = 256
const WIDE: Dictionary = {"market": 384}
var _out_dir: String = "res://assets/buildings"
var _index: int = -1
var _frame: int = 0
var _node: Node3D = null
var _camera: Camera3D = null


func _init() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out_dir = arg.get_slice("=", 1)
		elif arg.begins_with("--only="):
			IDS.clear()
			for id: String in arg.get_slice("=", 1).split(","):
				IDS.append(id)
	root.size = Vector2i(SIZE, SIZE)
	root.transparent_bg = true
	root.msaa_3d = Viewport.MSAA_4X
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#d8dde6")
	env.ambient_light_energy = 0.75
	var world := WorldEnvironment.new()
	world.environment = env
	root.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, -35, 0)
	sun.light_energy = 0.9
	root.add_child(sun)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	root.add_child(_camera)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame % 4 != 0:
		return false
	if _node != null:
		var image: Image = root.get_texture().get_image()
		image.save_png("%s/%s.png" % [_out_dir, IDS[_index]])
		_node.queue_free()
		_node = null
	_index += 1
	if _index >= IDS.size():
		quit()
		return false
	_node = Models3D.authored(IDS[_index])
	if _node == null and IDS[_index] == "tech_center":
		_node = Models3D.build_building("tech_center", Vector2i(2, 3))["root"] as Node3D
	if _node == null:
		# No authored model: draw the procedural one at its footprint.
		var file: FileAccess = FileAccess.open("res://data/buildings/buildings.json", FileAccess.READ)
		var cells := Vector2i(2, 2)
		for entry: Variant in JSON.parse_string(file.get_as_text()):
			if String((entry as Dictionary).get("id", "")) == IDS[_index]:
				var f: Array = (entry as Dictionary).get("footprint", [2, 2])
				cells = Vector2i(int(f[0]), int(f[1]))
		_node = Models3D.build_building(IDS[_index], cells)["root"] as Node3D
	if _node == null:
		push_error("missing model " + IDS[_index])
		return false
	root.size = Vector2i(int(WIDE.get(IDS[_index], SIZE)), SIZE)
	root.add_child(_node)
	_node.rotation_degrees.y = 25.0
	var box: AABB = _bounds(_node, Transform3D.IDENTITY)
	var centre: Vector3 = box.get_center()
	var span: float = maxf(box.size.x, maxf(box.size.y * 1.2, box.size.z)) * 1.25
	_camera.size = span / (float(root.size.x) / float(root.size.y))
	_camera.look_at_from_position(centre + Vector3(1.0, 0.85, 1.25).normalized() * 30.0, centre, Vector3.UP)
	return false


func _bounds(node: Node, xform: Transform3D) -> AABB:
	var box := AABB()
	var first: bool = true
	var stack: Array = [[node, xform]]
	while not stack.is_empty():
		var entry: Array = stack.pop_back()
		var n: Node = entry[0]
		var t: Transform3D = entry[1]
		if n is Node3D and n != node:
			t = t * (n as Node3D).transform
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			var part: AABB = t * (n as MeshInstance3D).mesh.get_aabb()
			box = part if first else box.merge(part)
			first = false
		for child: Node in n.get_children():
			stack.append([child, t])
	return box
