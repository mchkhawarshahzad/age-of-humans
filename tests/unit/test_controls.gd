class_name TestControls
extends RefCounted

## Double-click group selection, removing units and buildings, the Space panel toggle, quarter-turn
## camera, rain audio and weather, research days.


func run(a: TestAssertions, session: GameSession) -> void:
	session.start_new_game(9021)
	_test_space_and_camera(a, session)
	_test_group_selection(a, session)
	_test_remove(a, session)
	_test_rain(a, session)
	_test_unit_grades(a, session)
	_test_research_days(a, session)
	session.start_new_game(1)


func _spot(session: GameSession, id: String, skip: int) -> Vector2i:
	var origin: Vector2i = session.config.get_vector2i("world.spawn_origin", Vector2i(59, 65))
	var seen: int = 0
	for radius: int in range(2, 30):
		for y: int in range(origin.y - radius, origin.y + radius + 1):
			for x: int in range(origin.x - radius, origin.x + radius + 1):
				var cell := Vector2i(x, y)
				if bool(session.building_manager.validate_placement(id, cell, 0).get("ok", false)):
					if seen >= skip:
						return cell
					seen += 1
	return Vector2i(-1, -1)


func _test_space_and_camera(a: TestAssertions, session: GameSession) -> void:
	a.section("Order panels use icons, not text buttons")
	a.equal(OrderIcons.FORMATION_IDS.size(), Formation.NAMES.size(), "every formation has an icon")
	a.equal(OrderIcons.STANCE_IDS.size(), SoldierOrders.NAMES.size(), "every stance has an icon")
	for icon_id: String in OrderIcons._ids():
		var icon: Texture2D = OrderIcons.make(icon_id)
		var img: Image = icon.get_image()
		var opaque: int = 0
		for y: int in range(0, img.get_height(), 4):
			for x: int in range(0, img.get_width(), 4):
				if img.get_pixel(x, y).a > 0.5:
					opaque += 1
		a.check(opaque > 12, "icon %s is drawn" % icon_id)
	var panel_hud: HUD = session.hud
	var icon_buttons: Array[Button] = [panel_hud.post_man_button, panel_hud.post_release_button, panel_hud.post_all_button, panel_hud.post_select_button, panel_hud.queue_pause_button, panel_hud.queue_repeat_button, panel_hud.rally_clear_button, panel_hud.garrison_one_button, panel_hud.garrison_all_button, panel_hud.tech_button]
	icon_buttons.append_array(panel_hud.stance_buttons)
	icon_buttons.append_array(panel_hud.formation_buttons)
	icon_buttons.append_array(panel_hud.gate_mode_buttons)
	for button: Button in icon_buttons:
		a.check(button.icon != null and button.text == "" and button.tooltip_text != "", "%s is an icon with a tooltip" % button.name)
	for resource_id: String in panel_hud.food_rows.keys():
		var eat: Button = panel_hud.food_rows[resource_id]["button"] as Button
		a.check(eat.icon != null and eat.text == "", "the %s ration toggle is an icon" % resource_id)

	a.section("Space toggles the bottom panel; camera turns in quarters")
	var hud: HUD = session.hud
	a.check(hud.bottom_panel_shown, "the bottom panel starts shown")
	var picked: int = session.selection_controller.selected_villagers.size()
	EventBus.command_toggle_bottom_panel.emit()
	a.check(not hud.bottom_panel_shown, "Space hides the panel")
	a.equal(session.selection_controller.selected_villagers.size(), picked, "hiding the panel keeps the selection")
	EventBus.command_toggle_bottom_panel.emit()
	a.check(hud.bottom_panel_shown, "Space shows it again")
	a.equal(KeyBindings.default_key("toggle_panel"), KEY_SPACE, "Space is the bound key for the panel toggle")
	var space := InputEventKey.new()
	space.keycode = KEY_SPACE
	space.pressed = true
	session.input_router._unhandled_input(space)
	a.check(not hud.bottom_panel_shown, "a real Space key event hides the panel")
	session.input_router._unhandled_input(space)
	a.check(hud.bottom_panel_shown, "and the next one shows it again")
	var key_e := InputEventKey.new()
	key_e.keycode = KEY_E
	key_e.pressed = true
	session.camera_controller.set_orientation(0)
	session.input_router._unhandled_input(key_e)
	a.equal(session.camera_controller.orientation, 0, "a single E key press no longer snaps a quarter: held keys turn smoothly")
	session.camera_controller.turn_free(0.2)
	a.approx(session.camera_controller.rotation, 0.2, 0.0001, "the camera turns by any angle, degree by degree")
	session.camera_controller.turn_free(PI)
	a.check(session.camera_controller.orientation == 2 and absf(session.camera_controller.rotation - (PI + 0.2)) < 0.0001, "free turns keep the nearest quarter as orientation")
	session.camera_controller.turn_free(-(PI + 0.2) - 0.1)
	a.check(session.camera_controller.rotation > TAU - 0.2, "turning past zero wraps round the full circle")
	session.camera_controller.set_orientation(0)
	var camera: CameraController = session.camera_controller
	camera.set_orientation(0)
	var zoom_before: Vector2 = camera.zoom
	camera.turn_camera(0.3)
	a.equal(camera.orientation, 1, "a turn request is always a quarter turn")
	for i: int in range(7):
		camera.rotate_camera(1)
	a.equal(camera.orientation, 0, "seven more quarter turns wrap round to 0")
	a.equal(camera.zoom, zoom_before, "turning keeps the zoom")
	camera.set_orientation(0)


