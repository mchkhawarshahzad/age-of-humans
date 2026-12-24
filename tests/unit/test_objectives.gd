class_name TestObjectives
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Objectives")
	var hud: HUD = session.hud
	a.check(hud.objectives_panel != null, "HUD has an objectives panel")
	var manager: ObjectiveManager = hud.objective_manager
	var snapshot: Array[Dictionary] = manager.get_snapshot()
	a.equal(snapshot.size(), ObjectiveManager.default_objectives().size(), "all objectives listed")

	var keep_entry: Dictionary = {}
	for entry: Dictionary in snapshot:
		if String(entry["id"]) == "build_keep":
			keep_entry = entry
	a.check(bool(keep_entry.get("complete", false)), "completed starting keep satisfies its objective")

	var houses: Dictionary = {}
	for objective: Dictionary in manager.objectives:
		if String(objective["id"]) == "build_houses":
			houses = objective
	var completed_houses: int = 0
	for instance: BuildingInstance in session.building_manager.get_all():
		if instance.definition_id == "house" and instance.is_complete():
			completed_houses += 1
	a.equal(manager.get_progress(houses), completed_houses, "house progress counts completed houses")

	var food_objective: Dictionary = {
		"id": "t", "kind": ObjectiveManager.Kind.RESOURCE_AMOUNT, "target_id": "food", "target": 1
	}
	a.check(manager.is_complete(food_objective) == (session.resource_manager.get_quantity("food") >= 1), "resource objective tracks inventory")

	hud._update_objectives()
	a.check(hud.objectives_panel.rows.has("build_keep"), "panel renders a row per objective")
	a.check(
		bool(hud.objectives_panel.rows["build_keep"].get_meta("done", false)),
		"completed objective is checked"
	)
	var shown: int = 0
	for row: Variant in hud.objectives_panel.rows.values():
		if (row as Label).visible:
			shown += 1
	a.check(shown <= ObjectivesPanel.MAX_OPEN_SHOWN + ObjectivesPanel.MAX_DONE_SHOWN, "only a short window of objectives is shown")


