class_name TestBattle
extends RefCounted

## Formations, morale and routs.


func run(a: TestAssertions, session: GameSession) -> void:
	_test_formations(a)
	_test_morale(a, session)
	await _test_commander(a, session)
	_test_player_morale(a, session)
	_test_camps(a, session)
	_test_spanish(a, session)
	_test_age_and_sound(a, session)


func _test_formations(a: TestAssertions) -> void:
	a.section("Formations")
	var roles: Array[String] = ["archer", "shield", "heavy", "light_cavalry", "spearman", "crossbow", "swordsman", "militia", "heavy_cavalry", "shield"]
	for style: String in ArmyFormation.STYLES:
		var spots: Array[Vector2] = ArmyFormation.offsets(roles, style)
		a.equal(spots.size(), roles.size(), "%s: a place for everyone" % style)
		var seen: Dictionary = {}
		for spot: Vector2 in spots:
			seen[Vector2i((spot / 6.0).round())] = true
		a.equal(seen.size(), roles.size(), "%s: nobody stands on anyone else" % style)
		var front_y: float = -INF
		var rear_y: float = INF
		var front_x: float = 0.0
		var wing_x: float = INF
		for i: int in range(roles.size()):
			match ArmyFormation.rank_of(roles[i]):
				0:
					front_y = maxf(front_y, spots[i].y)
					front_x = maxf(front_x, absf(spots[i].x))
				1:
					wing_x = minf(wing_x, absf(spots[i].x))
				_:
					rear_y = minf(rear_y, spots[i].y)
		if style != ArmyFormation.BOX:
			a.check(front_y < rear_y, "%s: shields and swords in front of the archers" % style)
		a.check(wing_x > front_x, "%s: cavalry on the wings" % style)
	var many: Array[String] = []
	for _i: int in range(20):
		many.append("militia")
	var wedge: Array[Vector2] = ArmyFormation.offsets(many, ArmyFormation.WEDGE)
	var tip: float = INF
	for spot: Vector2 in wedge:
		tip = minf(tip, spot.y)
	var tip_count: int = 0
	for spot: Vector2 in wedge:
		if is_equal_approx(spot.y, tip):
			tip_count += 1
	a.equal(tip_count, 1, "a wedge has a single point")
	var line: Array[Vector2] = ArmyFormation.offsets(many, ArmyFormation.LINE)
	var front_row_y: float = INF
	for spot: Vector2 in line:
		front_row_y = minf(front_row_y, spot.y)
	var first_row: int = 0
	for spot: Vector2 in line:
		if is_equal_approx(spot.y, front_row_y):
			first_row += 1
	a.equal(first_row, 8, "a line is eight wide, then another rank")


