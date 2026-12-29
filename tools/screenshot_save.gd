extends SceneTree
## Loads a save file and renders the real 3D view (software GL): fog revealed, camera on the keep.
##   xvfb-run -a godot4 --rendering-method gl_compatibility --path . --script tools/screenshot_save.gd -- save=/abs/save.json out=/abs/dir [look=x,y zoom=n time=0..1]
var n := 0
var session
var save_path := ""
var out := "/tmp/shots"
var look := Vector2(-1, -1)
var zoom_steps := 0
var time_of_day := -1.0
var open_settings := false
var damage := false
var shot_frame := 260
var locale := ""
var _loaded := false

func _process(_d) -> bool:
	n += 1
	if n == 1:
		for a in OS.get_cmdline_user_args():
			if a.begins_with("save="): save_path = a.substr(5)
			if a.begins_with("out="): out = a.substr(4)
			if a.begins_with("look="): look = Vector2(float(a.substr(5).split(",")[0]), float(a.substr(5).split(",")[1]))
			if a.begins_with("zoom="): zoom_steps = int(a.substr(5))
			if a.begins_with("time="): time_of_day = float(a.substr(5))
			if a == "settings=1": open_settings = true
			if a == "damage=1":
				damage = true
				shot_frame = 420
			if a.begins_with("locale="): locale = a.substr(7)
		DirAccess.make_dir_recursive_absolute(out)
		root.add_child(load("res://scenes/main/Main.tscn").instantiate())
	if n == 3:
		for c in root.get_children():
			if c.get("session") != null: session = c.get("session")
		session.main_menu.close(); session.hud.tutorial_dialog.close_modal()
		DirAccess.make_dir_recursive_absolute("user://saves/named")
		var src := FileAccess.open(save_path, FileAccess.READ)
		if src == null:
			print("CANNOT OPEN ", save_path)
			quit(); return true
		var dst := FileAccess.open("user://saves/named/shot.json", FileAccess.WRITE)
		dst.store_string(src.get_as_text()); dst.close(); src.close()
		_load()
	if _loaded and n == 200:
		session.fog.reveal_everything()
		root.get_node("SimulationManager").set_paused(true)
		if time_of_day >= 0.0:
			session.calendar_manager.clock.restore(session.calendar_manager.clock.total_days, time_of_day)
		var c: Vector2 = look * 32.0 if look.x >= 0.0 else session.military_system.get_keep_position()
		session.camera_controller.center_on(c)
		for _i in range(absi(zoom_steps)):
			session.camera_controller.apply_zoom(1 if zoom_steps > 0 else -1, Vector2(640, 360))
	if _loaded and n == 205 and damage:
		for b in session.building_manager.get_all():
			b.health = session.building_manager.max_health_of(b.definition_id) * 0.2
	if _loaded and n == 230 and open_settings:
		if locale != "":
			TranslationServer.set_locale(locale)
		session.hud.settings_dialog.open_modal()
	if _loaded and n == shot_frame:
		var img: Image = root.get_texture().get_image()
		img.save_png("%s/save_view.png" % out)
		print("SHOT ", img.get_size(), " villagers=", session.population_manager.get_population_count(), " buildings=", session.building_manager.get_count())
		quit(); return true
	return false

func _load() -> void:
	var ok: bool = await root.get_node("GameManager").load_game_with_screen("named:shot")
	print("LOAD ", ok)
	_loaded = true
	n = 150
