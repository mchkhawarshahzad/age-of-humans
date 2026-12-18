class_name PilotShowcase
extends Node3D

## Test scene for the pilot GLB assets (assets/models_pilot/). It is NOT used by
## the game: it shows each pilot model next to the game's current procedural or
## kit stand-in, at the same scale and under the same kind of light, and plays
## every villager clip. Open res://scenes/pilot/PilotShowcase.tscn and press F6.
## Keys: 1 houses, 2 towers, 3 villager clips, 4 old vs new villager; mouse
## wheel zooms.

const DIR: String = "res://assets/models_pilot/"
const CLIPS: Array[String] = ["idle", "walk", "run", "gather", "chop", "mine", "build", "attack", "defend", "death"]
const LOOPING: Array[String] = ["idle", "walk", "run", "gather", "chop", "mine", "build", "defend"]

var camera: Camera3D = null
var _focus: Vector3 = Vector3.ZERO
var _distance: float = 14.0
var _yaw: float = 0.0
var _pitch: float = 52.0
var _players: Array[AnimationPlayer] = []
var _once_timer: float = 0.0


func _ready() -> void:
	_build_world()
	_build_models()
	view("houses")


func _build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#9fc4e0")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#c9d6e6")
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var holder := WorldEnvironment.new()
	holder.environment = env
	add_child(holder)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, -38.0, 0.0)
	sun.light_energy = 0.85
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(80, 80)
	ground.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#4f7a35")
	mat.roughness = 1.0
	ground.material_override = mat
	add_child(ground)
	camera = Camera3D.new()
	camera.fov = 40.0
	add_child(camera)


func _load(file: String) -> Node3D:
	var scene: PackedScene = load(DIR + file) as PackedScene
	if scene == null:
		return null
	var model: Node3D = scene.instantiate() as Node3D
	Models3D.apply_atlas(model)
	return model


func _label(text: String, at: Vector3) -> void:
	var label := Label3D.new()
	label.text = text
	label.position = at
	label.pixel_size = 0.012
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.modulate = Color.WHITE
	label.outline_size = 8
	add_child(label)


func _build_models() -> void:
	# Houses: current game model (left), pilot GLB (right).
	var old_house: Dictionary = Models3D.build_building("house", Vector2i(2, 2))
	var old_root: Node3D = old_house.get("root") as Node3D
	old_root.position = Vector3(-4.0, 0.0, 0.0)
	add_child(old_root)
	_label("current: house (kit)", Vector3(-4.0, 5.2, 0.0))
	var house: Node3D = _load("house_wooden.gltf")
	house.position = Vector3(4.0, 0.0, 0.0)
	add_child(house)
	_label("pilot: house_wooden.gltf", Vector3(4.0, 5.2, 0.0))
	# Towers.
	var old_tower: Dictionary = Models3D.build_rival_structure("tower")
	var old_tower_root: Node3D = old_tower.get("root") as Node3D
	old_tower_root.position = Vector3(-4.0, 0.0, -12.0)
	add_child(old_tower_root)
	_label("current: tower", Vector3(-4.0, 8.2, -12.0))
	var tower: Node3D = _load("watchtower.gltf")
	tower.position = Vector3(4.0, 0.0, -12.0)
	add_child(tower)
	_label("pilot: watchtower.gltf", Vector3(4.0, 8.2, -12.0))
	# Villager clips: one pilot villager per clip.
	for i: int in range(CLIPS.size()):
		var villager: Node3D = _load("villager_male.gltf")
		villager.position = Vector3(-9.0 + float(i) * 2.0, 0.0, 12.0)
		add_child(villager)
		var player: AnimationPlayer = villager.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if player != null:
			_players.append(player)
			var clip: Animation = player.get_animation(CLIPS[i])
			clip.loop_mode = Animation.LOOP_LINEAR if LOOPING.has(CLIPS[i]) else Animation.LOOP_NONE
			player.play(CLIPS[i])
		_label(CLIPS[i], villager.position + Vector3(0, 2.3, 0))
	# Old villager next to the new one for a size/style comparison.
	var old_person: Dictionary = Models3D.build_skinned("Male_Casual", Color.WHITE, 0.0)
	if not old_person.is_empty():
		var old_model: Node3D = old_person["model"] as Node3D
		old_model.position = Vector3(-4.0, 0.0, 20.0)
		add_child(old_model)
		Models3D.play_any(old_model, ["idle"])
		_label("current villager", Vector3(-4.0, 2.3, 20.0))
	var pilot_person: Node3D = _load("villager_male.gltf")
	pilot_person.position = Vector3(-2.0, 0.0, 20.0)
	add_child(pilot_person)
	_label("pilot villager", Vector3(-2.0, 2.3, 20.0))
	var pp: AnimationPlayer = pilot_person.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if pp != null:
		pp.get_animation("idle").loop_mode = Animation.LOOP_LINEAR
		pp.play("idle")


func view(name: String) -> void:
	match name:
		"houses":
			_focus = Vector3(0, 1.8, 0)
			_distance = 17.0
		"towers":
			_focus = Vector3(0, 3.0, -12)
			_distance = 21.0
		"clips":
			_focus = Vector3(0, 1.0, 12)
			_distance = 21.0
		"people":
			_focus = Vector3(-3, 0.9, 20)
			_distance = 6.5
	_apply_camera()


func _apply_camera() -> void:
	var rot := Basis.from_euler(Vector3(-deg_to_rad(_pitch), deg_to_rad(_yaw), 0.0))
	camera.global_transform = Transform3D(rot, _focus + rot * Vector3(0, 0, _distance))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		match (event as InputEventKey).keycode:
			KEY_1: view("houses")
			KEY_2: view("towers")
			KEY_3: view("clips")
			KEY_4: view("people")
			KEY_LEFT: _yaw += 15.0
			KEY_RIGHT: _yaw -= 15.0
		_apply_camera()
	elif event is InputEventMouseButton and event.pressed:
		var button: int = (event as InputEventMouseButton).button_index
		if button == MOUSE_BUTTON_WHEEL_UP:
			_distance = maxf(3.0, _distance * 0.9)
		elif button == MOUSE_BUTTON_WHEEL_DOWN:
			_distance = minf(60.0, _distance * 1.1)
		_apply_camera()


func _process(delta: float) -> void:
	# One-shot clips (attack, death) restart every few seconds so they stay visible.
	_once_timer += delta
	if _once_timer > 3.5:
		_once_timer = 0.0
		for i: int in range(mini(_players.size(), CLIPS.size())):
			if not LOOPING.has(CLIPS[i]):
				_players[i].play(CLIPS[i])