func run_build_tabs(a: TestAssertions, session: GameSession) -> void:
	a.section("Build category tabs")
	var hud: HUD = session.hud
	a.equal(hud.active_build_tab, BuildCategories.RESIDENTIAL, "construction list starts on Residential")
	a.equal(BuildCategories.TABS.size(), 10, "ten construction categories")
	var covered: int = 0
	var age: int = session.age_system.current()
	for tab: Array in BuildCategories.TABS:
		var tab_button: Button = hud.build_tab_buttons[String(tab[0])] as Button
		var offered: int = 0
		for definition: BuildingDefinition in session.building_manager.get_buildable_definitions():
			if definition.min_age <= age and BuildCategories.matches(String(tab[0]), definition):
				offered += 1
		a.equal(tab_button.visible, offered > 0, "%s tab is shown only when the age offers something" % String(tab[0]))
		if offered == 0:
			continue
		hud.set_build_tab(String(tab[0]))
		var shown: int = 0
		for id: Variant in hud.build_buttons.keys():
			var definition: BuildingDefinition = session.building_manager.get_definition(String(id))
			var button: Button = hud.build_buttons[id] as Button
			var belongs: bool = BuildCategories.matches(String(tab[0]), definition) and definition.min_age <= age
			if button.visible != belongs:
				a.check(false, "%s tab shows only its own buildings (%s)" % [String(tab[0]), String(id)])
			if button.visible:
				shown += 1
		covered += shown
		a.check(tab_button.button_pressed, "%s tab is highlighted" % String(tab[0]))
	var available: int = 0
	for definition: BuildingDefinition in session.building_manager.get_buildable_definitions():
		if definition.min_age <= age:
			available += 1
	a.equal(covered, available, "every available building sits under exactly one category")
	a.check(not (hud.build_buttons["armory"] as Button).visible, "buildings of later ages are not listed")
	hud.set_build_tab(BuildCategories.CULTURE)
	a.check((hud.build_buttons["tavern"] as Button).visible and (hud.build_buttons["chapel"] as Button).visible, "tavern and chapel sit under Religious and cultural")
	hud.set_build_tab(BuildCategories.RESIDENTIAL)
	a.check((hud.build_buttons["house"] as Button).visible, "residential tab lists the house")
	a.equal(BuildCategories.tab_for("defense"), "defense", "defense maps to Defense")
	a.equal(BuildCategories.tab_for("commerce"), "infrastructure", "commerce maps to Infrastructure")
	# Affordability: an empty stockpile dims the tile and the tooltip says what is missing.
	var house_button: Button = hud.build_buttons["house"] as Button
	var saved: Dictionary = session.resource_manager.get_snapshot()
	for key: Variant in saved.keys():
		if int(saved[key]) > 0:
			session.resource_manager.debit(String(key), int(saved[key]), "hud_test_drain_" + String(key))
	hud._refresh_build_affordability()
	a.check(house_button.modulate.r < 1.0 and house_button.tooltip_text.contains("Missing"), "unaffordable building is dimmed and explains why")
	for key: Variant in saved.keys():
		if int(saved[key]) > 0:
			session.resource_manager.credit(String(key), int(saved[key]), "hud_test_restore_" + String(key))
	hud._refresh_build_affordability()
	a.check(house_button.modulate.r >= 1.0, "affordable building is shown at full brightness")
	# Advancing the age lists the newly allowed buildings at once, flagged NEW, with nothing to restart.
	var before_age: int = session.age_system.index
	session.age_system.index = 2
	session.age_system.age_advanced.emit(2)
	a.check((hud.build_buttons["armory"] as Button).get_parent() != null, "the armory tile exists")
	hud.set_build_tab(BuildCategories.MILITARY)
	a.check((hud.build_buttons["armory"] as Button).visible, "the armory appears the moment its age is reached")
	a.check(hud._new_buildings.has("armory") and (hud.build_buttons["armory"] as Button).get_node("NewBadge").visible, "new buildings carry a NEW badge")
	hud._new_buildings.erase("armory")
	hud._refresh_build_tabs()
	a.check(not (hud.build_buttons["armory"] as Button).get_node("NewBadge").visible, "the badge goes once seen")
	hud._new_buildings.clear()
	session.age_system.index = before_age
	hud._refresh_build_tabs()
	hud.set_build_tab(BuildCategories.RESIDENTIAL)


func run_health_bar(a: TestAssertions, session: GameSession) -> void:
	a.section("Selection health bar")
	var hud: HUD = session.hud
	a.check(hud.health_bar != null, "selection panel owns a health bar")
	hud._set_health_bar(80.0, true)
	a.check(hud.health_bar.visible and is_equal_approx(hud.health_bar.value, 80.0), "bar shows value")
	hud._set_health_bar(10.0, true)
	var fill: StyleBoxFlat = hud.health_bar.get_theme_stylebox("fill") as StyleBoxFlat
	a.check(fill.bg_color == ThemeFactory.DANGER, "low health turns the bar red")
	hud._set_health_bar(0.0, false)
	a.check(not hud.health_bar.visible, "bar hides without a selection")


func run_command_panel(a: TestAssertions, session: GameSession) -> void:
	a.section("Stop command")
	var hud: HUD = session.hud
	a.check(hud.command_buttons.has("stop"), "info panel has a Stop button")
	a.check(not hud.command_buttons.has("repair"), "the unused Repair button is gone")
	a.check(hud.tool_buttons.is_empty(), "the left command panel is gone")
	a.check(
		hud.info_panel.is_ancestor_of(hud.command_buttons["stop"]), "Stop lives in the info panel"
	)
	hud._selected_villagers = []
	hud._update_selection_panel()
	a.check(not hud.command_buttons["stop"].visible, "Stop hides with no selection")

	var villager: Villager = session.population_manager.get_all_nodes()[0]
	var villager_id: int = villager.data.id
	session.population_manager.command_move([villager_id], villager.global_position + Vector2(300, 0))
	session.selection_controller.selected_villagers.append(villager_id)
	hud._selected_villagers = [villager_id]
	hud._update_selection_panel()
	a.check(hud.command_buttons["stop"].visible, "Stop shows for a selected villager")
	a.check(
		villager.data.current_task.type != GameEnums.TaskType.NONE, "villager has a move task"
	)
	hud.command_buttons["stop"].pressed.emit()
	a.equal(
		villager.data.current_task.type, GameEnums.TaskType.NONE, "Stop clears the selected task"
	)
	a.equal(villager.data.activity, GameEnums.Activity.IDLE, "Stop leaves the villager idle")
	a.check(villager.has_reached_destination(), "Stop clears the movement path")
	session.selection_controller.selected_villagers.clear()
	hud._selected_villagers = []
	hud._update_selection_panel()


