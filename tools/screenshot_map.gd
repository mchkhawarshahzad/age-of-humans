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
var demo := false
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
			if a == "demo=bridges": demo = true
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
	if n == 5 and demo:
		_place_demo()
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


## Lays a row of bridge pieces out from the first usable shore and a road beside the keep.
func _place_demo() -> void:
	var manager = session.building_manager
	manager.age_lookup = Callable()
	var world = session.world_manager
	var size: Vector2i = session.grid.size
	var found := false
	for y in range(3, size.y - 8):
		for x in range(3, size.x - 8):
			if found: break
			for dir in [Vector2i(1, 0), Vector2i(0, 1)]:
				var land := Vector2i(x, y)
				var ok: bool = world.is_walkable_terrain(land) and not session.grid.is_occupied(land) and not world.has_resource_node(land)
				for k in range(1, 6):
					var cell: Vector2i = land + dir * k
					ok = ok and world.get_terrain_id(cell) == "water" and not world.has_resource_node(cell)
				if ok:
					for k in range(1, 6):
						manager.add_building("bridge", land + dir * k, 0, 2, true, 1.0)
					found = true
					if look.x < 0.0:
						look = Vector2(land + dir * 3)
					break
	var keep: Vector2i = session.config.get_vector2i("world.keep_origin", Vector2i(62, 62))
	for i in range(10):
		manager.add_building("road", keep + Vector2i(i - 4, 6), 0, 2, true, 1.0)
	print("DEMO bridges placed at ", look)
