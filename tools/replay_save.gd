extends SceneTree
## Loads a real save and plays it forward headless, with the behaviour recorder on.
##   godot4 --headless --rendering-method dummy --audio-driver Dummy --fixed-fps 60 --path . \
##       --script tools/replay_save.gd -- save=/path/to/save.json days=6 [home=1] [sleep=1] [speed=8]
## Prints recorder warnings (with each villager's recent history), time per state, fire/bed trips,
## workplace staffing and production, so a bug seen in play can be reproduced and measured here.
var n := 0
var session
var sim
var save_path := ""
var days := 6
var speed := 8.0
var home := false
var sleep := false
var start_day := 0
var watch_id := -1
var stock_start := {}
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("save="): save_path = a.substr(5)
		if a.begins_with("days="): days = int(a.substr(5))
		if a.begins_with("speed="): speed = float(a.substr(6))
		if a.begins_with("watch="): watch_id = int(a.substr(6))
		if a == "home=1": home = true
		if a == "sleep=1": sleep = true

func _process(_d) -> bool:
	n += 1
	if n == 1: root.add_child(load("res://scenes/main/Main.tscn").instantiate())
	if n == 3:
		for c in root.get_children():
			if c.get("session") != null: session = c.get("session")
		session.main_menu.close(); session.hud.tutorial_dialog.close_modal()
		session.autosave_suspended = true
		var text := FileAccess.get_file_as_string(save_path)
		if text == "":
			print("REPLAY cannot read ", save_path); quit(); return true
		DirAccess.make_dir_recursive_absolute("user://saves")
		var out := FileAccess.open("user://saves/autosave.json", FileAccess.WRITE)
		out.store_string(text); out.close()
		var result: Dictionary = root.get_node("SaveManager").call("load_state", "autosave")
		if not bool(result.get("ok", false)):
			print("REPLAY load failed: ", result.get("error", "?")); quit(); return true
		session.raid_system.enabled = false
		print("REPLAY restored=", session.restore_state(result["state"]))
		session.daily_life.auto_home_visits = home
		session.daily_life.sleep_enabled = sleep
		session.behavior_recorder.enabled = true
		sim = root.get_node("SimulationManager")
		sim.set_speed(speed)
		start_day = session.calendar_manager.clock.total_days
		for r in session.resource_manager.definitions.keys():
			stock_start[r] = session.resource_manager.get_quantity(String(r))
		print("REPLAY start day=", start_day, " pop=", session.population_manager.get_population_count(), " buildings=", session.building_manager.get_count(), " home_visits=", home, " sleep=", sleep)
	if n > 3:
		sim.advance_real_seconds(1.0 / 60.0)
		if watch_id >= 0 and n % 60 == 0:
			var wn = session.population_manager.get_villager_node(watch_id)
			if wn != null:
				var wt = wn.data.current_task
				print("WATCH reached=%s countdown=%s fails=%s p=%.3f act=%d task=%s dest=%s pos=(%d,%d) path=%d state=%s wp=%d" % [wn.has_reached_destination(), session.population_manager._path_retry_countdown.get(watch_id, "-"), session.population_manager._path_failures.get(watch_id, {}).get("count", 0), session.daily_life.day_progress(), wn.data.activity, (wt.label if wt != null else "-"), (wt.destination if wt != null else "-"), wn.global_position.x, wn.global_position.y, wn.remaining_path().size(), wn.data.life_state, wn.data.workplace_id])
		if session.calendar_manager.clock.total_days >= start_day + days:
			_report()
			quit()
	return false

func _report() -> void:
	print("RECORDER ", session.behavior_recorder.report(25))
	print("TIME_BY_STATE ", session.behavior_recorder.time_by_state().slice(0, 10))
	var counts := {}
	for e in session.daily_life.transition_log:
		var key := "%s -> %s : %s" % [e["from"], e["to"], String(e["reason"]).substr(0, 60)]
		counts[key] = int(counts.get(key, 0)) + 1
	var keys := counts.keys()
	keys.sort_custom(func(a, b): return counts[a] > counts[b])
	for k in keys.slice(0, 12): print("TRANSITION x", counts[k], " ", k)
	var delta := {}
	for r in stock_start.keys():
		var now: int = session.resource_manager.get_quantity(String(r))
		if now != int(stock_start[r]): delta[r] = now - int(stock_start[r])
	print("STOCK_DELTA ", delta)
	var staffed := []
	for w in session.workplace_system.get_workplaces():
		var bid := int(w.get("building_id", -1))
		var inst = session.building_manager.get_instance(bid)
		if inst == null: continue
		staffed.append("%s#%d workers=%d working=%s stop=%s" % [inst.definition_id, bid, (w.get("workers", []) as Array).size(), session.workplace_system.is_working(bid), str(session.workplace_system.get_stop_reason(bid).get("kind", "-"))])
	print("WORKPLACES")
	for line in staffed: print("  ", line)
	var needs := []
	for id in session.population_manager.villagers.keys():
		var d = session.population_manager.villagers[id]
		needs.append("#%d %s h=%d t=%d f=%d wp=%d state=%s" % [d.id, d.profession_id, d.hunger, d.thirst, d.fatigue, d.workplace_id, d.life_state])
	print("VILLAGERS")
	for line in needs: print("  ", line)
