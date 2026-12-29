extends SceneTree
## Renders the New Skirmish page: top of the form, then scrolled to the bottom.
## xvfb-run -a -s "-screen 0 1024x600x24" godot4 --rendering-method gl_compatibility --path . --script tools/screenshot_menu.gd -- out=/abs/dir
var n := 0
var out := "/tmp"
var session: Node = null

func _process(_d) -> bool:
	n += 1
	if n == 1:
		for a in OS.get_cmdline_user_args():
			if a.begins_with("out="): out = a.substr(4)
		DirAccess.make_dir_recursive_absolute(out)
		root.add_child(load("res://scenes/main/Main.tscn").instantiate())
	if n == 100:
		for c in root.get_children():
			if c.get("session") != null: session = c.get("session")
		session.main_menu.open("skirmish")
	if n == 160:
		root.get_viewport().get_texture().get_image().save_png(out + "/skirmish_top.png")
		var sc: ScrollContainer = session.main_menu._scroll
		print("SCROLL max=", sc.get_v_scroll_bar().max_value, " page=", sc.get_v_scroll_bar().page)
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_WHEEL_DOWN
		ev.pressed = true
		ev.position = sc.get_global_rect().get_center()
		ev.global_position = ev.position
		for _i in 30:
			sc.get_viewport().push_input(ev)
	if n == 190:
		var sc2: ScrollContainer = session.main_menu._scroll
		print("SCROLLED to ", sc2.scroll_vertical)
		root.get_viewport().get_texture().get_image().save_png(out + "/skirmish_bottom.png")
		quit()
	return false