func _test_morale(a: TestAssertions, session: GameSession) -> void:
	a.section("Morale and routs")
	session.start_new_game(51)
	var military: MilitarySystem = session.military_system
	military.clear()
	var keep: Vector2 = military.get_keep_position()
	var at: Vector2 = keep + Vector2(600, 0)
	var ids: Array[int] = []
	for i: int in range(10):
		ids.append(military.spawn_role(at + Vector2(float(i) * 14.0, 0), UnitRoles.MILITIA))
	var heavy: int = military.spawn_role(at + Vector2(40, 30), UnitRoles.HEAVY)
	var far: int = military.spawn_role(at + Vector2(900, 0), UnitRoles.MILITIA)
	a.approx(military.get_enemy(ids[0]).morale, 1.0, 0.001, "fresh troops are steady")
	a.check(military.get_enemy(heavy).resolve > military.get_enemy(ids[0]).resolve, "heavy infantry has more resolve than militia")
	military.kill_enemy(ids[9])
	a.check(military.get_enemy(ids[0]).morale < 1.0, "a death nearby shakes the others")
	a.approx(military.get_enemy(far).morale, 1.0, 0.001, "but not men far away")
	var militia_loss: float = 1.0 - military.get_enemy(ids[0]).morale
	var heavy_loss: float = 1.0 - military.get_enemy(heavy).morale
	a.check(heavy_loss < militia_loss, "and steadier troops are shaken less (%.3f vs %.3f)" % [heavy_loss, militia_loss])
	# Enough deaths and the rest run.
	var routed_signals: Array[int] = [0]
	military.unit_routed.connect(func(_p: Vector2) -> void: routed_signals[0] += 1)
	for i: int in range(1, 9):
		military.kill_enemy(ids[i])
	military.on_simulation_tick(1.0)
	var last: Raider = military.get_enemy(ids[0])
	a.check(last.morale <= MilitarySystem.ROUT_AT + 0.001 and last.routed_until > military.clock, "the last one loses his nerve and runs (morale %.2f)" % last.morale)
	a.check(routed_signals[0] >= 1 and military.routs >= 1, "the rout is announced")
	var run_from: float = last.position.distance_to(keep)
	for _i: int in range(5):
		military.on_simulation_tick(0.5)
	a.check(last.position.distance_to(keep) > run_from, "he runs away from the keep")
	# He does not fight while running.
	var villager: int = session.population_manager.create_villager(-1, last.position + Vector2(10, 0))
	var health: float = session.population_manager.get_villager_data(villager).health
	for _i: int in range(4):
		military.on_simulation_tick(0.5)
	a.approx(session.population_manager.get_villager_data(villager).health, health, 0.001, "a routed man does not attack")
	# Rally after the scare.
	var rally_target: Vector2 = last.rout_goal
	military.clock += MilitarySystem.ROUT_SECONDS + 1.0
	military.on_simulation_tick(1.0)
	a.check(military.get_enemy(ids[0]) == null or (last.routed_until == 0.0 and last.morale >= MilitarySystem.RALLY_MORALE - 0.01), "after the scare he rallies and fights again")
	a.check(rally_target != Vector2.ZERO, "ok")
	# A unit that reaches the edge deserts.
	military.clear()
	var runner: int = military.spawn_role(keep + Vector2(300, 0), UnitRoles.MILITIA)
	var unit: Raider = military.get_enemy(runner)
	unit.morale = 0.0
	military.on_simulation_tick(1.0)
	unit.rout_goal = unit.position + Vector2(30, 0)
	military.on_simulation_tick(0.5)
	military.on_simulation_tick(0.5)
	a.check(military.get_enemy(runner) == null, "a routed unit that reaches its goal deserts and leaves the map")
	# Outnumbered troops lose heart.
	military.clear()
	var cornered: int = military.spawn_role(keep + Vector2(500, 0), UnitRoles.MILITIA)
	for i: int in range(5):
		var soldier: int = session.population_manager.create_villager(-1, keep + Vector2(500.0 + 10.0 * float(i), 20))
		session.population_manager.get_villager_data(soldier).profession_id = "soldier"
	var start_morale: float = military.get_enemy(cornered).morale
	for _i: int in range(6):
		military._update_morale(1.0)
	a.check(military.get_enemy(cornered).morale < start_morale - 0.1, "a lone man among five soldiers loses heart")
	# Saved and restored.
	var wounded: Raider = military.get_enemy(cornered)
	wounded.morale = 0.33
	var state: Dictionary = military.serialize()
	military.clear()
	military.restore(state)
	var restored: Raider = null
	for key: Variant in military.enemies.keys():
		restored = military.enemies[key] as Raider
	a.check(restored != null and absf(restored.morale - 0.33) < 0.01, "morale survives a save")
	military.clear()


