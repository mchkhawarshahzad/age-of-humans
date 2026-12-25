class_name TestDecisions
extends RefCounted

## Decision events, the choice dialog and the diplomacy window.


func run(a: TestAssertions, session: GameSession) -> void:
	_test_events(a, session)
	_test_dialogs(a, session)
	_test_save(a, session)


func _give(res: ResourceManager, id: String, amount: int) -> void:
	res.credit(id, amount, "test:%d" % Time.get_ticks_usec())


func _stock(session: GameSession) -> void:
	for entry: Array in [["gold", 300], ["food", 300], ["wood", 200]]:
		_give(session.resource_manager, String(entry[0]), int(entry[1]))


func _test_events(a: TestAssertions, session: GameSession) -> void:
	a.section("Decision events")
	session.start_new_game(41)
	var dec: DecisionEvents = session.decisions
	a.check(not dec.enabled, "they stay off in headless runs unless a test turns them on")
	dec.enabled = true
	dec.present_callback = Callable()
	_stock(session)
	var res: ResourceManager = session.resource_manager
	var people: PopulationManager = session.population_manager
	# Refugees.
	var before_people: int = people.get_population_count()
	var food: int = res.get_quantity("food")
	a.check(dec.trigger("refugees"), "refugees arrive")
	a.check(not dec.trigger("merchant"), "only one event at a time")
	var info: Dictionary = dec.describe("refugees", dec.pending["params"] as Dictionary)
	a.equal((info["options"] as Array).size(), 3, "three answers")
	var count: int = int((dec.pending["params"] as Dictionary)["count"])
	dec.choose(0)
	a.equal(people.get_population_count(), before_people + count, "taking them in adds villagers")
	a.equal(res.get_quantity("food"), food - count * 8, "and costs food")
	dec.last_day = -100
	dec.trigger("refugees")
	count = int((dec.pending["params"] as Dictionary)["count"])
	var soldiers: int = session.military_system.get_soldier_ids().size()
	dec.choose(1)
	a.equal(session.military_system.get_soldier_ids().size(), soldiers + count / 2, "or as soldiers")
	dec.trigger("refugees")
	var pop_now: int = people.get_population_count()
	dec.choose(2)
	a.equal(people.get_population_count(), pop_now, "turning them away changes nothing")
	# Merchant.
	var wood: int = res.get_quantity("wood")
	var gold: int = res.get_quantity("gold")
	dec.trigger("merchant")
	var params: Dictionary = (dec.pending["params"] as Dictionary).duplicate()
	dec.choose(0)
	a.equal(res.get_quantity("wood"), wood + int(params["wood"]), "buying brings the wood")
	a.equal(res.get_quantity("gold"), gold - int(params["price"]), "for the price")
	var wins: int = 0
	var losses: int = 0
	for _i: int in range(30):
		dec.trigger("merchant")
		var wood_before: int = res.get_quantity("wood")
		dec.choose(1)
		if res.get_quantity("wood") > wood_before:
			wins += 1
		else:
			losses += 1
		_give(res, "gold", 100)
		res.debit("wood", maxi(1, res.get_quantity("wood") - 100), "drain%d" % Time.get_ticks_usec())
	a.check(wins >= 5 and losses >= 5, "haggling is a gamble (%d won, %d lost)" % [wins, losses])
	# Bandits.
	var gold_b: int = res.get_quantity("gold")
	dec.trigger("bandits")
	var bandit: Dictionary = (dec.pending["params"] as Dictionary).duplicate()
	var enemies: int = session.military_system.get_enemy_count()
	dec.choose(0)
	a.equal(res.get_quantity("gold"), gold_b - int(bandit["gold"]), "paying costs the gold")
	a.equal(session.military_system.get_enemy_count(), enemies, "and no one attacks")
	dec.trigger("bandits")
	dec.choose(1)
	a.check(session.military_system.get_enemy_count() > enemies, "refusing brings the bandits")
	session.military_system.clear()
	var attacks: int = 0
	for _i: int in range(24):
		dec.trigger("bandits")
		dec.choose(2)
		if session.military_system.get_enemy_count() > 0:
			attacks += 1
			session.military_system.clear()
		_give(res, "gold", 100)
	a.check(attacks >= 2 and attacks <= 14, "a bribe usually works (%d of 24 failed)" % attacks)
	# Fever, feast, veteran, expedition.
	var food_f: int = res.get_quantity("food")
	dec.trigger("fever_rumour")
	dec.choose(0)
	a.equal(res.get_quantity("food"), food_f - 30, "quarantine costs food")
	dec.trigger("fever_rumour")
	dec.choose(1)
	a.check(dec.history.back().contains("fever"), "ignoring the fever lets it spread")
	var soldiers_v: int = session.military_system.get_soldier_ids().size()
	dec.trigger("veteran")
	dec.choose(0)
	a.equal(session.military_system.get_soldier_ids().size(), soldiers_v + 1, "a hired veteran is a soldier")
	dec.trigger("veteran")
	dec.choose(1)
	a.equal(session.military_system.get_soldier_ids().size(), soldiers_v + 1, "sent away, he is not")
	var gold_e: int = res.get_quantity("gold")
	var found: int = 0
	for _i: int in range(30):
		dec.trigger("expedition")
		var before: int = res.get_quantity("gold")
		dec.choose(0)
		if res.get_quantity("gold") > before:
			found += 1
		_give(res, "gold", 200)
	a.check(found >= 6 and found <= 24, "the expedition is a gamble (%d of 30 paid)" % found)
	if gold_e < 0:
		a.check(false, "unreachable")
	var fest: Array[bool] = [false]
	var token: Callable = func() -> void: fest[0] = true
	EventBus.command_hold_festival.connect(token)
	dec.trigger("feast")
	dec.choose(0)
	EventBus.command_hold_festival.disconnect(token)
	a.check(fest[0], "the feast starts a festival")
	# Lapse and cadence.
	dec.last_day = -100
	dec.trigger("veteran")
	for _i: int in range(DecisionEvents.EXPIRY_DAYS):
		dec.on_day_passed()
	a.check(dec.pending.is_empty(), "an unanswered event lapses to its default")
	var raised: int = 0
	dec.reset()
	dec.rng.seed = 7
	for _i: int in range(200):
		dec.on_day_passed()
		if not dec.pending.is_empty():
			raised += 1
			dec.choose(int(dec.describe(String(dec.pending["id"]), dec.pending["params"] as Dictionary)["default"]))
	a.check(raised >= 8 and raised <= 22, "over 200 days they come now and then (%d)" % raised)
	dec.enabled = false
	dec.reset()
	for _i: int in range(60):
		dec.on_day_passed()
	a.check(dec.pending.is_empty(), "and never when switched off")
	session.military_system.clear()
	dec.enabled = false
	dec.reset()


