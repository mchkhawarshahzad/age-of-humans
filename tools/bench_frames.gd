extends SceneTree
## Whole-frame script cost on a save, paused and at each speed (the numbers the F3 overlay cannot give):
##   xvfb-run -a godot4 --rendering-method gl_compatibility --path . --script tools/bench_frames.gd -- save=/abs/save.json
var n := 0
var session
var save_path := ""
var _loaded := false
var phase := -1
var frames := 0
var started := 0
var sum_process := 0.0
var phase_start := 0

const PHASES: Array = [["paused", 0.0], ["paused-no3d", 0.0], ["speed 1-no3d", 1.0], ["speed 1", 1.0]]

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
	if _loaded and n >= 200:
		if phase >= 0:
			frames += 1
			sum_process += Performance.get_monitor(Performance.TIME_PROCESS)
			if frames >= 60:
				print("FRAME %-8s process %.1f ms, wall %.1f ms per frame" % [PHASES[phase][0], sum_process / frames * 1000.0, float(Time.get_ticks_usec() - phase_start) / frames / 1000.0])
		if phase < 0 or frames >= 60:
			phase += 1
			frames = 0
			sum_process = 0.0
			phase_start = Time.get_ticks_usec()
			if phase >= PHASES.size():
				quit(); return true
			var sim = root.get_node("SimulationManager")
			sim.set_paused(PHASES[phase][1] == 0.0)
			if PHASES[phase][1] > 0.0:
				sim.set_speed(PHASES[phase][1])
			root.get_viewport().disable_3d = String(PHASES[phase][0]).contains("no3d")
			session.fog.reveal_everything()
	return false

func _load() -> void:
	var ok: bool = await root.get_node("GameManager").load_game_with_screen("named:bench")
	print("LOAD ", ok)
	_loaded = true
	n = 150