func _test_group_selection(a: TestAssertions, session: GameSession) -> void:
	a.section("Double-click selects the same type in view")
	var selection: SelectionController = session.selection_controller
	var manager: BuildingManager = session.building_manager
	var saved: Callable = manager.age_lookup
	manager.age_lookup = Callable()
	var first: BuildingInstance = manager.add_building("house", _spot(session, "house", 0), 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
	var second: BuildingInstance = manager.add_building("house", _spot(session, "house", 3), 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
	manager.age_lookup = saved
	a.check(first != null and second != null, "two houses exist for the test")
	if first == null or second == null:
		return
	session.camera_controller.center_on(session.grid.cell_to_world(first.origin))
	a.check(selection.select_same_building_type(first.id), "double-clicking a house selects houses")
	a.check(selection.selected_building_ids.has(first.id), "the clicked house is selected")
	a.check(selection.selected_building_ids.size() >= 1 and selection.selected_building_ids.size() <= manager.get_all().size(), "only houses are picked")
	for id: int in selection.selected_building_ids:
		a.equal(manager.get_instance(id).definition_id, "house", "building %d in the group is a house" % id)
	var rows: Array[Dictionary] = selection.selection_summary()
	a.check(rows.size() == 1 and int(rows[0]["count"]) == selection.selected_building_ids.size(), "the summary gives one row with the total")
	a.check(SelectionController.summary_text(rows).contains(" "), "the summary reads like '2 House'")
	# Villagers of one trade.
	var ids: Array[int] = []
	for node: Villager in session.population_manager.get_all_nodes():
		ids.append(node.data.id)
	if not ids.is_empty():
		var pick: int = ids[0]
		session.camera_controller.center_on(session.population_manager.get_villager_node(pick).global_position)
		a.check(selection.select_same_unit_type(pick), "double-clicking a villager selects the type")
		var key: String = selection.unit_type_key(pick)
		var all_same: bool = true
		for id: int in selection.selected_villagers:
			if selection.unit_type_key(id) != key:
				all_same = false
		a.check(all_same and selection.selected_villagers.has(pick), "everyone selected shares the type")
	selection.clear_selection()
	a.check(selection.selected_building_ids.is_empty(), "clearing empties the building group")
	# The same thing through real input events: a double click on a house.
	var spot: Vector2 = session.camera_controller.world_to_screen(session.grid.cell_to_world(first.origin) + Vector2(16, 16))
	selection.set_tool(GameEnums.Tool.SELECT)
	for double: bool in [false, true]:
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = true
		press.position = spot
		press.double_click = double
		selection._handle_mouse_button(press)
		var release := InputEventMouseButton.new()
		release.button_index = MOUSE_BUTTON_LEFT
		release.pressed = false
		release.position = spot
		selection._handle_mouse_button(release)
	a.check(selection.selected_building_ids.has(first.id) and selection.selected_building_ids.has(second.id), "a real double-click event selects every house in view")


func _test_remove(a: TestAssertions, session: GameSession) -> void:
	a.section("Removing units and demolishing groups")
	var pop: PopulationManager = session.population_manager
	var before: int = pop.get_population_count()
	var victims: Array[int] = []
	for node: Villager in pop.get_all_nodes():
		if victims.size() < 2:
			victims.append(node.data.id)
	var lost_before: int = session.villagers_lost
	var removed: int = session.remove_units(victims)
	a.equal(removed, victims.size(), "every selected unit is removed")
	a.equal(pop.get_population_count(), before - victims.size(), "population drops by the number removed")
	a.equal(session.villagers_lost, lost_before, "removing on purpose is not counted as a battle loss")
	a.equal(session.remove_units(victims), 0, "removing the same units again does nothing (no dangling ids)")
	for id: int in victims:
		a.check(not session.selection_controller.selected_villagers.has(id), "removed unit %d is no longer selected" % id)
	var manager: BuildingManager = session.building_manager
	var saved: Callable = manager.age_lookup
	manager.age_lookup = Callable()
	var one: BuildingInstance = manager.add_building("house", _spot(session, "house", 0), 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
	var two: BuildingInstance = manager.add_building("house", _spot(session, "house", 4), 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
	manager.age_lookup = saved
	if one != null and two != null:
		var count_before: int = manager.get_all().size()
		a.equal(session._on_demolish_many([one.id, two.id]), 2, "two selected buildings are demolished together")
		a.equal(manager.get_all().size(), count_before - 2, "both are gone from the manager")
		a.check(manager.get_instance(one.id) == null, "no stale reference stays")
	var keep_id: int = -1
	for instance: BuildingInstance in manager.get_all():
		if instance.definition_id == "keep":
			keep_id = instance.id
	a.equal(session._on_demolish_many([keep_id]), 0, "the keep cannot be demolished")


func _test_rain(a: TestAssertions, session: GameSession) -> void:
	a.section("Rain is a quiet, occasional effect")
	a.check(SfxPlayer.rain_bed_db(-9.0, 1.0) < -30.0, "heavy rain is far quieter than before")
	a.equal(SfxPlayer.rain_bed_db(-9.0, 0.0), -80.0, "dry weather is silent")
	var light: Dictionary = SfxPlayer.rain_levels(-9.0, 0.4)
	var heavy: Dictionary = SfxPlayer.rain_levels(-9.0, 1.0)
	a.check(float(light["downpour"]) <= -79.0 and float(light["rain"]) > -60.0, "drizzle uses only the light-rain sound")
	a.check(float(heavy["downpour"]) > -60.0 and float(heavy["rain"]) <= -79.0, "a downpour uses the heavy-rain sound")
	a.check(SfxBank.bed("downpour").data != SfxBank.bed("rain").data, "light and heavy rain are different sounds")
	var sfx: SfxPlayer = session.sfx
	var count: int = 0
	for child: Node in sfx.get_children():
		if child is AudioStreamPlayer and (child as AudioStreamPlayer).stream == SfxBank.bed("rain"):
			count += 1
	a.check(count <= 1, "only one light-rain stream exists")
	a.check((sfx._beds["rain"] as AudioStreamPlayer).stream_paused, "the rain stream is parked while it is dry")
	# Share of rainy days over a year with a few seeds.
	var rainy: int = 0
	var total: int = 0
	for seed_value: int in [11, 22, 33]:
		var weather := WeatherSystem.new()
		weather.reset(seed_value)
		for day: int in range(1, 241):
			var season: String = ["spring", "summer", "autumn", "winter"][(day / 15) % 4]
			weather.on_day_passed(day, season, 1)
			total += 1
			if weather.state_id == "rain" or weather.state_id == "storm":
				rainy += 1
	a.check(float(rainy) / float(total) < 0.2, "less than a fifth of all days are wet (%d/%d)" % [rainy, total])


func _test_research_days(a: TestAssertions, session: GameSession) -> void:
	a.section("Research runs on the simulation clock, not on days")
	var research: ResearchSystem = session.research_system
	a.equal(research.seconds_left(), 0.0, "nothing researching: no time left")
	var state: Dictionary = {"completed": [], "current": "crop_rotation", "days": 2.0}
	research.restore(state)
	a.approx(research.fraction(), 0.5, 0.01, "an old save's two of four days load as half done")
	research.on_day_passed(1, "spring", 1)
	a.approx(research.fraction(), 0.5, 0.01, "a passing day does not advance the player's research")
	var left: float = research.seconds_left()
	research.advance(5.0)
	a.approx(research.seconds_left(), left - 5.0, 0.001, "five simulated seconds take five seconds off")
	a.check(research.seconds_of("crop_rotation") >= 15.0 and research.seconds_of("crop_rotation") <= 300.0, "a technology lasts between 15 seconds and 5 minutes")
	research.advance(1000.0)
	a.check(research.is_done("crop_rotation") and research.current_id == "", "research completes when its time is up")
	research.restore({"completed": [], "current": "crop_rotation", "seconds": 7.5})
	a.approx(float(research.serialize()["seconds"]), 7.5, 0.001, "research progress is saved in seconds")
	research.reset()


func _test_unit_grades(a: TestAssertions, session: GameSession) -> void:
	a.section("Advanced troop grades")
	var ms: MilitarySystem = session.military_system
	a.check(MilitarySystem.can_train("barracks", "swordsman") and not MilitarySystem.can_train("archery_range", "swordsman"), "swordsmen come from the barracks only")
	a.check(MilitarySystem.can_train("archery_range", "crossbow") and not MilitarySystem.can_train("barracks", "crossbow"), "crossbowmen come from the archery range only")
	a.check(MilitarySystem.can_train("stable", "scout") and not MilitarySystem.can_train("barracks", "scout"), "scouts come from the stable only")
	a.equal(MilitarySystem.base_kind("crossbow"), "archer", "a crossbowman fights as an archer")
	a.check(MilitarySystem.costs_of("swordsman").has("iron"), "swordsmen need iron as well as wood")
	a.check(ms.requirement_reason("swordsman") != "", "a swordsman needs a technology first")
	a.equal(ms.requirement_reason("scout"), "", "scouts need nothing")
	a.check(TrainingQueue.new().seconds_for("swordsman") > TrainingQueue.new().seconds_for("spearman"), "a swordsman trains slower than a spearman")
	ms.grade[9999] = "scout"
	var state: Dictionary = ms.serialize()
	ms.grade.clear()
	ms.restore(state)
	a.equal(String(ms.grade.get(9999, "")), "scout", "grades survive saving")
	ms.grade.erase(9999)
