extends SceneTree
## Whole-frame wall time of a fresh game on a given map size, and what each part of the interface costs:
##   godot4 --headless --rendering-method dummy --path . --script tools/bench_newgame.gd -- size=3
var n := 0
var session
var size_index := 3
var phase := 0
var frames := 0
var started := 0
var names: Array = []
var hide_list: Array = []

func _process(_d) -> bool:
	n += 1
	if n == 1:
		for a in OS.get_cmdline_user_args():
			if a.begins_with("size="): size_index = int(a.substr(5))
		load("res://scripts/world/MapSizes.gd").forced_index = size_index
		root.add_child(load("res://scenes/main/Main.tscn").instantiate())
	if n == 3:
		for c in root.get_children():
			if c.get("session") != null: session = c.get("session")
		session.main_menu.close(); session.hud.tutorial_dialog.close_modal()
		session.next_map_type = "classic"
		session.start_new_game(7)
	if n == 200:
		print("MAP ", session.grid.size)
		# phase 0 = everything; then hide one top-level child of the session at a time
		root.get_viewport().disable_3d = true
		var hud_root: Node = session.hud.get_node("HUDRoot")
		for c in hud_root.get_children():
			if c is CanvasItem or c is CanvasLayer:
				hide_list.append(c)
		print("HUD descendants ", _count(session.hud), " nodes in tree ", _count(root))
		started = Time.get_ticks_usec()
	if n > 200:
		frames += 1
		if frames == 20:
			var ms: float = float(Time.get_ticks_usec() - started) / frames / 1000.0
			var label: String = "everything" if phase == 0 else "hidden: " + names[phase - 1]
			print("FRAME %-40s %.1f ms" % [label, ms])
			if phase > 0:
				var node = hide_list[phase - 1]
				node.visible = true
			if phase >= hide_list.size():
				quit(); return true
			phase += 1
			var next = hide_list[phase - 1]
			names.append(String(next.name) + " (" + next.get_class() + ")")
			next.visible = false
			frames = 0
			started = Time.get_ticks_usec()
	return false

func _count(node: Node) -> int:
	var total := 1
	for c in node.get_children():
		total += _count(c)
	return total