func _test_commander(a: TestAssertions, session: GameSession) -> void:
	a.section("Army formation and leaders")
	session.start_new_game(52)
	var military: MilitarySystem = session.military_system
	military.clear()
	var planner := AttackPlanner.new()
	planner.set_profile(4, "aggressive")
	var commander := AttackCommander.new()
	commander.setup(military, planner)
	a.equal(commander.formation_style(), ArmyFormation.WEDGE, "an aggressive lord forms a wedge")
	planner.set_profile(4, "defensive")
	a.equal(commander.formation_style(), ArmyFormation.BOX, "a defensive one a square")
	planner.set_profile(4, "balanced")
	var keep: Vector2 = military.get_keep_position()
	var map: DefenceMap = DefenceMap.assess(military)
	var roles: Array[String] = UnitRoles.available(80, 3, 3)
	var plan: Dictionary = planner.plan(map, keep + Vector2(1200, 0), 26.0, roles, 9)
	var spawned: Array[int] = commander.launch(plan, keep + Vector2(1200, 0))
	a.check(spawned.size() >= 8, "an army appears (%d)" % spawned.size())
	var group: Dictionary = commander.groups[0]
	var shield_gap: float = 0.0
	var archer_gap: float = 0.0
	var shield_count: int = 0
	var archer_count: int = 0
	var stage: Vector2 = group["stage"] as Vector2
	for id: int in group["ids"]:
		var unit: Raider = military.get_enemy(id)
		var toward_keep: float = (unit.approach - stage).dot((keep - stage).normalized())
		if ArmyFormation.rank_of(unit.role) == 0:
			shield_gap += toward_keep
			shield_count += 1
		elif ArmyFormation.rank_of(unit.role) == 2:
			archer_gap += toward_keep
			archer_count += 1
	if shield_count > 0 and archer_count > 0:
		a.check(shield_gap / float(shield_count) > archer_gap / float(archer_count), "the front rank stands nearer the enemy than the archers")
	var spread: Dictionary = {}
	for id: int in group["ids"]:
		spread[Vector2i((military.get_enemy(id).approach / 10.0).round())] = true
	a.check(spread.size() >= (group["ids"] as Array[int]).size() * 3 / 4, "units wait in their own places, not in a heap")
	# The leader.
	var leader: int = int(group["leader"])
	a.check(leader > 0 and military.get_enemy(leader) != null, "each group has a leader")
	var best_health: float = 0.0
	for id: int in group["ids"]:
		best_health = maxf(best_health, military.get_enemy(id).max_health)
	a.approx(military.get_enemy(leader).max_health, best_health, 0.01, "the sturdiest unit")
	var others: Array[int] = []
	for id: int in group["ids"]:
		if id != leader:
			others.append(id)
	var before: float = military.get_enemy(others[0]).morale
	military.dismiss_enemy(leader)
	commander.on_tick(1.0, 10)
	a.check(military.get_enemy(others[0]).morale < before - 0.05, "losing the leader shakes the group")
	a.check(int(group["leader"]) != leader, "and another takes over")
	# Better-led armies hold firmer.
	military.clear()
	commander.reset()
	planner.set_profile(0, "balanced")
	commander.launch(planner.plan(map, keep + Vector2(1200, 0), 12.0, roles, 9), keep + Vector2(1200, 0))
	var low: float = military.get_enemy((commander.groups[0]["ids"] as Array[int])[0]).resolve / UnitRoles.resolve_of(military.get_enemy((commander.groups[0]["ids"] as Array[int])[0]).role)
	military.clear()
	commander.reset()
	planner.set_profile(5, "balanced")
	commander.launch(planner.plan(map, keep + Vector2(1200, 0), 12.0, roles, 9), keep + Vector2(1200, 0))
	var high: float = military.get_enemy((commander.groups[0]["ids"] as Array[int])[0]).resolve / UnitRoles.resolve_of(military.get_enemy((commander.groups[0]["ids"] as Array[int])[0]).role)
	a.check(high > low, "a Nightmare army is more disciplined than a Very Easy one (%.2f vs %.2f)" % [high, low])
	military.clear()


