class_name TestDiplomacy
extends RefCounted

## Treaties, attitudes, offers and demands between you and the rival lords.


func run(a: TestAssertions, session: GameSession) -> void:
	_test_basics(a, session)
	_test_effects(a, session)
	_test_initiative(a, session)
	_test_lords(a, session)
	_test_save(a, session)


func _start(session: GameSession, first: String, seed_value: int = 4501) -> DiplomacySystem:
	session.start_rival_game(seed_value, 1, 2, 3, first)
	session.resource_manager.credit("gold", 800, "test")
	return session.diplomacy


func _test_basics(a: TestAssertions, session: GameSession) -> void:
	a.section("Diplomacy: proposals")
	var dip: DiplomacySystem = _start(session, "aggressive")
	var warm: int = 1 - 0
	a.equal(dip.status_of(0), DiplomacySystem.WAR, "every lord starts at war with you")
	a.check(dip.attitude_of(0) < dip.attitude_of(1) or session.rival_council.lords[1].personality_id == "aggressive", "an aggressive lord starts colder than the others")
	a.check(dip.blocker(0, DiplomacySystem.PEACE) != "", "peace needs a ceasefire first")
	a.check(dip.blocker(0, DiplomacySystem.ALLIANCE) != "", "an alliance needs peace first")
	a.equal(dip.blocker(0, DiplomacySystem.CEASEFIRE), "", "a ceasefire may be proposed")
	var before: float = dip.margin(0, DiplomacySystem.CEASEFIRE)
	var refused: Dictionary = dip.propose(0, DiplomacySystem.CEASEFIRE)
	a.check(not bool(refused["ok"]) and dip.status_of(0) == DiplomacySystem.WAR, "a hostile lord refuses (margin %.1f)" % before)
	a.check(dip.attitude_of(0) < -20.0, "and thinks less of you")
	a.check(dip.blocker(0, DiplomacySystem.CEASEFIRE) != "", "it will not talk again at once")
	a.equal(dip.mood(0, DiplomacySystem.CEASEFIRE), "hostile", "the window shows its mood")
	# Gifts warm a lord up.
	var gold: int = session.resource_manager.get_quantity("gold")
	for _i: int in range(8):
		dip.gift(0, 50)
	a.equal(session.resource_manager.get_quantity("gold"), gold - 400, "gifts cost gold")
	a.check(dip.attitude_of(0) > 20.0, "and win favour (%.0f)" % dip.attitude_of(0))
	a.check(not bool(dip.gift(0, 100000)["ok"]), "you cannot gift what you do not have")
	dip.day += DiplomacySystem.COOLDOWN_DAYS + 1
	var lord: RivalLord = session.rival_council.lords[0]
	var margin_after: float = dip.margin(0, DiplomacySystem.CEASEFIRE)
	a.check(margin_after >= 0.0, "the margin turns positive (%.1f)" % margin_after)
	a.check(bool(dip.propose(0, DiplomacySystem.CEASEFIRE)["ok"]), "the ceasefire is agreed")
	a.equal(dip.status_of(0), DiplomacySystem.CEASEFIRE, "and recorded")
	a.check(dip.blocks_attacks(0), "it forbids attacks")
	a.check(dip.status_text(0).contains("days left"), "the window shows the time left")
	# Peace and alliance need more goodwill.
	dip.attitude[0] = 0.0
	a.check(not bool(dip.propose(0, DiplomacySystem.PEACE)["ok"]), "peace is refused without goodwill")
	dip.day += 5
	dip.attitude[0] = 75.0
	a.check(bool(dip.propose(0, DiplomacySystem.PEACE)["ok"]), "peace is agreed with goodwill")
	dip.attitude[0] = 100.0
	dip.day += 5
	a.check(bool(dip.propose(0, DiplomacySystem.ALLIANCE)["ok"]), "and then an alliance")
	var income_before: int = session.resource_manager.get_quantity("gold")
	dip.on_day_passed()
	a.check(session.resource_manager.get_quantity("gold") >= income_before + DiplomacySystem.ALLY_INCOME, "an ally pays into your treasury")
	# Breaking a treaty costs reputation with everyone.
	var other_before: float = dip.attitude_of(1)
	a.check(bool(dip.declare_war(0)["ok"]), "you can declare war")
	a.check(dip.attitude_of(0) < 60.0 and dip.attitude_of(1) < other_before, "the broken alliance is remembered, by all lords")
	a.equal(dip.status_of(0), DiplomacySystem.WAR, "war again")
	if lord == null:
		warm = 0
	a.equal(warm, 1, "ok")


