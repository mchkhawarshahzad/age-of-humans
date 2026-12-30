extends SceneTree
## Runs the F5 script probe on a save (3D drawing switched off, so the table is about the game's own code):
##   xvfb-run -a godot4 --rendering-method gl_compatibility --path . --script tools/bench_scriptprobe.gd -- save=/abs/save.json
var n := 0
var session
var save_path := ""
var _loaded := false
var _started := false

func _process(_d) -> bool:
	n += 1
	if n == 1:
		for a in OS.get_cmdline_user_args():
			if a.begins_with("save="): save_path = a.substr(5)
		root.add_child(load("res://scenes/main/Main.tscn").instantiate())
	if n == 3:
		for c in root.get_children():
			if c.get("session") != null: session = c.get("session")
		session.main_menu.close(); session.hud.tutorial_dialog.close_modal()
		DirAccess.make_dir_recursive_absolute("user://saves/named")
		var src := FileAccess.open(save_path, FileAccess.READ)
		var dst := FileAccess.open("user://saves/named/bench.json", FileAccess.WRITE)
		dst.store_string(src.get_as_text()); dst.close(); src.close()
		_load()
	if _loaded and n == 200 and not _started:
		_started = true
		root.get_node("SimulationManager").set_speed(1.0)
		root.get_viewport().disable_3d = true
		session.perf_overlay.visible = true
		session.perf_overlay.set_process(true)
		session.perf_overlay.start_script_probe()
	if _started and session.perf_overlay.sp_text != "":
		print("PROBE\n", session.perf_overlay.sp_text)
		quit(); return true
	return false

func _load() -> void:
	var ok: bool = await root.get_node("GameManager").load_game_with_screen("named:bench")
	print("LOAD ", ok)
	_loaded = true
	n = 150
