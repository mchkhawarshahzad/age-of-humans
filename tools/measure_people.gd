extends SceneTree
## Counts draw calls for a crowd of soldiers and villagers seen from a near and a far camera (software GL):
##   xvfb-run -a godot4 --rendering-method gl_compatibility --path . --script tools/measure_people.gd
var n := 0
var cam: Camera3D
var results := []
func _process(_d) -> bool:
	n += 1
	if n == 1:
		var env := Environment.new(); env.background_mode = Environment.BG_COLOR
		var we := WorldEnvironment.new(); we.environment = env; root.add_child(we)
		root.add_child(DirectionalLight3D.new())
		var civs: Array[String] = ["chinese", "mongol", "turkish", "indian"]
		for i in range(60):
			var prof: String = ["soldier", "archer", "farmer", "woodcutter"][i % 4]
			var rig: Dictionary = Models3D.build_person(prof, i)
			var fights: bool = i % 4 < 2
			Models3D.add_civ_outfit(rig, civs[i % 4], i, fights)
			if fights:
				Models3D.add_civ_gear(rig, civs[i % 4])
			var node := rig["root"] as Node3D
			node.position = Vector3((i % 10) * 1.2 - 5.4, 0, (i / 10) * 1.2 - 3.0)
			root.add_child(node)
		cam = Camera3D.new(); root.add_child(cam)
	if n == 3:
		cam.position = Vector3(0, 12, 30); cam.look_at(Vector3(0, 0.5, 0))
	if n == 6:
		results.append("near (%.0f m): %d draw calls" % [cam.position.distance_to(Vector3.ZERO), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
		cam.position = Vector3(0, 40, 100); cam.look_at(Vector3(0, 0.5, 0))
	if n == 9:
		results.append("far (%.0f m): %d draw calls" % [cam.position.distance_to(Vector3.ZERO), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
		for r in results: print("MEASURE ", r)
		quit(); return true
	return false
