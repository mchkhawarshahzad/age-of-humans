extends SceneTree
## Loads a save file and renders the real 3D view (software GL): fog revealed, camera on the keep.
##   xvfb-run -a godot4 --rendering-method gl_compatibility --path . --script tools/screenshot_save.gd -- save=/abs/save.json out=/abs/dir [look=x,y zoom=n time=0..1]
var n := 0
var session
var save_path := ""
var out := "/tmp/shots"
var look := Vector2(-1, -1)
var zoom_steps := 0
var tilt_amount := 0.0
var select_soldiers := false
var dump_buttons := false
var site_progress := -1.0
var time_of_day := -1.0
var open_settings := false
var damage := false
var roadtest := false
var walltest := false
var bridgetest := false
var place_id := ""
var place_progress := 0.5
var garrison_count := 0
var mirror := false
var shot_frame := 260
var locale := ""
var _loaded := false
var area := false
var open_building := ""

func _process(_d) -> bool:
	n += 1
	if n == 1:
		for a in OS.get_cmdline_user_args():
			if a.begins_with("save="): save_path = a.substr(5)
			if a.begins_with("out="): out = a.substr(4)
			if a.begins_with("look="): look = Vector2(float(a.substr(5).split(",")[0]), float(a.substr(5).split(",")[1]))
			if a.begins_with("zoom="): zoom_steps = int(a.substr(5))
			if a.begins_with("tilt="): tilt_amount = float(a.substr(5))
			if a.begins_with("time="): time_of_day = float(a.substr(5))
			if a == "settings=1": open_settings = true
			if a == "area=1": area = true
			if a == "soldiers=1": select_soldiers = true
			if a == "dump=1": dump_buttons = true
			if a.begins_with("site="): site_progress = float(a.substr(5))
			if a.begins_with("open="): open_building = a.substr(5)
			if a == "mirror=1":
				mirror = true
			if a.begins_with("garrison="): garrison_count = int(a.substr(9))
			if a == "damage=1":
				damage = true
				shot_frame = 420
			if a.begins_with("locale="): locale = a.substr(7)
			if a == "bridgetest=1":
				bridgetest = true
			if a == "walltest=1":
				walltest = true
			if a == "roadtest=1":
				roadtest = true
			if a.begins_with("place="):
				place_id = a.substr(6).split(",")[0]
				place_progress = float(a.substr(6).split(",")[1])
			if a.begins_with("frame="): shot_frame = int(a.substr(6))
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
		if tilt_amount != 0.0:
			session.camera_controller.tilt_camera(tilt_amount)
		for _i in range(absi(zoom_steps)):
			session.camera_controller.apply_zoom(1 if zoom_steps > 0 else -1, Vector2(640, 360))
	if _loaded and n == 203 and mirror:
		session.view3d._apply_depth_effects(true)
	if _loaded and n == 205 and damage:
		for b in session.building_manager.get_all():
			b.health = session.building_manager.max_health_of(b.definition_id) * 0.2
	if _loaded and n == 210 and area:
		var keep: Vector2 = session.military_system.get_keep_position()
		var id: int = session.work_area_system.add_area("forest", keep + Vector2(150, 40), 5.0)
		session.work_area_system.select_at(keep + Vector2(150, 40))
	if _loaded and n == 212 and open_building != "":
		for b in session.building_manager.get_all():
			if b.definition_id == open_building and (b.is_complete() or true):
				session.camera_controller.center_on(session.grid.cell_to_world(b.origin) + Vector2(32, 32))
				if garrison_count > 0:
					session.garrison_system.garrisons[b.id] = session.population_manager.villagers.keys().slice(0, garrison_count)
				session.selection_controller.selected_building_id = b.id
				session.selection_controller._publish_selection()
				if garrison_count > 0:
					session.view3d.inspect_interior(b.id)
					session.garrison_system.garrisons[b.id] = session.population_manager.villagers.keys().slice(0, garrison_count)
				break
	if _loaded and n == 214 and select_soldiers:
		var ids: Array = session.military_system.get_soldier_ids()
		if ids.is_empty():
			ids = session.population_manager.villagers.keys().slice(0, 4)
			for id in ids:
				session.military_system.enlist(int(id)) if session.military_system.has_method("enlist") else null
		session.selection_controller.selected_villagers.clear()
		for id in ids:
			session.selection_controller.selected_villagers.append(int(id))
		session.selection_controller._publish_selection()
	if _loaded and n == 222 and select_soldiers:
		var node: Node = session.hud.military_panel
		while node != null and not (node is ScrollContainer):
			node = node.get_parent()
		if node != null:
			(node as ScrollContainer).scroll_vertical = 100000
	if _loaded and n == 216 and dump_buttons:
		var stack: Array = [session.hud]
		while not stack.is_empty():
			var node: Node = stack.pop_back()
			if node is Button and not (node is OptionButton) and (node as Button).text != "":
				print("TEXTBTN ", node.get_path(), " | ", (node as Button).text, " | icon=", (node as Button).icon != null)
			for child in node.get_children():
				stack.append(child)
	if _loaded and n == 213 and site_progress >= 0.0 and open_building != "":
		for b in session.building_manager.get_all():
			if b.definition_id == open_building:
				b.state = GameEnums.BuildingState.UNDER_CONSTRUCTION
				b.progress = site_progress
				break
	if _loaded and n == 213 and bridgetest:
		var kc2: Vector2i = session.grid.world_to_cell(session.military_system.get_keep_position())
		var found := false
		for radius in range(4, 60):
			for y in range(kc2.y - radius, kc2.y + radius + 1):
				for x in range(kc2.x - radius, kc2.x + radius + 1):
					if found or maxi(absi(x - kc2.x), absi(y - kc2.y)) != radius:
						continue
					var land := Vector2i(x, y)
					for dir in [Vector2i(1, 0), Vector2i(0, 1)]:
						var ok: bool = session.world_manager.is_walkable_terrain(land) and not session.grid.is_occupied(land)
						var side := Vector2i(dir.y, dir.x)
						var span := 0
						for i in range(1, 16):
							var wet := true
							for w in range(2):
								var c: Vector2i = land + dir * i + side * w
								if not session.grid.is_inside(c) or session.world_manager.get_terrain_id(c) != "water":
									wet = false
							if wet:
								span += 1
							else:
								break
						if ok and span >= 5 and span < 15 and not found:
							found = true
							var placed := 0
							var i2 := 1
							while i2 + 1 <= span:
								var piece = session.building_manager.add_building("bridge", land + dir * i2, 1 if dir.x != 0 else 0, GameEnums.BuildingState.COMPLETE, true, 1.0)
								if piece != null: placed += 1
								i2 += 2
							# A street, two houses and a well on the bank, to see the road surface, door spurs and the well bucket.
							var back: Vector2i = land - dir * 3
							var side2 := Vector2i(dir.y, dir.x)
							for k in range(-8, 3):
								session.building_manager.add_building("road", back + dir * k, 0, GameEnums.BuildingState.COMPLETE, true, 1.0)
							session.building_manager.add_building("house", back + dir * -4 - side2 * 5, 0, GameEnums.BuildingState.COMPLETE, true, 1.0)
							session.building_manager.add_building("house", back + dir * 0 + side2 * 4, 0, GameEnums.BuildingState.COMPLETE, true, 1.0)
							session.building_manager.add_building("well", back + dir * -6 + side2 * 3, 0, GameEnums.BuildingState.COMPLETE, true, 1.0)
							print("BRIDGE land=", land, " dir=", dir, " span=", span, " pieces=", placed)
		if not found:
			print("BRIDGE none found")
	if _loaded and n == 213 and walltest:
		# Wall shapes: a square with a gate, a diagonal spur, a T and a cross, and a tower at one end.
		var wk: Vector2i = session.grid.world_to_cell(session.military_system.get_keep_position()) + Vector2i(-10, 6)
		var cells: Array[Vector2i] = []
		for i in range(0, 11):
			cells.append(wk + Vector2i(i, 0)); cells.append(wk + Vector2i(i, 8))
		for j in range(1, 8):
			cells.append(wk + Vector2i(0, j)); cells.append(wk + Vector2i(10, j))
		for i in range(1, 5):
			cells.append(wk + Vector2i(10 + i, 8 + i))
		for j in range(2, 6):
			cells.append(wk + Vector2i(5, j))
		cells.append(wk + Vector2i(4, 4)); cells.append(wk + Vector2i(6, 4))
		var made_w := 0
		for c in cells:
			if c == wk + Vector2i(5, 0):
				continue
			if session.building_manager.add_building("wall", c, 0, GameEnums.BuildingState.COMPLETE, true, 1.0) != null: made_w += 1
		session.building_manager.add_building("gate", wk + Vector2i(5, 0), 0, GameEnums.BuildingState.COMPLETE, true, 1.0)
		print("WALLS ", made_w)
		session.camera_controller.center_on(session.grid.cell_to_world(wk + Vector2i(6, 5)))
	if _loaded and n == 213 and roadtest:
		# A winding road with a junction and a branch, finished, near the keep.
		var kc: Vector2i = session.grid.world_to_cell(session.military_system.get_keep_position())
		var path: Array[Vector2i] = []
		for i in range(0, 22):
			path.append(kc + Vector2i(-11 + i, 9 + int(round(2.5 * sin(float(i) * 0.45)))))
		for i in range(1, 9):
			path.append(path[10] + Vector2i(0, i))
		for i in range(1, 7):
			path.append(path[14] + Vector2i(i, -i))
		var made := 0
		for cell in path:
			var rb = session.building_manager.add_building("road", cell, 0, GameEnums.BuildingState.COMPLETE, true, 1.0)
			if rb != null: made += 1
		session.building_manager.add_building("well", kc + Vector2i(-2, 13), 0, GameEnums.BuildingState.COMPLETE, true, 1.0)
		session.building_manager.add_building("house", kc + Vector2i(-4, 12), 0, GameEnums.BuildingState.COMPLETE, true, 1.0)
		session.building_manager.add_building("house", kc + Vector2i(3, 13), 0, GameEnums.BuildingState.COMPLETE, true, 1.0)
		print("ROADS ", made, " of ", path.size(), " kc=", kc)
	if _loaded and n == 213 and place_id != "":
		# A real construction site: place a new building under construction near the keep and look at it.
		var keep_cell: Vector2i = session.grid.world_to_cell(session.military_system.get_keep_position())
		var placed: Object = null
		for radius in range(4, 30, 2):
			for dx in range(-radius, radius + 1, 2):
				for dy in [-radius, radius]:
					if placed == null:
						placed = session.building_manager.add_building(place_id, keep_cell + Vector2i(dx, dy), 0, GameEnums.BuildingState.COMPLETE if place_progress >= 1.0 else GameEnums.BuildingState.UNDER_CONSTRUCTION, true, place_progress)
		print("PLACED ", placed != null)
		if placed != null:
			session.camera_controller.center_on(session.grid.cell_to_world(placed.origin) + Vector2(32, 32))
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
