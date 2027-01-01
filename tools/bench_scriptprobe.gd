extends SceneTree
## Runs the F5 script probe on a save (3D drawing switched off, so the table is about the game's own code):
##   xvfb-run -a godot4 --rendering-method gl_compatibility --path . --script tools/bench_scriptprobe.gd -- save=/abs/save.json
var n := 0
var session
var save_path := ""
var stress := 0
var _loaded := false
var _started := false

func _process(_d) -> bool:
	n += 1
	if n == 1:
		for a in OS.get_cmdline_user_args():
			if a.begins_with("save="): save_path = a.substr(5)
			if a.begins_with("stress="): stress = int(a.substr(7))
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
		if stress > 0:
			_make_stress()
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


## A crowded settlement: `stress` extra houses, a walled ring, and a villager for every three houses.
func _make_stress() -> void:
	var keep_cell: Vector2i = session.grid.world_to_cell(session.military_system.get_keep_position())
	var made := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var tries := 0
	while made < stress and tries < stress * 20:
		tries += 1
		var cell := keep_cell + Vector2i(rng.randi_range(-44, 44), rng.randi_range(-44, 44))
		if session.building_manager.add_building("house", cell, 0, GameEnums.BuildingState.COMPLETE, true, 1.0) != null:
			made += 1
	var walls := 0
	for i in range(-46, 47):
		for c in [keep_cell + Vector2i(i, -46), keep_cell + Vector2i(i, 46), keep_cell + Vector2i(-46, i), keep_cell + Vector2i(46, i)]:
			if session.building_manager.add_building("wall", c, 0, GameEnums.BuildingState.COMPLETE, true, 1.0) != null:
				walls += 1
	var keep_id: int = session.building_manager.get_at_cell(keep_cell).id if session.building_manager.get_at_cell(keep_cell) != null else -1
	var people := 0
	for k in range(made / 3):
		if session.population_manager.create_villager(keep_id, session.grid.cell_to_world(keep_cell + Vector2i(rng.randi_range(-8, 8), rng.randi_range(8, 14)))) > 0:
			people += 1
	print("STRESS houses=", made, " walls=", walls, " villagers=", people, " total_buildings=", session.building_manager.get_count())
