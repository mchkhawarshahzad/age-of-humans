extends SceneTree

## Front-view lineup of the authored characters (idle pose, or --clip=<name> at --time=<s>).
##   xvfb-run -a godot4 --rendering-method gl_compatibility --path . \
##     --script tools/pilot_lineup.gd -- --out=/tmp/lineup.png [--clip=attack --time=0.4] [--yaw=0]

const NAMES: Array[String] = ["villager_male", "villager_female", "farmer", "woodcutter", "miner", "builder", "soldier", "spearman", "archer", "knight"]
var _frame: int = 0
var _out: String = "/tmp/pilot_lineup.png"


func _init() -> void:
	var clip: String = "idle"
	var time: float = 0.0
	var yaw: float = 0.0
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.get_slice("=", 1)
		elif arg.begins_with("--clip="):
			clip = arg.get_slice("=", 1)
		elif arg.begins_with("--time="):
			time = float(arg.get_slice("=", 1))
		elif arg.begins_with("--yaw="):
			yaw = float(arg.get_slice("=", 1))
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#b9cfe0")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.7
	var world := WorldEnvironment.new()
	world.environment = env
	root.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, -25, 0)
	sun.light_energy = 0.7
	root.add_child(sun)
	for i: int in range(NAMES.size()):
		var scene: PackedScene = load("res://assets/models_pilot/%s.gltf" % NAMES[i]) as PackedScene
		var node: Node3D = scene.instantiate() as Node3D
		Models3D.apply_atlas(node)
		node.position = Vector3(float(i) * 1.5, 0, 0)
		node.rotation_degrees.y = yaw
		root.add_child(node)
		var player: AnimationPlayer = node.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if player != null and player.has_animation(clip):
			player.play(clip)
			player.seek(time, true)
			player.pause()
		var label := Label3D.new()
		label.text = NAMES[i]
		label.position = Vector3(float(i) * 1.5, 2.45, 0)
		label.pixel_size = 0.006
		label.outline_size = 6
		root.add_child(label)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 3.9
	camera.position = Vector3(6.75, 1.3, 12)
	root.add_child(camera)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 8:
		root.get_texture().get_image().save_png(_out)
		quit()
	return false
