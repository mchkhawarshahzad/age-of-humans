extends SceneTree
## Renders the real 3D view of a map type and saves PNGs (software GL, so slow but real).
##   xvfb-run -a godot4 --rendering-method gl_compatibility --path . --script tools/screenshot_map.gd -- type=islands seed=7 out=/abs/dir
var n := 0
var session
var type_id := "classic"
var seed_value := 7
var out := "/tmp/shots"
var look := Vector2(-1, -1)
var time_of_day := -1.0
var start_season := ""
var start_weather := ""
var snap_weather := false
var flash := false
var zoom_steps := 0

func _process(_d) -> bool:
	n += 1
	if n == 1:
		for a in OS.get_cmdline_user_args():
			if a.begins_with("type="): type_id = a.substr(5)
			if a.begins_with("size="): load("res://scripts/world/MapSizes.gd").forced_index = int(a.substr(5))
			if a.begins_with("seed="): seed_value = int(a.substr(5))
			if a.begins_with("out="): out = a.substr(4)
			if a.begins_with("look="): look = Vector2(float(a.substr(5).split(",")[0]), float(a.substr(5).split(",")[1]))
			if a.begins_with("zoom="): zoom_steps = int(a.substr(5))
			if a.begins_with("time="): time_of_day = float(a.substr(5))
			if a.begins_with("season="): start_season = a.substr(7)
			if a.begins_with("weather="): start_weather = a.substr(8)
			if a == "snap=1": snap_weather = true
			if a == "flash=1": flash = true
		DirAccess.make_dir_recursive_absolute(out)
		root.add_child(load("res://scenes/main/Main.tscn").instantiate())
	if n == 3:
		for c in root.get_children():
			if c.get("session") != null: session = c.get("session")
		session.main_menu.close(); session.hud.tutorial_dialog.close_modal()
		session.next_map_type = type_id
		session.next_start_season = start_season
		session.next_start_weather = start_weather
		session.next_start_time = time_of_day
		session.start_new_game(seed_value)
	if n == 6 and time_of_day >= 0.0:
		root.get_node("SimulationManager").set_paused(true)
	if false:
		root.get_node("SimulationManager").set_paused(true)
		session.calendar_manager.clock.restore(session.calendar_manager.clock.total_days, time_of_day)
	if n == 7:
		session.fog.reveal_everything()
	if n == 8:
		if look.x >= 0.0:
			session.camera_controller.center_on(look * 32.0)
		for _i in range(absi(zoom_steps)):
			session.camera_controller.apply_zoom(1 if zoom_steps > 0 else -1, Vector2(640, 360))
	if n == 100 and snap_weather:
		# Skip the slow soaking so a still shows the finished wet ground.
		session.view3d._wet = session.view3d._wet_target
		session.view3d._renderer.set_wet(session.view3d._wet)
	if n == 149 and flash:
		session.view3d._flash = 1.0
	if n == 30 or n == 150:
		var img: Image = root.get_texture().get_image()
		img.save_png("%s/%s_%d_%d.png" % [out, type_id, seed_value, n])
		print("SHOT ", type_id, " ", n, " ", img.get_size())
	if n == 151:
		quit(); return true
	return false
