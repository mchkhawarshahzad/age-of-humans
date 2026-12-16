class_name TestPersistence
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Versioned save, restore and invalid-file handling")
	session.camera_controller.set_orientation(2)
	session.calendar_manager.advance_days(30)
	# Save outside the default 06:00–18:00 shift to exercise the time boundary.
	session.calendar_manager.clock.restore(session.calendar_manager.clock.total_days, 0.8)
	session.selection_controller.clear_selection()
	var before: Dictionary = session.serialize()
	var before_snapshot: Dictionary = session.get_debug_snapshot()
	var before_wall_connections: Dictionary = _wall_connections(session)
	a.equal(
		int(before["schema_version"]) if before.has("schema_version") else 1,
		1,
		"session snapshot has expected shape"
	)
	var game_manager: Node = TestAssertions.autoload("GameManager")
	var save_manager: Node = TestAssertions.autoload("SaveManager")
	a.check(bool(game_manager.call("save_game")), "save_game succeeds")
	var path: String = String(save_manager.call("get_save_path"))
	var valid_text: String = _read_text(path)
	a.check(valid_text.length() > 100, "save file contains serialized JSON")

	var rejected: Dictionary = save_manager.call("save_state", {"schema_version": 999})
	a.equal(bool(rejected.get("ok", false)), false, "invalid save state is rejected")
	a.equal(_read_text(path), valid_text, "failed save does not overwrite a valid save")

	_write_text(path, "{ this is not valid JSON ")
	var unchanged_inventory: Dictionary = session.get_debug_snapshot()["inventory"]
	var invalid_load: Dictionary = save_manager.call("load_state")
	a.equal(bool(invalid_load.get("ok", false)), false, "malformed JSON save is rejected")
	a.equal(bool(game_manager.call("load_game")), false, "load_game rejects malformed save")
	a.equal(
		session.get_debug_snapshot()["inventory"],
		unchanged_inventory,
		"invalid load leaves active session unchanged"
	)
	_write_text(path, valid_text)

	var validation: Dictionary = SaveValidator.validate({"schema_version": 1})
	a.equal(
		bool(validation.get("ok", false)),
		false,
		"SaveValidator rejects incomplete save dictionaries"
	)

	a.check(session.start_new_game(777777), "new game can be started before restore")
	a.equal(
		session.get_debug_snapshot()["world"]["seed"], 777777, "new game uses the requested seed"
	)
	a.check(bool(game_manager.call("load_game")), "load_game restores a valid save")
	var after: Dictionary = session.serialize()
	var after_snapshot: Dictionary = session.get_debug_snapshot()
	a.equal(int(after["map_seed"]), int(before["map_seed"]), "map seed restored")
	a.equal(int(after["world"]["seed"]), int(before["world"]["seed"]), "world seed restored")
	a.equal(
		after["resources"]["inventory"],
		before["resources"]["inventory"],
		"resource inventories restored"
	)
	a.equal(
		int(after["calendar"]["total_days"]),
		int(before["calendar"]["total_days"]),
		"calendar day counter restored"
	)
	a.approx(
		float(after["calendar"]["day_progress"]),
		0.8,
		0.0001,
		"off-shift time of day survives save/load"
	)
	var bakery_id: int = -1
	for instance: BuildingInstance in session.building_manager.get_all():
		if instance.definition_id == "bakery" and instance.is_complete():
			bakery_id = instance.id
			break
	a.check(bakery_id >= 0, "bakery fixture restored")
	if bakery_id >= 0:
		var shift_def: WorkplaceDefinition = session.workplace_system.get_definition("bake_bread")
		shift_def.shift_start_hour = 6.0
		shift_def.shift_end_hour = 18.0
		a.check(
			not bool(session.workplace_system.get_workplace_info(bakery_id).get("on_shift", true)),
			"workplace remains off shift after save/load"
		)
		shift_def.shift_start_hour = 0.0
		shift_def.shift_end_hour = 24.0
	a.equal(
		String(after["calendar"]["season"]), String(before["calendar"]["season"]), "season restored"
	)
	a.equal(
		int(after["camera"]["orientation"]),
		int(before["camera"]["orientation"]),
		"camera orientation restored"
	)
	a.approx(
		float(after["camera"]["position"][0]),
		float(before["camera"]["position"][0]),
		0.01,
		"camera X position restored"
	)
	a.approx(
		float(after["camera"]["position"][1]),
		float(before["camera"]["position"][1]),
		0.01,
		"camera Y position restored"
	)
	a.equal(
		_villager_signature(after["villagers"]),
		_villager_signature(before["villagers"]),
		"villager IDs, professions and positions restored"
	)
	a.equal(
		_building_signature(after["buildings"]),
		_building_signature(before["buildings"]),
		"building states, progress and workers restored"
	)
	a.equal(
		JSON.stringify(after["workplaces"]),
		JSON.stringify(before["workplaces"]),
		"workplace state restored from disk"
	)
	a.check(not before_wall_connections.is_empty(), "wall connectivity exercised before save")
	a.equal(
		_wall_connections(session), before_wall_connections, "wall connectivity rebuilt after load"
	)
	a.equal(
		after_snapshot["inventory"],
		before_snapshot["inventory"],
		"HUD-facing inventory snapshot restored"
	)
	a.equal(int(after["next_id"]), int(before["next_id"]), "ID generator counter restored")
	a.check(
		_assignments_match(session), "building worker assignments match restored villager tasks"
	)
	var loaded: Dictionary = save_manager.call("load_state")
	a.equal(
		bool(SaveValidator.validate(loaded["state"]).get("ok", false)),
		true,
		"reloaded save passes schema validation"
	)


