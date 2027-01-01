class_name TestResearch
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Technology research")
	session.start_new_game(6161)
	var research: ResearchSystem = session.research_system
	var resources: ResourceManager = session.resource_manager
	a.check(research != null and research.technologies.size() >= 25, "the technology tree is loaded")
	a.check(not bool(research.can_start("iron_tools")["ok"]), "research needs a Technology Center")
	a.check((String(research.can_start("iron_tools")["reason"]).contains("Technology Center") or String(research.can_start("iron_tools")["reason"]).contains("centro tecnológico")), "the reason names the Technology Center")
	var center: BuildingInstance = _place(session, "tech_center")
	a.check(center != null and session.has_technology_center(), "a finished Technology Center allows research")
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
	a.check(not research.is_done("iron_tools"), "days going by do not finish the player's research")
	research.advance(research.seconds_of("iron_tools") * 0.5)
	a.approx(research.fraction(), 0.5, 0.01, "half the time is half the research")
	research.advance(research.seconds_of("iron_tools"))
	a.check(research.is_done("iron_tools"), "research completes when its time is up")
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


	_test_tree_shape(a, research)
	_test_effects(a, session)
	_test_panel(a, session)


func _place(session: GameSession, id: String) -> BuildingInstance:
	var keep_cell: Vector2i = session.grid.world_to_cell(session.military_system.get_keep_position())
	for r: int in range(4, 24):
		for dx: int in range(-r, r + 1, 2):
			for dy: int in [-r, r]:
				var cell: Vector2i = keep_cell + Vector2i(dx, dy)
				if session.building_manager.validate_placement(id, cell, 0).get("ok", false):
					return session.building_manager.add_building(id, cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
	return null


func _test_tree_shape(a: TestAssertions, research: ResearchSystem) -> void:
	a.section("Technology tree data")
	a.equal(research.categories.size(), 8, "eight technology categories")
	for category: String in research.categories:
		a.check(research.in_category(category).size() >= 2, "%s has several technologies" % category)
	var ids: Dictionary = {}
	var all_valid: bool = true
	for tech: Dictionary in research.technologies:
		ids[String(tech["id"])] = true
		if int(tech.get("days", 0)) <= 0 or (tech.get("cost", {}) as Dictionary).is_empty() or String(tech.get("name", "")).is_empty() or String(tech.get("description", "")).is_empty():
			all_valid = false
	a.check(all_valid, "every technology has a name, a description, a cost and a duration")
	var prerequisites_exist: bool = true
	for tech: Dictionary in research.technologies:
		for required: Variant in tech.get("requires", []):
			if not ids.has(String(required)):
				prerequisites_exist = false
	a.check(prerequisites_exist, "every prerequisite is a technology")
	a.check(not (research.get_tech("plate_armor")["requires"] as Array).is_empty(), "late technologies need earlier ones")


func _test_effects(a: TestAssertions, session: GameSession) -> void:
	a.section("Technology effects")
	var research: ResearchSystem = session.research_system
	research.reset()
	a.equal(research.visual_tier(), 0, "no technology tier yet")
	research.completed["sharp_axes"] = true
	a.approx(research.bonus("work_speed", "wood"), 0.25, 0.0001, "axes speed up woodcutting")
	a.equal(research.bonus("work_speed", "stone"), 0.0, "axes leave stone alone")
	research.completed["merchant_guild"] = true
	a.approx(research.bonus("yield", "fish"), 0.1, 0.0001, "the merchants' guild raises every yield")
	research.reset()
	# storage
	var group: String = ResourceManager.storage_group_of("wood")
	var before: int = session.building_manager.get_storage_capacity(group)
	research.completed["storehouses"] = true
	session._apply_research_extras()
	a.check(session.building_manager.get_storage_capacity(group) > before, "Better Storehouses raise capacity")
	research.reset()
	session._apply_research_extras()
	a.equal(session.building_manager.get_storage_capacity(group), before, "capacity returns when research is cleared")
	# trade
	var sell_before: int = session.trade_system.sell_price("wood")
	research.completed["trade_agreements"] = true
	a.check(session.trade_system.sell_price("wood") > sell_before, "Trade Agreements pay more for goods")
	research.reset()
	# armour
	var ids: Array = session.population_manager.villagers.keys()
	if not ids.is_empty():
		var data: VillagerData = session.population_manager.get_villager_data(int(ids[0]))
		var old_profession: String = data.profession_id
		data.profession_id = MilitarySystem.SOLDIER_PROFESSION
		data.health = 100.0
		session.military_system.damage_villager(int(ids[0]), 20.0)
		a.approx(data.health, 80.0, 0.01, "a soldier takes full damage without armour")
		data.health = 100.0
		research.completed["padded_armor"] = true
		session.military_system.damage_villager(int(ids[0]), 20.0)
		a.approx(data.health, 83.0, 0.01, "padded armour cuts the damage by 15%")
		data.profession_id = old_profession
		data.health = 100.0
		research.reset()
	# visuals
	research.completed["masonry"] = true
	research.completed["lime_mortar"] = true
	a.equal(research.visual_tier(), 2, "masonry and mortar raise the building tier")
	research.reset()
	# construction speed is read by the construction manager
	a.check(session.construction_manager.research == research, "construction reads the research bonuses")
	a.check(session.woodcutting_system.research == research, "woodcutting reads the research bonuses")


func _test_panel(a: TestAssertions, session: GameSession) -> void:
	a.section("Technology Center window")
	var research: ResearchSystem = session.research_system
	research.reset()
	var panel := TechPanel.new()
	panel.setup(research, session.hud.localization, session.resource_manager)
	panel.refresh()
	a.equal(panel.tab_buttons.size(), 8, "one tab per category")
	a.equal(panel.cards.size(), research.in_category(panel.current_category).size(), "a card per technology of the open category")
	panel.set_category("military")
	a.equal(panel.current_category, "military", "tabs switch the category")
	a.check(panel.cards.has("padded_armor") and panel.cards.has("plate_armor"), "military cards are shown")
	a.check(panel.cards["plate_armor"].find_child("Needs", true, false) != null, "a locked card names what it requires")
	a.check(panel.start_buttons.has("padded_armor"), "an available card has a Research button")
	session.resource_manager.credit("wood", 200, "test:panel:wood")
	session.resource_manager.credit("iron", 100, "test:panel:iron")
	panel.refresh()
	a.check(not (panel.start_buttons["padded_armor"] as Button).disabled, "the button is enabled when affordable")
	var requested: Array = []
	panel.start_requested.connect(func(id: String) -> void: requested.append(id))
	(panel.start_buttons["padded_armor"] as Button).pressed.emit()
	a.equal(requested, ["padded_armor"], "pressing Research requests that technology")
	var started: Dictionary = research.start("padded_armor")
	a.check(bool(started["ok"]), "the request can be started")
	panel.refresh()
	a.check(panel.cards["padded_armor"].find_child("TechProgress", true, false) != null, "research in progress shows a progress bar")
	a.check(panel.progress_label.text.contains("Padded"), "the header names the current research")
	research.reset()
	panel.free()