func _test_dialogs(a: TestAssertions, session: GameSession) -> void:
	a.section("Choice dialog and diplomacy window")
	session.start_rival_game(4601, 1, 2, 3, "economic")
	_stock(session)
	var hud: HUD = session.hud
	var choice: ChoiceDialog = hud.choice_dialog
	a.check(choice != null and hud.diplomacy_dialog != null, "the HUD has both dialogs")
	var picked: Array = []
	choice.present({"title": "T", "body": "B", "options": [{"label": "One"}, {"label": "Two"}], "default": 1, "on_choice": func(i: int) -> void: picked.append(i)})
	choice.present({"title": "T2", "body": "B2", "options": [{"label": "Only"}], "default": 0, "on_choice": func(i: int) -> void: picked.append(10 + i)})
	a.check(choice.visible, "the dialog opens")
	a.equal(choice.option_box.get_child_count(), 2, "with a button per option")
	a.equal(choice.pending_count(), 2, "a second request waits")
	(choice.option_box.get_child(0) as Button).pressed.emit()
	a.equal(picked, [0], "pressing a button answers")
	a.equal(choice.title_label.text, "T2", "and the next request follows")
	choice.close_modal()
	a.equal(picked, [0, 10], "closing picks the default")
	a.check(not choice.visible and choice.pending_count() == 0, "and the queue is empty")
	# A lord's offer shows up as a decision.
	var dip: DiplomacySystem = session.diplomacy
	session.bind_offer_callback()
	dip._offer(0, DiplomacySystem.CEASEFIRE, "Ceasefire?", "Talk.")
	a.check(choice.visible and choice.title_label.text == "Ceasefire?", "a lord's offer is put to you")
	(choice.option_box.get_child(0) as Button).pressed.emit()
	a.equal(dip.status_of(0), DiplomacySystem.CEASEFIRE, "accepting signs the treaty")
	dip.treaties[0] = {"status": DiplomacySystem.WAR, "until": -1}
	dip._cooldown.clear()
	dip._offer(0, "tribute", "Pay up", "Gold.")
	choice.close_modal()
	a.equal(dip.status_of(0), DiplomacySystem.WAR, "closing a demand refuses it")
	# The diplomacy window.
	var window: DiplomacyDialog = hud.diplomacy_dialog
	EventBus.command_toggle_diplomacy.emit()
	a.check(window.visible, "N opens the window")
	var rows: int = window.rows_box.get_child_count()
	a.equal(rows, 2, "one row per lord")
	a.check(window.rows_box.get_child(0).find_children("*", "Button", true, false).size() >= 3, "each with several actions")
	var gold: int = session.resource_manager.get_quantity("gold")
	var gift: Button = null
	for node: Node in window.rows_box.get_child(0).find_children("*", "Button", true, false):
		if (node as Button).text.begins_with("Gift"):
			gift = node as Button
	a.check(gift != null, "a gift button exists")
	gift.pressed.emit()
	a.equal(session.resource_manager.get_quantity("gold"), gold - DiplomacySystem.GIFT_STEP, "pressing it sends the gift")
	a.check(window.message_label.text.begins_with("Gift sent"), "and the window says so")
	var propose: Button = null
	for node: Node in window.rows_box.get_child(0).find_children("*", "Button", true, false):
		if (node as Button).text.begins_with("Propose"):
			propose = node as Button
	a.check(propose != null and propose.text.contains("("), "a proposal button shows the lord's mood: %s" % propose.text)
	EventBus.command_toggle_diplomacy.emit()
	a.check(not window.visible, "N closes it")
	session.start_new_game(1)
	window.refresh()
	a.check(window.rows_box.get_child(0) is Label, "with no lords it says so")


func _test_save(a: TestAssertions, session: GameSession) -> void:
	a.section("Decision events: save and load")
	session.start_new_game(42)
	var dec: DecisionEvents = session.decisions
	dec.enabled = true
	dec.trigger("merchant")
	var params: Dictionary = (dec.pending["params"] as Dictionary).duplicate()
	var state: Dictionary = session.serialize()
	session.start_new_game(1)
	a.check(session.decisions.pending.is_empty(), "a new game has no event pending")
	var shown: Array = []
	session.decisions.present_callback = func(request: Dictionary) -> void: shown.append(request)
	a.check(session.restore_state(SaveSerializer.pack(state)), "the save loads")
	a.equal(String(session.decisions.pending.get("id", "")), "merchant", "the pending event survives")
	a.equal(int((session.decisions.pending["params"] as Dictionary)["wood"]), int(params["wood"]), "with its numbers")
	a.equal(session.hud.choice_dialog.pending_count() + shown.size() > 0, true, "and is put to you again")
	session.hud.choice_dialog.close_modal()
	session.decisions.enabled = false
	session.start_new_game(1)
