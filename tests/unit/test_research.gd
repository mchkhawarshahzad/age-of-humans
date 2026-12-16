class_name TestResearch
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Technology research")
	session.start_new_game(6161)
	var research: ResearchSystem = session.research_system
	var resources: ResourceManager = session.resource_manager
	a.check(research != null and research.technologies.size() >= 6, "technologies are loaded")
	a.check(not bool(research.can_start("steel_weapons")["ok"]), "a technology needs its prerequisite")
	a.equal(research.bonus("melee_damage"), 0.0, "no bonus before research")
	resources.credit("wood", 40, "test:research:wood")
	resources.credit("gold", 60, "test:research:gold")
	var gold_before: int = resources.get_quantity("gold")
	var started: Dictionary = research.start("iron_tools")
	a.check(bool(started["ok"]), "iron tools can be started")
	a.equal(resources.get_quantity("gold"), gold_before - 60, "research costs gold")
	a.check(not bool(research.can_start("archery")["ok"]), "only one technology at a time")
	for day: int in range(4):
		research.on_day_passed(day, "spring", 1)
	a.check(research.is_done("iron_tools"), "research completes after its days")
	a.approx(research.bonus("yield", "stone"), 0.25, 0.0001, "iron tools raise stone yield")
	a.equal(research.bonus("yield", "wheat"), 0.0, "iron tools leave wheat alone")
	var saved: Dictionary = research.serialize()
	research.reset()
	a.check(not research.is_done("iron_tools"), "reset clears research")
	research.restore(saved)
	a.check(research.is_done("iron_tools"), "research survives a save and load")
	# Fortification raises existing defences.
	var fort: Dictionary = research.get_tech("fortification")
	a.check(not fort.is_empty(), "fortification exists")
	research.completed["fortification"] = true
	session._apply_defense_bonus()
	a.approx(session.building_manager.health_bonus, 0.25, 0.0001, "fortification raises building health")
	research.reset()
	session._apply_defense_bonus()
	a.approx(session.building_manager.health_bonus, 0.0, 0.0001, "bonus clears again")
