extends RefCounted


class InvalidCounter:
	extends RefCounted
	var count: int = 0

	func on_invalid(_reason: String) -> void:
		count += 1


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Live placement feedback and localized validation")
	var placement: PlacementManager = session.placement_manager
	var hud: HUD = session.hud
	var buildings: BuildingManager = session.building_manager
	var world: WorldManager = session.world_manager
	var resources: ResourceManager = session.resource_manager
	var inventory: Dictionary = resources.serialize()
	var old_simulation: Dictionary = SimulationManager.serialize()
	SimulationManager.set_paused(true)
	var cell: Vector2i = _find_free_cell(session)
	a.check(cell.x >= 0, "found a valid placement feedback fixture")
	if cell.x < 0:
		return
	var keep: Vector2i = session.config.get_vector2i("world.keep_origin", Vector2i(62, 62))
	var unknown: Dictionary = buildings.validate_placement("missing", cell, 0)
	a.equal(unknown.get("reason_code"), "unknown_building", "unknown definition has stable reason")
	a.equal(unknown.get("reason"), "Unknown building definition.", "English reason is preserved")
	a.equal(
		buildings.validate_placement("keep", cell, 0).get("reason_code"),
		"unbuildable",
		"unbuildable reason"
	)
	a.equal(
		buildings.validate_placement("house", Vector2i(-1, 0), 0).get("reason_code"),
		"outside_map",
		"outside-map reason"
	)
	a.equal(
		buildings.validate_placement("house", keep, 0).get("reason_code"),
		"occupied",
		"occupied reason"
	)
	a.check(hud.set_locale("es"), "select Spanish for live placement")
	a.check(placement.begin("house"), "begin placement while paused")
	a.check(
		hud.placement_status_label.text.contains("Mueve el cursor"),
		"initial prompt updates immediately"
	)
	a.check(resources.restore(inventory), "inventory update before hovering is safe")
	a.equal(placement.reason_code, "choose_location", "inventory update preserves pending prompt")
	placement.rotate()
	a.check(hud.placement_status_label.text.contains("90°"), "rotation updates while paused")
	placement.set_hover_world(session.grid.cell_to_world(keep))
	a.equal(placement.reason_code, "occupied", "hover validates occupied cell")
	a.equal(placement.footprint, Vector2i(2, 2), "invalid placement preserves house footprint")
	a.equal(placement.preview.footprint, Vector2i(2, 2), "invalid preview shows full footprint")
	a.check(
		hud.placement_status_label.text.contains("Ya hay un edificio"),
		"occupied reason localized without a tick"
	)
	a.check(hud.set_locale("en"), "switch language with placement active")
	a.check(
		hud.placement_status_label.text.contains("already occupies"),
		"active reason switches to English"
	)
	a.check(hud.set_locale("es"), "switch placement back to Spanish")
	a.check(
		hud.placement_status_label.text.contains("Ya hay un edificio"),
		"active reason switches back to Spanish"
	)
	hud.notification_log.clear()
	var counter := InvalidCounter.new()
	EventBus.placement_invalid.connect(counter.on_invalid)
	var before: int = hud.get_notification_history().size()
	var result: Dictionary = placement.try_place([])
	a.check(not bool(result.get("ok", true)), "invalid click is rejected")
	a.equal(
		hud.get_notification_history().size(), before + 1, "invalid click creates one notification"
	)
	before = hud.get_notification_history().size()
	result = session.construction_manager.place_building("house", keep, 0, [])
	a.check(not bool(result.get("ok", true)), "direct invalid construction is rejected")
	a.equal(
		hud.get_notification_history().size(),
		before + 1,
		"direct invalid construction creates one notification"
	)
	a.equal(counter.count, 2, "both invalid-placement facts are still emitted")
	EventBus.placement_invalid.disconnect(counter.on_invalid)
	placement.set_hover_world(session.grid.cell_to_world(cell))
	a.check(placement.valid, "free cell is valid")
	a.check(hud.placement_status_label.text.contains("Válido"), "validity updates while paused")
	var wood: int = resources.get_quantity("wood")
	a.check(resources.debit("wood", wood, "test:placement-feedback"), "deplete construction budget")
	a.equal(
		placement.reason_code, "insufficient_resources", "inventory change revalidates placement"
	)
	a.check(
		hud.placement_status_label.text.contains("No hay suficientes recursos"),
		"insufficient resources localized immediately"
	)
	a.check(resources.restore(inventory), "restore test inventory")
	a.check(placement.valid, "restored resources revalidate placement")
	a.check(hud.placement_status_label.text.contains("Válido"), "restored budget updates HUD")
	var index: int = session.grid.index(cell)
	var original_terrain: int = int(world.terrain[index])
	world.terrain[index] = GameEnums.Terrain.WATER
	var terrain: Dictionary = buildings.validate_placement("house", cell, 0)
	a.equal(terrain.get("reason_code"), "terrain", "terrain validation has stable code")
	a.equal(
		(terrain.get("reason_params", {}) as Dictionary).get("terrain"),
		"water",
		"terrain ID is structured"
	)
	placement.set_hover_world(session.grid.cell_to_world(cell))
	a.check(
		hud.placement_status_label.text.contains("terreno no es adecuado: agua"),
		"terrain and reason are localized"
	)
	world.terrain[index] = original_terrain
	var key: String = session.grid.cell_key(cell)
	world.trees[key] = ResourceNode.create_tree(cell, 10)
	a.equal(
		buildings.validate_placement("house", cell, 0).get("reason_code"),
		"resource_node",
		"resource obstruction has stable code"
	)
	placement.set_hover_world(session.grid.cell_to_world(cell))
	a.check(
		hud.placement_status_label.text.contains("Retira los árboles"),
		"resource obstruction is localized"
	)
	world.trees.erase(key)
	var status_copy: Dictionary = placement.get_status()
	(status_copy["reason_params"] as Dictionary)["terrain"] = "mutated"
	a.check(not placement.reason_params.has("terrain"), "status reason parameters are copied")
	a.equal(
		hud._localized_placement_reason({"reason_code": "future", "reason": "Fallback"}),
		"Fallback",
		"unknown reason falls back"
	)
	# The session preference path is an existing file; using it as a directory forces a write failure.
	var preferences_path: String = GameSettings.preferences.path
	a.check(
		FileAccess.file_exists(preferences_path), "preference failure fixture is an existing file"
	)
	GameSettings.preferences.setup(preferences_path + "/unwritable.json")
	hud.locale_selector.select(1)
	hud.locale_selector.item_selected.emit(1)
	a.equal(
		hud.localization.get_locale(),
		"es",
		"write failure keeps selected language for this session"
	)
	a.check(
		String(hud.get_notification_history()[-1]["text"]).contains("No se pudo guardar"),
		"preference failure warning is localized"
	)
	GameSettings.preferences.setup(preferences_path)
	hud._on_season_changed("spring", 3)
	a.check(
		String(hud.get_notification_history()[-1]["text"]).contains("Primavera, año 3"),
		"season notification is localized"
	)
	placement.cancel()
	a.check(hud.placement_status_label.text.begins_with("Elige"), "cancel updates immediately")
	a.check(placement.begin("market"), "start rectangular placement")
	placement.set_hover_world(session.grid.cell_to_world(keep))
	a.equal(placement.preview.footprint, Vector2i(3, 2), "invalid rectangular footprint is intact")
	placement.rotate()
	a.equal(
		placement.preview.footprint,
		Vector2i(2, 3),
		"invalid rectangular footprint rotates correctly"
	)
	placement.cancel()
	a.check(hud.set_locale("en"), "restore language")
	SimulationManager.restore(old_simulation)


func _find_free_cell(session: GameSession) -> Vector2i:
	for y: int in range(session.grid.size.y):
		for x: int in range(session.grid.size.x):
			var cell := Vector2i(x, y)
			if bool(session.building_manager.validate_placement("house", cell, 0).get("ok", false)):
				return cell
	return Vector2i(-1, -1)
