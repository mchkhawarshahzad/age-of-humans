extends SceneTree
## Road ribbon on a rolling test terrain, one row per material:
##   xvfb-run -a godot4 --rendering-method gl_compatibility --path . --script tools/shot_roads.gd -- out=/abs/file.png [tint=#a8a49a]
var n := 0
var out := "/tmp/roads.png"
var only := ""
func ground(x: float, z: float) -> float:
	return 0.0
func _process(_d) -> bool:
	n += 1
	if n == 1:
		for a in OS.get_cmdline_user_args():
			if a.begins_with("out="): out = a.substr(4)
			if a.begins_with("mat="): only = a.substr(4)
		var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color("#9bb5d6")
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color("#cfd6e8"); env.ambient_light_energy = 0.8
		var we := WorldEnvironment.new(); we.environment = env; root.add_child(we)
		var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, -30, 0); root.add_child(sun)
		var cells := {}
		for i in range(0, 20):
			cells[Vector2i(i, 3 + int(round(2.2 * sin(float(i) * 0.45))))] = true
		for i in range(1, 7):
			cells[Vector2i(9, 3 + i)] = true
		for i in range(1, 6):
			cells[Vector2i(13 + i, 3 - i)] = true
		for x in range(3, 6):
			for y in range(9, 12):
				cells[Vector2i(x, y)] = true
		var z0 := 0.0
		for mat in RoadRibbon.MATERIALS:
			if only != "" and mat != only: continue
			var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(60, 40); pm.subdivide_depth = 1; g.mesh = pm
			var gm := StandardMaterial3D.new(); gm.albedo_color = Color("#6f8a48"); g.material_override = gm
			g.position = Vector3(20, -0.05, 10 + z0); root.add_child(g)
			var mesh: ArrayMesh = RoadRibbon.build(cells, Callable(self, "ground"), mat, Color("#a8a49a"), 17, Vector2i(-1, -1), Vector2i(24, 16))
			var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.position = Vector3(0, 0, z0); root.add_child(mi)
			z0 += 50.0
			break
		var cam := Camera3D.new(); root.add_child(cam)
		cam.position = Vector3(16, 13, 22); cam.look_at(Vector3(16, 0, 8))
		cam.fov = 55
	if n == 12:
		root.get_texture().get_image().save_png(out)
		quit(); return true
	return false
