extends SceneTree
## Renders one soldier per civilization (software GL):
##   xvfb-run -a godot4 --rendering-method gl_compatibility --path . --script tools/shot_soldiers.gd -- out=/abs/file.png
var n := 0
var out := "/tmp/soldiers.png"
func _process(_d) -> bool:
	n += 1
	if n == 1:
		for a in OS.get_cmdline_user_args():
			if a.begins_with("out="): out = a.substr(4)
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color("#9bb7d4")
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.8, 0.82, 0.9)
		env.ambient_light_energy = 0.8
		var we := WorldEnvironment.new(); we.environment = env; root.add_child(we)
		var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-45, -30, 0); root.add_child(sun)
		var i := 0
		for civ: String in Civilizations.ids():
			var rig: Dictionary = Models3D.build_person("raider", 3)
			var look: Dictionary = Civilizations.info(civ).get("army_look", {}) as Dictionary
			Models3D.dye_cloth(rig["root"] as Node3D, Color(String(look.get("tunic", "#a02a24"))), 0.8)
			Models3D.add_civ_gear(rig, civ)
			(rig["root"] as Node3D).position = Vector3(float(i) * 1.4 - 2.1, 0, 0)
			root.add_child(rig["root"] as Node3D)
			i += 1
		var cam := Camera3D.new(); root.add_child(cam)
		cam.position = Vector3(0, 1.5, 5.0)
		cam.look_at(Vector3(0, 1.0, 0))
	if n == 12:
		root.get_texture().get_image().save_png(out)
		quit(); return true
	return false
