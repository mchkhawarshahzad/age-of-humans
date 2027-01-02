extends SceneTree

## Demo scene for visual approval: town centre, house, barracks, archery range, well, a connected wall with a gate, a road
## and a bridge over a river, with villagers, a swordsman, a spearman, an archer and a mounted knight, seen from the
## game's strategy camera (50 degree field of view, 52 degree pitch). Software GL; terrain is a flat stand-in.
##   xvfb-run -a godot4 --rendering-method gl_compatibility --path . --script tools/demo_scene.gd -- civ=chinese out=/tmp/demo.png [stage=3] [zoom=1.5]
var n := 0
var civ := "chinese"
var out := "/tmp/demo.png"
var stage := 3
var zoom := 1.5
var focus := Vector3(1.0, 0.0, -2.0)
var _people: Array[Dictionary] = []

func _place(id: String, cells: Vector2i, at: Vector3, rot: float = 0.0, level: int = 1) -> Node3D:
	var built: Dictionary = Models3D.build_building(id, cells, level, 0, false, -1, civ, stage)
	var node: Node3D = built["root"]
	node.position = at
	node.rotation.y += rot
	root.add_child(node)
	return node

func _dirt(at: Vector3) -> void:
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(2.0, 0.05, 2.0); mi.mesh = bm
	var m := StandardMaterial3D.new(); m.albedo_color = Color("#8d7752"); m.roughness = 1.0; mi.material_override = m
	mi.position = at + Vector3(0, 0.02, 0); root.add_child(mi)

func _process(_d) -> bool:
	n += 1
	if n == 1:
		for a in OS.get_cmdline_user_args():
			if a.begins_with("civ="): civ = a.substr(4)
			if a.begins_with("out="): out = a.substr(4)
			if a.begins_with("stage="): stage = int(a.substr(6))
			if a.begins_with("zoom="): zoom = float(a.substr(5))
			if a.begins_with("focus="): focus = Vector3(float(a.substr(6).split(",")[0]), 0.0, float(a.substr(6).split(",")[1]))
		root.size = Vector2i(1600, 900)
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color("#a9c4de")
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.82, 0.84, 0.92)
		env.ambient_light_energy = 0.55
		var we := WorldEnvironment.new(); we.environment = env; root.add_child(we)
		var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-48, -32, 0); sun.shadow_enabled = true
		sun.directional_shadow_max_distance = 80.0; sun.light_energy = 1.15; sun.light_color = Color("#fff1d8"); root.add_child(sun)
		var ground := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(120, 90); ground.mesh = pm
		var gm := StandardMaterial3D.new(); gm.albedo_color = Color("#587338"); gm.roughness = 1.0; ground.material_override = gm; root.add_child(ground)
		var river := MeshInstance3D.new(); var rm := PlaneMesh.new(); rm.size = Vector2(26, 4.4); river.mesh = rm
		var wm := StandardMaterial3D.new(); wm.albedo_color = Color("#2f6f96"); wm.roughness = 0.2; river.material_override = wm
		river.position = Vector3(22, 0.02, -1.0); root.add_child(river)
		# Buildings (cell = 2 m)
		_place("keep", Vector2i(3, 3), Vector3(-6, 0, -8), 0.0, 1)
		_place("house", Vector2i(2, 2), Vector3(-15, 0, -8))
		_place("barracks", Vector2i(3, 3), Vector3(2.5, 0, -8))
		_place("archery_range", Vector2i(3, 2), Vector3(10.5, 0, -8))
		_place("well", Vector2i(2, 2), Vector3(-15, 0, -1.5))
		for k in range(-9, 7):
			_dirt(Vector3(float(k) * 2.0 + 1.0, 0.0, -1.0))
		for k in range(-7, 8):
			var x: float = float(k) * 2.0
			if absf(x) < 4.5:
				continue
			Models3D.set_wall_links(0b0101)
			var links: int = 0b0101
			if k == -7: links = 0b0001
			if k == 7: links = 0b0100
			Models3D.set_wall_links(links)
			_place("wall", Vector2i(1, 1), Vector3(x, 0, 7.0), 0.0, 2)
		Models3D.set_wall_links(0)
		_place("gate", Vector2i(4, 1), Vector3(0, 0, 7.0), 0.0, 3)
		_place("bridge", Vector2i(2, 2), Vector3(18, 0, -1.0))
		for i in range(4):
			_dirt(Vector3(18, 0.0, 3.0 + float(i) * 2.0))
			_dirt(Vector3(18, 0.0, -5.0 - float(i) * 2.0))
		# People on the street
		var cast: Array = [["builder", -11.0, false], ["farmer", -9.6, false], ["soldier", -5.0, true], ["spearman", -3.5, true], ["archer", -2.0, true], ["knight", 2.5, true]]
		for i in range(cast.size()):
			var prof: String = cast[i][0]
			var rig: Dictionary = Models3D.build_person(prof, 7 + i * 3)
			Models3D.dye_cloth(rig["root"] as Node3D, Models3D.clothing_color(0, 7 + i * 3))
			Models3D.add_civ_outfit(rig, civ, 7 + i * 3, cast[i][2])
			if cast[i][2]:
				Models3D.add_civ_gear(rig, civ)
			if prof == "knight":
				Models3D.mount_horse(rig, Color("#8a5a36"))
				Models3D.animate_horse(rig, 0.0, 0.0)
			var node := rig["root"] as Node3D
			node.position = Vector3(float(cast[i][1]), 0, 0.6)
			node.rotation.y = deg_to_rad(20.0)
			root.add_child(node)
			_people.append(rig)
		var cam := Camera3D.new(); root.add_child(cam)
		cam.fov = 50.0
		var pitch := deg_to_rad(52.0)
		var target := focus
		var dist: float = 38.0 / zoom
		cam.position = target + Vector3(0, sin(pitch), cos(pitch)) * dist
		cam.look_at(target)
	if n == 3:
		for rig in _people:
			if rig.has("anim"):
				var player: AnimationPlayer = rig["anim"]
				for c in ["idle", "walk"]:
					if player.has_animation(c):
						player.play(c); player.seek(0.3, true); break
	if n == 14:
		root.get_texture().get_image().save_png(out)
		quit(); return true
	return false
