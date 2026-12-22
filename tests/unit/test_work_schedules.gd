class_name TestWorkSchedules
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Workplace daily shifts")
	# Shipped workplaces run around the clock; the shift mechanism is still supported.
	var shipped: WorkplaceDefinition = session.workplace_system.get_definition("bake_bread")
	a.approx(shipped.work_seconds(0.0, 2.0, 8.0), 2.0, 0.0001, "shipped bakery works day and night")
	var definition: WorkplaceDefinition = WorkplaceDefinition.from_dictionary({
		"id": "shift_test", "building_id": "bakery", "profession_id": "baker",
		"output_id": "bread", "enabled": true,
		"shift_start_hour": 6.0, "shift_end_hour": 18.0
	})
	a.check(definition.is_valid(), "bakery shift definition loads")
	a.approx(definition.shift_start_hour, 6.0, 0.001, "shift starts at 06:00")
	a.approx(definition.shift_end_hour, 18.0, 0.001, "shift ends at 18:00")
	a.check(not definition.is_on_shift(0.0), "midnight is off shift")
	a.check(definition.is_on_shift(0.25), "shift start is inclusive")
	a.check(definition.is_on_shift(0.5), "midday is on shift")
	a.check(not definition.is_on_shift(0.75), "shift end is exclusive")
	a.approx(
		definition.work_seconds(0.0, 2.0, 8.0),
		0.0,
		0.0001,
		"overnight interval contributes no work"
	)
	a.approx(
		definition.work_seconds(0.2, 0.8, 8.0),
		0.4,
		0.0001,
		"shift-start crossing counts only working time"
	)
	a.approx(
		definition.work_seconds(0.7, 0.8, 8.0),
		0.4,
		0.0001,
		"shift-end crossing counts only working time"
	)
	a.approx(
		definition.work_seconds(0.0, 24.0, 8.0), 12.0, 0.0001, "multi-day work duration is exact"
	)
	a.approx(
		definition.work_seconds(0.0, -1.0, 8.0), 0.0, 0.0001, "negative elapsed time does no work"
	)
	a.approx(
		definition.work_seconds(0.0, 1.0, 0.0), 0.0, 0.0001, "invalid day duration does no work"
	)

	var legacy: Dictionary = {
		"id": "legacy",
		"building_id": "bakery",
		"profession_id": "baker",
		"output_id": "bread",
		"enabled": true
	}
	var full_day: WorkplaceDefinition = WorkplaceDefinition.from_dictionary(legacy)
	a.check(full_day.is_valid(), "legacy definition without shift fields remains valid")
	a.approx(
		full_day.work_seconds(0.9, 2.0, 8.0),
		2.0,
		0.0001,
		"legacy shift works all day across midnight"
	)
	legacy["shift_start_hour"] = 22.0
	legacy["shift_end_hour"] = 6.0
	var overnight: WorkplaceDefinition = WorkplaceDefinition.from_dictionary(legacy)
	a.check(overnight.is_valid(), "overnight shift is valid")
	a.check(overnight.is_on_shift(23.0 / 24.0), "overnight shift includes late evening")
	a.check(overnight.is_on_shift(5.0 / 24.0), "overnight shift includes early morning")
	a.check(not overnight.is_on_shift(12.0 / 24.0), "overnight shift excludes midday")
	a.approx(
		overnight.work_seconds(21.0 / 24.0, 4.0, 24.0),
		3.0,
		0.0001,
		"overnight shift counts correctly across midnight"
	)
	legacy["shift_start_hour"] = 6.0
	legacy["shift_end_hour"] = 6.0
	a.check(
		not WorkplaceDefinition.from_dictionary(legacy).is_valid(),
		"equal shift endpoints are rejected"
	)
	legacy["shift_end_hour"] = 25.0
	a.check(
		not WorkplaceDefinition.from_dictionary(legacy).is_valid(),
		"out-of-range shift endpoint is rejected"
	)
	legacy["shift_end_hour"] = "18"
	a.check(
		not WorkplaceDefinition.from_dictionary(legacy).is_valid(),
		"nonnumeric shift endpoint is rejected"
	)

	var bakery_id: int = -1
	for building: BuildingInstance in session.building_manager.get_all():
		if building.definition_id == "bakery" and building.is_complete():
			bakery_id = building.id
			break
	a.check(bakery_id >= 0, "production fixture has a completed bakery")
	if bakery_id < 0:
		return
	# The shipped bakery runs all day; exercise the shift mechanism on a 06-18 schedule.
	shipped.shift_start_hour = 6.0
	shipped.shift_end_hour = 18.0
	var saved: Dictionary = SaveSerializer.pack(session.serialize())
	var clock: GameClock = session.calendar_manager.clock
	clock.seconds_per_day = 8.0  # these checks are about shifts and speed scaling, not the default day length
	var season_rate: float = session.season_manager.get_modifier("production_speed", 1.0)
	# Workers' morale scales output; pin it to the neutral value for this check.
	for node: Villager in session.population_manager.get_all_nodes():
		if node.data != null:
			node.data.morale = 60.0
	var before: float = session.workplace_system.get_progress(bakery_id)
	var bread_before: int = session.resource_manager.get_quantity("bread")
	session.workplace_system.on_simulation_tick(1.0, 0.0, 8.0)
	a.approx(
		session.workplace_system.get_progress(bakery_id),
		before,
		0.0001,
		"off shift leaves partial progress intact"
	)
	a.equal(
		session.resource_manager.get_quantity("bread"), bread_before, "off shift produces no bread"
	)
	clock.restore(clock.total_days, 0.24)
	session._on_simulation_tick(0.16)
	var after_start: float = session.workplace_system.get_progress(bakery_id)
	a.approx(
		after_start - before,
		0.08 * season_rate,
		0.001,
		"session tick counts only the on-shift portion"
	)
	var info: Dictionary = session.workplace_system.get_workplace_info(bakery_id)
	a.check(bool(info.get("on_shift", false)), "workplace reports on-shift status after boundary")
	session.hud._on_selection_changed([], bakery_id)
	a.check(session.hud.workplace_info_label.text.contains("On shift"), "HUD shows on-shift status")
	session.hud.set_locale("es")
	a.check(
		session.hud.building_card_title.text.contains("Panadería"), "workplace name is localized"
	)
	a.check(
		session.hud.workplace_info_label.text.contains("Panadero"),
		"workplace profession is localized"
	)
	a.check(session.hud.workplace_info_label.text.contains("Pan"), "workplace output is localized")
	session.hud.set_locale("en")
	a.check(
		session.hud.workplace_info_label.text.contains("06:00–18:00"), "HUD shows scheduled hours"
	)
	clock.restore(clock.total_days, 0.74)
	session._on_simulation_tick(0.16)
	var after_end: float = session.workplace_system.get_progress(bakery_id)
	a.approx(after_end - after_start, 0.08 * season_rate, 0.001, "shift end preserves partial work")
	info = session.workplace_system.get_workplace_info(bakery_id)
	a.check(
		not bool(info.get("on_shift", true)), "workplace reports off-shift status after boundary"
	)
	session.hud._update_workplace_panel()
	a.check(
		session.hud.workplace_info_label.text.contains("Off shift"), "HUD shows off-shift status"
	)

	var sim: Node = TestAssertions.autoload("SimulationManager")
	sim.call("set_paused", true)
	var paused_progress: float = session.workplace_system.get_progress(bakery_id)
	sim.call("advance_real_seconds", 2.0)
	a.approx(
		session.workplace_system.get_progress(bakery_id),
		paused_progress,
		0.0001,
		"pause freezes scheduled production"
	)

	clock.restore(clock.total_days, 0.3)
	var start: float = session.workplace_system.get_progress(bakery_id)
	sim.call("set_speed", 1.0)
	sim.call("advance_real_seconds", 0.2)
	var normal: float = session.workplace_system.get_progress(bakery_id) - start
	sim.call("set_speed", 2.0)
	start = session.workplace_system.get_progress(bakery_id)
	sim.call("advance_real_seconds", 0.2)
	var fast: float = session.workplace_system.get_progress(bakery_id) - start
	sim.call("set_speed", 4.0)
	start = session.workplace_system.get_progress(bakery_id)
	sim.call("advance_real_seconds", 0.2)
	var very_fast: float = session.workplace_system.get_progress(bakery_id) - start
	a.check(normal > 0.0, "normal speed advances on-shift production")
	a.approx(fast, normal * 2.0, 0.001, "2x speed advances twice the on-shift work")
	a.approx(very_fast, normal * 4.0, 0.001, "4x speed advances four times the on-shift work")
	a.check(session.restore_state(saved), "session restores after shift tests")
	a.approx(
		session.calendar_manager.clock.get_day_progress(),
		float(saved["calendar"]["day_progress"]),
		0.0001,
		"saved time of day is restored"
	)
	a.approx(
		session.workplace_system.get_progress(bakery_id),
		float(saved["workplaces"]["progress"].get(str(bakery_id), 0.0)),
		0.0001,
		"partial workplace progress is restored"
	)
	shipped.shift_start_hour = 0.0
	shipped.shift_end_hour = 24.0