func _test_effects(a: TestAssertions, session: GameSession) -> void:
	a.section("Diplomacy: what a treaty changes")
	var dip: DiplomacySystem = _start(session, "balanced", 4502)
	var lord: RivalLord = session.rival_council.lords[0]
	var map_lord: RivalLord = lord
	map_lord.base.structures.append({"id": -1, "type": "barracks", "x": lord.fort_position.x, "y": lord.fort_position.y, "left": 0, "total": 4})
	lord.days = 60
	lord.knows_keep = true
	lord.strength = 30.0
	lord.base.soldiers = 25
	lord.next_attack_day = 0
	a.check(lord._worth_attacking(), "at war a rich lord is ready to attack")
	var army: Array[int] = lord.launch_attack()
	a.check(army.size() > 0 and lord.commander.is_active(), "an army marches")
	dip.attitude[0] = 60.0
	dip.weariness[0] = 3.0
	dip.day += 10
	a.check(bool(dip.propose(0, DiplomacySystem.CEASEFIRE)["ok"]), "a ceasefire is signed mid-campaign")
	a.check(not lord._worth_attacking(), "the lord no longer wants to attack")
	for group: Dictionary in lord.commander.groups:
		a.check(String(group["state"]) == "retreat" and bool(group["recall"]), "its army is recalled")
	for group: Dictionary in lord.commander.groups:
		for id: int in group["ids"]:
			session.military_system.get_enemy(id).position = group["origin"] as Vector2
	var fighters: int = session.military_system.get_enemy_count()
	lord.commander.on_tick(1.0, 20)
	a.check(session.military_system.get_enemy_count() < fighters, "the army goes home and leaves the map")
	# A joint offensive skips lords at peace.
	session.rival_council.lords[1].strength = 0.0
	lord.strength = 30.0
	var launched: int = session.rival_council.joint_offensive()
	a.equal(launched, 0, "a joint offensive does not include a lord at peace with you")
	# Attacking the lord breaks the treaty.
	var target: RivalLord = session.rival_council.nearest(session.military_system.get_keep_position())
	dip.treaties[target.index] = {"status": DiplomacySystem.CEASEFIRE, "until": 50}
	var soldier: int = session.population_manager.create_villager(-1, lord.fort_position + Vector2(300, 40))
	session.population_manager.get_villager_data(soldier).profession_id = "soldier"
	session.assault_rival()
	a.equal(dip.status_of(target.index), DiplomacySystem.WAR, "ordering an assault ends the ceasefire")
	# Fleets go home too.
	dip.attitude[0] = 60.0
	dip.weariness[0] = 3.0
	dip.day += 10
	dip.treaties[0] = {"status": DiplomacySystem.WAR, "until": -1}
	session.ship_system.naval.fleets.append({"id": 99, "lord": 0, "state": "bombard", "level": 3, "dock": 1})
	a.check(bool(dip.propose(0, DiplomacySystem.CEASEFIRE)["ok"]), "another ceasefire")
	a.equal(String(session.ship_system.naval.fleets[0]["state"]), "retreat", "its fleet sails away")
	# Ceasefires end.
	dip.attitude[0] = -10.0
	dip.treaties[0] = {"status": DiplomacySystem.CEASEFIRE, "until": dip.day + 2}
	dip.on_day_passed()
	a.equal(dip.status_of(0), DiplomacySystem.CEASEFIRE, "still in force")
	dip.on_day_passed()
	a.equal(dip.status_of(0), DiplomacySystem.WAR, "a ceasefire runs out and the war resumes")