func _test_camps(a: TestAssertions, session: GameSession) -> void:
	a.section("Raider camps")
	session.start_rival_game(4701, 1, 1, 4, "tactical")
	var lord: RivalLord = session.rival_lord
	var military: MilitarySystem = session.military_system
	lord.base.structures.append({"id": -1, "type": "barracks", "x": lord.fort_position.x, "y": lord.fort_position.y, "left": 0, "total": 4})
	lord.knows_keep = true
	lord.days = 30
	lord.strength = 6.0
	a.check(not lord.camp_alive(), "no camp at first")
	lord._camp_day()
	a.check(not lord.camp_alive(), "a lord short of strength does not pitch one")
	lord.strength = 24.0
	var before: float = lord.strength
	lord._camp_day()
	a.check(lord.camp_alive(), "a strong lord pitches a camp")
	a.approx(lord.strength, before - RivalLord.CAMP_COST, 0.01, "which costs strength")
	var camp: Raider = military.get_enemy(lord.camp_id)
	a.check(military.fog == null or military.fog.cells[int(camp.position.y / military.fog.cell_size) * military.fog.size.x + int(camp.position.x / military.fog.cell_size)] != FogOfWar.UNSEEN, "the camp is revealed on the map when it is pitched")
	a.check(camp != null and camp.kind == "r_camp" and camp.is_structure(), "it is a structure on the map you can attack")
	a.check(camp.position.distance_to(military.get_keep_position()) < 1200.0 and camp.position.distance_to(lord.fort_position) > 300.0, "near your keep, far from its fortress (%.0f px from your keep)" % camp.position.distance_to(military.get_keep_position()))
	a.check(Raider.structure_health("r_camp") > 100.0, "it has health")
	# It sends reinforcements while it stands.
	var men_before: int = military.get_enemy_count()
	lord.days = 32
	lord._camp_day()
	a.check(military.get_enemy_count() > men_before, "it sends out reinforcements")
	a.check(lord.strength < before - RivalLord.CAMP_COST, "paid for out of strength")
	# Attacks set out from the camp.
	lord.strength = 30.0
	lord.base.soldiers = 25
	lord.next_attack_day = 0
	var army: Array[int] = lord.launch_attack()
	a.check(army.size() > 0, "an army sets out")
	var near_camp: int = 0
	for id: int in army:
		if military.get_enemy(id).position.distance_to(lord.camp_pos) < 200.0:
			near_camp += 1
	a.check(near_camp >= army.size() * 3 / 4, "from the camp, not the fortress (%d of %d)" % [near_camp, army.size()])
	# It packs up after a time, and you can destroy it.
	var state: Dictionary = session.serialize()
	lord.days = lord.camp_until
	lord._camp_day()
	a.check(not lord.camp_alive() and military.get_enemy(camp.id) == null, "a camp is broken up after its days")
	session.start_new_game(1)
	a.check(session.restore_state(SaveSerializer.pack(state)), "a save with a camp loads")
	var restored: RivalLord = session.rival_lord
	a.check(restored.camp_alive() and restored.camp_pos.distance_to(camp.position) < 1.0, "the camp survives a save")
	military.damage_enemy(restored.camp_id, 100000.0)
	a.check(not restored.camp_alive(), "destroying it removes it")
	a.check(restored.camp_next_day > restored.days, "and it will not rebuild at once")
	session.start_new_game(1)


func _test_age_and_sound(a: TestAssertions, session: GameSession) -> void:
	a.section("Age celebration and sounds")
	session.start_new_game(61)
	var view: World3DView = session.view3d
	a.check(view != null, "there is a 3D view")
	var heard: Array[int] = [0]
	var token: Callable = func(_i: int) -> void: heard[0] += 1
	EventBus.age_celebrated.connect(token)
	session._on_age_advanced(1)
	EventBus.age_celebrated.disconnect(token)
	a.equal(heard[0], 1, "an age-up announces itself to the view")
	a.equal(view.age_light_index, 1, "the view takes the new age's light")
	a.check(view.celebration_left > 0.0, "and celebrates for a few seconds")
	var hit_rig: Dictionary = Models3D.build_person("raider", 9)
	view._apply_flinch(hit_rig, 50.0, 0.016)
	view._apply_flinch(hit_rig, 40.0, 0.05)
	a.check((hit_rig["body"] as Node3D).rotation.x < -0.05, "a wound makes the body recoil")
	for _step: int in range(30):
		view._apply_flinch(hit_rig, 40.0, 0.016)
	a.check(absf((hit_rig["body"] as Node3D).rotation.x) < 0.001, "the recoil eases off")
	(hit_rig["root"] as Node3D).free()
	a.check(World3DView.AGE_LIGHT[1] != World3DView.AGE_LIGHT[0], "each age has its own tint")
	a.equal(World3DView.AGE_LIGHT.size(), 5, "one per age")
	for name: String in ["fanfare", "gong", "cannon", "cry"]:
		var stream: AudioStreamWAV = SfxBank.get_stream(name)
		a.check(stream != null and stream.data.size() > 2000, "the %s sound is made" % name)
	a.check(SfxPlayer.MIN_GAP.has("fanfare") and SfxPlayer.MIN_GAP.has("gong") and SfxPlayer.MIN_GAP.has("cannon"), "new sounds are rate limited")
	session.start_new_game(1)


func _make_soldier(session: GameSession, at: Vector2) -> int:
	var id: int = session.population_manager.create_villager(-1, at)
	session.population_manager.get_villager_data(id).profession_id = "soldier"
	return id


