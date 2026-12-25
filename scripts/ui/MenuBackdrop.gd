class_name MenuBackdrop
extends SubViewportContainer

## The living picture behind the home screen: the game's own keep, walls, tower, houses and
## soldiers under a dusk sky with drifting embers, seen by a slowly swaying camera.
## Built only when a real renderer is present.

var _camera: Camera3D = null
var _time: float = 0.0
var _viewport: SubViewport = null


func _ready() -> void:
	name = "MenuBackdrop"
	stretch = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_viewport.msaa_3d = Viewport.MSAA_2X
	add_child(_viewport)
	_build_scene(_viewport)


func _build_scene(parent: Node) -> void:
	var env := Environment.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#27344d")
	sky_material.sky_horizon_color = Color("#d9834e")
	sky_material.ground_horizon_color = Color("#8a5a3c")
	sky_material.ground_bottom_color = Color("#2a2018")
	sky_material.sun_angle_max = 25.0
	var sky := Sky.new()
	sky.sky_material = sky_material
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color("#c9805a")
	env.fog_density = 0.007
	env.glow_enabled = true
	env.glow_intensity = 0.6
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	parent.add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#ffb070")
	sun.light_energy = 1.15
	sun.rotation_degrees = Vector3(-14, -128, 0)
	sun.shadow_enabled = true
	parent.add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(300, 300)
	ground.mesh = plane
	var grass := StandardMaterial3D.new()
	grass.albedo_color = Color("#4b5a30")
	grass.roughness = 1.0
	ground.material_override = grass
	parent.add_child(ground)
	var stage := Node3D.new()
	parent.add_child(stage)
	_place(stage, "keep", Vector2i(4, 4), Vector3(8, 0, -14), 0.0, 1.3)
	_place(stage, "tower", Vector2i(2, 2), Vector3(-9, 0, -4), 0.0, 1.4)
	_place(stage, "tower", Vector2i(2, 2), Vector3(24, 0, -4), 0.0, 1.4)
	for i: int in range(12):
		_place(stage, "wall", Vector2i(2, 2), Vector3(-5.0 + float(i) * 2.6, 0, -4), 0.0, 1.0)
	_place(stage, "house", Vector2i(2, 2), Vector3(-14, 0, -14), 20.0, 1.2)
	_place(stage, "house", Vector2i(2, 2), Vector3(26, 0, -16), -25.0, 1.2)
	_place(stage, "barracks", Vector2i(3, 3), Vector3(-4, 0, -20), 8.0, 1.2)
	# Soldiers in the foreground
	for i: int in range(4):
		var rig: Dictionary = Models3D.build_person("soldier", i + 3)
		var person: Node3D = rig["root"] as Node3D
		person.position = Vector3(-5.0 + float(i) * 1.9, 0, 11.0 - float(i % 2) * 1.2)
		person.rotation.y = PI - 0.4 + float(i) * 0.15
		person.scale = Vector3.ONE * 1.8
		stage.add_child(person)
		var player: AnimationPlayer = rig.get("anim") as AnimationPlayer
		if player != null:
			Models3D.play_any(player.get_parent(), ["idle"])
	# Fire glow and embers over the keep
	var glow := OmniLight3D.new()
	glow.light_color = Color("#ff7a30")
	glow.light_energy = 2.4
	glow.omni_range = 18.0
	glow.position = Vector3(8, 3, -8)
	parent.add_child(glow)
	var embers := CPUParticles3D.new()
	embers.amount = 90
	embers.lifetime = 7.0
	embers.position = Vector3(8, 0.5, -9)
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	embers.emission_box_extents = Vector3(14, 0.2, 5)
	embers.direction = Vector3(0.3, 1, 0)
	embers.spread = 25.0
	embers.initial_velocity_min = 0.8
	embers.initial_velocity_max = 2.0
	embers.gravity = Vector3(0.2, 0.1, 0)
	var mote := SphereMesh.new()
	mote.radius = 0.04
	mote.height = 0.08
	mote.radial_segments = 4
	mote.rings = 2
	var mote_material := StandardMaterial3D.new()
	mote_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mote_material.albedo_color = Color("#ffb060")
	mote.material = mote_material
	embers.mesh = mote
	parent.add_child(embers)
	_camera = Camera3D.new()
	_camera.fov = 48.0
	_camera.far = 400.0
	parent.add_child(_camera)
	_camera.current = true
	_sway()


func _place(parent: Node3D, id: String, cells: Vector2i, at: Vector3, yaw_degrees: float, scale_factor: float) -> void:
	var built: Dictionary = Models3D.build_building(id, cells)
	var model: Node3D = built["root"] as Node3D
	model.position = at
	model.rotation_degrees.y = yaw_degrees
	model.scale = Vector3.ONE * scale_factor
	parent.add_child(model)


func _sway() -> void:
	var swing: float = sin(_time * 0.12)
	_camera.position = Vector3(-1.0 + swing * 3.0, 2.4, 19.0)
	_camera.look_at(Vector3(9.0 + swing * 1.5, 4.6, -10.0), Vector3.UP)


func _process(delta: float) -> void:
	if not is_visible_in_tree() or _camera == null:
		return
	_time += delta
	_sway()