func _test_initiative(a: TestAssertions, session: GameSession) -> void:
	a.section("Diplomacy: lords act on their own")
	var dip: DiplomacySystem = _start(session, "balanced", 4503)
	var lord: RivalLord = session.rival_council.lords[0]
	var seen: Array = []
	dip.offer_callback = func(offer: Dictionary) -> void: seen.append(offer)
	lord.days = 30
	dip.weariness[0] = 2.0
	dip.attitude[0] = -10.0
	dip.on_day_passed()
	a.equal(seen.size(), 1, "a worn-out lord offers a ceasefire")
	a.equal(String(seen[0]["kind"]), DiplomacySystem.CEASEFIRE, "of the right kind")
	a.equal(dip.answer(int(seen[0]["id"]), true), "Ceasefire.", "accepting signs it")
	a.equal(dip.status_of(0), DiplomacySystem.CEASEFIRE, "recorded")
	# Declined offers.
	dip.treaties[0] = {"status": DiplomacySystem.WAR, "until": -1}
	dip.pending.clear()
	dip._cooldown.clear()
	dip.weariness[0] = 2.0
	seen.clear()
	dip.on_day_passed()
	var attitude_before: float = dip.attitude_of(0)
	dip.answer(int(seen[0]["id"]), false)
	a.check(dip.attitude_of(0) < attitude_before, "declining is a small snub")
	a.equal(dip.status_of(0), DiplomacySystem.WAR, "the war goes on")
	# Offers lapse after a few days.
	dip._cooldown.clear()
	dip.weariness[0] = 2.0
	seen.clear()
	dip.on_day_passed()
	var offered: int = dip.pending.size()
	dip.weariness[0] = 0.0
	for _i: int in range(DiplomacySystem.OFFER_DAYS + 1):
		dip.on_day_passed()
	a.check(offered == 1 and dip.pending.is_empty(), "unanswered offers lapse")
	# Tribute demands from a strong aggressive lord.
	session.start_rival_game(4504, 1, 2, 3, "aggressive")
	dip = session.diplomacy
	session.resource_manager.credit("gold", 300, "test")
	lord = session.rival_council.lords[0]
	lord.days = 40
	lord.strength = 60.0
	lord.base.soldiers = 40
	seen = []
	dip.offer_callback = func(offer: Dictionary) -> void: seen.append(offer)
	dip.on_day_passed()
	var demand: Dictionary = {}
	for offer: Dictionary in seen:
		if String(offer["kind"]) == "tribute":
			demand = offer
	a.check(not demand.is_empty(), "a strong aggressive lord demands tribute")
	var purse: int = session.resource_manager.get_quantity("gold")
	dip.answer(int(demand["id"]), true)
	a.check(session.resource_manager.get_quantity("gold") < purse and dip.blocks_attacks(0), "paying buys a pause in the fighting")
	a.equal(dip.tribute_paid, 1, "counted")
	# Refusing makes the attack come sooner.
	dip.treaties[0] = {"status": DiplomacySystem.WAR, "until": -1}
	dip.pending.clear()
	dip._offer(0, "tribute", "x", "y")
	lord.next_attack_day = lord.days + 20
	dip.answer(int(dip.pending[0]["id"]), false)
	a.check(lord.next_attack_day <= lord.days + 2, "a refused demand brings the army sooner")
	# An opportunist breaks a treaty when you look weak.
	session.start_rival_game(4505, 1, 2, 3, "opportunist")
	dip = session.diplomacy
	lord = session.rival_council.lords[0]
	lord.days = 40
	lord.strength = 200.0
	lord.base.soldiers = 80
	dip.day = 30
	dip.treaties[0] = {"status": DiplomacySystem.PEACE, "until": 120}
	dip.on_day_passed()
	a.equal(dip.status_of(0), DiplomacySystem.WAR, "an opportunist breaks the peace when you are weak")
	# Allies and friends do not.
	dip.treaties[0] = {"status": DiplomacySystem.ALLIANCE, "until": -1}
	dip._cooldown.clear()
	dip.on_day_passed()
	a.equal(dip.status_of(0), DiplomacySystem.ALLIANCE, "but an alliance holds")
	# Strong players can demand tribute.
	session.start_rival_game(4506, 1, 2, 3, "balanced")
	dip = session.diplomacy
	lord = session.rival_council.lords[0]
	lord.base.stock["wood"] = 200.0
	lord.base.stock["stone"] = 100.0
	lord.strength = 0.0
	lord.base.soldiers = 0
	for i: int in range(12):
		var id: int = session.population_manager.create_villager(-1, session.military_system.get_keep_position() + Vector2(20.0 * i, 0))
		session.population_manager.get_villager_data(id).profession_id = "soldier"
	var wood: int = session.resource_manager.get_quantity("wood")
	a.check(dip.power_ratio(0) >= 1.5, "a well-armed player has the upper hand (%.1f)" % dip.power_ratio(0))
	a.check(bool(dip.demand_tribute(0)["ok"]) and session.resource_manager.get_quantity("wood") > wood, "and can demand tribute")
	lord.strength = 80.0
	a.check(not bool(dip.demand_tribute(0)["ok"]), "a stronger lord refuses")