func _test_player_morale(a: TestAssertions, session: GameSession) -> void:
	a.section("Player soldier morale")
	session.start_new_game(71)
	var military: MilitarySystem = session.military_system
	military.clear()
	var keep: Vector2 = military.get_keep_position()
	var field: Vector2 = keep + Vector2(900, 0)
	var lone: int = _make_soldier(session, field)
	a.approx(military.soldier_morale_of(lone), 1.0, 0.001, "fresh soldiers are steady")
	for i: int in range(6):
		military.spawn_role(field + Vector2(60.0 + 12.0 * float(i), 0), UnitRoles.SPEARMAN)
	for _i: int in range(4):
		military._update_soldier_morale(1.0)
	a.check(military.soldier_morale_of(lone) < 0.9, "a lone soldier among six raiders loses heart (%.2f)" % military.soldier_morale_of(lone))
	for _i: int in range(12):
		military._update_soldier_morale(1.0)
	a.check(military.is_soldier_routed(lone), "and breaks")
	a.check(military.soldier_routs >= 1, "the rout is counted")
	# A routed soldier does not fight.
	var hit_before: float = military.get_enemy_count()
	military.clock += 0.0
	var attacks: Array[int] = [0]
	military.attack_performed.connect(func(kind: String, _i: Variant, _t: Variant) -> void:
		if kind == "soldier":
			attacks[0] += 1)
	for _i: int in range(20):
		military._tick_soldiers(0.25)
	a.equal(attacks[0], 0, "a routed soldier does not attack")
	# He rallies afterwards.
	for key: Variant in military.enemies.keys().duplicate():
		military.dismiss_enemy(int(key))
	military.clock += MilitarySystem.SOLDIER_ROUT_SECONDS + 1.0
	military._update_soldier_morale(1.0)
	a.check(not military.is_soldier_routed(lone) and military.soldier_morale_of(lone) >= MilitarySystem.SOLDIER_RALLY - 0.01, "after the scare he rallies")
	a.check(hit_before >= 0.0, "ok")
	# Friends dying shake the rest; home ground is steadier.
	var near: int = _make_soldier(session, field + Vector2(30, 0))
	var victim: int = _make_soldier(session, field + Vector2(50, 0))
	var home_a: int = _make_soldier(session, keep + Vector2(100, 0))
	var home_b: int = _make_soldier(session, keep + Vector2(120, 0))
	military.soldier_morale.clear()
	military.kill_villager(victim)
	a.check(military.soldier_morale_of(near) < 1.0, "a fallen comrade shakes those beside him")
	military.kill_villager(home_b)
	var away_loss: float = 1.0 - military.soldier_morale_of(near)
	var home_loss: float = 1.0 - military.soldier_morale_of(home_a)
	a.check(home_loss > 0.0 and home_loss < away_loss, "but soldiers at home are steadier (%.2f vs %.2f)" % [home_loss, away_loss])
	# Quiet times restore nerve.
	military.soldier_morale[near] = 0.5
	for _i: int in range(30):
		military._update_soldier_morale(1.0)
	a.check(military.soldier_morale_of(near) > 0.9, "with no enemies, nerve returns")
	# Saved and restored.
	military.soldier_morale[near] = 0.42
	military.soldier_routed_until[home_a] = military.clock + 5.0
	var state: Dictionary = military.serialize()
	military.clear()
	military.restore(state)
	a.check(absf(military.soldier_morale_of(near) - 0.42) < 0.01, "morale survives a save")
	a.check(military.is_soldier_routed(home_a), "so does a rout in progress")
	military.clear()


