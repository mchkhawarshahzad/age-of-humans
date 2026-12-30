extends SceneTree
## Times the 3D view's per-frame steps on a save (script cost only; the renderer does not matter):
##   xvfb-run -a godot4 --rendering-method gl_compatibility --path . --script tools/bench_view.gd -- save=/abs/save.json [runs=200]
var n := 0
var session
var save_path := ""
var runs := 200
var _loaded := false

const STEPS: Array[String] = [
	"_update_territory_border", "_update_sun", "_animate_buildings", "_update_damage_effects", "_update_interior",
	"_update_hover", "_update_people_lod", "_update_markers", "_update_route_overlay", "_update_area_rings",
	"_update_object_ring", "_sync_banners", "_update_shoppers", "_sync_people", "_sync_enemies", "_sync_ships",
	"_sync_arrows", "_update_falling", "_update_corpses", "_update_ghost",
	"_ease_camera", "_update_wind", "_update_birds", "_update_lightning", "_update_fire_pit", "_update_mirror", "_update_governor",
	"_rebuild_masks", "_rebuild_resources", "_rebuild_buildings", "_process",
]
const WITH_DELTA: Array[String] = ["_update_damage_effects", "_update_people_lod", "_sync_people", "_sync_enemies", "_sync_ships", "_sync_arrows", "_update_falling", "_update_corpses", "_update_shoppers", "_update_markers", "_ease_camera", "_update_wind", "_update_birds", "_update_lightning", "_update_mirror", "_update_governor", "_process"]

func _process(_d) -> bool:
	n += 1
	if n == 1:
		for a in OS.get_cmdline_user_args():
			if a.begins_with("save="): save_path = a.substr(5)
			if a.begins_with("runs="): runs = int(a.substr(5))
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
	if _loaded and n == 200:
		session.fog.reveal_everything()
		root.get_node("SimulationManager").set_paused(true)
		var view = session.view3d
		var rows: Array = []
		for step: String in STEPS:
			var reps: int = 3 if step.begins_with("_rebuild") else runs
			var started: int = Time.get_ticks_usec()
			for _i in range(reps):
				if step in WITH_DELTA:
					view.call(step, 0.016)
				else:
					view.call(step)
			rows.append([float(Time.get_ticks_usec() - started) / float(reps), step])
		# Inside _animate_buildings: what one pass over every building costs, helper by helper.
		var entries: Dictionary = view._building_nodes
		var probes := {
			"door": func(id, entry): view._animate_door(entry, 0.016),
			"is_working": func(id, entry): view.workplace_system.is_working(int(id)),
			"chimney": func(id, entry): if Models3D.HOME_SMOKE.has(String(entry["definition_id"])): view.chimney_state(int(id), view._home_occupied(int(id), String(entry["definition_id"]))),
			"smoke_anim": func(id, entry): if entry["smoke"] != null and (entry["smoke"] as Node3D).visible: Models3D.animate_smoke(entry["smoke"], view._time, false, 1.0, Vector2.ZERO),
			"farm": func(id, entry): if not (entry["crops"] as Dictionary).is_empty(): view._animate_farm(int(id), entry),
		}
		for label: String in probes.keys():
			var started2: int = Time.get_ticks_usec()
			for _i in range(runs):
				for id in entries.keys():
					if bool(entries[id]["complete"]):
						(probes[label] as Callable).call(id, entries[id])
			rows.append([float(Time.get_ticks_usec() - started2) / float(runs), "  building pass: " + label])
		var tail_started: int = Time.get_ticks_usec()
		for _i in range(runs):
			view._update_rally_flag()
			view._update_deposit_label()
		rows.append([float(Time.get_ticks_usec() - tail_started) / float(runs), "  rally flag + deposit label"])
		rows.sort_custom(func(a, b): return a[0] > b[0])
		for row in rows:
			print("BENCH %8.1f us  %s" % [row[0], row[1]])
		quit(); return true
	return false

func _load() -> void:
	var ok: bool = await root.get_node("GameManager").load_game_with_screen("named:bench")
	print("LOAD ", ok)
	_loaded = true
	n = 150
