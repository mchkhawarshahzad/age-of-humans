class_name TestHudLayout
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Responsive HUD layout")
	var hud: HUD = session.hud
	var root: Control = hud.root
	var scroll: ScrollContainer = hud.right_panel.get_node("ConstructionScroll") as ScrollContainer
	a.check(scroll != null, "construction panel has a scrollable content area")
	if scroll == null:
		return
	# Exercise the same anchored controls at the project viewport and a range of
	# smaller/larger viewport sizes, without depending on a windowing server.
	var original_workplace_text: String = hud.workplace_info_label.text
	var original_log_visibility: bool = hud.notification_history_label.visible
	hud.workplace_info_label.text = "Workplace: Bakery\nProfession: baker · Output: bread\nWorkers: 2/2 · Progress: 99%\nProduced: 100\nShift 06:00–18:00 · On shift\nTime 10:00"
	hud.notification_history_label.visible = true
	# The details column no longer holds the build list, so make the log tall
	# enough to guarantee overflow at every tested window size.
	var original_log_height: float = hud.notification_history_label.custom_minimum_size.y
	hud.notification_history_label.custom_minimum_size = Vector2(0, 420)
	root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	for viewport_size: Vector2 in [Vector2(1280, 720), Vector2(1366, 768), Vector2(1024, 600)]:
		root.size = viewport_size
		await session.get_tree().process_frame
		await session.get_tree().process_frame
		var panel_rect: Rect2 = hud.right_panel.get_global_rect()
		var minimap_rect: Rect2 = hud.minimap.get_global_rect()
		var bottom_rect: Rect2 = hud.bottom_bar.get_global_rect()
		a.check(
			not panel_rect.intersects(minimap_rect),
			"%s: panel does not overlap minimap" % viewport_size
		)
		a.check(
			not minimap_rect.intersects(bottom_rect),
			"%s: minimap does not overlap toolbar" % viewport_size
		)
		a.check(scroll.size.y > 0, "%s: content scroll remains visible" % viewport_size)
		a.check(
			scroll.get_v_scroll_bar().max_value > scroll.get_v_scroll_bar().page,
			"%s: overflowing controls can scroll" % viewport_size
		)
		for button: Button in hud.build_buttons.values():
			a.check(
				button.autowrap_mode != TextServer.AUTOWRAP_OFF,
				"%s: build text wraps" % viewport_size
			)
			a.check(
				button.size.x <= scroll.size.x, "%s: build button fits scroll width" % viewport_size
			)
		scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
		await session.get_tree().process_frame
		a.check(scroll.scroll_vertical > 0, "%s: lower controls are reachable" % viewport_size)
		scroll.ensure_control_visible(hud.notification_toggle_button)
		await session.get_tree().process_frame
		a.check(
			scroll.get_global_rect().intersects(hud.notification_toggle_button.get_global_rect()),
			"%s: notification control is reachable by scrolling" % viewport_size
		)
		scroll.scroll_vertical = 0
		await session.get_tree().process_frame
		var build_scroll: ScrollContainer = hud.build_menu.get_parent() as ScrollContainer
		build_scroll.scroll_vertical = int(build_scroll.get_v_scroll_bar().max_value)
		await session.get_tree().process_frame
		a.check(
			build_scroll.scroll_vertical > 0, "%s: construction list can scroll" % viewport_size
		)
		var last_button: Control = (
			hud.build_menu.get_child(hud.build_menu.get_child_count() - 1) as Control
		)
		a.check(
			build_scroll.get_global_rect().intersects(last_button.get_global_rect()),
			"%s: last building is reachable" % viewport_size
		)
		build_scroll.scroll_vertical = 0
	# The new language control remains reachable in a smaller viewport even
	# when translated labels and notification history occupy the same panel.
	hud.set_locale("es")
	root.size = Vector2(1024, 600)
	await session.get_tree().process_frame
	await session.get_tree().process_frame
	scroll.ensure_control_visible(hud.locale_selector)
	await session.get_tree().process_frame
	a.check(
		scroll.get_global_rect().intersects(hud.locale_selector.get_global_rect()),
		"language selector is reachable in Spanish at 1024x600"
	)
	a.check(
		not hud.right_panel.get_global_rect().intersects(hud.minimap.get_global_rect()),
		"Spanish construction panel does not overlap minimap"
	)
	var toolbar_rect: Rect2 = hud.left_panel.get_global_rect()
	for button: Button in hud.tool_buttons.values():
		a.check(
			toolbar_rect.encloses(button.get_global_rect()),
			"Spanish tool button remains inside the command panel at 1024x600"
		)
	hud.set_locale("en")
	hud.workplace_info_label.text = original_workplace_text
	hud.notification_history_label.visible = original_log_visibility
	hud.notification_history_label.custom_minimum_size = Vector2(0, original_log_height)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await session.get_tree().process_frame
