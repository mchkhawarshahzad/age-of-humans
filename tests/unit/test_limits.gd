class_name TestLimits
extends RefCounted

## Follow-ups: full wood store halts woodcutters, naval techs, man-all posts.


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Follow-up polish")
	session.start_new_game(1)
	var wood_def: WorkplaceDefinition = null
	for definition: WorkplaceDefinition in session.workplace_system.definitions:
		if definition.source_kind == "trees":
			wood_def = definition
	a.check(wood_def != null, "a woodcutter workplace exists")
	if wood_def != null:
		a.check(not session.workplace_system._missing_inputs(wood_def, -1).has("storage"), "woodcutters work while wood has room")
		var space: int = session.resource_manager.get_space("wood")
		if space < 100000:
			session.resource_manager.credit("wood", space, "limits_fill_wood")
			a.check(session.workplace_system._missing_inputs(wood_def, -1).has("storage"), "woodcutters wait when the wood store is full")
	var research: ResearchSystem = session.research_system
	a.check(not research.get_tech("harbour_trade").is_empty() and not research.get_tech("deep_sea_nets").is_empty(), "naval techs for harbours exist")
	a.equal(session.post_system.man_all("tower"), 0, "man-all with no towers sends nobody")
	session.start_new_game(1)
