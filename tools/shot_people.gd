extends SceneTree
## Renders people of every culture side by side (software GL):
##   xvfb-run -a godot4 --rendering-method gl_compatibility --path . --script tools/shot_people.gd -- out=/abs/file.png profs=farmer,builder,soldier,archer [clip=walk t=0.3]
var n := 0
var out := "/tmp/people.png"
var yaw_deg := 0.0
var clip := ""
var clip_time := 0.3
var only_row := -1
var cam_x := 2.5
var cam_z := 4.0
var profs: PackedStringArray = ["woodcutter", "farmer", "builder", "soldier", "archer"]
func _process(_d) -> bool:
	n += 1
	if n == 1:
		for a in OS.get_cmdline_user_args():
			if a.begins_with("out="): out = a.substr(4)
			if a.begins_with("profs="): profs = a.substr(6).split(",")
			if a.begins_with("clip="): clip = a.substr(5)
			if a.begins_with("cam="): cam_x = float(a.substr(4).split(",")[0]); cam_z = float(a.substr(4).split(",")[1])
			if a.begins_with("row="): only_row = int(a.substr(4))
			if a.begins_with("yaw="): yaw_deg = float(a.substr(4))
			if a.begins_with("t="): clip_time = float(a.substr(2))
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color("#9bb7d4")
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.8, 0.82, 0.9)
		env.ambient_light_energy = 0.7
		var we := WorldEnvironment.new(); we.environment = env; root.add_child(we)
		var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, -30, 0); root.add_child(sun)
		var ground := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(40, 20); ground.mesh = pm
		var gm := StandardMaterial3D.new(); gm.albedo_color = Color("#6a8a4a"); ground.material_override = gm; root.add_child(ground)
		var civs: Array[String] = ["chinese", "mongol", "turkish", "indian"]
		for row in range(civs.size()):
			if only_row >= 0 and row != only_row: continue
			var zrow := 0.0 if only_row >= 0 else (float(row) - 1.5) * -1.5
			for col in range(profs.size()):
				var prof: String = profs[col]
				var rig: Dictionary = Models3D.build_person(prof, row * 7 + col)
				Models3D.dye_cloth(rig["root"] as Node3D, Models3D.clothing_color(0, row * 7 + col))
				var fights: bool = ["soldier", "archer", "spearman", "knight"].has(prof)
				Models3D.add_civ_outfit(rig, civs[row], row * 7 + col, fights)
				if fights:
					Models3D.add_civ_gear(rig, civs[row])
				if clip != "" and rig.has("anim"):
					var player: AnimationPlayer = rig["anim"]
					if player.has_animation(clip):
						player.play(clip)
						player.seek(clip_time, true)
				if prof == "knight":
					Models3D.mount_horse(rig, Color("#8a5a36") if col % 2 == 0 else Color("#4a3a30"))
					Models3D.animate_horse(rig, 0.0, 0.0)
				var node := rig["root"] as Node3D
				node.position = Vector3((float(col) - float(profs.size() - 1) * 0.5) * 1.4, 0, zrow)
				node.rotation.y = deg_to_rad(yaw_deg)
				root.add_child(node)
		var cam := Camera3D.new(); root.add_child(cam)
		cam.position = Vector3(cam_x, 1.3, cam_z)
		cam.look_at(Vector3(0, 1.1, 0))
	if n == 12:
		root.get_texture().get_image().save_png(out)
		quit(); return true
	return false