func run_icons_and_portrait(a: TestAssertions, session: GameSession) -> void:
	a.section("Resource icons and portrait")
	var hud: HUD = session.hud
	for key: String in ["population", "wood", "stone", "food", "iron", "gold"]:
		a.check(hud.top_icons.has(key), "top bar has an icon for %s" % key)
		var icon: ResourceIcon = hud.top_icons[key] as ResourceIcon
		a.equal(icon.resource_id, key, "icon %s knows its resource" % key)
		a.check(icon.get_parent() == hud.top_labels[key].get_parent().get_parent(), "%s icon shares its label cell" % key)
		a.check(hud.top_rates.has(key), "%s shows a per-day line" % key)
	a.check(not hud.top_icons.has("calendar"), "calendar and speed stay text only")
	a.check(hud.top_labels["population"].text.contains("/"), "population label keeps its capacity")

	var portrait: PortraitView = hud.portrait
	a.check(portrait != null, "selection panel has a portrait")
	portrait.show_villager("builder", 100.0)
	a.check(portrait.has_subject and portrait.group_count == 0, "portrait shows a single villager")
	portrait.show_group(4, 60.0)
	a.equal(portrait.group_count, 4, "portrait shows a group marker")
	portrait.clear_subject()
	a.check(not portrait.has_subject, "portrait clears")
	a.check(
		PortraitView.coat_color("builder") != PortraitView.coat_color("soldier"),
		"portrait tints by profession"
	)

	var villager: Villager = session.population_manager.get_all_nodes()[0]
	hud._selected_villagers = [villager.data.id]
	hud._update_selection_panel()
	a.check(portrait.has_subject, "selecting a villager fills the portrait")
	a.equal(portrait.profession_id, villager.data.profession_id, "portrait matches the profession")
	hud._selected_villagers = []
	hud._update_selection_panel()
	a.check(not portrait.has_subject, "deselecting clears the portrait")


func run_layout_polish(a: TestAssertions, session: GameSession) -> void:
	a.section("Layout polish")
	var hud: HUD = session.hud
	hud._selected_villagers = []
	hud._update_selection_panel()
	a.check(String(hud.left_labels["name"].text).contains("villagers"), "nothing selected shows the settlement summary")
	a.check(not (hud.left_labels["movement"] as Label).visible, "the unused movement row is hidden")
	a.check(String(hud.left_labels["health"].text).begins_with("Food"), "summary lists the food stock")
	a.check((hud.left_labels["name"] as Label).visible, "name row always shows")
	var villager: Villager = session.population_manager.get_all_nodes()[0]
	hud._selected_villagers = [villager.data.id]
	hud._update_selection_panel()
	a.check((hud.left_labels["profession"] as Label).visible, "rows return for a selection")
	hud._selected_villagers = []
	hud._update_selection_panel()

	a.check(
		hud.objectives_panel.get_parent() == hud.top_right_column,
		"objectives live in the top-right column"
	)
	a.check(
		hud.root.is_ancestor_of(hud.notification_box),
		"notifications appear as toasts at the top centre"
	)
	a.check(
		hud.bottom_bar.is_ancestor_of(hud.build_tab_buttons["residential"]),
		"build tabs live in the bottom bar"
	)
	for tab: Array in BuildCategories.TABS:
		var button: Button = hud.build_tab_buttons[String(tab[0])] as Button
		a.check(not button.tooltip_text.is_empty(), "tab %s names itself in its tooltip" % String(tab[0]))
	var full_names: PackedStringArray = PackedStringArray()
	for tab: Array in BuildCategories.TABS:
		full_names.append(String((hud.build_tab_buttons[String(tab[0])] as Button).get_meta("tab_name", "")))
	a.check(full_names.has("Residential"), "Residential tab shows its name")


