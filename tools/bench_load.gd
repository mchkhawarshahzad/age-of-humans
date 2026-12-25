extends SceneTree
## Times loading the "bench" save under a real renderer: per-stage cost from the session's own
## stage timings, the total, and the frames that follow (view rebuild). Run with xvfb-run.
##   xvfb-run -a godot4 --rendering-method gl_compatibility --path . --script tools/bench_load.gd
var n := 0
var session
var t0 := 0
var frame_log: Array = []
var _loaded := false

func _process(_d) -> bool:
	n += 1
	if n == 1: root.add_child(load("res://scenes/main/Main.tscn").instantiate())
	if n == 3:
		for c in root.get_children():
			if c.get("session") != null: session = c.get("session")
		session.main_menu.close(); session.hud.tutorial_dialog.close_modal()
		t0 = Time.get_ticks_usec()
		_run()
	if _loaded and frame_log.size() < 12:
		frame_log.append(Time.get_ticks_usec())
	if _loaded and frame_log.size() >= 12:
		var diffs := []
		for i in range(1, frame_log.size()): diffs.append(snappedf((frame_log[i] - frame_log[i - 1]) / 1000.0, 0.1))
		print("FRAMES_AFTER_MS ", diffs)
		quit(); return true
	return false

func _run() -> void:
	var gm = root.get_node("GameManager")
	# `old=1` reproduces the previous behaviour: load on the main thread with no loading screen.
	var ok: bool
	if OS.get_cmdline_user_args().has("old=1"):
		gm.set("current_slot", "bench"); root.get_node("SaveManager").current_slot = "bench"; ok = gm.load_game()
		await process_frame
	else:
		ok = await gm.load_game_with_screen("bench")
	var total: float = float(Time.get_ticks_usec() - t0) / 1000.0
	print("LOAD ok=", ok, " total_ms=", snappedf(total, 1.0))
	for row in session.load_timings: print("  STAGE %-55s %8.1f ms" % [row[0], row[1]])
	print("VILLAGERS ", session.population_manager.get_population_count(), " BUILDINGS ", session.building_manager.get_count())
	_loaded = true