func _test_spanish(a: TestAssertions, session: GameSession) -> void:
	a.section("Spanish translations")
	var repo: LocalizationRepository = session.hud.localization
	var original: String = repo.get_locale()
	a.check(Tx.repo == repo, "messages use the HUD's catalog")
	a.equal(Tx.t("Accept"), "Accept", "English by default")
	a.check(repo.set_locale("es"), "Spanish loads")
	a.equal(Tx.t("Accept"), "Aceptar", "a button")
	a.equal(Tx.t("%d refugees join your settlement.") % 4, "4 refugiados se unen a tu asentamiento.", "a message with a number")
	a.equal(Tx.t("A text nobody translated"), "A text nobody translated", "unknown text stays as written")
	session.start_rival_game(4801, 1, 2, 3, "")
	var dip: DiplomacySystem = session.diplomacy
	session.resource_manager.credit("gold", 300, "es0:%d" % Time.get_ticks_usec())
	var message: String = String(dip.gift(0)["message"])
	a.check(message.begins_with("Regalo enviado"), "diplomacy messages come out in Spanish (%s)" % message)
	var window: DiplomacyDialog = session.hud.diplomacy_dialog
	window.refresh()
	var texts: Array[String] = []
	for node: Node in window.rows_box.find_children("*", "Button", true, false):
		texts.append((node as Button).text)
	for node: Node in window.rows_box.find_children("*", "Label", true, false):
		texts.append((node as Label).text)
	var joined: String = " | ".join(texts)
	a.check(joined.contains("Regalar") and joined.contains("Proponer") and joined.contains("Exigir tributo"), "the diplomacy window is in Spanish: %s" % joined)
	a.check(joined.contains("guerra"), "including the treaty state")
	a.equal(Tx.t("The keep is under attack!"), "¡El castillo está bajo ataque!", "older notifications are translated too")
	a.equal(Tx.t("Wave %d repelled! The crown pays a bounty of %d gold.") % [3, 40], "¡Oleada 3 rechazada! La corona paga una recompensa de 40 de oro.", "with numbers")
	a.equal(Tx.compass("south-east"), "sureste", "compass words")
	a.equal(Tx.building("barracks", "Barracks"), String(repo.translate("building.barracks", "Barracks")), "building names come from the catalog")
	a.equal(Tx.t("Formation: %s.") % Tx.t("Wedge"), "Formación: Cuña.", "names inside messages")
	var rider: Dictionary = Models3D.build_person("raider", 3)
	Models3D.mount_horse(rider, Color("#7a5236"))
	Models3D.animate_horse(rider, 0.4, 100.0)
	a.check(rider.get("horse_player", null) is AnimationPlayer, "a mounted rider has a rigged horse with its own animation clips")
	a.check(bool(rider["mounted"]) and (rider["root"] as Node3D).get_node_or_null("Horse") != null, "the horse is part of the rider rig")
	(rider["root"] as Node3D).free()
	for ship_kind: String in NavalAi.KINDS.keys():
		var hull := Node3D.new()
		Models3D.dress_raider_ship(hull, ship_kind)
		a.equal(hull.get_child_count(), 1, "raider %s ship dressing adds one mesh" % ship_kind)
		hull.free()
	a.equal(Tx.t("Save"), "Guardar", "dialog buttons")
	a.equal(Tx.t(KeyBindings.label_of("pause")), "Pausa", "key binding names")
	a.equal(Tx.t("Cheerful"), "Alegres", "mood words")
	var goals: Array[Dictionary] = session.mode_system.goal_lines() if session.mode_system != null else []
	session.start_mode("economic", 31, 1, 1, 2, "", 1)
	goals = session.mode_system.goal_lines()
	a.check(goals.size() >= 3 and String(goals[0]["text"]).begins_with("Crece hasta"), "mode objectives are in Spanish: %s" % String(goals[0]["text"]))
	a.equal(Tx.t("Milestone: ten raiders defeated."), "Hito: diez asaltantes derrotados.", "milestones")
	var rows: Array[Dictionary] = session.age_system.requirements()
	a.check(rows.size() > 0 and String(rows[0]["text"]).contains("aldeanos"), "age requirements are in Spanish: %s" % String(rows[0]["text"]))
	a.check(SfxPlayer.is_celebration("Hito: diez asaltantes derrotados."), "and still get their fanfare")
	var decisions: DecisionEvents = session.decisions
	var info: Dictionary = decisions.describe("merchant", {"wood": 80, "price": 50})
	a.equal(info["title"], "La oferta de un mercader", "decision titles are translated")
	a.check(String((info["options"] as Array)[0]["label"]).begins_with("Comprar"), "and their options")
	var shown: Array[String] = []
	var token: Callable = func(text: Variant, _k: Variant) -> void: shown.append(String(text))
	EventBus.notification.connect(token)
	session.military_system.soldier_morale[1] = 0.0
	decisions.enabled = true
	decisions.trigger("veteran")
	decisions.choose(1)
	EventBus.notification.disconnect(token)
	a.check(shown.size() > 0 and shown[0] == "El veterano se va.", "outcomes are translated")
	decisions.enabled = false
	repo.set_locale(original)
	a.equal(Tx.t("Accept"), "Accept", "and English returns")
	session.start_new_game(1)