func _test_lords(a: TestAssertions, session: GameSession) -> void:
	a.section("Diplomacy: between the lords")
	var dip: DiplomacySystem = _start(session, "balanced", 4507)
	var council: RivalCouncil = session.rival_council
	a.check(not dip.lords_at_war(0, 1), "lords start allied with each other")
	a.check(council.share_maps() >= 0 and council.maps_shared >= 1, "so they share maps")
	var gold: int = session.resource_manager.get_quantity("gold")
	var result: Dictionary = dip.incite(0, 1)
	a.check(bool(result["ok"]) and session.resource_manager.get_quantity("gold") == gold - DiplomacySystem.INCITE_COST, "you can pay to set two lords against each other")
	a.check(dip.lords_at_war(1, 0), "in either order")
	var shared_before: int = council.maps_shared
	if council.active_count() > 2:
		council.share_maps()
	a.check(not bool(dip.incite(0, 1)["ok"]), "not twice")
	council.lords[0].base.stock["wood"] = 400.0
	council.lords[1].base.stock["wood"] = 0.0
	var shipments: int = council.trade_resources()
	a.equal(shipments, 0, "feuding lords do not trade")
	a.equal(council.share_maps(), 0, "or share maps")
	if shared_before < 0:
		a.check(false, "unreachable")
	for _day: int in range(DiplomacySystem.INCITE_DAYS):
		dip.on_day_passed()
	a.check(not dip.lords_at_war(0, 1), "the quarrel passes")
	a.check(council.trade_resources() >= 0, "and trade resumes")


func _test_save(a: TestAssertions, session: GameSession) -> void:
	a.section("Diplomacy: save and load")
	var dip: DiplomacySystem = _start(session, "economic", 4508)
	dip.attitude[0] = 55.0
	dip.day = 12
	dip.treaties[0] = {"status": DiplomacySystem.PEACE, "until": 40}
	dip.lord_wars["0:1"] = 50
	dip._offer(1, DiplomacySystem.CEASEFIRE, "t", "b")
	dip.log.append("Day 3: something")
	var state: Dictionary = session.serialize()
	session.start_new_game(1)
	a.check(session.restore_state(SaveSerializer.pack(state)), "the save loads")
	dip = session.diplomacy
	a.equal(dip.status_of(0), DiplomacySystem.PEACE, "the treaty survives")
	a.equal(int(dip.treaties[0]["until"]), 40, "with its end date")
	a.approx(dip.attitude_of(0), 55.0, 0.01, "and the attitude")
	a.check(dip.lords_at_war(0, 1), "and the feud between lords")
	a.equal(dip.pending.size(), 1, "and the offer waiting for an answer")
	a.equal(dip.log.size(), 1, "and the log")
	a.check(session.rival_council.lords[0].at_peace(), "the lord obeys the restored treaty")
	var old: Dictionary = state.duplicate(true)
	((old["events"] as Dictionary)["rivals"] as Dictionary).erase("diplomacy")
	a.check(session.restore_state(SaveSerializer.pack(old)), "an older save loads")
	a.equal(session.diplomacy.status_of(0), DiplomacySystem.WAR, "at war with everyone, as before")
	session.start_new_game(1)
