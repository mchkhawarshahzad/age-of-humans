class_name TestMinimap
extends RefCounted


class CenterRecorder:
	extends RefCounted
	var positions: Array[Vector2] = []

	func on_center_world(world_position: Vector2) -> void:
		positions.append(world_position)


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Interactive minimap pan")
	var ids: Array = session.population_manager.villagers.keys()
	if ids.size() >= 3:
		var first: VillagerData = session.population_manager.get_villager_data(int(ids[0]))
		var second: VillagerData = session.population_manager.get_villager_data(int(ids[1]))
		var old_first: float = first.health
		var old_second: float = second.health
		first.health = 40.0
		second.health = 80.0
		session.hud._on_selection_changed([ids[0], ids[1]], -1)
		a.check(
			session.hud.left_labels["health"].text.contains("60%"),
			"group selection shows average health"
		)
		a.check(
			session.hud.left_labels["profession"].text.contains("idle"),
			"group selection shows activity counts"
		)
		first.health = 20.0
		session.hud._on_villager_state_changed(int(ids[2]))
		a.check(
			not session.hud._selection_refresh_pending,
			"unselected changes do not schedule a refresh"
		)
		for _i: int in range(20):
			session.hud._on_villager_state_changed(int(ids[0]))
		a.check(
			session.hud._selection_refresh_pending, "selected changes schedule one deferred refresh"
		)
		a.check(
			session.hud.left_labels["health"].text.contains("60%"),
			"selection panel remains unchanged until deferred refresh"
		)
		await session.get_tree().process_frame
		a.check(not session.hud._selection_refresh_pending, "deferred refresh clears pending state")
		a.check(
			session.hud.left_labels["health"].text.contains("50%"),
			"group feedback refreshes on state change"
		)
		first.health = 30.0
		session.hud._on_villager_state_changed(int(ids[0]))
		session.hud.refresh()
		a.check(
			not session.hud._selection_refresh_pending,
			"full HUD refresh clears pending selection refresh"
		)
		a.check(
			session.hud.left_labels["health"].text.contains("55%"),
			"full HUD refresh displays current group health"
		)
		await session.get_tree().process_frame
		a.check(
			session.hud.left_labels["health"].text.contains("55%"),
			"stale deferred callback leaves full refresh intact"
		)
		first.health = 10.0
		session.hud._on_villager_state_changed(int(ids[0]))
		session.hud._on_selection_changed([ids[1]], -1)
		a.check(
			not session.hud._selection_refresh_pending,
			"selection changes cancel stale group refresh"
		)
		second.health = 70.0
		session.hud._on_villager_state_changed(int(ids[1]))
		await session.get_tree().process_frame
		a.check(
			session.hud.left_labels["health"].text.contains("70%"),
			"new selection receives later deferred update"
		)
		first.health = old_first
		second.health = old_second
		session.hud._on_selection_changed([], -1)
		a.check(
			not session.hud.left_labels["health"].text.contains("70%"), "clearing selection clears group feedback"
		)
	var minimap: Minimap = session.hud.minimap
	a.check(minimap != null, "HUD exposes a minimap")
	if minimap == null:
		return
	var saved_offsets: Array[float] = [
		minimap.offset_left, minimap.offset_top, minimap.offset_right, minimap.offset_bottom
	]
	minimap.size = Vector2(200, 144)
	var original_camera: Dictionary = session.camera_controller.serialize()
	session.camera_controller.set_orientation(0)
	var map_rect := Rect2(Vector2(4, 4), minimap.size - Vector2(8, 8))
	var view_rect: Rect2 = minimap._camera_view_rect(map_rect)
	var expected_width: float = (
		session.camera_controller.get_viewport_rect().size.x
		/ session.camera_controller.zoom.x
		* map_rect.size.x
		/ session.grid.world_bounds().size.x
	)
	a.approx(view_rect.size.x, expected_width, 0.01, "minimap view uses world-unit scale")
	session.camera_controller.set_orientation(1)
	var rotated_rect: Rect2 = minimap._camera_view_rect(map_rect)
	var expected_rotated_width: float = (
		session.camera_controller.get_viewport_rect().size.y
		/ session.camera_controller.zoom.x
		* map_rect.size.x
		/ session.grid.world_bounds().size.x
	)
	a.approx(rotated_rect.size.x, expected_rotated_width, 0.01, "quarter-turn swaps viewport axes")
	var recorder := CenterRecorder.new()
	var bus: Node = TestAssertions.autoload("EventBus")
	bus.connect("command_center_world", recorder.on_center_world)

	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = Vector2(100, 72)
	minimap._gui_input(press)
	a.equal(recorder.positions.size(), 1, "minimap click emits one center command")
	if recorder.positions.size() > 0:
		var center: Vector2 = recorder.positions[0]
		a.approx(center.x, 2048.0, 1.0, "minimap center click maps to world X center")
		a.approx(center.y, 2048.0, 1.0, "minimap center click maps to world Y center")
		a.approx(session.camera_controller.position.x, 2048.0, 1.0, "camera X centers from minimap")
		a.approx(session.camera_controller.position.y, 2048.0, 1.0, "camera Y centers from minimap")

	var drag := InputEventMouseMotion.new()
	drag.position = Vector2(150, 100)
	minimap._gui_input(drag)
	a.equal(recorder.positions.size(), 2, "dragging the minimap emits a second center command")
	if recorder.positions.size() > 1:
		a.check(recorder.positions[1].x > recorder.positions[0].x, "minimap drag moves camera east")
		a.check(
			recorder.positions[1].y > recorder.positions[0].y, "minimap drag moves camera south"
		)

	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.position = Vector2(150, 100)
	minimap._gui_input(release)
	var after_release := InputEventMouseMotion.new()
	after_release.position = Vector2(20, 20)
	minimap._gui_input(after_release)
	a.equal(recorder.positions.size(), 2, "motion after release does not pan")

	var outside := InputEventMouseButton.new()
	outside.button_index = MOUSE_BUTTON_LEFT
	outside.pressed = true
	outside.position = Vector2(-50, -50)
	minimap._gui_input(outside)
	a.equal(recorder.positions.size(), 3, "out-of-bounds minimap click is clamped, not discarded")
	if recorder.positions.size() > 2:
		var bounds: Rect2 = session.grid.world_bounds()
		a.check(
			bounds.has_point(recorder.positions[2]) or recorder.positions[2] == bounds.position,
			"clamped minimap position remains inside world bounds"
		)

	bus.disconnect("command_center_world", recorder.on_center_world)
	session.camera_controller.restore(original_camera)
	minimap.offset_left = saved_offsets[0]
	minimap.offset_top = saved_offsets[1]
	minimap.offset_right = saved_offsets[2]
	minimap.offset_bottom = saved_offsets[3]
	await session.get_tree().process_frame
