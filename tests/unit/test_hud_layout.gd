class_name TestHudLayout
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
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
		menu_rect.encloses(hud.locale_selector.get_global_rect()),
		"language selector sits inside the menu"
	)
	a.check(
		menu_rect.encloses(hud.notification_toggle_button.get_global_rect()),
		"notification log toggle sits inside the menu"
	)
	a.check(
		hud.menu_panel.is_ancestor_of(hud.wall_toggle_button), "wall toggle lives in the menu"
	)

	# Selecting a building opens a card beside it, clear of the bars.
	var keep_id: int = -1
	for building: BuildingInstance in session.building_manager.get_all():
		if building.definition_id == "keep":
			keep_id = building.id
	hud._on_selection_changed([], keep_id)
	await session.get_tree().process_frame
	a.check(hud.building_card.visible, "selecting a building shows its card")
	var card_rect: Rect2 = hud.building_card.get_global_rect()
	a.check(view_rect.encloses(card_rect), "the building card stays inside the window")
	a.check(
		not card_rect.intersects(hud.bottom_bar.get_global_rect()),
		"the building card stays above the build bar"
	)
	a.check(
		not card_rect.intersects(hud.top_bar.get_global_rect()), "the building card stays below the top bar"
	)
	a.check(not hud.demolish_button.visible, "the keep cannot be demolished")
	hud._on_selection_changed([], -1)
	a.check(not hud.building_card.visible, "deselecting hides the card")

	hud.set_locale("en")
	hud.menu_panel.visible = false
	hud.notification_history_label.visible = false
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await session.get_tree().process_frame
