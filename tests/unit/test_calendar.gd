class_name TestCalendar
extends RefCounted


class SeasonRecorder:
	extends RefCounted
	var seasons: Array[String] = []

	func on_season_changed(season_id: String, _year: int, _day: int) -> void:
		seasons.append(season_id)


class TickCounter:
	extends RefCounted
	var count: int = 0

	func on_tick(_step: float) -> void:
		count += 1


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Seasonal calendar and simulation speeds")
	var config: ConfigRepository = session.config
	var clock := GameClock.new()
	var seasons := SeasonManager.new()
	seasons.setup(DefinitionRepository.load_seasons(), config)
	var calendar := CalendarManager.new()
	calendar.setup(clock, seasons, config)
	var recorder := SeasonRecorder.new()
	seasons.season_changed.connect(recorder.on_season_changed)
	a.equal(calendar.derive(clock.total_days)["season"], "spring", "calendar starts in spring")
	a.equal(int(calendar.derive(clock.total_days)["year"]), 1, "calendar starts in year 1")
	calendar.advance_days(30)
	a.equal(calendar.derive(clock.total_days)["season"], "summer", "spring advances to summer")
	calendar.advance_days(30)
	a.equal(calendar.derive(clock.total_days)["season"], "autumn", "summer advances to autumn")
	calendar.advance_days(30)
	a.equal(calendar.derive(clock.total_days)["season"], "winter", "autumn advances to winter")
	calendar.advance_days(30)
	var final_state: Dictionary = calendar.derive(clock.total_days)
	a.equal(final_state["season"], "spring", "winter advances back to spring")
	a.equal(int(final_state["year"]), 2, "winter advances to the next year")
	a.check(
		(
			recorder.seasons.has("summer")
			and recorder.seasons.has("autumn")
			and recorder.seasons.has("winter")
		),
		"SeasonManager publishes season_changed for transitions"
	)
	a.check(
		seasons.get_modifier("construction_speed", 1.0) > 0.0,
		"centralized seasonal modifiers are readable"
	)
	var restored: Dictionary = calendar.serialize()
	var other_calendar := CalendarManager.new()
	other_calendar.setup(GameClock.new(), seasons, config)
	a.check(other_calendar.restore(restored), "calendar state restores from serialized values")
	a.equal(
		other_calendar.derive(other_calendar.clock.total_days)["season"],
		"spring",
		"restored calendar season is deterministic"
	)
	a.equal(
		int(other_calendar.derive(other_calendar.clock.total_days)["year"]),
		2,
		"restored calendar year is deterministic"
	)

	var sim: Node = TestAssertions.autoload("SimulationManager")
	var original_speed: float = float(sim.get("speed"))
	var original_paused: bool = bool(sim.get("paused"))
	var counter := TickCounter.new()
	sim.connect("simulation_tick", counter.on_tick)
	sim.call("set_speed", 1.0)
	sim.call("set_paused", true)
	sim.call("advance_real_seconds", 1.0)
	a.equal(counter.count, 0, "pause stops simulation progression")
	sim.call("set_paused", false)
	counter.count = 0
	sim.call("advance_real_seconds", 0.35)
	a.equal(counter.count, 3, "normal speed produces three 0.1s ticks in 0.35s")
	sim.call("set_speed", 2.0)
	counter.count = 0
	sim.call("advance_real_seconds", 0.2)
	a.equal(counter.count, 4, "fast speed doubles fixed-step ticks")
	sim.call("set_speed", 4.0)
	counter.count = 0
	sim.call("advance_real_seconds", 0.2)
	a.equal(counter.count, 8, "very fast speed quadruples fixed-step ticks")
	sim.disconnect("simulation_tick", counter.on_tick)
	sim.call("restore", {"speed": original_speed, "paused": original_paused})
	seasons.free()
	calendar.free()
	other_calendar.free()
