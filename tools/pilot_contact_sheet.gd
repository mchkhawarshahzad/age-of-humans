extends SceneTree

## Renders a side-view contact sheet of every pilot villager clip (rows = clips,
## columns = evenly spaced times). Used to check poses without playing the game:
##   xvfb-run -a godot4 --rendering-method gl_compatibility --path . \
##     --script tools/pilot_contact_sheet.gd -- --part=0 --out=/tmp/sheet0.png
## part 0 = first five clips, part 1 = the rest.

const CLIPS: Array[String] = ["idle", "walk", "run", "gather", "chop", "mine", "build", "attack", "defend", "death"]
const COLUMNS: int = 8
var _frame: int = 0
var _part: int = 0
var _out: String = "/tmp/pilot_sheet.png"


func _init() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--part="):
			_part = int(arg.get_slice("=", 1))
		elif arg.begins_with("--out="):
			_out = arg.get_slice("=", 1)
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
	sun.rotation_degrees = Vector3(-30, -20, 0)
	sun.light_energy = 0.6
	root.add_child(sun)
	var scene: PackedScene = load("res://assets/models_pilot/villager_male.glb") as PackedScene
	for row: int in range(5):
		var clip: String = CLIPS[_part * 5 + row]
		for col: int in range(COLUMNS):
			var villager: Node3D = scene.instantiate() as Node3D
			Models3D.apply_atlas(villager)
			villager.position = Vector3(float(col) * 2.0, -float(row) * 2.2, 0.0)
			villager.rotation_degrees.y = 90.0  # face +X, seen from the side
			root.add_child(villager)
			var player: AnimationPlayer = villager.find_child("AnimationPlayer", true, false) as AnimationPlayer
			var animation: Animation = player.get_animation(clip)
			player.play(clip)
			player.seek(animation.length * float(col) / float(COLUMNS - 1) * 0.999, true)
			player.pause()
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 11.0
	camera.position = Vector3(7.0, -4.0, 20.0)
	root.add_child(camera)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 8:
		root.get_texture().get_image().save_png(_out)
		quit()
	return false
