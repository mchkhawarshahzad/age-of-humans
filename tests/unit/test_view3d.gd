class_name TestView3D
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("3D view")
	session.start_new_game(3131)
	var view: World3DView = session.view3d
	a.check(view != null and view.camera != null, "session owns a 3D view with a camera")
	if view == null:
		return

	# Models.
	for kind: String in Models3D.TREE_KINDS:
		var mesh: Mesh = Models3D.tree_mesh(kind)
		a.check(mesh != null and mesh.get_surface_count() >= 1, "%s tree has a mesh" % kind)
	a.check(Models3D.rock_mesh().get_surface_count() == 1, "rock has a mesh")
	for profession: String in ["woodcutter", "farmer", "builder", "soldier", "baker", "raider", "merchant"]:
		var rig: Dictionary = Models3D.build_person(profession, 7)
		a.check(rig.has("leg_l") and rig.has("arm_r") and rig.has("ring"), "%s person is rigged" % profession)
		a.check((rig["loads"] as Dictionary).has("logs") and (rig["tools"] as Dictionary).has("hammer"), "%s carries visible goods and tools" % profession)
		(rig["root"] as Node3D).free()
	for definition: BuildingDefinition in session.building_manager.get_buildable_definitions():
		var built: Dictionary = Models3D.build_building(definition.id, definition.footprint)
		var root: Node3D = built["root"] as Node3D
		a.check(root != null and root.get_child_count() > 0, "%s has a 3D model" % definition.id)
		if root != null:
			root.free()
	a.check(Models3D.build_building("mill", Vector2i(3, 3))["sails"] != null, "the mill has sails")

	# Ground and world content build without errors.
	view._terrain = session.world_manager.terrain
	view._rebuild_terrain()
	a.check(view._renderer != null and view._renderer.get_node_or_null("Ground") != null, "the continuous ground mesh is built")
	a.check(view._renderer.get_node_or_null("Water") != null, "the water surface is built")
	a.check((view._renderer.get_node("Ground") as MeshInstance3D).material_override is ShaderMaterial, "the ground uses the terrain shader material")
	view._trees = session.world_manager.trees
	view._stones = session.world_manager.stones
	view._rebuild_resources()
	a.check(view._resource_root.get_child_count() > 0, "trees and rocks are instanced")
	view._buildings = session.building_manager.get_all()
	view._rebuild_buildings()
	a.check(view._building_nodes.size() == session.building_manager.get_count(), "every building has a model")

	# Camera maths: screen and ground agree in both directions.
	session.set_view_3d(true)
	a.check(session.camera_controller.view3d == view, "3D mode takes over picking")
	a.check(not session.world_view.visible, "the flat world is hidden in 3D")
	var center: Vector2 = session.camera_controller.position
	view.set_view(center, 1.0, 0.0)
	var screen_center: Vector2 = session.get_viewport().get_visible_rect().size * 0.5
	var back: Vector2 = view.ground_point(screen_center)
	a.check(back.distance_to(center) < 2.0, "the screen centre looks at the camera target")
	for rotation_value: float in [0.0, PI * 0.5, PI]:
		view.set_view(center, 1.3, rotation_value)
		var probe: Vector2 = center + Vector2(90.0, -60.0)
		var round_trip: Vector2 = view.ground_point(view.to_screen(probe))
		a.check(round_trip.distance_to(probe) < 1.5, "ground and screen round-trip at rotation %.1f" % rotation_value)
	view.set_view(center, 1.0, 0.0)
	var above: Vector2 = view.to_screen(center + Vector2(0.0, -200.0))
	var below: Vector2 = view.to_screen(center + Vector2(0.0, 200.0))
	a.check(above.y < below.y, "world north is up the screen")
	session.set_view_3d(false)
	a.check(session.camera_controller.view3d == null and session.world_view.visible, "2D mode is restored")
