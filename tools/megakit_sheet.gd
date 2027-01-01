extends SceneTree
## Evaluation sheet of the Medieval Village MegaKit pieces: page=0..N, 40 pieces per page.
var n := 0
var names: Array = []
func _aabb(node: Node, xf: Transform3D, box: Array) -> void:
	if node is Node3D: xf = xf * (node as Node3D).transform
	if node is MeshInstance3D and (node as MeshInstance3D).mesh:
		var b: AABB = xf * (node as MeshInstance3D).mesh.get_aabb()
		box[0] = b if box[0] == null else (box[0] as AABB).merge(b)
	for c in node.get_children(): _aabb(c, xf, box)
func _process(_d) -> bool:
	n += 1
	if n == 1:
		var page := 0; var out := "/tmp/mks.png"
		for a in OS.get_cmdline_user_args():
			if a.begins_with("page="): page = int(a.substr(5))
			if a.begins_with("out="): out = a.substr(4)
		set_meta("out", out)
		var d := DirAccess.open("res://assets/models/megakit")
		for f in d.get_files():
			if f.ends_with(".gltf"): names.append(f.get_basename())
		names.sort()
		var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color("#8fa7c0")
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.85,0.85,0.9); env.ambient_light_energy = 0.9
		var we := WorldEnvironment.new(); we.environment = env; root.add_child(we)
		var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50,-30,0); root.add_child(sun)
		var cols := 8
		var items := names.slice(page*40, page*40+40)
		for i in items.size():
			var m: Node3D = (load("res://assets/models/megakit/%s.gltf" % items[i]) as PackedScene).instantiate()
			var box := [null]; _aabb(m, Transform3D.IDENTITY, box)
			var bb: AABB = box[0]
			var s: float = 2.2 / maxf(0.01, maxf(bb.size.x, maxf(bb.size.y, bb.size.z)))
			m.scale = Vector3.ONE * s
			var c: Vector3 = bb.get_center() * s
			m.position = Vector3((i % cols) * 3.0 - c.x, -(i / cols) * 3.2 - c.y, -c.z)
			m.rotation.y = 0
			root.add_child(m)
			var l := Label3D.new(); l.text = items[i]; l.font_size = 40; l.pixel_size = 0.0045; l.position = Vector3((i % cols) * 3.0, -(i / cols) * 3.2 - 1.45, 1.0); l.no_depth_test = true; root.add_child(l)
		var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 17.5; root.add_child(cam)
		cam.position = Vector3(10.5, -7.5, 20); cam.rotation_degrees = Vector3(-12, 12, 0)
		root.size = Vector2i(1800, 1000)
	if n == 14:
		root.get_texture().get_image().save_png(get_meta("out")); quit(); return true
	return false
