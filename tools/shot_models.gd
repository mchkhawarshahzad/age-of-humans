extends SceneTree
## Renders buildings side by side on a plain ground (software GL):
##   xvfb-run -a godot4 --rendering-method gl_compatibility --path . --script tools/shot_models.gd -- out=/abs/file.png ids=stable,siege_workshop,house cells=4 variants=0,1,2
var n := 0
var out := "/tmp/models.png"
var damage: float = 0.0
var ids: PackedStringArray = ["stable", "siege_workshop"]
var cells := 4
var variants: PackedStringArray = []
var civ := ""
var stage := 0
var civs: PackedStringArray = []
var stages: PackedStringArray = []
var sites: PackedStringArray = []   # site=0.2,0.5,0.9 renders construction sites at those progress values
func _process(_d) -> bool:
	n += 1
	if n == 1:
		for a in OS.get_cmdline_user_args():
			if a.begins_with("out="): out = a.substr(4)
			if a.begins_with("damage="): damage = float(a.substr(7))
			if a.begins_with("ids="): ids = a.substr(4).split(",")
			if a.begins_with("cells="): cells = int(a.substr(6))
			if a.begins_with("variants="): variants = a.substr(9).split(",")
			if a.begins_with("civ="): civ = a.substr(4)
			if a.begins_with("stage="): stage = int(a.substr(6))
			if a.begins_with("civs="): civs = a.substr(5).split(",")
			if a.begins_with("stages="): stages = a.substr(7).split(",")
			if a.begins_with("site="): sites = a.substr(5).split(",")
		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color("#9bb7d4")
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.8, 0.82, 0.9)
		env.ambient_light_energy = 0.7
		var we := WorldEnvironment.new(); we.environment = env; root.add_child(we)
		var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, -30, 0); root.add_child(sun)
		var ground := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(80, 30); ground.mesh = pm
		var gm := StandardMaterial3D.new(); gm.albedo_color = Color("#6a8a4a"); ground.material_override = gm; root.add_child(ground)
		var count := ids.size() if variants.is_empty() else variants.size()
		if not civs.is_empty(): count = civs.size()
		if not stages.is_empty(): count = stages.size()
		if not sites.is_empty(): count = sites.size()
		var step := 8.0
		for i in range(count):
			var id: String = ids[0] if (not sites.is_empty() or not civs.is_empty() or not stages.is_empty() or not variants.is_empty()) else ids[i]
			var this_civ := civs[i] if not civs.is_empty() else civ
			var this_stage := int(stages[i]) if not stages.is_empty() else stage
			var v := -1 if variants.is_empty() else int(variants[i])
			var built: Dictionary = Models3D.build_building(id, Vector2i(cells, cells), 1, 0, false, v, this_civ, this_stage)
			var node := built["root"] as Node3D
			node.position = Vector3((float(i) - float(count - 1) * 0.5) * step, 0, 0)
			root.add_child(node)
			if not sites.is_empty():
				var progress := float(sites[i])
				node.add_child(Models3D.scaffold(Vector2i(cells, cells)))
				node.add_child(Models3D.site_materials(Vector2i(cells, cells), progress))
				var top := 0.0
				for m in node.find_children("*", "MeshInstance3D", true, false):
					top = maxf(top, (m as MeshInstance3D).get_aabb().end.y)
				var cut: float = top * 1.05 * progress
				for m in node.find_children("*", "MeshInstance3D", true, false):
					(m as MeshInstance3D).set_instance_shader_parameter("build_cut", cut)
			if damage > 0.0:
				node.add_child(Models3D.damage_geometry(Vector2i(cells, cells), 2.5, damage * float(i + 1) / float(count), i))
		var cam := Camera3D.new(); root.add_child(cam)
		var span := float(count) * step * 0.35 + 4.0
		cam.position = Vector3(0, span * 0.55, span * 0.9)
		cam.look_at(Vector3(0, 1.5, 0))
	if n == 12:
		root.get_texture().get_image().save_png(out)
		quit(); return true
	return false