func run_minimap_corner(a: TestAssertions, session: GameSession) -> void:
	a.section("Minimap bottom-right")
	var hud: HUD = session.hud
	var root: Control = hud.root
	root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	for viewport_size: Vector2 in [Vector2(1280, 720), Vector2(1024, 600)]:
		root.size = viewport_size
		await session.get_tree().process_frame
		await session.get_tree().process_frame
		var map_rect: Rect2 = hud.minimap.get_global_rect()
		var backdrop: Rect2 = hud.minimap_panel.get_global_rect()
		a.check(map_rect.end.x > viewport_size.x * 0.75, "%s: minimap is on the right" % viewport_size)
		a.check(map_rect.position.y > viewport_size.y * 0.5, "%s: minimap is in the lower half" % viewport_size)
		a.check(backdrop.encloses(map_rect), "%s: backdrop frames the minimap" % viewport_size)
		a.check(
			hud.minimap_panel.is_ancestor_of(hud.minimap) and hud.bottom_bar.is_ancestor_of(hud.minimap_panel),
			"%s: minimap sits in its own bottom-right section" % viewport_size
		)
		a.check(hud.info_panel.size.y > 0, "%s: info panel stays visible" % viewport_size)
		a.check(
			hud.bottom_bar.get_global_rect().encloses(hud.info_panel.get_global_rect()),
			"%s: info panel sits inside the bottom bar" % viewport_size
		)
		a.check(
			not hud.top_bar.get_global_rect().intersects(hud.bottom_bar.get_global_rect()),
			"%s: top and bottom bars do not overlap" % viewport_size
		)
		a.check(
			hud.top_bar.get_global_rect().end.x <= viewport_size.x + 1.0,
			"%s: top bar stays inside the window" % viewport_size
		)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await session.get_tree().process_frame


func run_top_and_bottom(a: TestAssertions, session: GameSession) -> void:
	a.section("Top bar and bottom bar rework")
	var hud: HUD = session.hud
	for speed: float in [0.0, 1.0, 2.0, 4.0]:
		a.check(hud.speed_buttons.has(speed), "speed %s button exists" % speed)
		a.check(
			hud.top_bar.is_ancestor_of(hud.speed_buttons[speed]),
			"speed %s button is in the top bar" % speed
		)
	a.check(hud.top_bar.is_ancestor_of(hud.banner_label), "top bar shows the banner")
	a.check(hud.menu_panel != null and not hud.menu_panel.visible, "session menu starts closed")
	hud.menu_button.button_pressed = true
	hud.menu_button.toggled.emit(true)
	a.check(hud.menu_panel.visible, "menu button opens the session menu")
	hud.menu_button.button_pressed = false
	hud.menu_button.toggled.emit(false)
	a.check(not hud.menu_panel.visible, "menu button closes the session menu")
	a.check(hud.bottom_bar.is_ancestor_of(hud.build_menu), "build tiles live in the bottom bar")
	a.check(hud.bottom_bar.is_ancestor_of(hud.portrait), "portrait lives in the bottom info panel")
	a.check(hud.info_panel.is_ancestor_of(hud.left_labels["name"]), "selection rows are in the info panel")
	var tile: Button = hud.build_buttons["house"] as Button
	a.check(tile.custom_minimum_size.x >= 56.0, "build tiles are icon-sized")
	a.check(tile.get_node("Costs").get_child_count() >= 2, "build tiles list their costs")
	a.check(tile.tooltip_text.contains("Small House"), "building name and cost show on hover")
	a.check(tile.tooltip_text.contains("Wood"), "build tooltip lists costs")
	a.check(tile.icon != null, "house tile shows its artwork")
