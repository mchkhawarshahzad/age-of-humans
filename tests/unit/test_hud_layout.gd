class_name TestHudLayout
extends RefCounted


## Every button in the HUD must say what it does: a label, or (for icon-only ones) a tooltip.
func _collect_buttons(node: Node, found: Array[Button]) -> void:
	if node is Button and not (node is OptionButton) and (node as Button).is_visible_in_tree():
		found.append(node as Button)
	for child: Node in node.get_children():
		_collect_buttons(child, found)


func check_buttons_explained(a: TestAssertions, session: GameSession) -> void:
	var hud: HUD = session.hud
	a.section("HUD buttons are explained")
	var buttons: Array[Button] = []
	_collect_buttons(hud.root, buttons)
	a.check(buttons.size() > 15, "found the HUD buttons (%d)" % buttons.size())
	var unexplained: Array[String] = []
	for button: Button in buttons:
		if button.text.strip_edges().is_empty() and button.tooltip_text.strip_edges().is_empty():
			unexplained.append(String(button.get_path()))
	a.check(unexplained.is_empty(), "icon-only buttons all have a tooltip (missing: %s)" % ", ".join(unexplained))
	var without_icon: Array[String] = []
	for button: Button in buttons:
		if button.text.strip_edges().is_empty() and button.icon == null and button.get_child_count() == 0:
			without_icon.append(String(button.get_path()))
	a.check(without_icon.is_empty(), "icon-only buttons show an icon (missing: %s)" % ", ".join(without_icon))
	# Select one of each kind of building and check what its panel shows.
	var checked: int = 0
	for id: String in ["barracks", "archery_range", "stable", "siege_workshop", "granary", "tower", "gate", "mill", "market", "tavern", "chapel", "smithy", "bakery", "storage"]:
		var cell: Vector2i = _free_cell(session, id)
		if cell.x < 0 or session.building_manager.definitions.get(id, null) == null:
			continue
		var instance: BuildingInstance = session.building_manager.add_building(id, cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
		if instance == null:
			continue
		hud._on_selection_changed([], instance.id)
		var panel_buttons: Array[Button] = []
		_collect_buttons(hud.root, panel_buttons)
		var bare: Array[String] = []
		for button: Button in panel_buttons:
			if button.text.strip_edges().is_empty() and button.tooltip_text.strip_edges().is_empty():
				bare.append(button.name)
		a.check(bare.is_empty(), "%s panel: every icon button has a tooltip (missing: %s)" % [id, ", ".join(bare)])
		checked += 1
		hud._on_selection_changed([], -1)
		session.building_manager.remove_building(instance.id)
	a.check(checked >= 3, "checked the panels of several buildings (%d)" % checked)


func run(a: TestAssertions, session: GameSession) -> void:
	check_buttons_explained(a, session)
	a.section("Responsive HUD layout")
	var hud: HUD = session.hud
	var root: Control = hud.root
	root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	for viewport_size: Vector2 in [Vector2(1280, 720), Vector2(1366, 768), Vector2(1024, 600)]:
		root.size = viewport_size
		await session.get_tree().process_frame
		await session.get_tree().process_frame
		var top_rect: Rect2 = hud.top_bar.get_global_rect()
		var bottom_rect: Rect2 = hud.bottom_bar.get_global_rect()
		var minimap_rect: Rect2 = hud.minimap.get_global_rect()
		a.check(
			not minimap_rect.intersects(hud.build_menu.get_global_rect()),
			"%s: minimap does not overlap the build menu" % viewport_size
		)
		a.check(
			not top_rect.intersects(bottom_rect), "%s: top and bottom bars do not overlap" % viewport_size
		)
		a.check(
			top_rect.end.x <= viewport_size.x + 1.0, "%s: top bar fits the window" % viewport_size
		)
		for key: String in ["food", "wood", "stone", "iron", "gold", "population"]:
			var label: Label = hud.top_labels[key] as Label
			a.check(
				top_rect.encloses(label.get_global_rect()),
				"%s: %s cell stays inside the top bar" % [viewport_size, key]
			)
		var build_scroll: ScrollContainer = hud.build_menu.get_parent() as ScrollContainer
		a.check(build_scroll.size.y > 0, "%s: build tiles remain visible" % viewport_size)
		for button: Button in hud.build_buttons.values():
			a.check(
				button.size.x <= build_scroll.size.x, "%s: build tile fits the scroll width" % viewport_size
			)
		build_scroll.scroll_vertical = int(build_scroll.get_v_scroll_bar().max_value)
		await session.get_tree().process_frame
		var last_button: Control = (
			hud.build_menu.get_child(hud.build_menu.get_child_count() - 1) as Control
		)
		build_scroll.ensure_control_visible(last_button)
		await session.get_tree().process_frame
		a.check(
			build_scroll.get_global_rect().intersects(last_button.get_global_rect()),
			"%s: last building is reachable" % viewport_size
		)
		build_scroll.scroll_vertical = 0

	# The session menu (language, notification log) stays on screen in Spanish.
	hud.set_locale("es")
	root.size = Vector2(1024, 600)
	hud.menu_panel.visible = true
	hud.notification_history_label.visible = true
	await session.get_tree().process_frame
	await session.get_tree().process_frame
	var view_rect := Rect2(Vector2.ZERO, root.size)
	var menu_rect: Rect2 = hud.menu_panel.get_global_rect()
	a.check(view_rect.encloses(menu_rect), "Spanish menu fits the window at 1024x600")
	a.check(
		not hud.menu_panel.is_ancestor_of(hud.locale_selector),
		"language selector is not in the session menu"
	)
	a.check(
		not hud.menu_panel.is_ancestor_of(hud.notification_toggle_button),
		"notification log toggle is not in the session menu"
	)
	a.check(
		not hud.menu_panel.is_ancestor_of(hud.wall_toggle_button)
		and hud.settings_dialog.is_ancestor_of(hud.wall_toggle_button),
		"wall toggle lives in the settings dialog, not the menu"
	)
	for gone: String in ["Research", "Trade", "Help", "Call Raiders", "3D View", "Wall Segment"]:
		var found: bool = false
		for button: Node in hud.menu_panel.find_children("*", "Button", true, false):
			if (button as Button).text.begins_with(gone):
				found = true
		a.check(not found, "menu no longer lists %s" % gone)
	a.check(hud.menu_panel.find_child("SettingsButton", true, false) != null, "menu has a Settings button")
	a.check(hud.menu_panel.find_child("Volume_music", true, false) == null, "menu has no volume sliders")

	# Selecting a building puts its commands in the bottom-middle pane and its
	# details in the bottom-right pane.
	var keep_id: int = -1
	for building: BuildingInstance in session.building_manager.get_all():
		if building.definition_id == "keep":
			keep_id = building.id
	hud._on_selection_changed([], keep_id)
	await session.get_tree().process_frame
	for width: float in [1280.0, 1024.0]:
		hud.root.size = Vector2(width, 720.0)
		await session.get_tree().process_frame
		await session.get_tree().process_frame
		a.check(hud.bottom_bar.get_global_rect().grow(1.0).encloses(hud.minimap_panel.get_global_rect()), "%d wide: minimap panel stays inside the bar with a building selected" % int(width))
	hud.root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await session.get_tree().process_frame
	a.check(hud.building_card.visible, "selecting a building shows its commands")
	a.check(hud.info_panel.is_ancestor_of(hud.building_card), "the commands live in the info panel")
	a.check(hud.build_area_box.visible, "the construction panel stays available beside the commands")
	a.check(hud.info_panel.is_ancestor_of(hud.building_info_box) and hud.building_info_box.visible, "building details are in the info panel")
	a.check(hud.info_panel.is_ancestor_of(hud.demolish_button), "the demolish tool sits in the info panel")
	a.check(hud.demolish_button.visible, "the demolish tool is always available")
	a.check(hud.train_button.tooltip_text != "" and hud.train_button.icon != null, "command buttons are icons with tooltips")
	hud._on_selection_changed([], -1)
	a.check(not hud.building_card.visible and hud.build_area_box.visible, "deselecting hides the commands")

	# Demolish tool: the hammer cursor/tool stays until a right-click.
	hud.demolish_button.toggled.emit(true)
	a.equal(session.selection_controller.tool, GameEnums.Tool.DEMOLISH, "the demolish icon arms the demolish tool")
	a.check(hud.demolish_tool_active and hud.demolish_button.button_pressed, "the demolish icon shows as active")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = Vector2(400, 300)
	click.pressed = true
	session.selection_controller._handle_mouse_button(click)
	click.pressed = false
	session.selection_controller._handle_mouse_button(click)
	a.equal(session.selection_controller.tool, GameEnums.Tool.DEMOLISH, "clicking with the demolish tool keeps it armed")
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	session.selection_controller._handle_mouse_button(right)
	a.equal(session.selection_controller.tool, GameEnums.Tool.SELECT, "right-click puts the demolish tool away")
	a.check(not hud.demolish_tool_active and not hud.demolish_button.button_pressed, "the demolish icon resets")

	# Dock commands are icons now; the words and the reason a ship is locked live in the tooltip.
	for kind: String in ShipSystem.TYPES.keys():
		var ship_button: Button = hud.ship_buttons[kind] as Button
		a.check(ship_button.icon != null and ship_button.expand_icon, "the %s button is an icon" % kind)
	var dock_cell: Vector2i = _free_cell(session, "dock")
	if dock_cell.x >= 0:
		var dock: BuildingInstance = session.building_manager.add_building("dock", dock_cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
		if dock != null:
			hud._on_selection_changed([], dock.id)
			var yard_tip: String = (hud.ship_buttons[ShipSystem.WAR_GALLEY] as Button).tooltip_text
			a.check(yard_tip.contains(Tx.t("Cost")) and yard_tip.contains(Tx.t("Build time")) and yard_tip.contains(Tx.t("Locked: needs a shipyard.")), "a locked galley says why in its tooltip")
			a.check(ShipSystem.TYPES[ShipSystem.FISHING_BOAT]["info"] in (hud.ship_buttons[ShipSystem.FISHING_BOAT] as Button).tooltip_text, "the tooltip describes the ship")
			hud._on_selection_changed([], -1)
	# Barracks commands: icon buttons showing the total cost per soldier.
	var test_buildings: Array[int] = []
	var barracks_cell: Vector2i = _free_cell(session, "barracks")
	if barracks_cell.x >= 0:
		var barracks: BuildingInstance = session.building_manager.add_building(
			"barracks", barracks_cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0
		)
		hud._on_selection_changed([], barracks.id)
		await session.get_tree().process_frame
		a.check(hud.train_spear_button.visible and not hud.train_archer_button.visible, "barracks show the spearman button only (archers are trained at the archery range)")
		a.equal(hud.view3d_inspecting, barracks.id, "selecting a barracks opens its interior by itself")
		a.check(not hud.inspect_button.visible, "there is no Inside button any more")
		hud._on_selection_changed([], -1)
		a.equal(hud.view3d_inspecting, -1, "deselecting closes the interior")
		hud._on_selection_changed([], barracks.id)
		a.equal(hud.train_spear_button.text, "10 wood", "the spearman price is on its button")
		var saved_age: Callable = session.building_manager.age_lookup
		var saved_tech: Callable = session.building_manager.tech_lookup
		session.building_manager.age_lookup = Callable()
		session.building_manager.tech_lookup = Callable()
		var range_cell: Vector2i = _free_cell(session, "archery_range")
		var archery: BuildingInstance = null
		if range_cell.x >= 0:
			archery = session.building_manager.add_building("archery_range", range_cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
		session.building_manager.age_lookup = saved_age
		session.building_manager.tech_lookup = saved_tech
		if archery != null:
			hud._on_selection_changed([], archery.id)
			await session.get_tree().process_frame
			a.check(hud.train_archer_button.visible and not hud.train_spear_button.visible, "an archery range shows the archer button only")
			a.equal(hud.train_archer_button.text, "15 wood", "the archer price is on its button")
			a.check(not hud.rally_button.visible, "no Rally Point button: right-click sets it")
			hud._on_selection_changed([], barracks.id)
			await session.get_tree().process_frame
		a.check(hud.train_spear_button.icon != null, "soldier buttons use icons")
		var house_cell: Vector2i = _free_cell(session, "house")
		if house_cell.x >= 0:
			var test_house: BuildingInstance = session.building_manager.add_building("house", house_cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
			test_buildings.append(test_house.id)
		test_buildings.append(barracks.id)
		session.resource_manager.credit("wood", 100, "test:hud_train")
		hud.train_spear_button.pressed.emit()
		a.equal(session.training_queue.queued_at(barracks.id), 1, "clicking queues a spearman with no villager needed")
		session.resource_manager.debit("wood", 100, "test:hud_train_undo")
		session.training_queue.reset()
	# Granary: stock and its trend appear in the info pane.
	var granary_cell: Vector2i = _free_cell(session, "granary")
	if granary_cell.x >= 0:
		var granary: BuildingInstance = session.building_manager.add_building(
			"granary", granary_cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0
		)
		test_buildings.append(granary.id)
		hud.localization.set_locale("en")
		hud._on_selection_changed([], granary.id)
		await session.get_tree().process_frame
		a.check(hud.granary_stock_label.visible and hud.info_panel.is_ancestor_of(hud.granary_stock_label), "granary stock shows in the info pane")
		a.check(hud.granary_stock_label.text.begins_with("Food stored"), "granary stock text")
		a.check(hud.granary_stock_label.text.contains("steady") or hud.granary_stock_label.text.contains("▲") or hud.granary_stock_label.text.contains("▼"), "granary shows the change")
	hud._on_selection_changed([], -1)
	for test_id: int in test_buildings:
		session.building_manager.remove_building(test_id)

	hud.set_locale("en")
	hud.menu_panel.visible = false
	hud.notification_history_label.visible = false
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await session.get_tree().process_frame


func _free_cell(session: GameSession, definition_id: String) -> Vector2i:
	var center: Vector2i = session.config.get_vector2i("world.spawn_origin", Vector2i(59, 65))
	for radius: int in range(2, 28):
		for y: int in range(center.y - radius, center.y + radius + 1):
			for x: int in range(center.x - radius, center.x + radius + 1):
				var cell := Vector2i(x, y)
				if bool(session.building_manager.validate_placement(definition_id, cell, 0).get("ok", false)) and not session.world_manager.has_tree(cell):
					return cell
	return Vector2i(-1, -1)

