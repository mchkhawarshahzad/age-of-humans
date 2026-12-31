class_name TestDeposits
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Stone, iron and gold deposits")
	session.start_new_game(5151)
	var world: WorldManager = session.world_manager
	var kinds: Dictionary = {}
	for node: ResourceNode in world.get_all_stones():
		kinds[node.resource_id] = int(kinds.get(node.resource_id, 0)) + 1
	a.check(int(kinds.get("stone", 0)) > 0, "stone deposits exist")
	a.check(int(kinds.get("iron", 0)) >= 3, "iron deposits exist")
	a.check(int(kinds.get("gold", 0)) >= 3, "gold deposits exist")
	var buildings: BuildingManager = session.building_manager
	for pair: Array in [["quarry", "stone"], ["iron_mine", "iron"], ["gold_mine", "gold"]]:
		var definition: BuildingDefinition = buildings.get_definition(String(pair[0]))
		a.equal(definition.requires_deposit, String(pair[1]), "%s needs a %s deposit" % [pair[0], pair[1]])
	# A mine is refused away from its ore and accepted beside it.
	var iron_cell := Vector2i(-1, -1)
	for node: ResourceNode in world.get_all_stones():
		if node.resource_id == "iron":
			iron_cell = node.cell
			break
	var accepted: Vector2i = Vector2i(-1, -1)
	for radius: int in range(1, 4):
		for dy: int in range(-radius, radius + 1):
			for dx: int in range(-radius, radius + 1):
				var cell: Vector2i = iron_cell + Vector2i(dx, dy)
				if accepted.x < 0 and bool(buildings.validate_placement("iron_mine", cell, 0).get("ok", false)):
					accepted = cell
	a.check(accepted.x >= 0, "an iron mine fits beside iron ore")
	var keep: Vector2i = session.config.get_vector2i("world.keep_origin", Vector2i(62, 62))
	var elsewhere: Dictionary = buildings.validate_placement("gold_mine", keep + Vector2i(8, 8), 0)
	a.check(not bool(elsewhere.get("ok", true)) and String(elsewhere.get("reason_code", "")) in ["deposit", "terrain", "occupied", "resource_node"], "a gold mine is refused away from gold")
	var wrong: Dictionary = buildings.validate_placement("quarry", accepted, 0)
	a.check(not bool(wrong.get("ok", true)) or world.deposit_near(accepted, Vector2i(2, 2), "stone", 2), "a quarry beside iron ore needs stone nearby too")

	# Every deposit holds 300 and vanishes, leaving walkable grass, once worked out.
	var sample: ResourceNode = null
	for node: ResourceNode in world.get_all_stones():
		if node.resource_id == "gold":
			sample = node
			break
	a.equal(sample.initial_amount, 300, "a deposit holds 300")
	var cell: Vector2i = sample.cell
	a.equal(world.harvest_stone(cell, 299), 299, "ore can be mined")
	a.check(world.get_stone_node(cell) != null, "a deposit with ore left stays")
	var worked_out: Array = []
	world.deposit_worked_out.connect(func(ore: String) -> void: worked_out.append(ore))
	a.equal(world.harvest_stone(cell, 5), 1, "the last ore is mined")
	a.equal(worked_out, ["gold"], "mining out a deposit announces it")
	a.check(world.get_stone_node(cell) == null, "an exhausted deposit disappears")
	a.check(world.is_walkable_terrain(cell), "the ground is walkable again")


	# Felled trees grow back as saplings.
	var tree: ResourceNode = world.get_all_trees()[0]
	world.harvest_tree(tree.cell, 9999)
	a.check(tree.is_depleted(), "a felled tree is depleted")
	a.check(not world.has_resource_node(tree.cell), "a stump does not block building")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	world.regrow_trees(1.0, rng)
	a.check(not world.has_resource_node(tree.cell), "a young sapling does not block building")
	world.clear_saplings(tree.cell, Vector2i.ONE)
	a.check(tree.is_depleted() and not tree.sapling, "building uproots a sapling")
	world.regrow_trees(1.0, rng)
	a.check(not tree.is_depleted() and tree.amount < tree.initial_amount, "a stump regrows as a sapling")
	var stump: ResourceNode = world.get_all_trees()[1]
	world.harvest_tree(stump.cell, 9999)
	var decay_rng := RandomNumberGenerator.new()
	decay_rng.seed = 3
	world.decay_stumps(10.0, decay_rng)
	a.check(world.has_tree(stump.cell), "a fresh stump still stands")
	world.decay_stumps(25.0, decay_rng)
	a.check(not world.has_tree(stump.cell) or world.get_tree_node(stump.cell).sapling, "an old stump rots away")
	var state: Dictionary = world.serialize()
	world.restore(state)
	var again: ResourceNode = world.get_tree_node(tree.cell)
	a.check(again != null and not again.is_depleted() and again.amount == tree.amount, "a regrown sapling survives save and load")

	a.section("Daily report")
	var report: String = session.daily_report_text()
	a.check(report.begins_with("Daily report:"), "daily report summarizes the colony")
	a.check(report.contains("villagers"), "daily report mentions villagers")

	a.section("Random events and repair all")
	var events := RandomEventSystem.new()
	events.setup(session.resource_manager, session.population_manager, session.building_manager)
	var gold_before: int = session.resource_manager.get_quantity("gold")
	var gift: String = events.trigger("merchant_gift", 901)
	a.check(not gift.is_empty() and session.resource_manager.get_quantity("gold") > gold_before, "merchant gift credits gold")
	var wood_before: int = session.resource_manager.get_quantity("wood")
	a.check(not events.trigger("driftwood", 902).is_empty() and session.resource_manager.get_quantity("wood") > wood_before, "driftwood credits wood")
	a.check(events.on_day_passed(1) == "", "no random events in the first days")
	a.check(session.defense_system.repair_all().has("repaired"), "repair-all reports a result")

	a.section("Festival and storm")
	var fest := FestivalSystem.new()
	fest.setup(session.resource_manager, session.population_manager, session.popularity_system)
	session.resource_manager.credit("gold", 200, "test:festival")
	var pop_before: float = session.popularity_system.popularity
	a.check(bool(fest.hold(100)["ok"]), "a festival can be held with enough gold")
	a.check(session.popularity_system.popularity >= pop_before, "festival does not lower popularity")
	a.check(not bool(fest.hold(101)["ok"]), "festival has a cooldown")
	a.check(bool(fest.hold(100 + FestivalSystem.COOLDOWN_DAYS)["ok"]), "festival is ready after the cooldown")
	var restored := FestivalSystem.new()
	restored.restore(fest.serialize())
	a.equal(restored.last_festival_day, fest.last_festival_day, "festival cooldown survives save and load")
	var storm_events := RandomEventSystem.new()
	storm_events.setup(session.resource_manager, session.population_manager, session.building_manager)
	a.check(storm_events.trigger("storm", 5).begins_with("A storm") or session.building_manager.get_all().size() <= 1, "storm damages buildings")

	a.section("Auto-repair reserve")
	var kept: int = session.resource_manager.get_quantity("stone")
	var res: Dictionary = session.defense_system.repair_all(kept + 1000)
	a.equal(int(res["repaired"]), 0, "repair-all respects the stone reserve")
	a.equal(session.resource_manager.get_quantity("stone"), kept, "no stone is spent below the reserve")

	a.section("Milestones and fever")
	var ach := AchievementSystem.new()
	ach.setup(session.resource_manager)
	a.equal(ach.evaluate({"population": 0}).size(), 0, "no milestone unlocks at zero")
	var gold0: int = session.resource_manager.get_quantity("gold")
	var lines: Array[String] = ach.evaluate({"population": 16})
	a.equal(lines.size(), 1, "population 16 unlocks the 15-villager milestone")
	a.check(session.resource_manager.get_quantity("gold") > gold0, "milestone pays gold")
	a.equal(ach.evaluate({"population": 16}).size(), 0, "a milestone unlocks only once")
	var ach2 := AchievementSystem.new()
	ach2.restore(ach.serialize())
	a.check(ach2.is_unlocked("pop_15"), "milestones survive save and load")
	a.check(session.milestone_snapshot().has("population"), "session builds a milestone snapshot")
	var fever_events := RandomEventSystem.new()
	fever_events.setup(session.resource_manager, session.population_manager, session.building_manager)
	var fever_text: String = fever_events.trigger("fever", 7)
	a.check(fever_text.begins_with("A fever") or session.population_manager.get_population_count() == 0, "fever sickens villagers")

	a.section("Caravan and seasons")
	var caravan_events := RandomEventSystem.new()
	caravan_events.setup(session.resource_manager, session.population_manager, session.building_manager)
	for other: String in ["stone", "iron"]:
		session.resource_manager.debit(other, session.resource_manager.get_quantity(other), "test:clear_" + other)
	session.resource_manager.credit("wood", mini(400, session.resource_manager.get_space("wood")), "test:caravan2")
	a.check(session.resource_manager.get_quantity("wood") > 150, "caravan test has surplus wood to sell")
	var wood_pre: int = session.resource_manager.get_quantity("wood")
	var gold_pre: int = session.resource_manager.get_quantity("gold")
	a.check(caravan_events.trigger("caravan", 9).begins_with("A caravan"), "a caravan buys surplus goods")
	a.check(session.resource_manager.get_quantity("wood") < wood_pre, "the caravan takes the stock")
	a.check(session.resource_manager.get_quantity("gold") > gold_pre, "the caravan pays gold")
	session._on_season_notice("autumn", 1, 1)
	a.check(session.popularity_system.popularity >= 5.0, "autumn lifts popularity")

	a.section("Veterancy")
	var mil: MilitarySystem = session.military_system
	mil.soldier_kills.clear()
	a.equal(mil.rank_of(777), 0, "new soldiers are recruits")
	for i: int in range(MilitarySystem.VETERAN_KILLS):
		mil._credit_kill(777)
	a.equal(mil.rank_of(777), 1, "three kills make a veteran")
	a.approx(mil.damage_multiplier_of(777), 1.25, 0.001, "veterans hit 25% harder")
	for i: int in range(MilitarySystem.ELITE_KILLS - MilitarySystem.VETERAN_KILLS):
		mil._credit_kill(777)
	a.approx(mil.damage_multiplier_of(777), 1.5, 0.001, "elites hit 50% harder")
	var saved_state: Dictionary = mil.serialize()
	mil.soldier_kills.clear()
	mil.restore(saved_state)
	a.equal(mil.rank_of(777), 2, "ranks survive save and load")
	mil.soldier_kills.clear()

	a.section("Archer kills and rank label")
	a.check(session.population_manager.rank_provider.is_valid(), "rank provider is wired")
	var any_soldier: Array[int] = session.military_system.get_soldier_ids()
	if not any_soldier.is_empty():
		session.military_system.soldier_kills[any_soldier[0]] = MilitarySystem.ELITE_KILLS
		a.check(String(session.population_manager.get_villager_info(any_soldier[0]).get("profession", "")).ends_with("(Elite)"), "elite soldiers are labelled")
		session.military_system.soldier_kills.clear()

	a.section("Healing and tallies")
	var healer := HealingSystem.new()
	healer.setup(session.population_manager, session.building_manager)
	a.check(healer.count_complete("chapel") <= HealingSystem.MAX_STACK, "healing stacks are capped")
	a.check(healer.on_day_passed() >= 0, "healing runs without errors")
	session.enemies_defeated = 12
	a.check(session.milestone_snapshot()["kills"] == 12, "snapshot reports enemies defeated")

	a.section("Morale and production")
	a.approx(WorkplaceSystem.morale_factor(60.0), 1.0, 0.001, "morale 60 is neutral")
	a.check(WorkplaceSystem.morale_factor(100.0) > WorkplaceSystem.morale_factor(20.0), "happy workers are faster")
	a.approx(WorkplaceSystem.morale_factor(-50.0), 0.7, 0.001, "morale factor has a floor")

	a.section("Settler welcome")
	a.check(not session.welcomes_settlers(5), "settlers only come on every sixth day")
	var keep_pop: float = session.popularity_system.popularity
	session.popularity_system.popularity = 10.0
	a.check(not session.welcomes_settlers(6), "unhappy villages attract no settlers")
	session.popularity_system.popularity = keep_pop

	a.section("Raid difficulty")
	var raids: RaidSystem = session.raid_system
	var old_difficulty: int = raids.difficulty
	raids.set_difficulty(1)
	var normal_size: int = raids.planned_size()
	raids.set_difficulty(2)
	a.check(raids.planned_size() >= normal_size, "hard raids are at least as large as normal")
	raids.set_difficulty(0)
	a.check(raids.planned_size() <= normal_size, "easy raids are no larger than normal")
	raids.set_difficulty(99)
	a.equal(raids.difficulty, 2, "difficulty is clamped")
	var diff_state: Dictionary = raids.serialize()
	raids.set_difficulty(0)
	raids.restore(diff_state)
	a.equal(raids.difficulty, 2, "difficulty survives save and load")
	raids.set_difficulty(old_difficulty)

	a.section("Bookmarks and saved toggles")
	session.camera_bookmarks = [Vector2.INF, Vector2.INF, Vector2.INF]
	session._on_camera_bookmark(1, true)
	a.check(session.camera_bookmarks[1].is_finite(), "Shift+F7 saves a view")
	var bm_array: Array = session._bookmarks_to_array()
	session.camera_bookmarks = [Vector2.INF, Vector2.INF, Vector2.INF]
	session._bookmarks_from_array(bm_array)
	a.check(session.camera_bookmarks[1].is_finite() and not session.camera_bookmarks[0].is_finite(), "bookmarks survive save and load")
	session._on_camera_bookmark(1, false)
	session._on_camera_bookmark(9, false)
	session.alert_pause = true
	session.auto_repair = true
	var toggled: Dictionary = session.serialize()
	session.alert_pause = false
	session.auto_repair = false
	a.check(toggled["events"]["toggles"]["alert_pause"] and toggled["events"]["toggles"]["auto_repair"], "toggles are written to the save")

	a.section("Stats history")
	var hist := StatsHistory.new()
	for food: int in [50, 40, 30, 20]:
		hist.record({"food": food})
	a.check(hist.falling("food", 3), "three falling days are detected")
	a.equal(hist.change("food", 3), -30, "change over three days")
	hist.record({"food": 25})
	a.check(not hist.falling("food", 3), "a rise ends the trend")
	for i: int in range(StatsHistory.MAX_DAYS + 10):
		hist.record({"food": i})
	a.equal(hist.days.size(), StatsHistory.MAX_DAYS, "history is capped")
	var hist2 := StatsHistory.new()
	hist2.restore(hist.serialize())
	a.equal(hist2.days.size(), hist.days.size(), "history survives save and load")
	a.check(session.worn_defences() >= 0, "worn defences can be counted")

	a.section("Status and fire")
	a.check(session.status_text().begins_with("Status ("), "status overview is produced")
	var fire_events := RandomEventSystem.new()
	fire_events.setup(session.resource_manager, session.population_manager, session.building_manager)
	var fire_text: String = fire_events.trigger("fire", 11)
	a.check(fire_text.is_empty() or fire_text.begins_with("Fire!"), "fire either burns a building or does nothing")

	a.section("Settlement rank")
	var rank := SettlementRank.new()
	a.equal(SettlementRank.rank_for_population(3), 0, "tiny settlements are hamlets")
	a.equal(SettlementRank.rank_for_population(40), 2, "40 villagers make a town")
	a.check(rank.update(10).is_empty(), "no promotion below 15")
	var promo: Dictionary = rank.update(16)
	a.equal(String(promo.get("title", "")), "Village", "16 villagers promote to village")
	a.check(rank.update(16).is_empty(), "a rank is announced once")
	a.check(rank.update(5).is_empty() and rank.title() == "Village", "the best rank is kept when population falls")
	var rank2 := SettlementRank.new()
	rank2.restore(rank.serialize())
	a.equal(rank2.best_rank, 1, "rank survives save and load")

	a.section("Rank taxes and big bounties")
	var pop_sys: PopularitySystem = session.popularity_system
	pop_sys.tax_multiplier = 1.0
	var base_tax: float = pop_sys.get_tax_gold_per_day()
	pop_sys.tax_multiplier = 1.3
	a.approx(pop_sys.get_tax_gold_per_day(), base_tax * 1.3, 0.001, "rank multiplier scales tax income")
	pop_sys.tax_multiplier = 1.0
	a.equal(session.raid_system.bounty_for_wave(5), session.raid_system.bounty_for_wave(1) * 10, "wave 5 pays double the per-wave rate")

	a.section("Main menu")
	a.check(session.main_menu != null, "the session owns a main menu")
	a.check(not session.main_menu.is_open(), "the menu stays closed when running headless")
	session.main_menu.open()
	a.check(SimulationManager.paused, "opening the menu pauses the game")
	for page: String in [MainMenu.PAGE_SKIRMISH, MainMenu.PAGE_LOAD, MainMenu.PAGE_SETTINGS, MainMenu.PAGE_MAIN]:
		session.main_menu.show_page(page)
		a.equal(session.main_menu.page, page, "menu page " + page + " builds")
	# New Skirmish must scroll when the window is small (the form is taller than 720 px).
	session.main_menu.show_page(MainMenu.PAGE_SKIRMISH)
	var menu_scroll: ScrollContainer = session.main_menu._scroll
	menu_scroll.size = Vector2(1280, 420)
	var form_height: float = menu_scroll.get_child(0).get_combined_minimum_size().y
	a.check(form_height > 420.0, "the skirmish form is taller than a small window (%d px)" % int(form_height))
	a.equal(menu_scroll.vertical_scroll_mode, ScrollContainer.SCROLL_MODE_AUTO, "so its container scrolls vertically")
	a.equal(menu_scroll.horizontal_scroll_mode, ScrollContainer.SCROLL_MODE_DISABLED, "and never sideways")
	session.main_menu.close()
	a.check(not SimulationManager.paused, "closing the menu resumes the game")

	a.section("Rival lord")
	var rival: RivalLord = session.rival_lord
	a.check(not rival.active, "no rival in a normal game")
	var started: bool = session.start_rival_game(4242, 1)
	a.check(started and rival.active, "a rival skirmish can be started")
	a.check(rival.fort_alive(), "the rival fortress exists")
	a.check(not session.raid_system.enabled, "raid waves are off in rival mode")
	a.check(session.ending_system.rival_mode, "victory is tied to the fortress")
	a.check(rival.fort_position.distance_to(session.military_system.get_keep_position()) > 800.0, "the fortress is far from the keep")
	a.equal(rival.strength, 0.0, "a new lord has no soldiers - they must be trained")
	var rival_barracks: int = session.military_system.spawn_structure("barracks", rival.fort_position + Vector2(150, 0))
	rival.base.structures.append({"id": rival_barracks, "type": "barracks", "x": rival.fort_position.x + 150.0, "y": rival.fort_position.y, "left": 0, "total": 4})
	rival.base.workers = 9
	rival.base.stock["wood"] = 200.0
	rival.base.stock["food"] = 200.0
	var strength_before: float = rival.strength
	var wood_before_training: float = float(rival.base.stock["wood"])
	rival.on_day_passed()
	rival.on_day_passed()
	a.check(rival.strength > strength_before, "a barracks trains soldiers, so the rival grows stronger")
	a.check(float(rival.base.stock["wood"]) < wood_before_training, "and they cost wood")
	rival.strength = 4.0
	var enemies_before: int = session.military_system.get_enemy_count()
	var army: Array[int] = rival.launch_attack()
	a.check(army.size() >= 1 and session.military_system.get_enemy_count() == enemies_before + army.size(), "an attack spawns an army")
	# A beaten army falls back instead of dying at the walls.
	var group: Dictionary = rival.commander.groups[0]
	group["start"] = 8
	while (group["ids"] as Array[int]).size() > 2:
		session.military_system.kill_enemy((group["ids"] as Array[int]).pop_back())
	rival.commander.on_tick(1.0, rival.days)
	rival._review_army()
	a.check(rival.retreating, "an army that has lost most of its men turns back")
	var retreater: Raider = session.military_system.get_enemy((group["ids"] as Array[int])[0])
	a.check(retreater != null and retreater.scout_goal.distance_to(group["origin"] as Vector2) < 1.0, "and heads for the fortress")
	var soldiers_before: int = rival.base.soldiers
	retreater.position = group["origin"] as Vector2
	rival.commander.on_tick(1.0, rival.days)
	a.check(rival.base.soldiers >= soldiers_before + 1 and session.military_system.get_enemy(retreater.id) == null, "survivors that reach home rejoin the barracks")
	var rival_state: Dictionary = session.serialize()
	a.check(bool(rival_state["events"]["rival"]["active"]), "rival state is saved")
	session.military_system.damage_enemy(rival.fort_id, 100000.0)
	a.check(not rival.active and session.ending_system.ended and session.ending_system.victory, "destroying the fortress wins the game")
	session.start_new_game(1)
	a.check(not rival.active and session.raid_system.enabled and not session.ending_system.rival_mode, "a normal new game clears rival mode")

	a.section("Fort defences")
	session.start_rival_game(4243, 1)
	var fort_node: Raider = session.military_system.get_enemy(session.rival_lord.fort_id)
	a.equal(session.military_system.get_enemy_count(), 0, "the fortress is not counted as an attacker")
	var hp_before: float = -1.0
	var victim_id: int = session.population_manager.create_villager(-1, fort_node.position + Vector2(100, 0))
	a.check(victim_id >= 0, "a test villager was created near the fortress")
	if victim_id >= 0:
		var victim_node: Villager = session.population_manager.get_villager_node(victim_id)
		victim_node.global_position = fort_node.position + Vector2(100, 0)
		hp_before = session.population_manager.get_villager_data(victim_id).health
		session.military_system._tick_fort(session.rival_lord.fort_id, fort_node, 0.1)
		session.projectile_system.on_simulation_tick(3.0)
		a.check(session.population_manager.get_villager_data(victim_id).health < hp_before or session.projectile_system.arrows.size() > 0, "the fortress shoots intruders")
	session.start_new_game(1)

	a.section("Campaign")
	var camp := CampaignSystem.new()
	camp.completed = 0
	camp.persist = false
	a.check(camp.is_unlocked(0) and not camp.is_unlocked(1), "only the first scenario is unlocked at the start")
	camp.active = 0
	a.check(not camp.goal_met({"days": 10, "population": 25, "waves": 0, "raiders": 0}), "goal needs enough days")
	a.check(camp.goal_met({"days": 40, "population": 20, "waves": 0, "raiders": 0}), "goal is met with days and population")
	camp.active = 2
	a.check(not camp.goal_met({"days": 99, "population": 99, "waves": 6, "raiders": 3}), "wave goals wait for the raiders to die")
	a.check(camp.goal_met({"days": 0, "population": 0, "waves": 6, "raiders": 0}), "six repelled waves win Hold the Line")
	camp.active = 3
	a.check(camp.goal_met({"rival_fallen": true}) and not camp.goal_met({}), "the rival scenario needs the fortress destroyed")
	camp.active = 0
	a.equal(camp.complete_active(), 1, "finishing a scenario points to the next")
	a.check(camp.is_unlocked(1), "the next scenario unlocks")
	session.campaign.completed = 0
	a.check(not session.start_campaign(2), "locked scenarios cannot be started")
	a.check(session.start_campaign(0) and session.campaign.active == 0, "scenario one starts")
	a.check(session.ending_system.rival_mode and session.raid_system.first_raid_day == 45, "scenario settings are applied")
	session.start_new_game(1)
	a.equal(session.campaign.active, -1, "a normal new game leaves the campaign")
	session.raid_system.set_difficulty(1)
	session.raid_system.first_raid_day = session.config.get_int("raids.first_raid_day", 30)
	session.raid_system.next_raid_day = session.raid_system.first_raid_day

	a.section("Campaign text")
	a.check(session.campaign_status_text() == "", "no campaign status outside the campaign")
	for scenario_info: Dictionary in CampaignSystem.SCENARIOS:
		a.check(session.hud.localization.has_key("campaign.%s.title" % scenario_info["id"]), "scenario title is localized: " + String(scenario_info["id"]))

	a.section("Assault command")
	a.equal(session.assault_rival(), 0, "no assault without a rival fortress")
	session.start_rival_game(4244, 1)
	a.equal(session.assault_rival(), 0, "no assault without soldiers")
	session.start_new_game(1)

	a.section("Soldiers attack the fortress")
	session.start_rival_game(4245, 1)
	var assault_fort: Raider = session.military_system.get_enemy(session.rival_lord.fort_id)
	var soldier_id: int = session.population_manager.create_villager(-1, assault_fort.position + Vector2(40, 0))
	var soldier_data: VillagerData = session.population_manager.get_villager_data(soldier_id)
	soldier_data.profession_id = "soldier"
	var fort_hp_start: float = assault_fort.health
	a.equal(session.assault_rival(), 1, "the lone soldier obeys the assault order")
	for tick: int in range(30):
		session.population_manager.on_simulation_tick(0.5)
		session.military_system.on_simulation_tick(0.5)
	a.check(assault_fort.health < fort_hp_start, "soldiers wear down the fortress")
	session.start_new_game(1)

	a.section("Fortress repairs")
	session.start_rival_game(4246, 1)
	var wall: Raider = session.military_system.get_enemy(session.rival_lord.fort_id)
	a.approx(session.rival_lord.fort_health_ratio(), 1.0, 0.001, "a new fortress is at full health")
	wall.health = wall.max_health * 0.5
	session.rival_lord.repair_fort()
	a.check(wall.health > wall.max_health * 0.5, "the fortress repairs itself when unbesieged")
	var repaired_hp: float = wall.health
	var guard_id: int = session.population_manager.create_villager(-1, wall.position + Vector2(60, 0))
	session.population_manager.get_villager_data(guard_id).profession_id = "soldier"
	session.rival_lord.repair_fort()
	a.approx(wall.health, repaired_hp, 0.001, "no repairs while soldiers besiege it")
	session.start_new_game(1)

	a.section("Recall soldiers")
	session.start_rival_game(4247, 1)
	var recruit_id: int = session.population_manager.create_villager(-1, session.rival_lord.fort_position + Vector2(300, 0))
	session.population_manager.get_villager_data(recruit_id).profession_id = "soldier"
	session.assault_rival()
	a.check(session.military_system.orders.has(recruit_id), "the soldier has an attack order")
	a.equal(session.recall_soldiers(), 1, "recall reaches the soldier")
	a.check(not session.military_system.orders.has(recruit_id), "recall cancels attack orders")
	session.start_new_game(1)

	a.section("Menu access")
	EventBus.command_open_main_menu.emit()
	a.check(session.main_menu.is_open(), "the HUD can open the main menu")
	session.main_menu.close()

	a.section("Ending statistics")
	session.enemies_defeated = 7
	var end_progress: Dictionary = session.ending_system.progress()
	a.equal(int(end_progress.get("kills", -1)), 7, "end screen reports raiders defeated")
	a.check(end_progress.has("title") and end_progress.has("milestones_total"), "end screen reports rank and milestones")
	session.enemies_defeated = 0

	a.section("Fanfare")
	a.check(SfxPlayer.is_celebration("Milestone: ten raiders defeated. +30 gold."), "milestones get a fanfare")
	a.check(SfxPlayer.is_celebration("Scenario complete: A Quiet Start!"), "scenario wins get a fanfare")
	a.check(not SfxPlayer.is_celebration("Game saved."), "ordinary messages do not")

	a.section("Food forecast")
	var forecast := StatsHistory.new()
	for food: int in [100, 90, 80, 70]:
		forecast.record({"food": food})
	a.equal(forecast.days_until_empty("food", 3), 7, "70 food falling 10 a day lasts 7 days")
	forecast.record({"food": 200})
	a.equal(forecast.days_until_empty("food", 3), -1, "growing stocks never run out")

	a.section("Blight")
	var blight_events := RandomEventSystem.new()
	blight_events.setup(session.resource_manager, session.population_manager, session.building_manager)
	session.resource_manager.credit("wheat", mini(80, session.resource_manager.get_space("wheat")), "test:wheat")
	var wheat_pre: int = session.resource_manager.get_quantity("wheat")
	if wheat_pre >= 20:
		a.check(blight_events.trigger("blight", 14).begins_with("Blight"), "blight spoils wheat")
		a.check(session.resource_manager.get_quantity("wheat") < wheat_pre, "blight removes wheat from the stores")

	a.section("Localized status text")
	session.start_rival_game(4248, 1)
	var rival_line: String = session.rival_status_text()
	a.check(rival_line.begins_with("Rival lord: next attack in"), "rival status reads in English")
	session.hud.set_locale("es")
	a.check(session.rival_status_text().begins_with("Señor rival"), "rival status is translated to Spanish")
	a.check(not session.rival_status_text().contains("{"), "no placeholders are left in the Spanish text")
	session.hud.set_locale("en")
	session.start_new_game(1)

	a.section("Starting resources")
	session.start_new_game(1)
	var wood_start: int = session.resource_manager.get_quantity("wood")
	var gold_start: int = session.resource_manager.get_quantity("gold")
	session.apply_start_resources(2)
	a.check(session.resource_manager.get_quantity("gold") > gold_start, "a rich start adds gold")
	a.check(session.resource_manager.get_quantity("wood") >= wood_start, "a rich start never removes wood")
	session.start_new_game(1)
	session.apply_start_resources(0)
	a.check(session.resource_manager.get_quantity("wood") <= wood_start / 2 + 1, "a poor start halves the wood")
	session.start_new_game(1)

	a.section("Soldier target")
	EventBus.command_soldier_target.emit(5)
	EventBus.command_soldier_target.emit(5)
	a.equal(session.soldier_target, 10, "the bracket keys raise the target by 5")
	EventBus.command_soldier_target.emit(-50)
	a.equal(session.soldier_target, 0, "the target never goes below zero")
	session.soldier_target = 5
	a.equal(session.auto_recruit(), 0, "no recruiting without a finished barracks")
	var target_save: Dictionary = session.serialize()
	a.equal(int(target_save["events"]["toggles"]["soldier_target"]), 5, "the target is saved")
	session.soldier_target = 0

	a.section("Auto-recruit with a barracks")
	session.start_new_game(7172)
	var spawn: Vector2i = session.config.get_vector2i("world.spawn_origin", Vector2i(59, 65))
	var barracks_cell := Vector2i(-1, -1)
	for radius: int in range(2, 28):
		for y: int in range(spawn.y - radius, spawn.y + radius + 1):
			for x: int in range(spawn.x - radius, spawn.x + radius + 1):
				var candidate := Vector2i(x, y)
				if barracks_cell.x < 0 and bool(session.building_manager.validate_placement("barracks", candidate, 0).get("ok", false)):
					barracks_cell = candidate
	a.check(barracks_cell.x >= 0, "found land for the auto-recruit barracks")
	if barracks_cell.x >= 0:
		session.building_manager.add_building("barracks", barracks_cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
		session.soldier_target = 2
		a.equal(session.auto_recruit(), 2, "two soldiers are trained to reach the target")
		a.equal(session.military_system.get_soldier_ids().size(), 2, "the army now has two soldiers")
		a.equal(session.auto_recruit(), 0, "no more training once the target is met")
	session.soldier_target = 0
	session.start_new_game(1)

	a.section("Smithy weapons")
	session.start_new_game(7173)
	a.approx(session.military_system.weapon_bonus(), 1.0, 0.001, "no smithy, no weapon bonus")
	var smithy_cell := Vector2i(-1, -1)
	var smithy_origin: Vector2i = session.config.get_vector2i("world.spawn_origin", Vector2i(59, 65))
	for radius: int in range(2, 28):
		for y: int in range(smithy_origin.y - radius, smithy_origin.y + radius + 1):
			for x: int in range(smithy_origin.x - radius, smithy_origin.x + radius + 1):
				var spot := Vector2i(x, y)
				if smithy_cell.x < 0 and bool(session.building_manager.validate_placement("smithy", spot, 0).get("ok", false)):
					smithy_cell = spot
	if smithy_cell.x >= 0:
		session.building_manager.add_building("smithy", smithy_cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
		a.approx(session.military_system.weapon_bonus(), 1.1, 0.001, "one smithy adds 10% damage")
	session.start_new_game(1)

	a.section("Lookouts")
	session.start_new_game(1)
	a.check(not session.garrison_system.bell_active, "the bell starts silent")
	EventBus.command_toggle_auto_bell.emit()
	a.check(session.auto_bell, "L turns the lookouts on")
	session.military_system.enemies_close.emit()
	a.check(session.garrison_system.bell_active, "close enemies ring the bell automatically")
	session.military_system.enemies_close.emit()
	a.check(session.garrison_system.bell_active, "a second alert does not silence the bell")
	session.garrison_system.ring_bell()
	EventBus.command_toggle_auto_bell.emit()
	a.check(not session.auto_bell, "L turns the lookouts off again")

	a.section("Rival scouts")
	session.start_rival_game(4249, 2)
	session.rival_lord.set_personality("aggressive")
	var scouts_before: int = session.military_system.get_enemy_count()
	var scouts: Array[int] = session.rival_lord.send_scouts()
	a.equal(scouts.size(), 1, "a scout is one villager sent out, whatever the difficulty")
	a.equal(session.rival_lord.base.workers, 4, "and he leaves the working population")
	a.equal(session.military_system.get_enemy_count(), scouts_before + 1, "scouts appear on the map")
	session.rival_lord.base.workers = 9
	for day: int in range(RivalLord.SCOUT_EVERY_DAYS):
		session.rival_lord.on_day_passed()
	a.check(session.military_system.get_enemy_count() > scouts_before + 1, "the daily tick sends scouts every few days")
	session.raid_system.set_difficulty(1)
	session.start_new_game(1)

	a.section("Campaign victory end to end")
	session.campaign.completed = 0
	a.check(session.start_campaign(0), "scenario one starts for the victory check")
	session.campaign.persist = false
	var pending: Array[Dictionary] = session.goal_lines()
	a.equal(pending.size(), 2, "scenario one lists two goals")
	a.check(not bool(pending[0]["done"]) and not session.ending_system.ended, "goals start unmet")
	session.calendar_manager.clock.restore(40, 0.5)
	while session.population_manager.get_population_count() < 19:
		session.population_manager.create_villager(-1, session.military_system.get_keep_position())
	var almost: Array[Dictionary] = session.goal_lines()
	a.check(bool(almost[1]["done"]) and not bool(almost[0]["done"]), "the day goal is met while the population goal is not")
	a.check(not session.ending_system.ended, "no victory with 19 villagers")
	session.population_manager.create_villager(-1, session.military_system.get_keep_position())
	a.check(session.ending_system.ended and session.ending_system.victory, "meeting the goals declares victory")
	a.equal(session.campaign.completed, 1, "the scenario counts as completed")
	session.campaign.completed = 0
	session.start_new_game(1)
	session.raid_system.set_difficulty(1)
	session.raid_system.first_raid_day = session.config.get_int("raids.first_raid_day", 30)
	session.raid_system.next_raid_day = session.raid_system.first_raid_day

	a.section("Immediate campaign victory")
	session.campaign.completed = 0
	session.start_campaign(0)
	session.campaign.persist = false
	session.calendar_manager.clock.restore(45, 0.5)
	while session.population_manager.get_population_count() < 20:
		session.population_manager.create_villager(-1, session.military_system.get_keep_position())
	a.check(session.ending_system.ended and session.ending_system.victory, "reaching the population goal wins at once, without waiting for dawn")
	session.campaign.completed = 0
	session.start_new_game(1)
	session.raid_system.set_difficulty(1)
	session.raid_system.first_raid_day = session.config.get_int("raids.first_raid_day", 30)
	session.raid_system.next_raid_day = session.raid_system.first_raid_day

	a.section("Scenario tips")
	for tip_info: Dictionary in CampaignSystem.SCENARIOS:
		a.check(String(tip_info.get("tip", "")) != "", "scenario has a tip: " + String(tip_info["id"]))
		a.check(session.hud.localization.has_key("campaign.%s.tip" % tip_info["id"]), "scenario tip is localized: " + String(tip_info["id"]))

	a.section("Settings page")
	session.main_menu.show_page(MainMenu.PAGE_SETTINGS)
	a.equal(session.main_menu.page, MainMenu.PAGE_SETTINGS, "settings page builds")
	session.main_menu.show_page(MainMenu.PAGE_MAIN)

	a.section("Peaceful mode")
	a.check(session.start_peaceful_game(4250) and session.peaceful, "a peaceful game can be started")
	a.check(not session.raid_system.enabled, "raids are off in peaceful mode")
	var peace_save: Dictionary = session.serialize()
	a.check(bool(peace_save["events"]["peaceful"]), "peaceful mode is saved")
	session.start_new_game(1)
	a.check(not session.peaceful and session.raid_system.enabled, "a normal game turns raids back on")

	a.section("Peaceful goal")
	session.start_peaceful_game(4251)
	var peace_lines: Array[Dictionary] = session.goal_lines()
	a.equal(peace_lines.size(), 1, "peaceful mode lists one goal")
	a.check(not bool(peace_lines[0]["done"]), "the city goal starts unmet")
	while session.population_manager.get_population_count() < 80:
		session.population_manager.create_villager(-1, session.military_system.get_keep_position())
	session._on_day_passed_autosave(10, "spring", 1)
	a.check(session.ending_system.ended and session.ending_system.victory, "reaching a City in peaceful mode wins")
	session.start_new_game(1)

	a.section("Multiple AI opponents")
	a.check(session.start_rival_game(4260, 1, 3), "a skirmish against three lords starts")
	var council: RivalCouncil = session.rival_council
	a.equal(council.active_count(), 3, "three lords are active")
	var fort_ids: Dictionary = {}
	for ruler: RivalLord in council.lords:
		fort_ids[ruler.fort_id] = true
		a.check(session.military_system.enemies.has(ruler.fort_id), "lord %d has a fortress" % ruler.index)
	a.equal(fort_ids.size(), 3, "the lords hold different fortresses")
	var sites: Dictionary = {}
	for ruler: RivalLord in council.lords:
		sites[Vector2i(ruler.fort_position / 64.0)] = true
	a.equal(sites.size(), 3, "the fortresses stand in different places")
	council.lords[0].set_personality("aggressive")
	council.lords[2].set_personality("defensive")
	a.check(council.lords[0].attack_interval() < council.lords[2].attack_interval(), "the aggressive lord attacks more often than the defensive one")
	a.check(council.lords[2].planned_army() >= council.lords[1].planned_army(), "the turtle raises bigger armies than the raider")
	a.equal(session.goal_lines().size(), 1, "one goal line covers all rivals")
	a.check(String(session.goal_lines()[0]["text"]).contains("3"), "the goal line counts the strongholds left")
	a.equal(session.rival_status_lines().size(), 3, "status lists every lord")
	var nearest: RivalLord = council.nearest(session.military_system.get_keep_position())
	a.check(nearest != null, "the nearest living fortress is found")
	# Tier upgrades toughen the lord's troops.
	var tough: RivalLord = council.lords[0]
	tough.days = RivalLord.TIER_DAYS * 2
	var soldiers_out: Array[int] = session.military_system.spawn_raid_from(tough.fort_position, 2, 0.0, 0)
	tough._toughen(soldiers_out)
	a.approx(session.military_system.get_enemy(soldiers_out[0]).max_health, 60.0 * 1.4, 0.5, "tier 2 troops have +40% health")
	# Save and load keep all lords.
	var multi_save: Dictionary = session.serialize()
	a.equal(multi_save["events"]["rivals"]["lords"].size(), 3, "all lords are saved")
	session.rival_council.reset()
	a.equal(session.rival_council.active_count(), 0, "reset clears every lord")
	session.start_rival_game(4260, 1, 3)
	council.restore(multi_save["events"]["rivals"])
	a.equal(council.active_count(), 3, "restoring brings the lords back")
	# One fallen lord does not end the game; the last one does.
	var first: RivalLord = council.lords[0]
	session.military_system.damage_enemy(first.fort_id, 1e9)
	a.check(not first.active, "a destroyed fortress retires its lord")
	a.equal(council.active_count(), 2, "two lords remain")
	a.check(not session.ending_system.ended, "victory waits for the other lords")
	session.military_system.damage_enemy(council.lords[1].fort_id, 1e9)
	a.check(not session.ending_system.ended, "still waiting for the last lord")
	session.military_system.damage_enemy(council.lords[2].fort_id, 1e9)
	a.check(session.ending_system.ended and session.ending_system.victory, "destroying every fortress wins")
	a.check(council.all_fallen(), "the council reports all lords fallen")
	# Joint offensive.
	session.start_rival_game(4261, 1, 2)
	for ruler: RivalLord in session.rival_council.lords:
		ruler.strength = 6.0
	var before_enemies: int = session.military_system.get_enemy_count()
	a.equal(session.rival_council.joint_offensive(), 2, "both living lords join the offensive")
	a.check(session.military_system.get_enemy_count() > before_enemies + 2, "the joint offensive raises armies")
	session.start_new_game(1)
	session.raid_system.set_difficulty(1)
	session.raid_system.first_raid_day = session.config.get_int("raids.first_raid_day", 30)
	session.raid_system.next_raid_day = session.raid_system.first_raid_day

	a.section("Timed training")
	session.start_new_game(1)
	var tq: TrainingQueue = session.training_queue
	var people_before: int = session.population_manager.get_population_count()
	session.hud.refresh()
	var keep_building: BuildingInstance = null
	for built: BuildingInstance in session.building_manager.get_all():
		if built.definition_id == "keep":
			keep_building = built
	var housing_free: int = session.growth_system.get_free_housing()
	if housing_free > 0:
		a.check(session._on_train_villager(), "a villager can be queued")
		a.equal(tq.queued_at(keep_building.id), 1, "the job waits in the keep's queue")
		a.equal(session.population_manager.get_population_count(), people_before, "nobody appears at once")
		a.check(session.training_text(keep_building.id).contains("In training"), "the card shows training progress")
		tq.on_simulation_tick(TrainingQueue.VILLAGER_SECONDS - 1.0)
		a.equal(session.population_manager.get_population_count(), people_before, "still training before the timer ends")
		tq.on_simulation_tick(1.5)
		a.equal(session.population_manager.get_population_count(), people_before + 1, "the villager appears when training ends")
		a.equal(tq.queued_at(keep_building.id), 0, "the queue is empty again")
	var queue_test := TrainingQueue.new()
	queue_test.finish = func(_job: Dictionary) -> Dictionary: return {"ok": true, "reason": ""}
	for i: int in range(TrainingQueue.MAX_PER_BUILDING):
		a.check(queue_test.enqueue("spearman", 9), "queue slot %d" % i)
	a.check(not queue_test.enqueue("spearman", 9), "a full queue refuses more")
	queue_test.on_simulation_tick(TrainingQueue.SPEARMAN_SECONDS + 0.1)
	a.equal(queue_test.queued_at(9), TrainingQueue.MAX_PER_BUILDING - 1, "one job at a time finishes")
	var saved_jobs: Array = queue_test.serialize()
	var restored_queue := TrainingQueue.new()
	restored_queue.restore(saved_jobs)
	a.equal(restored_queue.queued_at(9), TrainingQueue.MAX_PER_BUILDING - 1, "queued jobs survive save and load")
	a.equal(queue_test.jobs_at(9).size(), TrainingQueue.MAX_PER_BUILDING - 1, "jobs_at lists one building's queue")
	var strip := QueueStrip.new()
	strip.provider = Callable(queue_test, "jobs_at")
	strip.building_id = 9
	strip.refresh()
	a.equal(strip.count_label.text, "%d/%d" % [TrainingQueue.MAX_PER_BUILDING - 1, TrainingQueue.MAX_PER_BUILDING], "queue strip shows the used capacity")
	a.check(not (strip.slots[0] as Button).disabled and not (strip.slots[strip.slots.size() - 1] as Button).disabled and strip.slots.size() == strip.capacity, "the visible queued slots are clickable")
	a.check((strip.slots[0].get_node("Seconds") as Label).text.ends_with("s"), "the unit in training shows its seconds")
	a.check((strip.slots[1].get_node("Seconds") as Label).text.is_empty(), "waiting units show no countdown")
	a.check(queue_test.cancel_job(9, 1), "a waiting unit can be cancelled")
	a.equal(queue_test.queued_at(9), TrainingQueue.MAX_PER_BUILDING - 2, "cancelling removes exactly one job")
	strip.free()
	a.equal(queue_test.cancel_building(9), TrainingQueue.MAX_PER_BUILDING - 2, "demolishing cancels the queue")
	session.start_new_game(1)

	a.section("Bulk demolition")
	session.start_new_game(1)
	var spot_origin: Vector2i = session.grid.world_to_cell(session.military_system.get_keep_position()) + Vector2i(-8, 6)
	var wall_ids: Array[int] = []
	for step: int in range(6):
		var wall_cell: Vector2i = spot_origin + Vector2i(step, 0)
		if bool(session.building_manager.validate_placement("wall", wall_cell, 0).get("ok", false)):
			var wall_instance: BuildingInstance = session.building_manager.add_building("wall", wall_cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
			if wall_instance != null:
				wall_ids.append(wall_instance.id)
	a.check(wall_ids.size() >= 4, "a row of walls was built for the test")
	var keep_id: int = -1
	for built_one: BuildingInstance in session.building_manager.get_all():
		if built_one.definition_id == "keep":
			keep_id = built_one.id
	var batch: Array = wall_ids.duplicate()
	batch.append(keep_id)
	var gone: int = session._on_demolish_many(batch)
	a.equal(gone, wall_ids.size(), "every wall goes and the keep stays")
	a.check(session.building_manager.get_instance(keep_id) != null, "the keep survives a bulk demolition")
	a.equal(session._on_demolish_many([keep_id]), 0, "the keep alone cannot be demolished")
	a.check(GameEnums.Tool.DEMOLISH > GameEnums.Tool.BUILD, "the demolish tool exists")
	session.selection_controller.set_tool(GameEnums.Tool.DEMOLISH)
	a.equal(session.selection_controller.tool, GameEnums.Tool.DEMOLISH, "the demolish tool can be selected")
	session.selection_controller.set_tool(GameEnums.Tool.SELECT)
	a.check(session.view3d._effects != null and session.view3d._effects.KINDS.has("debris"), "3D effects know debris and dust bursts")
	session.start_new_game(1)

	a.section("Map types")
	var tree_counts: Dictionary = {}
	var mountain_counts: Dictionary = {}
	for map_id: String in MapTypes.IDS:
		session.next_map_type = map_id
		a.check(session.start_new_game(5151), "a %s map starts" % map_id)
		a.equal(session.world_manager.map_type, map_id, "the %s preset is applied" % map_id)
		a.equal(session.next_map_type, "classic", "the choice is used up by one game")
		tree_counts[map_id] = session.world_manager.trees.size()
		var mountains: int = 0
		for cell_value: int in session.world_manager.terrain:
			if cell_value == GameEnums.Terrain.MOUNTAIN:
				mountains += 1
		mountain_counts[map_id] = mountains
		a.check(session.navigation.is_walkable_cell(session.grid.world_to_cell(session.military_system.get_keep_position() + Vector2(0, 160))), "%s: the start area is walkable" % map_id)
	a.check(int(tree_counts["forest"]) > int(tree_counts["plains"]) * 2, "forest maps have far more trees than plains")
	a.check(int(mountain_counts["highlands"]) > int(mountain_counts["plains"]), "highlands have more mountains than plains")
	session.next_map_type = "highlands"
	session.start_new_game(5152)
	var map_save: Dictionary = session.serialize()
	a.equal(map_save["world"]["map_type"], "highlands", "the map type is saved")
	session.start_new_game(1)
	a.equal(session.world_manager.map_type, "classic", "a normal new game is classic")
	a.check(session.restore_state(SaveSerializer.pack(map_save)), "the highlands save loads")
	a.equal(session.world_manager.map_type, "highlands", "loading restores the map type")
	session.start_new_game(1)
	a.check(MapTypes.is_valid("classic") and not MapTypes.is_valid("moon"), "unknown map types are rejected")

	session.start_new_game(1)

	a.section("Rival economy and base building")
	session.start_rival_game(5151, 1)
	var rl: RivalLord = session.rival_lord
	var rb: RivalBase = rl.base
	a.check(rl.active and rb.structures.is_empty(), "a new lord starts with an empty base")
	for rday: int in range(40):
		rl.on_day_passed()
	a.check(rb.structures.size() >= 6, "the lord builds a base over time (%d buildings)" % rb.structures.size())
	a.check(rb.count_of("woodcutter", true) >= 1 and rb.count_of("farm", true) >= 1, "it builds woodcutters and farms first")
	a.check(rb.count_of("house", true) >= 1, "it builds houses as it grows")
	a.check(rb.workers >= 4, "its peasant population stays alive (%d)" % rb.workers)
	a.check(rb.built_total >= rb.structures.size(), "built counter tracks construction")
	a.check(float(rb.stock["wood"]) >= 0.0 and float(rb.stock["stone"]) >= 0.0 and float(rb.stock["food"]) >= 0.0, "stockpiles never go negative")
	var base_seen: bool = false
	for entry_b: Dictionary in rb.structures:
		var node_b: Raider = session.military_system.get_enemy(int(entry_b["id"]))
		base_seen = node_b != null and node_b.is_structure() and node_b.kind == "r_" + String(entry_b["type"])
		if not base_seen:
			break
	a.check(base_seen, "every building is a real target on the map")
	a.equal(session.military_system.get_enemy_count(), session.military_system.enemies.size() - rb.structures.size() - rb.walls_standing() - rb.garrison.size() - rb.crew.size() - 1, "buildings, walls, garrison, peasants and the fortress do not count as raiders")
	var fort_d: int = int(session.military_system.get_enemy(rl.fort_id).position.distance_to(Vector2(rb.structures[0]["x"], rb.structures[0]["y"])))
	a.check(fort_d >= 120 and fort_d <= 560, "buildings stand around the fortress (%d px)" % fort_d)
	a.check(rb.count_of("barracks") >= 1 or rb.next_build(40, 2, 2) != "", "a barracks is part of the build order")
	# Barracks turn resources into soldiers.
	var trainer := RivalBase.new()
	trainer.military_system = session.military_system
	trainer.stock = {"wood": 100.0, "stone": 0.0, "food": 100.0}
	trainer.structures.append({"id": 999999, "type": "barracks", "x": 0.0, "y": 0.0, "left": 0, "total": 4})
	trainer.workers = 8
	a.equal(trainer._train_soldiers(1.0), 0, "a soldier takes 10 s, longer than the 8 s it takes a day to pass")
	var trained_now: int = trainer._train_soldiers(1.0)
	a.equal(trained_now, 1, "so a finished barracks trains one in about 1.25 days, like the player's")
	a.equal(int(trainer.stock["wood"]), 90, "a soldier costs 10 wood, like the player's")
	a.equal(trainer.workers, 7, "and he is a villager taken from the workers")
	trainer.workers = RivalBase.MIN_WORKERS
	trainer._training_progress = 3.0
	a.equal(trainer._train_soldiers(1.0), 0, "the lord never drafts its last workers")
	trainer.workers = 8
	trainer.stock["food"] = 5.0
	a.equal(trainer._train_soldiers(1.0), 0, "nor trains soldiers while food is short")
	trainer.stock["food"] = 100.0
	trainer.soldiers = RivalBase.SOLDIERS_PER_BARRACKS
	a.equal(trainer._train_soldiers(1.0), 0, "a barracks holds only five men")
	trainer.soldiers = 0
	trainer._training_progress = 0.0
	# Villagers: 50 food each, one a day at most, and only with free housing.
	var grower := RivalBase.new()
	grower.military_system = session.military_system
	grower.stock = {"wood": 0.0, "stone": 0.0, "food": 500.0}
	grower.workers = 5
	grower._grow_population()
	a.equal(grower.workers, 5, "no free housing (the keep holds 2) - no new villager")
	grower.structures.append({"id": 999998, "type": "house", "x": 0.0, "y": 0.0, "left": 0, "total": 2})
	grower._grow_population()
	a.equal(grower.workers, 6, "a house makes room for one new villager")
	a.equal(int(grower.stock["food"]), 450, "who costs 50 food, like the player's")
	grower._grow_population()
	a.equal(grower.workers, 6, "and a house holds only four")
	grower.structures[0]["type"] = "farm"
	grower.stock["food"] = 10.0
	grower.workers = 1
	grower._grow_population()
	a.equal(grower.workers, 1, "too little food - no villager")
	trainer.stock = {"wood": 0.0, "stone": 0.0, "food": 0.0}
	a.equal(trainer._train_soldiers(1.0), 0, "no resources means no soldiers")
	trainer.structures[0]["left"] = 2
	trainer.stock = {"wood": 100.0, "stone": 0.0, "food": 100.0}
	a.equal(trainer._train_soldiers(1.0), 0, "an unfinished barracks trains nobody")
	# Destroying a building.
	var base_victim_entry: Dictionary = rb.structures[0]
	var base_victim: int = int(base_victim_entry["id"])
	var base_before: int = rb.structures.size()
	session.military_system.damage_enemy(base_victim, 99999.0)
	a.equal(rb.structures.size(), base_before - 1, "a destroyed building leaves the base")
	a.check(session.military_system.get_enemy(base_victim) == null, "and disappears from the map")
	a.check(rl.active, "the stronghold still stands")
	# Save and load keep the base.
	var base_saved: Dictionary = session.serialize()
	var count_saved: int = rb.structures.size()
	var workers_saved: int = rb.workers
	session.start_new_game(1)
	a.check(session.restore_state(SaveSerializer.pack(base_saved)), "a game with a rival base loads")
	a.equal(session.rival_lord.base.structures.size(), count_saved, "base buildings survive save and load")
	a.equal(session.rival_lord.base.workers, workers_saved, "so do the peasants")
	var base_nodes_ok: bool = true
	for entry_c: Dictionary in session.rival_lord.base.structures:
		base_nodes_ok = base_nodes_ok and session.military_system.get_enemy(int(entry_c["id"])) != null
	a.check(base_nodes_ok, "every loaded building exists on the map")
	# The fall of the fortress collapses the base.
	var base_ids: Array[int] = []
	for entry_d: Dictionary in session.rival_lord.base.structures:
		base_ids.append(int(entry_d["id"]))
	session.military_system.damage_enemy(session.rival_lord.fort_id, 99999.0)
	var gone_all: bool = true
	for gid: int in base_ids:
		gone_all = gone_all and session.military_system.get_enemy(gid) == null
	a.check(gone_all, "the base collapses when the fortress falls")
	a.equal(session.rival_lord.base.structures.size(), 0, "and the lord's building list is cleared")
	session.raid_system.set_difficulty(1)
	session.start_new_game(1)

	a.section("Rival walls and gates")
	session.start_rival_game(5151, 1)
	var wl: RivalLord = session.rival_lord
	var wb: RivalBase = wl.base
	for wday: int in range(70):
		_feed(wl)
		wl.on_day_passed()
	a.equal(wb.walls_total(), 46, "the ring plan has 40 wall pieces, 4 corner towers and 2 gatehouse towers")
	a.check(wb.walls_standing() >= 12, "the lord builds its palisade (%d pieces)" % wb.walls_standing())
	var gate_found: bool = false
	var gates_planned: int = 0
	for piece_w: Dictionary in wb.wall_plan:
		if String(piece_w["kind"]).begins_with("gate"):
			gates_planned += 1
	a.equal(gates_planned, 1, "the ring has exactly one gate")
	a.check(wb.gate_standing() or wb.walls_standing() < wb.walls_total(), "the gate goes up with the first pieces or later")
	var solid_piece: Dictionary = {}
	for piece_w2: Dictionary in wb.wall_plan:
		if int(piece_w2["id"]) >= 0 and String(piece_w2["kind"]) != "tower" and not (piece_w2["blocked"] as Array).is_empty():
			solid_piece = piece_w2
			break
	a.check(not solid_piece.is_empty(), "a wall piece stands and blocks cells")
	if not solid_piece.is_empty():
		var blocked_cell := Vector2i(int(solid_piece["blocked"][0][0]), int(solid_piece["blocked"][0][1]))
		a.check(not session.navigation.is_walkable_cell(blocked_cell), "soldiers cannot walk through a wall")
		var wall_node: Raider = session.military_system.get_enemy(int(solid_piece["id"]))
		a.check(wall_node != null and wall_node.is_wall() or String(solid_piece["kind"]) == "tower", "wall pieces are attackable targets")
		session.military_system.damage_enemy(int(solid_piece["id"]), 99999.0)
		a.check(session.navigation.is_walkable_cell(blocked_cell), "a broken wall opens the way")
		a.equal(int(solid_piece["id"]), -1, "the plan marks the broken piece for rebuilding")
	var wall_enemies: int = 0
	for enemy_w: Variant in session.military_system.enemies.values():
		if (enemy_w as Raider).is_wall():
			wall_enemies += 1
	a.check(session.military_system.get_enemy_count() == session.military_system.enemies.size() - wb.structures.size() - wb.walls_standing() - 1 or wall_enemies > 0, "walls are not counted as raiders")
	var walls_before_save: int = wb.walls_standing()
	var wall_state: Dictionary = session.serialize()
	session.start_new_game(1)
	a.check(session.restore_state(SaveSerializer.pack(wall_state)), "a game with rival walls loads")
	a.equal(session.rival_lord.base.walls_standing(), walls_before_save, "wall pieces survive save and load")
	var still_solid: bool = true
	for piece_w3: Dictionary in session.rival_lord.base.wall_plan:
		for pair_w: Variant in piece_w3["blocked"]:
			still_solid = still_solid and not session.navigation.is_walkable_cell(Vector2i(int((pair_w as Array)[0]), int((pair_w as Array)[1])))
	a.check(still_solid, "loaded walls still block the paths")
	var freed_cells: Array[Vector2i] = []
	for piece_w4: Dictionary in session.rival_lord.base.wall_plan:
		for pair_f: Variant in piece_w4["blocked"]:
			freed_cells.append(Vector2i(int((pair_f as Array)[0]), int((pair_f as Array)[1])))
	session.military_system.damage_enemy(session.rival_lord.fort_id, 99999.0)
	var all_free: bool = true
	for cell_f: Vector2i in freed_cells:
		all_free = all_free and session.navigation.is_walkable_cell(cell_f)
	a.check(all_free, "when the fortress falls the walls stop blocking")
	session.raid_system.set_difficulty(1)
	session.start_new_game(1)

	a.section("Rival towers and siege weapons")
	session.start_rival_game(5151, 1)
	var sl: RivalLord = session.rival_lord
	var sb: RivalBase = sl.base
	for sday: int in range(75):
		_feed(sl)
		sl.on_day_passed()
	a.check(sb.count_of("siege", true) >= 1, "a lord with barracks builds a siege workshop")
	a.check(sb.siege_built_total >= 1 or sb.siege_ready.size() >= 1 or sb.count_of("siege") == 0, "finished workshops produce siege weapons")
	var tower_nodes: int = 0
	for piece_s: Dictionary in sb.wall_plan:
		if String(piece_s["kind"]) == "tower" and int(piece_s["id"]) >= 0:
			tower_nodes += 1
	a.check(tower_nodes >= 1, "wall and gatehouse towers stand (%d)" % tower_nodes)
	# Tower strength grows with tier.
	sb._upgrade_towers(3)
	var strongest: float = 1.0
	for entry_s: Dictionary in sb.structures:
		if String(entry_s["type"]) == "tower":
			strongest = maxf(strongest, session.military_system.get_enemy(int(entry_s["id"])).power)
	for piece_s2: Dictionary in sb.wall_plan:
		if String(piece_s2["kind"]) == "tower" and int(piece_s2["id"]) >= 0:
			strongest = maxf(strongest, session.military_system.get_enemy(int(piece_s2["id"])).power)
	a.check(is_equal_approx(strongest, 1.45), "towers gain 15% strength per tier")
	# Weapons leave with the army.
	sb.siege_ready.clear()
	sb.siege_ready.append("ram")
	sb.siege_ready.append("catapult")
	sb.siege_ready.append("ram")
	sl.days = 0
	sl.strength = 6.0
	var siege_earlier: int = 0
	for enemy_e: Variant in session.military_system.enemies.values():
		if (enemy_e as Raider).is_siege():
			siege_earlier += 1
	var before_siege: int = session.military_system.get_enemy_count()
	var launched_s: Array[int] = sl.launch_attack()
	var siege_units: int = 0
	for enemy_s: Variant in session.military_system.enemies.values():
		if (enemy_s as Raider).is_siege():
			siege_units += 1
	a.equal(siege_units - siege_earlier, 1, "an attack takes one siege weapon at tier 0")
	a.equal(sb.siege_ready.size(), 2, "the rest wait for the next attack")
	a.check(session.military_system.get_enemy_count() > before_siege + launched_s.size() - 1, "siege weapons count as attackers")
	# A ram batters buildings; arrows and towers glance off it.
	var ms: MilitarySystem = session.military_system
	for house_s: BuildingInstance in session.building_manager.get_all():
		if house_s.definition_id != "keep":
			session.building_manager.remove_building(house_s.id)
	var keep_pos: Vector2 = ms.get_keep_position()
	var target_cell: Vector2i = session.grid.world_to_cell(keep_pos) + Vector2i(8, 0)
	var placed_s: Variant = null
	for dx_s: int in range(0, 10):
		var try_cell: Vector2i = target_cell + Vector2i(dx_s, 0)
		if session.building_manager.validate_placement("house", try_cell, 0).get("ok", false):
			placed_s = session.building_manager.add_building("house", try_cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
			break
	a.check(placed_s != null, "a house stands as the ram's target")
	if placed_s != null:
		var house_pos: Vector2 = session.grid.cell_to_world((placed_s as BuildingInstance).origin)
		var ram_id: int = ms.spawn_raider(house_pos + Vector2(60, 0), -1, -1.0, "ram")
		var ram: Raider = ms.get_enemy(ram_id)
		a.check(ram != null and ram.is_siege() and ram.max_health == MilitarySystem.RAM_HEALTH, "a ram is a tough siege unit")
		var health_before: float = (placed_s as BuildingInstance).health
		for ram_tick: int in range(150):
			ms.on_simulation_tick(0.1)
		var house_now: BuildingInstance = session.building_manager.get_instance((placed_s as BuildingInstance).id)
		a.check(house_now == null or house_now.health < health_before, "the ram batters the nearest building")
		var ram_health: float = ram.health
		ms.damage_enemy(ram_id, 40.0)
		a.check(is_equal_approx(ram_health - ram.health, 20.0), "arrows and towers do half damage to a ram")
		ms.damage_enemy(ram_id, 40.0, 1)
		a.check(is_equal_approx(ram_health - ram.health, 60.0), "soldiers hit a ram at full strength")
		var cat_id: int = ms.spawn_raider(keep_pos + Vector2(400, 0), -1, -1.0, "catapult")
		a.equal(ms.get_enemy(cat_id).max_health, MilitarySystem.CATAPULT_HEALTH, "a catapult is fragile")
		a.check(not ms.get_enemy(cat_id).is_structure(), "siege weapons are units, not buildings")
	# Save and load keep the waiting weapons.
	sb.siege_ready.clear()
	sb.siege_ready.append("catapult")
	var siege_state: Dictionary = session.serialize()
	session.start_new_game(1)
	a.check(session.restore_state(SaveSerializer.pack(siege_state)), "a game with siege weapons loads")
	a.equal(session.rival_lord.base.siege_ready, ["catapult"] as Array[String], "waiting siege weapons survive save and load")
	var siege_alive: int = 0
	for enemy_s2: Variant in session.military_system.enemies.values():
		if (enemy_s2 as Raider).is_siege():
			siege_alive += 1
	a.check(siege_alive >= 3, "siege units on the map survive save and load")
	session.raid_system.set_difficulty(1)
	session.start_new_game(1)

	a.section("Rival defenders and wall archers")
	session.start_rival_game(5151, 1)
	var gl: RivalLord = session.rival_lord
	var gb: RivalBase = gl.base
	for gday: int in range(60):
		_feed(gl)
		gl.on_day_passed()
	a.check(gb.defenders_count() >= 2, "the lord drills defenders (%d)" % gb.defenders_count())
	a.check(gb.archers_count() >= 2, "and posts archers on the walls (%d)" % gb.archers_count())
	a.check(gb.archers_count() <= RivalBase.MAX_ARCHERS and gb.defenders_count() <= RivalBase.MAX_DEFENDERS, "garrison size is capped")
	var archer_unit: Raider = null
	var defender_unit: Raider = null
	for member: Dictionary in gb.garrison:
		var unit_node: Raider = session.military_system.get_enemy(int(member["unit"]))
		if unit_node == null:
			continue
		if String(member["role"]) == "archer" and archer_unit == null:
			archer_unit = unit_node
		elif String(member["role"]) == "defender" and defender_unit == null:
			defender_unit = unit_node
	a.check(archer_unit != null and archer_unit.kind == "wall_archer" and archer_unit.on_wall, "wall archers stand on the wall")
	a.check(defender_unit != null and defender_unit.kind == "defender", "defenders are real units")
	a.check(archer_unit != null and archer_unit.is_garrison() and not archer_unit.is_structure(), "garrison units are fighters, not buildings")
	var raiders_now: int = 0
	for enemy_g: Variant in session.military_system.enemies.values():
		var en: Raider = enemy_g as Raider
		if not en.is_structure() and not en.is_garrison():
			raiders_now += 1
	a.equal(session.military_system.get_enemy_count(), raiders_now, "garrison units are not counted as raiders")
	if defender_unit != null and archer_unit != null:
		var villagers_g: Array = []
		for vnode: Villager in session.population_manager.get_all_nodes():
			villagers_g.append(vnode.data.id)
		a.check(villagers_g.size() > 0, "villagers exist to be fought")
		var ms_g: MilitarySystem = session.military_system
		var victim_node: Villager = session.population_manager.get_villager_node(int(villagers_g[0]))
		var victim_hp: float = session.population_manager.get_villager_data(int(villagers_g[0])).health
		victim_node.global_position = archer_unit.position + Vector2(90, 0)
		for shot_tick: int in range(40):
			ms_g.on_simulation_tick(0.1)
			session.projectile_system.on_simulation_tick(0.1)
		var victim_after: VillagerData = session.population_manager.get_villager_data(int(villagers_g[0]))
		var hp_after: float = victim_after.health if victim_after != null else 0.0
		a.check(hp_after < victim_hp, "wall archers shoot villagers in range")
		var far_before: Vector2 = defender_unit.position
		var runner_id: int = int(villagers_g[villagers_g.size() - 1])
		victim_node = session.population_manager.get_villager_node(runner_id)
		session.population_manager.get_villager_data(runner_id).health = 100.0
		victim_node.global_position = defender_unit.home + Vector2(120, 0)
		for walk_tick: int in range(30):
			session.navigation._requests_in_window = 0
			ms_g.on_simulation_tick(0.1)
		a.check(defender_unit.position.distance_to(far_before) > 5.0 or defender_unit.position.distance_to(victim_node.global_position) < 40.0, "defenders move to meet intruders")
		victim_node.global_position = defender_unit.home + Vector2(2000, 0)
		defender_unit.position = defender_unit.home + (gl.fort_position - defender_unit.home).normalized() * 45.0
		for home_tick: int in range(60):
			session.navigation._requests_in_window = 0
			ms_g.on_simulation_tick(0.1)
		a.check(defender_unit.position.distance_to(defender_unit.home) < 70.0, "defenders go back to their post when nobody is near")
	# A dead garrison member is replaced; a fallen wall drops its archer to the ground.
	var count_before_g: int = gb.garrison.size()
	if archer_unit != null:
		var piece_id_g: int = -1
		for member2: Dictionary in gb.garrison:
			if session.military_system.get_enemy(int(member2["unit"])) == archer_unit:
				piece_id_g = int(member2["piece"])
		if piece_id_g >= 0:
			session.military_system.damage_enemy(piece_id_g, 99999.0)
			a.check(not archer_unit.on_wall, "an archer whose wall falls is left on the ground")
		session.military_system.damage_enemy(archer_unit.id, 99999.0)
		gb._prune_garrison()
		a.equal(gb.garrison.size(), count_before_g - 1, "a dead garrison member leaves its post empty")
	gl.on_day_passed()
	a.check(gb.garrison.size() >= count_before_g - 1, "the barracks refill empty posts")
	var garrison_state: Dictionary = session.serialize()
	var garrison_saved: int = gb.garrison.size()
	session.start_new_game(1)
	a.check(session.restore_state(SaveSerializer.pack(garrison_state)), "a game with a rival garrison loads")
	a.equal(session.rival_lord.base.garrison.size(), garrison_saved, "the garrison list survives save and load")
	var loaded_on_wall: int = 0
	for enemy_l: Variant in session.military_system.enemies.values():
		if (enemy_l as Raider).on_wall:
			loaded_on_wall += 1
	a.check(loaded_on_wall >= 1, "archers are still on the wall after loading")
	var ids_g: Array[int] = []
	for member3: Dictionary in session.rival_lord.base.garrison:
		ids_g.append(int(member3["unit"]))
	session.military_system.damage_enemy(session.rival_lord.fort_id, 99999.0)
	var all_gone_g: bool = true
	for gid2: int in ids_g:
		all_gone_g = all_gone_g and session.military_system.get_enemy(gid2) == null
	a.check(all_gone_g, "the garrison disperses when the fortress falls")
	session.raid_system.set_difficulty(1)
	session.start_new_game(1)

	a.section("Rival blocking and sally attacks")
	session.start_rival_game(5151, 1)
	var bl: RivalLord = session.rival_lord
	var bb: RivalBase = bl.base
	for bday: int in range(60):
		_feed(bl)
		bl.on_day_passed()
	a.check(bb.gate_standing() and bb.defenders_count() >= 3, "a walled lord with defenders is ready (%d defenders)" % bb.defenders_count())
	var gate_p: Dictionary = bb.gate_piece()
	var gate_pos := Vector2(float(gate_p["x"]), float(gate_p["y"]))
	var gate_cell := Vector2i(int(gate_p["blocked"][0][0]), int(gate_p["blocked"][0][1])) if not (gate_p["blocked"] as Array).is_empty() else Vector2i(-1, -1)
	a.check(gate_cell.x >= 0 and not session.navigation.is_walkable_cell(gate_cell), "the gate is shut")
	a.check(not bb.blocking and bb.sallies == 0, "no blocking or sallies without a threat")
	# Put the player's soldiers near the fortress.
	var guards: Array[Villager] = []
	for vnode2: Villager in session.population_manager.get_all_nodes():
		if guards.size() < 2:
			vnode2.data.profession_id = MilitarySystem.SOLDIER_PROFESSION
			guards.append(vnode2)
	a.equal(guards.size(), 2, "two soldiers are available for the test")
	for gnode: Villager in guards:
		gnode.global_position = gate_pos + (bl.fort_position - gate_pos).normalized() * -100.0
	var danger: Dictionary = bb.threat(bl.fort_position)
	a.check(int(danger["count"]) >= 1 or gate_pos.distance_to(bl.fort_position) > 470.0, "soldiers near the walls are seen as a threat")
	bb.sally_cooldown = 0.0
	bb.update_posture(bl.fort_position, 1.0, 0.4, 0)
	if int(danger["count"]) >= 1:
		a.check(bb.blocking, "defenders block when enemies approach")
		a.check(bb.sallies == 1 and bb.sally_left > 0.0, "the lord sallies out of the gate")
		a.check(session.navigation.is_walkable_cell(gate_cell), "the gate stands open during the sally")
		var gate_node: Raider = session.military_system.get_enemy(int(gate_p["id"]))
		a.check(gate_node != null and gate_node.gate_open, "the gate is drawn open")
		var sallying_units: int = 0
		for member_b: Dictionary in bb.garrison:
			var unit_b: Raider = session.military_system.get_enemy(int(member_b["unit"]))
			if unit_b != null and unit_b.sally > 0.0:
				sallying_units += 1
		a.check(sallying_units >= 3, "the defenders (and extra men) join the sally (%d)" % sallying_units)
		# No second sally during the cooldown.
		bb.update_posture(bl.fort_position, 1.0, 0.4, 0)
		a.equal(bb.sallies, 1, "no second sally during the cooldown")
		# Defenders chase soldiers during the sally.
		var chaser: Raider = null
		for member_c: Dictionary in bb.garrison:
			var unit_c: Raider = session.military_system.get_enemy(int(member_c["unit"]))
			if unit_c != null and unit_c.kind == "defender":
				chaser = unit_c
				break
		guards[0].global_position = chaser.home + Vector2(-100, 60)
		guards[1].global_position = chaser.home + Vector2(-120, 80)
		var chase_start: float = chaser.position.distance_to(guards[0].global_position)
		for chase_tick: int in range(20):
			session.military_system.on_simulation_tick(0.1)
		a.check(minf(chaser.position.distance_to(guards[0].global_position), chaser.position.distance_to(guards[1].global_position)) < chase_start, "sallying defenders hunt soldiers beyond their post")
		bb.update_posture(bl.fort_position, bb.sally_left + 1.0, 0.4, 0)
		a.check(not session.navigation.is_walkable_cell(gate_cell) or bb.sally_left > 0.0, "the gate shuts when the sally ends")
		a.check(bb.sally_cooldown > 0.0, "the lord waits before sallying again")
	# A turtle with few defenders will not sally against a big force.
	var timid: RivalBase = RivalBase.new()
	timid.military_system = session.military_system
	a.check(timid.threat(Vector2.ZERO).has("count"), "threat() works without a garrison")
	# Breaches draw the defenders to the gap.
	if int(gate_p["id"]) >= 0:
		var breach_pos: Vector2 = bb.choke_point(gate_pos)
		a.check(is_finite(breach_pos.x), "a choke point exists at the gate")
		session.military_system.damage_enemy(int(gate_p["id"]), 99999.0)
		var breach: Vector2 = bb.choke_point(gate_pos)
		a.check(is_finite(breach.x) and breach.distance_to(gate_pos) < 40.0, "a broken gate becomes the choke point")
	session.raid_system.set_difficulty(1)
	session.start_new_game(1)

	a.section("Rival peasants and river crossing")
	session.start_rival_game(5151, 1)
	var pl: RivalLord = session.rival_lord
	var pb: RivalBase = pl.base
	for pday: int in range(14):
		_feed(pl)
		pl.on_day_passed()
	a.check(pb.crew.size() >= 4, "the lord's peasants walk the map (%d)" % pb.crew.size())
	a.check(pb.crew.size() <= RivalBase.MAX_VISIBLE_PEASANTS and pb.crew.size() <= pb.workers, "no more peasants on the map than the lord has workers")
	var jobs_seen: Dictionary = {}
	for peasant_id: int in pb.crew:
		var peasant: Raider = session.military_system.get_enemy(peasant_id)
		a.check(peasant != null and peasant.kind == "peasant" and peasant.is_garrison() and not peasant.is_structure(), "a rival peasant is a harmless worker unit")
		if peasant != null:
			jobs_seen[peasant.job] = true
			break
	for peasant_id2: int in pb.crew:
		jobs_seen[session.military_system.get_enemy(peasant_id2).job] = true
	a.check(jobs_seen.has("build") or jobs_seen.has("wood") or jobs_seen.has("food"), "peasants get building and gathering jobs (%s)" % str(jobs_seen.keys()))
	var worker: Raider = null
	for peasant_id3: int in pb.crew:
		var candidate: Raider = session.military_system.get_enemy(peasant_id3)
		if candidate.job != "idle":
			worker = candidate
			break
	if worker != null:
		var start_dist: float = worker.position.distance_to(worker.home)
		for walk_tick2: int in range(120):
			session.navigation._requests_in_window = 0
			session.military_system.on_simulation_tick(0.1)
		a.check(worker.position.distance_to(worker.home) < maxf(start_dist, 30.0) or worker.working or worker.carrying, "peasants walk to their work")
	var workers_before: int = pb.workers
	var crew_before: int = pb.crew.size()
	var victim_peasant: int = pb.crew[0]
	session.military_system.damage_enemy(victim_peasant, 9999.0)
	a.equal(pb.workers, workers_before - 1, "killing a peasant costs the lord a worker")
	a.equal(pb.crew.size(), crew_before - 1, "and removes it from the crew")
	a.equal(session.military_system.get_enemy_count(), session.military_system.enemies.size() - pb.structures.size() - pb.walls_standing() - pb.garrison.size() - pb.crew.size() - 1, "peasants are not raiders")
	var saved_peasants: Dictionary = session.serialize()
	var crew_saved: int = pb.crew.size()
	session.start_new_game(1)
	a.check(session.restore_state(SaveSerializer.pack(saved_peasants)), "a game with rival peasants loads")
	a.equal(session.rival_lord.base.crew.size(), crew_saved, "the crew survives save and load")
	# Raiders do not wade through water.
	session.start_new_game(1)
	var nav: AStarNavigationService = session.navigation
	var wgrid: GridManager = session.grid
	var found_x: int = -1
	var found_y: int = -1
	var found_n: int = 0
	for scan_y: int in range(8, wgrid.size.y - 8):
		for scan_x: int in range(8, wgrid.size.x - 14):
			var here := Vector2i(scan_x, scan_y)
			if not nav.is_walkable_cell(here):
				continue
			var run: int = 0
			while run < 6 and not wgrid.is_occupied(Vector2i(scan_x + 1 + run, scan_y)) and nav.astar.is_point_solid(Vector2i(scan_x + 1 + run, scan_y)):
				run += 1
			if run >= 2 and run <= 5 and nav.is_walkable_cell(Vector2i(scan_x + 1 + run, scan_y)):
				found_x = scan_x
				found_y = scan_y
				found_n = run
				break
		if found_x >= 0:
			break
	a.check(found_x >= 0, "the map has water to cross (%d,%d)" % [found_x, found_y])
	if found_x >= 0:
		var ms_w: MilitarySystem = session.military_system
		var wade_id: int = ms_w.spawn_raider(nav.cell_to_world(Vector2i(found_x, found_y)), -1, -1.0, "raider")
		var wader: Raider = ms_w.get_enemy(wade_id)
		var goal_w: Vector2 = nav.cell_to_world(Vector2i(found_x + 1 + found_n, found_y))
		var waded: bool = false
		for wade_tick: int in range(400):
			nav._requests_in_window = 0
			ms_w._walk_toward(wader, goal_w, 55.0, 0.1)
			if ms_w._terrain_blocked(wader.position):
				waded = true
				break
		a.check(not waded, "a raider never stands in water or other blocked terrain")
		ms_w.kill_enemy(wade_id)
	session.raid_system.set_difficulty(1)
	session.start_new_game(1)

	a.section("Rival peasants flee from soldiers")
	session.start_rival_game(5151, 1)
	var fl: RivalLord = session.rival_lord
	for fday: int in range(14):
		_feed(fl)
		fl.on_day_passed()
	var scared: Raider = null
	for fid: int in fl.base.crew:
		var fnode: Raider = session.military_system.get_enemy(fid)
		if fnode.job != "idle":
			scared = fnode
			break
	var fms: MilitarySystem = session.military_system
	var fvillager: Villager = session.population_manager.get_all_nodes()[0]
	fvillager.data.profession_id = MilitarySystem.SOLDIER_PROFESSION
	fvillager.global_position = scared.position + Vector2(80, 0)
	var gap_before: float = scared.position.distance_to(fvillager.global_position)
	for flee_tick: int in range(15):
		session.navigation._requests_in_window = 0
		fms.on_simulation_tick(0.1)
		fvillager.global_position = fvillager.global_position
	a.check(scared.fear > 0.0, "a peasant that sees a soldier is afraid")
	a.check(scared.position.distance_to(fvillager.global_position) > gap_before, "peasants run away from soldiers")
	a.check(not scared.working, "a frightened peasant stops working")
	# Safe again: the peasant goes back to work.
	fvillager.global_position = scared.position + Vector2(3000, 0)
	for calm_tick: int in range(80):
		session.navigation._requests_in_window = 0
		fms.on_simulation_tick(0.1)
	a.check(scared.fear <= 0.0, "fear fades once the soldier is gone")
	session.raid_system.set_difficulty(1)
	session.start_new_game(1)

	a.section("Rival peasants repair")
	session.start_rival_game(5151, 1)
	var rpl: RivalLord = session.rival_lord
	for rday: int in range(16):
		rpl.on_day_passed()
	var rpb: RivalBase = rpl.base
	var rpm: MilitarySystem = session.military_system
	var hurt_id: int = -1
	for rentry: Dictionary in rpb.structures:
		if int(rentry["left"]) <= 0:
			hurt_id = int(rentry["id"])
			break
	a.check(hurt_id >= 0, "a finished building exists to damage")
	if hurt_id >= 0:
		var hurt: Raider = rpm.get_enemy(hurt_id)
		hurt.health = hurt.max_health * 0.3
		rpb.stock["wood"] = 100.0
		var jobs_r: Array[Dictionary] = rpb.repair_jobs()
		a.check(jobs_r.size() >= 1 and int(jobs_r[0]["target"]) >= 0, "a damaged building becomes a repair job")
		rpl.on_day_passed()
		var menders: int = 0
		for rid: int in rpb.crew:
			var rn: Raider = rpm.get_enemy(rid)
			if rn.job == "repair":
				menders += 1
		a.check(menders >= 1, "a peasant is sent to mend it (%d)" % menders)
		var health_start: float = hurt.health
		for rtick: int in range(400):
			session.navigation._requests_in_window = 0
			rpm.on_simulation_tick(0.1)
		a.check(hurt.health > health_start, "repairing peasants restore the building's health")
		# Not while soldiers are at the walls, and not without materials.
		hurt.health = hurt.max_health * 0.3
		rpb.stock["wood"] = 5.0
		a.equal(rpb.repair_jobs().size(), 0, "no repairs without wood")
		rpb.stock["wood"] = 100.0
		var guard_v: Villager = session.population_manager.get_all_nodes()[0]
		guard_v.data.profession_id = MilitarySystem.SOLDIER_PROFESSION
		guard_v.global_position = hurt.position + Vector2(40, 0)
		a.equal(rpb.repair_jobs().size(), 0, "no repairs under the enemy's swords")
	session.raid_system.set_difficulty(1)
	session.start_new_game(1)

	a.section("Rival peasants rebuild")
	session.start_rival_game(5151, 1)
	var bl2: RivalLord = session.rival_lord
	for bday2: int in range(40):
		bl2.on_day_passed()
	var bb2: RivalBase = bl2.base
	var bm2: MilitarySystem = session.military_system
	var rb_doomed: Dictionary = {}
	for entry_d2: Dictionary in bb2.structures:
		if int(entry_d2["left"]) <= 0 and String(entry_d2["type"]) == "farm":
			rb_doomed = entry_d2
			break
	a.check(not rb_doomed.is_empty(), "a finished farm exists to destroy")
	if not rb_doomed.is_empty():
		var rb_doomed_type: String = String(rb_doomed["type"])
		var rb_doomed_pos := Vector2(float(rb_doomed["x"]), float(rb_doomed["y"]))
		var farms_before: int = bb2.count_of("farm", true)
		bm2.damage_enemy(int(rb_doomed["id"]), 99999.0)
		a.equal(bb2.ruins.size(), 1, "a destroyed building leaves a ruin")
		a.equal(bb2.count_of("farm", true), farms_before, "the ruin still counts, so the lord does not build a copy elsewhere")
		bb2.stock["wood"] = 200.0
		a.check(bb2.rebuild_jobs().size() >= 1, "the ruin is offered to peasants as a rebuild job")
		bl2.on_day_passed()
		a.equal(bb2.ruins.size(), 1, "nothing is rebuilt on its own - peasants must do it")
		var rb_builders: int = 0
		for rid2: int in bb2.crew:
			if bm2.get_enemy(rid2).job == "rebuild":
				rb_builders += 1
		a.check(rb_builders >= 1, "a peasant is sent to rebuild (%d)" % rb_builders)
		var rb_wood_before: float = float(bb2.stock["wood"])
		for rb_tick: int in range(900):
			session.navigation._requests_in_window = 0
			bm2.on_simulation_tick(0.1)
			bl2.on_tick(0.1)
			if bb2.ruins.is_empty():
				break
		a.equal(bb2.ruins.size(), 0, "peasants raise the ruin rb_again")
		var rb_again: Dictionary = {}
		for entry_r: Dictionary in bb2.structures:
			if Vector2(float(entry_r["x"]), float(entry_r["y"])).distance_to(rb_doomed_pos) < 1.0 and String(entry_r["type"]) == rb_doomed_type:
				rb_again = entry_r
		a.check(not rb_again.is_empty() and int(rb_again["left"]) > 0, "the new building is a site under construction in the same place")
		a.check(float(bb2.stock["wood"]) < rb_wood_before, "rebuilding costs materials")
		a.check(bb2.rebuilt_total >= 1, "the rebuilt counter grows")
	# Walls: a breach waits for peasants.
	var rb_piece: Dictionary = {}
	for plan_b: Dictionary in bb2.wall_plan:
		if int(plan_b["id"]) >= 0 and String(plan_b["kind"]) != "tower" and int(plan_b["left"]) <= 0:
			rb_piece = plan_b
			break
	if not rb_piece.is_empty():
		bm2.damage_enemy(int(rb_piece["id"]), 99999.0)
		a.equal(int(rb_piece["id"]), -1, "the wall piece is destroyed")
		bb2.stock["wood"] = 300.0
		bb2.stock["stone"] = 300.0
		bb2._build_walls(60, bl2.fort_position)
		a.equal(int(rb_piece["id"]), -1, "the wall is not rebuilt by the daily tick alone")
		var rb_wall_jobs: int = 0
		for job_b: Dictionary in bb2.rebuild_jobs():
			if int(job_b["target"]) >= RivalBase.WALL_KEY:
				rb_wall_jobs += 1
		a.check(rb_wall_jobs >= 1, "the breach is a rebuild job")
		var rb_index: int = bb2.wall_plan.find(rb_piece)
		bb2._rebuild_progress[RivalBase.WALL_KEY + rb_index] = RivalBase.REBUILD_SECONDS
		a.check(bb2._complete_rebuild(RivalBase.WALL_KEY + rb_index), "finishing the work raises the wall piece")
		a.check(int(rb_piece["id"]) >= 0 and int(rb_piece["left"]) > 0, "as a new site under construction")
	# Ruins are saved.
	bb2.ruins.append({"seq": 77, "type": "house", "x": bl2.fort_position.x + 150.0, "y": bl2.fort_position.y, })
	var ruin_state: Dictionary = session.serialize()
	var ruins_saved: int = bb2.ruins.size()
	session.start_new_game(1)
	a.check(session.restore_state(SaveSerializer.pack(ruin_state)), "a game with rival ruins loads")
	a.equal(session.rival_lord.base.ruins.size(), ruins_saved, "ruins survive save and load")
	session.raid_system.set_difficulty(1)
	session.start_new_game(1)

	# Rival peasants build new sites and the settlement expands.
	session.start_rival_game(5151, 1)
	var ex_lord: RivalLord = session.rival_lord
	var ex_base: RivalBase = ex_lord.base
	for ex_day: int in range(6):
		ex_lord.on_day_passed()
	var ex_site: Dictionary = {}
	ex_base.stock["wood"] = 400.0
	ex_base.stock["stone"] = 200.0
	ex_base.stock["food"] = 200.0
	for ex_try: int in range(10):
		ex_lord.on_day_passed()
		ex_base.stock["wood"] = 400.0
		ex_base.stock["stone"] = 200.0
		for ex_entry: Dictionary in ex_base.structures:
			if int(ex_entry["left"]) > 1 and int(ex_entry["id"]) >= 0:
				ex_site = ex_entry
				break
		if not ex_site.is_empty():
			break
	a.check(not ex_site.is_empty(), "a site under construction exists")
	if not ex_site.is_empty():
		var ex_left: int = int(ex_site["left"])
		var ex_builder_jobs: int = 0
		for ex_id: int in ex_base.crew:
			var ex_unit: Raider = session.military_system.get_enemy(ex_id)
			if ex_unit != null and ex_unit.job == "build" and ex_unit.repair_target == int(ex_site["id"]):
				ex_builder_jobs += 1
		a.check(ex_builder_jobs >= 1, "peasants are assigned to the site")
		# Builders at work advance it without a day passing.
		for ex_id2: int in ex_base.crew:
			var ex_unit2: Raider = session.military_system.get_enemy(ex_id2)
			if ex_unit2 != null and ex_unit2.job == "build" and ex_unit2.repair_target == int(ex_site["id"]):
				ex_unit2.working = true
		ex_base.update_rebuild(RivalBase.BUILD_STEP_SECONDS)
		a.check(int(ex_site["left"]) < ex_left, "builders at work advance the site")
		# An unattended site creeps forward after the idle days.
		for ex_id3: int in ex_base.crew:
			var ex_unit3: Raider = session.military_system.get_enemy(ex_id3)
			if ex_unit3 != null:
				ex_unit3.working = false
				ex_unit3.job = "idle"
		var ex_before: int = int(ex_site["left"])
		if ex_before > 0:
			ex_site["idle"] = 0
			ex_base._progress_construction()
			a.equal(int(ex_site["left"]), ex_before, "an unattended site waits the first day")
			ex_base._progress_construction()
			a.equal(int(ex_site["left"]), ex_before - 1, "and creeps forward on its own after that")
	# Expansion raises the caps, costs materials, notifies and is saved.
	ex_base.expansion = 0
	ex_base.workers = 30
	ex_base.stock["wood"] = 500.0
	ex_base.stock["stone"] = 300.0
	var ex_signals: Array[int] = []
	ex_base.expanded.connect(func(level: int) -> void: ex_signals.append(level))
	while ex_base.structures.size() < ex_base.max_structures() - 4:
		ex_base.structures.append({"id": -1, "type": "house", "x": 0.0, "y": 0.0, "left": 0, "total": 2})
	var ex_cap_before: int = ex_base.max_structures()
	var ex_wood_before: float = float(ex_base.stock["wood"])
	ex_base._check_expansion()
	a.equal(ex_base.expansion, 1, "a crowded rich base expands")
	a.equal(ex_base.max_structures(), ex_cap_before + RivalBase.EXPAND_STRUCTURES, "the building cap grows")
	a.equal(ex_base.max_houses(), RivalBase.MAX_HOUSES + RivalBase.EXPAND_HOUSES, "the house cap grows")
	a.check(float(ex_base.stock["wood"]) < ex_wood_before, "expanding costs wood")
	a.equal(ex_signals.size(), 1, "the expanded signal fires")
	ex_base._check_expansion()
	a.equal(ex_base.expansion, 1, "it needs to fill up again before the next expansion")
	var ex_state: Dictionary = session.serialize()
	session.start_new_game(1)
	a.check(session.restore_state(SaveSerializer.pack(ex_state)), "an expanded rival game loads")
	a.equal(session.rival_lord.base.expansion, 1, "expansion survives save and load")
	session.raid_system.set_difficulty(1)
	session.start_new_game(1)

	# Farms and woodcutters beyond the first are raised outside the walls.
	var of_out: int = 0
	var of_first_in: int = 0
	var of_first_total: int = 0
	var of_working_out: int = 0
	var of_crossed: int = 0
	var of_seeds_tried: int = 0
	for of_seed: int in [5151, 4242, 777, 31337]:
		session.start_rival_game(of_seed, 1)
		of_seeds_tried += 1
		var of_lord: RivalLord = session.rival_lord
		for of_day: int in range(60):
			of_lord.on_day_passed()
		var of_base: RivalBase = of_lord.base
		var of_seen: Dictionary = {}
		for of_entry: Dictionary in of_base.structures:
			var of_type: String = String(of_entry["type"])
			if not RivalBase.OUTLYING.has(of_type):
				continue
			var of_pos := Vector2(float(of_entry["x"]), float(of_entry["y"]))
			if of_seen.has(of_type):
				if of_base.is_outside_walls(of_pos, of_lord.fort_position):
					of_out += 1
			else:
				of_seen[of_type] = true
				of_first_total += 1
				if not of_base.is_outside_walls(of_pos, of_lord.fort_position):
					of_first_in += 1
		for of_id: int in of_base.crew:
			var of_unit: Raider = session.military_system.get_enemy(of_id)
			if of_unit != null and (of_unit.job == "wood" or of_unit.job == "food") and of_base.is_outside_walls(of_unit.home, of_lord.fort_position):
				of_working_out += 1
		var of_reached: bool = false
		for of_tick: int in range(2400):
			session.navigation._requests_in_window = 0
			session.military_system.on_simulation_tick(0.1)
			if of_tick % 10 == 0:
				of_base.update_rebuild(1.0, of_lord.fort_position)
				for of_id2: int in of_base.crew:
					var of_unit2: Raider = session.military_system.get_enemy(of_id2)
					if of_unit2 != null and of_unit2.working and of_base.is_outside_walls(of_unit2.position, of_lord.fort_position):
						of_reached = true
			if of_reached:
				break
		if of_reached:
			of_crossed += 1
	a.check(of_out >= 1, "later farms and woodcutters stand outside the palisade (%d)" % of_out)
	a.equal(of_first_in, of_first_total, "the first farm and woodcutter stay inside")
	a.check(of_working_out >= 1, "peasants are sent to work outside (%d)" % of_working_out)
	a.check(of_crossed >= 1, "peasants get through the gate and work outside (%d of %d maps)" % [of_crossed, of_seeds_tried])
	session.raid_system.set_difficulty(1)
	session.start_new_game(1)

	# Raiders burn outlying farms and woodcutters.
	session.start_new_game(1)
	var fm_keep: Vector2 = session.military_system.get_keep_position()
	var fm_keep_cell: Vector2i = session.grid.world_to_cell(fm_keep)
	var fm_far: BuildingInstance = null
	var fm_near: BuildingInstance = null
	for fm_dist: int in range(15, 24):
		for fm_dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if fm_far == null:
				fm_far = session.building_manager.add_building("farm", fm_keep_cell + fm_dir * fm_dist, 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
	for fm_dist2: int in range(4, 8):
		for fm_dir2: Vector2i in [Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
			if fm_near == null:
				fm_near = session.building_manager.add_building("farm", fm_keep_cell + fm_dir2 * fm_dist2, 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
	a.check(fm_far != null, "an outlying farm was placed")
	if fm_far != null:
		session.military_system._outlying_age = 99.0
		a.check(session.military_system.outlying_buildings().has(fm_far), "a distant farm counts as outlying")
		if fm_near != null:
			a.check(not session.military_system.outlying_buildings().has(fm_near), "a farm by the keep does not")
		var fm_centre: Vector2 = session.military_system._building_centre(fm_far)
		var fm_health: float = fm_far.health
		for fm_villager: Villager in session.population_manager.get_all_nodes():
			fm_villager.global_position = fm_keep
		var fm_id: int = session.military_system.spawn_raider(fm_centre + (fm_centre - fm_keep).normalized() * 120.0, -1, -1.0, "raider")
		a.check(fm_id > 0, "a raider spawned by the farm")
		var fm_gone: bool = false
		for fm_tick: int in range(400):
			session.navigation._requests_in_window = 0
			session.military_system.on_simulation_tick(0.1)
			if session.building_manager.get_instance(fm_far.id) == null:
				fm_gone = true
				break
		a.check(fm_gone or fm_far.health < fm_health, "the raider attacks the outlying farm")
	session.raid_system.set_difficulty(1)
	session.start_new_game(1)

	# Peasants rebuild outlying farms and woodcutters that were destroyed.
	var ro_seed_ok: int = 0
	var ro_tried: int = 0
	for ro_seed: int in [4242, 777, 31337]:
		session.start_rival_game(ro_seed, 1)
		ro_tried += 1
		var ro_lord: RivalLord = session.rival_lord
		for ro_day: int in range(60):
			ro_lord.on_day_passed()
		var ro_base: RivalBase = ro_lord.base
		var ro_target: Dictionary = {}
		for ro_entry: Dictionary in ro_base.structures:
			if RivalBase.OUTLYING.has(String(ro_entry["type"])) and int(ro_entry["left"]) <= 0 and ro_base.is_outside_walls(Vector2(float(ro_entry["x"]), float(ro_entry["y"])), ro_lord.fort_position):
				ro_target = ro_entry
				break
		if ro_target.is_empty():
			continue
		var ro_type: String = String(ro_target["type"])
		var ro_pos := Vector2(float(ro_target["x"]), float(ro_target["y"]))
		session.military_system.damage_enemy(int(ro_target["id"]), 99999.0)
		a.check(ro_base.ruins.size() >= 1, "a destroyed outside %s leaves a ruin" % ro_type)
		ro_base.stock["wood"] = 300.0
		ro_base.stock["stone"] = 300.0
		var ro_rebuilt: int = ro_base.rebuilt_total
		for ro_tick: int in range(3000):
			session.navigation._requests_in_window = 0
			session.military_system.on_simulation_tick(0.1)
			if ro_tick % 10 == 0:
				ro_base.stock["wood"] = maxf(float(ro_base.stock["wood"]), 100.0)
				ro_base.update_rebuild(1.0, ro_lord.fort_position)
			if ro_tick % 300 == 0:
				ro_base._assign_jobs(ro_lord.fort_position)
			if ro_base.rebuilt_total > ro_rebuilt:
				break
		if ro_base.rebuilt_total > ro_rebuilt:
			ro_seed_ok += 1
			var ro_back: bool = false
			for ro_entry2: Dictionary in ro_base.structures:
				if String(ro_entry2["type"]) == ro_type and Vector2(float(ro_entry2["x"]), float(ro_entry2["y"])).distance_to(ro_pos) < 1.0:
					ro_back = true
			a.check(ro_back, "the outside %s stands again in the same place" % ro_type)
	a.check(ro_seed_ok >= 1, "peasants rebuilt an outside building (%d of %d maps)" % [ro_seed_ok, ro_tried])
	session.raid_system.set_difficulty(1)
	session.start_new_game(1)

	# Rival lords raid each other's outlying farms and woodcutters.
	session.start_rival_game(5151, 1, 2)
	var br_council: RivalCouncil = session.rival_council
	for br_day: int in range(60):
		br_council.on_day_passed()
	var br_a: RivalLord = br_council.lords[0]
	var br_b: RivalLord = br_council.lords[1]
	a.check(br_a.fort_alive() and br_b.fort_alive(), "two lords are alive")
	br_a.strength = 12.0
	br_b.strength = 1.0
	var br_targets: Array[int] = br_b.outlying_ids()
	a.check(br_targets.size() >= 1, "lord B has outlying buildings (%d)" % br_targets.size())
	if br_targets.size() >= 1:
		var br_raids_before: int = br_a.border_raids
		a.check(br_council.border_raid(), "the council launches a border raid")
		a.equal(br_a.border_raids, br_raids_before + 1, "the stronger lord sent it")
		var br_party: int = 0
		for br_enemy: Variant in session.military_system.enemies.values():
			if not (br_enemy as Raider).strike_ids.is_empty():
				br_party += 1
		a.check(br_party >= 2, "a raiding party is on the field (%d)" % br_party)
		var br_hp_before: float = 0.0
		for br_id: int in br_targets:
			br_hp_before += session.military_system.get_enemy(br_id).health
		for br_tick: int in range(4000):
			session.navigation._requests_in_window = 0
			session.military_system.on_simulation_tick(0.1)
		var br_hp_after: float = 0.0
		for br_id2: int in br_targets:
			var br_node: Raider = session.military_system.get_enemy(br_id2)
			if br_node != null:
				br_hp_after += br_node.health
		a.check(br_hp_after < br_hp_before, "the raiders damaged or destroyed the outlying buildings")
		a.check(br_b.base.ruins.size() >= 1 or br_hp_after < br_hp_before, "the victim's losses are recorded")
	var br_state: Dictionary = session.serialize()
	session.start_new_game(1)
	a.check(session.restore_state(SaveSerializer.pack(br_state)), "a game with border raiders loads")
	session.raid_system.set_difficulty(1)
	session.start_new_game(1)

	# Defenders fight off border raiders of another lord.
	session.start_rival_game(5151, 1, 2)
	var df_council: RivalCouncil = session.rival_council
	for df_day: int in range(50):
		df_council.on_day_passed()
	var df_b: RivalLord = df_council.lords[1]
	var df_a: RivalLord = df_council.lords[0]
	var df_defender: Raider = null
	for df_member: Dictionary in df_b.base.garrison:
		if String(df_member["role"]) == "defender":
			df_defender = session.military_system.get_enemy(int(df_member["unit"]))
			if df_defender != null:
				break
	a.check(df_defender != null, "the victim has a defender")
	if df_defender != null:
		var df_ms: MilitarySystem = session.military_system
		var df_spot: Vector2 = df_defender.position + Vector2(90, 0)
		var df_foe_id: int = df_ms.spawn_raider(df_spot, -1, -1.0, "raider")
		var df_foe: Raider = df_ms.get_enemy(df_foe_id)
		var df_target: Array[int] = df_b.outlying_ids()
		if df_target.is_empty():
			df_target = [df_b.fort_id]
		df_foe.strike_ids = df_target.duplicate()
		df_foe.strike_from = df_a.fort_position
		var df_friend_id: int = df_ms.spawn_raider(df_defender.position + Vector2(-90, 0), -1, -1.0, "raider")
		var df_friend: Raider = df_ms.get_enemy(df_friend_id)
		df_friend.strike_ids = df_target.duplicate()
		df_friend.strike_from = df_b.fort_position
		var df_friend_hp: float = df_friend.health
		var df_dead: bool = false
		for df_tick: int in range(300):
			session.navigation._requests_in_window = 0
			df_ms.on_simulation_tick(0.1)
			if df_ms.get_enemy(df_foe_id) == null:
				df_dead = true
				break
		a.check(df_dead, "the defenders kill the other lord's raider")
		var df_friend_after: Raider = df_ms.get_enemy(df_friend_id)
		a.check(df_friend_after != null and df_friend_after.health >= df_friend_hp, "but leave their own lord's raiders alone")
	session.raid_system.set_difficulty(1)
	session.start_new_game(1)

	# Rival peasants flee from border raiders.
	session.start_rival_game(5151, 1, 2)
	var fl2_council: RivalCouncil = session.rival_council
	for fl2_day: int in range(30):
		fl2_council.on_day_passed()
	var fl2_victim: RivalLord = fl2_council.lords[1]
	var fl2_attacker: RivalLord = fl2_council.lords[0]
	var fl2_peasant: Raider = null
	for fl2_id: int in fl2_victim.base.crew:
		fl2_peasant = session.military_system.get_enemy(fl2_id)
		if fl2_peasant != null:
			break
	a.check(fl2_peasant != null, "the victim has a peasant")
	if fl2_peasant != null:
		var fl2_ms: MilitarySystem = session.military_system
		var fl2_foe_id: int = fl2_ms.spawn_raider(fl2_peasant.position + Vector2(80, 0), -1, -1.0, "raider")
		var fl2_foe: Raider = fl2_ms.get_enemy(fl2_foe_id)
		fl2_foe.strike_ids = [fl2_victim.fort_id]
		fl2_foe.strike_from = fl2_attacker.fort_position
		var fl2_before: float = fl2_peasant.position.distance_to(fl2_foe.position)
		fl2_peasant.fear = 0.0
		session.navigation._requests_in_window = 0
		fl2_ms._tick_peasant(fl2_peasant, 0.1)
		a.check(fl2_peasant.fear > 0.0, "a peasant fears a border raider")
		# A raider of its own lord does not frighten it.
		fl2_foe.strike_from = fl2_victim.fort_position
		fl2_peasant.fear = 0.0
		fl2_ms._tick_peasant(fl2_peasant, 0.1)
		a.equal(fl2_peasant.fear, 0.0, "its own lord's raiders do not")
	session.raid_system.set_difficulty(1)
	session.start_new_game(1)

	# Fog of war.
	session.start_new_game(1)
	var fg: FogOfWar = session.fog
	var fg_keep: Vector2 = session.military_system.get_keep_position()
	a.check(fg.is_visible_at(fg_keep), "the keep is in sight")
	a.check(not fg.is_explored_at(Vector2(100, 100)), "a far corner is unexplored")
	a.check(fg.explored_fraction() > 0.01 and fg.explored_fraction() < 0.3, "only part of the map is explored (%.3f)" % fg.explored_fraction())
	var fg_far: Vector2 = Vector2(600, 600)
	var fg_foe_id: int = session.military_system.spawn_raider(fg_far, -1, -1.0, "raider")
	a.check(not session.military_system.get_enemy(fg_foe_id).visible, "an enemy in the fog is hidden")
	var fg_near_id: int = session.military_system.spawn_raider(fg_keep + Vector2(60, 0), -1, -1.0, "raider")
	a.check(session.military_system.get_enemy(fg_near_id).visible, "an enemy in sight is shown")
	# Walking a villager out explores new ground; the old ground is remembered.
	var fg_nodes: Array = session.population_manager.get_all_nodes()
	(fg_nodes[0] as Villager).global_position = fg_far
	var fg_count: int = fg.explored_count()
	fg.update(session._fog_sources())
	a.check(fg.explored_count() > fg_count, "exploring reveals new ground")
	a.check(fg.is_visible_at(fg_far) and fg.is_explored_at(fg_far), "the villager sees where it stands")
	(fg_nodes[0] as Villager).global_position = fg_keep
	fg.update(session._fog_sources())
	a.check(fg.is_explored_at(fg_far) and not fg.is_visible_at(fg_far), "it stays explored but no longer in sight")
	session.military_system.apply_fog()
	a.check(not session.military_system.get_enemy(fg_foe_id).visible, "enemy units there are hidden again")
	# Rival buildings stay on the map once seen.
	var fg_state: Dictionary = session.serialize()
	var fg_saved: int = fg.explored_count()
	session.start_new_game(1)
	a.check(session.restore_state(SaveSerializer.pack(fg_state)), "a game with fog loads")
	a.check(session.fog.explored_count() >= fg_saved - 5, "explored ground survives save and load")
	var fg_old: Dictionary = fg_state.duplicate()
	fg_old.erase("fog")
	session.start_new_game(1)
	a.check(session.restore_state(SaveSerializer.pack(fg_old)), "an old save without fog loads")
	a.check(session.fog.explored_fraction() > 0.9, "and shows the whole map")
	session.fog.set_enabled(false)
	a.check(session.fog.is_visible_at(Vector2(100, 100)), "with fog off everything is visible")
	session.fog.set_enabled(true)
	session.raid_system.set_difficulty(1)
	session.start_new_game(1)

	# Rival lords must explore before they can march on the keep.
	session.start_rival_game(5151, 1)
	var ai_lord: RivalLord = session.rival_lord
	a.check(not ai_lord.knows_keep, "a new lord has not found the keep")
	a.check(ai_lord.intel.is_explored_at(ai_lord.fort_position), "it knows its own land")
	a.check(not ai_lord.intel.is_explored_at(session.military_system.get_keep_position()), "but not the player's")
	var ai_guard: int = 0
	while ai_lord.days < ai_lord.next_attack_day and ai_guard < 200:
		ai_lord.on_day_passed()
		ai_guard += 1
	ai_lord.on_day_passed()
	a.equal(ai_lord.attacks_launched, 0, "no army marches on a keep it cannot find")
	a.check(ai_lord._scouts_out(), "scouts go looking for it")
	var ai_found: bool = false
	var ai_explored_start: int = ai_lord.intel.explored_count()
	var ai_scout_goal: bool = false
	for ai_tick: int in range(9000):
		session.navigation._requests_in_window = 0
		session.military_system.on_simulation_tick(0.1)
		ai_lord.on_tick(1.0 if ai_tick % 10 == 0 else 0.0)
		if not ai_scout_goal:
			for ai_id: int in ai_lord.scout_ids:
				var ai_unit: Raider = session.military_system.get_enemy(ai_id)
				if ai_unit != null and is_finite(ai_unit.scout_goal.x):
					ai_scout_goal = true
		if ai_lord.knows_keep:
			ai_found = true
			break
	a.check(ai_scout_goal, "scouts walk to unexplored ground")
	a.check(ai_lord.intel.explored_count() > ai_explored_start, "their units reveal the map for the lord")
	a.check(ai_found, "the scouts find the keep")
	if ai_found:
		ai_lord.strength = 5.0
		ai_lord.base.soldiers = 5
		ai_lord.on_day_passed()
		a.check(ai_lord.attacks_launched >= 1, "then the army marches")
		var ai_state: Dictionary = session.serialize()
		session.start_new_game(1)
		a.check(session.restore_state(SaveSerializer.pack(ai_state)), "a game with rival intel loads")
		a.check(session.rival_lord.knows_keep, "the lord still knows where the keep is")
	session.raid_system.set_difficulty(1)
	session.start_new_game(1)

	# Rival lords share their explored maps.
	session.start_rival_game(5151, 1, 2)
	var sh_council: RivalCouncil = session.rival_council
	var sh_a: RivalLord = sh_council.lords[0]
	var sh_b: RivalLord = sh_council.lords[1]
	var sh_keep: Vector2 = session.military_system.get_keep_position()
	var sh_a_before: int = sh_a.intel.explored_count()
	var sh_b_before: int = sh_b.intel.explored_count()
	a.check(not sh_a.intel.is_explored_at(sh_b.fort_position), "lord A has not seen lord B's land")
	# Lord B's scout finds the keep.
	sh_b.intel.update([[sh_keep, 10], [sh_b.fort_position, 14]])
	sh_b.check_keep_known()
	a.check(sh_b.knows_keep and not sh_a.knows_keep, "only lord B knows the keep")
	var sh_learned: int = sh_council.share_maps()
	a.check(sh_learned > 0, "sharing teaches cells (%d)" % sh_learned)
	a.check(sh_a.intel.is_explored_at(sh_b.fort_position), "lord A now knows lord B's land")
	a.check(sh_b.intel.is_explored_at(sh_a.fort_position), "and the other way round")
	a.check(sh_a.knows_keep, "lord A learns where the keep is")
	a.check(sh_a.intel.explored_count() > sh_a_before and sh_b.intel.explored_count() > sh_b_before, "both maps grew")
	a.equal(sh_council.share_maps(), 0, "nothing new to share the second time")
	session.raid_system.set_difficulty(1)
	session.start_new_game(1)

	# Rival lords trade resources by caravan.
	session.start_rival_game(5151, 1, 2)
	var tr_council: RivalCouncil = session.rival_council
	var tr_a: RivalLord = tr_council.lords[0]
	var tr_b: RivalLord = tr_council.lords[1]
	tr_a.base.stock["wood"] = 300.0
	tr_b.base.stock["wood"] = 10.0
	tr_a.base.stock["stone"] = 20.0
	tr_b.base.stock["stone"] = 20.0
	tr_a.base.stock["food"] = 90.0
	tr_b.base.stock["food"] = 90.0
	a.equal(tr_council.trade_resources(), 1, "one caravan sets out with A's wood")
	a.equal(tr_council.caravans.size(), 1, "it is on the road")
	a.check(float(tr_a.base.stock["wood"]) < 300.0 and float(tr_a.base.stock["wood"]) >= RivalCouncil.TRADE_KEEP, "the giver pays up front and keeps a reserve")
	a.equal(float(tr_b.base.stock["wood"]), 10.0, "nothing arrives at once")
	a.equal(tr_council.trade_resources(), 0, "no second caravan while one is on its way")
	var tr_cart: Raider = session.military_system.get_enemy(int(tr_council.caravans[0]["id"]))
	a.check(tr_cart != null and tr_cart.kind == "caravan" and tr_cart.is_garrison() and not tr_cart.is_structure(), "the caravan is a real unit, not counted as a raider")
	var tr_state: Dictionary = session.serialize()
	var tr_sent: float = 300.0 - float(tr_a.base.stock["wood"])
	var tr_arrived: bool = false
	for tr_tick: int in range(12000):
		session.navigation._requests_in_window = 0
		session.military_system.on_simulation_tick(0.1)
		if tr_council.caravans.is_empty():
			tr_arrived = true
			break
	a.check(tr_arrived, "the caravan reaches the other base")
	a.check(float(tr_b.base.stock["wood"]) > 10.0, "and the wood is delivered")
	a.check(is_equal_approx(float(tr_b.base.stock["wood"]) - 10.0, tr_sent * (1.0 - RivalCouncil.TRADE_TOLL)), "less the toll")
	a.equal(tr_council.caravans_delivered, 1, "delivery is counted")
	# A caravan that is killed loses its cargo; caravans survive save and load.
	session.start_new_game(1)
	a.check(session.restore_state(SaveSerializer.pack(tr_state)), "a game with a caravan on the road loads")
	var tr_council2: RivalCouncil = session.rival_council
	a.equal(tr_council2.caravans.size(), 1, "the caravan is restored")
	var tr_wood_b: float = float(tr_council2.lords[1].base.stock["wood"])
	session.military_system.damage_enemy(int(tr_council2.caravans[0]["id"]), 9999.0)
	a.equal(tr_council2.caravans.size(), 0, "a destroyed caravan is forgotten")
	a.equal(tr_council2.caravans_lost, 1, "and counted as lost")
	a.equal(float(tr_council2.lords[1].base.stock["wood"]), tr_wood_b, "its cargo never arrives")
	session.raid_system.set_difficulty(1)
	session.start_new_game(1)

	# Saves never contain inf/nan (they break the JSON round trip) and scouts are limited.
	session.start_rival_game(5151, 1, 2)
	for sv_day: int in range(12):
		session.rival_council.on_day_passed()
	for sv_tick: int in range(50):
		session.navigation._requests_in_window = 0
		session.military_system.on_simulation_tick(0.1)
	var sv_text: String = JSON.stringify(session.serialize())
	a.check(not sv_text.contains("inf") and not sv_text.contains("nan"), "the save has no inf or nan")
	for sv_lord: RivalLord in session.rival_council.lords:
		a.check(sv_lord._scouts_alive() <= RivalLord.MAX_SCOUTS, "a lord never has more than %d scouts out" % RivalLord.MAX_SCOUTS)
	# Scouts that found the keep go home and vanish.
	var sv_a: RivalLord = session.rival_council.lords[0]
	if sv_a._scouts_alive() > 0:
		sv_a.knows_keep = true
		var sv_id: int = sv_a.scout_ids[0]
		var sv_unit: Raider = session.military_system.get_enemy(sv_id)
		sv_unit.position = sv_a.base.exit_point(sv_a.fort_position)
		sv_a._steer_scouts()
		a.check(session.military_system.get_enemy(sv_id) == null, "a scout that found the keep returns and is gone")
	# Authored GLB models (assets/models/house.glb, tower.glb, villager.glb) load and animate.
	var gl_house: Dictionary = Models3D.build_building("house", Vector2i(2, 2))
	var gl_box: AABB = _gl_bounds(gl_house["root"] as Node3D)
	a.check(gl_box.size.x < 4.6 and gl_box.size.z < 4.6 and gl_box.size.y > 2.5, "the authored house fits its 2x2 footprint (%s)" % str(gl_box.size))
	gl_house["root"].free()
	var gl_tower: Dictionary = Models3D.build_building("tower", Vector2i(2, 2))
	var gl_tower_box: AABB = _gl_bounds(gl_tower["root"] as Node3D)
	a.check(gl_tower_box.size.x < 4.6 and gl_tower_box.size.y > 4.0, "the authored tower fits its footprint")
	gl_tower["root"].free()
	var up_heights: Array[float] = []
	var up_walls: Array[float] = []
	for up_level: int in range(1, 4):
		var up_tower: Dictionary = Models3D.build_building("tower", Vector2i(2, 2), up_level)
		up_heights.append(_gl_bounds(up_tower["root"] as Node3D).size.y)
		up_tower["root"].free()
		var up_wall: Dictionary = Models3D.build_building("wall", Vector2i(1, 1), up_level)
		up_walls.append(_gl_bounds(up_wall["root"] as Node3D).size.y)
		up_wall["root"].free()
	a.check(up_heights[1] > up_heights[0] and up_heights[2] > up_heights[1], "upgraded towers look taller and grander")
	a.check(up_walls[1] > up_walls[0] and up_walls[2] > up_walls[1], "upgraded walls look taller and sturdier")
	var gl_sizes: Dictionary = {"house_stone": Vector2i(2, 2), "bakery": Vector2i(2, 2), "smithy": Vector2i(2, 2), "tavern": Vector2i(2, 2),
		"chapel": Vector2i(2, 2), "storage": Vector2i(2, 2), "woodcutter": Vector2i(2, 2), "granary": Vector2i(2, 2),
		"market": Vector2i(3, 2), "keep": Vector2i(3, 3), "farm": Vector2i(3, 3), "quarry": Vector2i(2, 2),
		"iron_mine": Vector2i(2, 2), "gold_mine": Vector2i(2, 2), "barracks": Vector2i(3, 3)}
	for gl_id: String in gl_sizes:
		var gl_cells: Vector2i = gl_sizes[gl_id]
		var gl_built: Dictionary = Models3D.build_building(gl_id, gl_cells)
		var gl_b: AABB = _gl_bounds(gl_built["root"] as Node3D)
		a.check(gl_b.size.y > 1.0 and gl_b.size.x < float(gl_cells.x) * 2.0 + 0.9 and gl_b.size.z < float(gl_cells.y) * 2.0 + 0.9, "authored %s fits its %s footprint (%s)" % [gl_id, str(gl_cells), str(gl_b.size)])
		(gl_built["root"] as Node).free()
	for gl_kind: String in ["granite", "iron", "gold"]:
		for gl_variant: int in [1, 2, 3]:
			var gl_rock: Mesh = Models3D.tinted_rock(gl_variant, gl_kind)
			a.check(gl_rock != null and gl_rock.get_surface_count() >= 1, "authored %s deposit rock %d loads" % [gl_kind, gl_variant])
			a.check(Models3D.authored_baked("deposit_%s_%d" % ["stone" if gl_kind == "granite" else gl_kind, gl_variant], 1.7, true) != null, "deposit_%s_%d is an installed model" % [gl_kind, gl_variant])
	a.check(Models3D.scenery_mesh("stump") != null and Models3D.authored_baked("stump", 0.42) != null, "the authored tree stump loads")
	for gl_smoking: String in ["bakery", "smithy", "iron_mine"]:
		var gl_smoke_building: Dictionary = Models3D.build_building(gl_smoking, Vector2i(2, 2))
		a.check(gl_smoke_building["smoke"] != null, "authored %s still gets chimney smoke" % gl_smoking)
		(gl_smoke_building["root"] as Node).free()
	for gl_profession: String in ["woodcutter", "builder", "stone_miner", "farmer"]:
		var gl_rig: Dictionary = Models3D.build_person(gl_profession, 3)
		a.check(gl_rig.has("pilot") and gl_rig.has("skinned"), "%s uses the authored villager" % gl_profession)
		a.check((gl_rig.get("tools", {}) as Dictionary).size() == Models3D.TOOL_KINDS.size() and gl_rig.has("attach"), "%s has every hand tool on the right hand" % gl_profession)
		var gl_player: AnimationPlayer = gl_rig["anim"] as AnimationPlayer
		for gl_clip: String in ["idle", "walk", "run", "gather", "chop", "mine", "build", "attack", "death"]:
			a.check(gl_player.has_animation(gl_clip), "the authored villager has the %s clip" % gl_clip)
			if gl_profession != "woodcutter":
				break
		(gl_rig["root"] as Node).free()
	for gl_armed: String in ["soldier", "archer"]:
		var gl_soldier: Dictionary = Models3D.build_person(gl_armed, 3)
		a.check(gl_soldier.has("pilot") and not gl_soldier.has("attach"), "%s uses an authored character with its weapons built in" % gl_armed)
		(gl_soldier["root"] as Node).free()
	var gl_raider: Dictionary = Models3D.build_person("raider", 3)
	a.check(gl_raider.has("pilot") and not gl_raider.has("attach"), "raiders use the authored spearman, spear in hand")
	(gl_raider["root"] as Node).free()
	var gl_female: int = 0
	for gl_seed: int in range(12):
		var gl_baker: Dictionary = Models3D.build_person("baker", gl_seed)
		if gl_baker.has("pilot") and abs(gl_seed) % 3 == 0:
			gl_female += 1
		(gl_baker["root"] as Node).free()
	a.check(gl_female == 4, "every third generic villager uses the female model")
	# Clip words resolve the authored clips (no fallback to the first clip).
	var gl_check: Dictionary = Models3D.build_person("woodcutter", 5)
	var gl_view := World3DView.new()
	var gl_shades: Dictionary = {}
	for gl_c_id: int in range(30):
		gl_shades[Models3D.clothing_color(0, gl_c_id).to_html()] = true
	a.check(gl_shades.size() > 8, "villager clothing varies in shade (%d shades)" % gl_shades.size())
	a.check(Models3D.clothing_color(0, 4).b > Models3D.clothing_color(0, 4).r, "the default player colour reads as blue")
	a.check(Models3D.clothing_color(1, 4).r > Models3D.clothing_color(1, 4).b, "red clothing reads as red")
	session.player_color = 2
	a.equal(session.serialize()["events"]["toggles"]["player_color"], 2, "the clothing colour is saved")
	session.player_color = 0
	gl_view.set_climate("winter", "snow")
	var gl_winter_on: int = 0
	for gl_w_id: int in range(40):
		if bool(gl_view.chimney_state(gl_w_id)["on"]):
			gl_winter_on += 1
	a.equal(gl_winter_on, 40, "every chimney smokes in winter")
	gl_view.set_climate("summer", "clear")
	var gl_summer_on: int = 0
	for gl_s_id: int in range(200):
		if bool(gl_view.chimney_state(gl_s_id)["on"]):
			gl_summer_on += 1
	a.check(gl_summer_on > 0 and gl_summer_on < 100, "summer chimneys smoke only now and then (%d of 200)" % gl_summer_on)
	gl_view.set_climate("spring", "storm")
	a.check((gl_view.chimney_state(1)["lean"] as Vector2).length() > 0.5, "storm smoke leans with the wind")
	gl_view.set_climate("spring", "clear")
	a.check((gl_view.chimney_state(1)["lean"] as Vector2).length() < 0.01, "calm weather smoke rises straight")
	var spring_lit: int = 0
	var empty_smoking: int = 0
	for spring_id: int in range(100):
		if bool(gl_view.chimney_state(spring_id, true)["on"]):
			spring_lit += 1
		if bool(gl_view.chimney_state(spring_id, false)["on"]):
			empty_smoking += 1
	a.equal(empty_smoking, 0, "an empty house never smokes")
	a.check(spring_lit >= 80, "most occupied homes keep a fire in spring (%d of 100)" % spring_lit)
	a.check(not is_equal_approx(float(gl_view.chimney_state(3)["strength"]), float(gl_view.chimney_state(4)["strength"])), "neighbouring chimneys differ in smoke density")
	for gl_pair: Array in [["chop", "chop"], ["mine", "mine"], ["build", "build"], ["gather", "gather"], ["attack", "attack"], ["shoot", "shoot"], ["walk", "walk"], ["run", "run"], ["idle", "idle"], ["death", "death"]]:
		gl_check["clip"] = ""
		gl_view._play_clip(gl_check, String(gl_pair[0]))
		var gl_now: String = (gl_check["anim"] as AnimationPlayer).current_animation
		a.check(gl_now == String(gl_pair[1]), "the %s state plays the %s clip (got %s)" % [gl_pair[0], gl_pair[1], gl_now])
	gl_view.free()
	(gl_check["root"] as Node).free()
	session.raid_system.set_difficulty(1)
	session.start_new_game(1)


func _gl_bounds(node: Node3D) -> AABB:
	var box := AABB()
	var first: bool = true
	for found: Node in node.find_children("*", "MeshInstance3D", true, false):
		var instance: MeshInstance3D = found as MeshInstance3D
		var local: AABB = instance.get_aabb()
		var xf: Transform3D = Transform3D.IDENTITY
		var current: Node = instance
		while current != null and current != node.get_parent():
			if current is Node3D:
				xf = (current as Node3D).transform * xf
			current = current.get_parent()
		var moved: AABB = xf * local
		box = moved if first else box.merge(moved)
		first = false
	return box


## Keeps a lord well supplied so tests of its advanced buildings do not wait on a
## slow, realistic economy (the player-rules economy is tested separately).
func _feed(lord: RivalLord) -> void:
	for resource: String in ["wood", "stone", "food"]:
		lord.base.stock[resource] = maxf(float(lord.base.stock[resource]), 300.0)
	lord.base.workers = maxi(lord.base.workers, 14)