func _wall_connections(session: GameSession) -> Dictionary:
	var result: Dictionary = {}
	for instance: BuildingInstance in session.building_manager.get_all():
		if instance.definition_id == "wall" and instance.is_complete():
			result[instance.origin] = session.world_view.buildings_view.get_wall_connections(
				instance.origin
			)
	return result


func _villager_signature(villagers: Variant) -> String:
	var parts: PackedStringArray = PackedStringArray()
	if typeof(villagers) == TYPE_ARRAY:
		for entry: Variant in villagers:
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			var data: Dictionary = entry
			var position: Array = data.get("position", [0, 0])
			parts.append(
				(
					"%d:%s:%d:%d"
					% [
						int(data.get("id", -1)),
						String(data.get("profession", "")),
						int(float(position[0])),
						int(float(position[1]))
					]
				)
			)
	parts.sort()
	return "|".join(parts)


func _building_signature(buildings: Variant) -> String:
	var parts: PackedStringArray = PackedStringArray()
	if typeof(buildings) == TYPE_ARRAY:
		for entry: Variant in buildings:
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			var data: Dictionary = entry
			var workers: Array = data.get("assigned_workers", [])
			var worker_ids: PackedStringArray = PackedStringArray()
			for worker: Variant in workers:
				worker_ids.append(str(int(worker)))
			worker_ids.sort()
			(
				parts
				. append(
					(
						"%d:%s:%d:%0.3f:%s:%s"
						% [
							int(data.get("id", -1)),
							String(data.get("definition_id", "")),
							int(data.get("state", -1)),
							float(data.get("progress", 0.0)),
							str(bool(data.get("costs_deducted", false))),
							",".join(worker_ids),
						]
					)
				)
			)
	parts.sort()
	return "|".join(parts)


func _assignments_match(session: GameSession) -> bool:
	for instance: BuildingInstance in session.building_manager.get_all():
		var expected: Array[int] = session.population_manager.get_assigned_builder_ids(instance.id)
		if instance.assigned_workers.size() != expected.size():
			return false
		for worker_id: int in expected:
			if not instance.assigned_workers.has(worker_id):
				return false
	return true


func _read_text(path: String) -> String:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var text: String = file.get_as_text()
	file.close()
	return text


func _write_text(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("TestPersistence: cannot write " + path)
		return
	file.store_string(text)
	file.close()
