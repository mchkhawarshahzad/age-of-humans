class_name TestCamera
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Rotatable camera and coordinate transforms")
	var camera: CameraController = session.camera_controller
	var hud: HUD = session.hud
	var original: Dictionary = camera.serialize()
	var hud_rect: Rect2 = hud.top_bar.get_global_rect()
	a.check(hud is CanvasLayer, "HUD is a fixed-screen CanvasLayer")

	# Camera2D inherits Node2D.rotate(float), so the discrete RTS command has
	# its own name and must remain wired through the EventBus in both directions.
	camera.set_orientation(0)
	camera.rotate_camera(1)
	a.equal(camera.orientation, 1, "camera rotation command turns one quarter clockwise")
	camera.rotate_camera(-1)
	a.equal(camera.orientation, 0, "camera rotation command turns one quarter counterclockwise")
	camera.rotate_camera(-1)
	a.equal(camera.orientation, 3, "counterclockwise rotation wraps around")
	camera.rotate_camera(0)
	a.equal(camera.orientation, 3, "zero direction keeps the current orientation")
	var event_bus: Node = TestAssertions.autoload("EventBus")
	event_bus.emit_signal("command_rotate_camera", 1)
	a.equal(camera.orientation, 0, "camera command signal wraps clockwise through GameSession")
	event_bus.emit_signal("command_rotate_camera", -1)
	a.equal(
		camera.orientation, 3, "camera command signal rotates counterclockwise through GameSession"
	)
	camera.set_orientation(0)

	for orientation: int in range(4):
		camera.set_orientation(orientation)
		await session.get_tree().process_frame
		a.approx(
			camera.rotation,
			float(orientation) * PI * 0.5,
			0.001,
			"orientation %d uses exact quarter-turn" % orientation
		)
		var center: Vector2 = camera.get_viewport_rect().size * 0.5
		var world_center: Vector2 = camera.screen_to_world(center)
		var round_trip: Vector2 = camera.world_to_screen(world_center)
		a.approx(
			round_trip.x, center.x, 0.05, "orientation %d screen->world->screen X" % orientation
		)
		a.approx(
			round_trip.y, center.y, 0.05, "orientation %d screen->world->screen Y" % orientation
		)
		var screen_direction := Vector2(0, -1)
		var actual_direction: Vector2 = (
			(camera.screen_to_world(center + screen_direction * 100.0) - world_center).normalized()
		)
		var expected_direction: Vector2 = (
			CameraCoordinates
			. screen_direction_to_world_direction(screen_direction, orientation)
			. normalized()
		)
		a.check(
			actual_direction.dot(expected_direction) > 0.99,
			"orientation %d screen-up maps to correct world direction" % orientation
		)

	# Free rotation: any angle, nearest quarter tracked, Q/E snap to the next quarter, saved.
	camera.set_orientation(0)
	camera.turn_camera(0.3)
	a.approx(camera.rotation, 0.3, 0.001, "free turn rotates by an arbitrary angle")
	a.equal(camera.orientation, 0, "small free turn keeps the nearest quarter")
	camera.turn_camera(0.9)
	a.equal(camera.orientation, 1, "a larger free turn moves to the nearest quarter")
	var saved_state: Dictionary = camera.serialize()
	camera.rotate_camera(1)
	a.approx(camera.rotation, PI * 0.5, 0.001, "Q/E snaps forward to the next quarter from a free angle")
	camera.restore(saved_state)
	a.approx(camera.rotation, 1.2, 0.001, "a free angle survives save and load")
	camera.rotate_camera(-1)
	a.approx(camera.rotation, 0.0, 0.001, "Q/E snaps back to the previous quarter")
	camera.set_orientation(0)

	var hud_rect_after: Rect2 = hud.top_bar.get_global_rect()
	a.approx(hud_rect_after.position.x, hud_rect.position.x, 0.001, "HUD top bar X does not rotate")
	a.approx(hud_rect_after.position.y, hud_rect.position.y, 0.001, "HUD top bar Y does not rotate")

	var start_zoom: float = camera.zoom.x
	camera.apply_zoom(1, camera.get_viewport_rect().size * 0.5)
	a.check(camera.zoom.x > start_zoom, "mouse wheel zoom in increases zoom")
	camera.apply_zoom(-1, camera.get_viewport_rect().size * 0.5)
	a.approx(camera.zoom.x, start_zoom, 0.001, "mouse wheel zoom out reverses zoom")
	camera.center_on(Vector2(1.0e6, 1.0e6))
	var limits: Rect2 = session.grid.world_bounds().grow(camera.limit_margin)
	a.check(limits.has_point(camera.position), "camera limits keep position near the map")

	# Selection and placement coordinate checks at all four orientations.
	var villager: Villager = session.population_manager.get_all_nodes()[0]
	var villager_id: int = villager.data.id
	for orientation: int in range(4):
		camera.set_orientation(orientation)
		await session.get_tree().process_frame
		var screen_point: Vector2 = CameraCoordinates.world_to_screen(
			villager.global_position, camera
		)
		var drag_rect := Rect2(screen_point - Vector2(18, 18), Vector2(36, 36))
		session.selection_controller.call("_select_villagers_in_rect", drag_rect, false)
		a.check(
			session.selection_controller.get_selected_villager_ids().has(villager_id),
			"orientation %d drag selection finds villager" % orientation
		)

	var free_cell: Vector2i = _find_free_house_cell(session)
	a.check(free_cell.x >= 0, "found a free grass cell for placement test")
	if free_cell.x >= 0:
		session.placement_manager.begin("house")
		var before_rotation: int = camera.orientation
		event_bus.emit_signal("command_rotate_building")
		a.equal(
			session.placement_manager.rotation,
			1,
			"building rotation command still rotates placement"
		)
		a.equal(camera.orientation, before_rotation, "building rotation does not rotate the camera")
		for orientation: int in range(4):
			camera.set_orientation(orientation)
			await session.get_tree().process_frame
			var cell_world: Vector2 = session.grid.cell_to_world(free_cell)
			var screen_point: Vector2 = camera.world_to_screen(cell_world)
			var world_back: Vector2 = camera.screen_to_world(screen_point)
			session.placement_manager.set_hover_world(world_back)
			var status: Dictionary = session.placement_manager.get_status()
			a.check(
				bool(status.get("valid", false)),
				"orientation %d placement preview is valid" % orientation
			)
			a.equal(
				session.grid.world_to_cell(world_back),
				free_cell,
				"orientation %d placement maps to same logical cell" % orientation
			)
		session.placement_manager.cancel()

	camera.set_orientation(0)
	camera.restore(original)
	await session.get_tree().process_frame
	session.selection_controller.clear_selection()


func _find_free_house_cell(session: GameSession) -> Vector2i:
	var center: Vector2i = session.config.get_vector2i("world.spawn_origin", Vector2i(59, 65))
	for radius: int in range(2, 20):
		for y: int in range(center.y - radius, center.y + radius + 1):
			for x: int in range(center.x - radius, center.x + radius + 1):
				var cell := Vector2i(x, y)
				if (
					session.grid.is_inside(cell)
					and bool(
						session.building_manager.validate_placement("house", cell, 0).get(
							"ok", false
						)
					)
				):
					return cell
	return Vector2i(-1, -1)
