class_name TestAi
extends RefCounted

## The enemy AI: roles and counters, how attackers read your defences, plan an attack and run it
## (staging, flanks, retreat, regroup), the skill levels and personalities, and saving all of it.


func run(a: TestAssertions, session: GameSession) -> void:
	_test_roles(a, session)
	_test_profiles(a)
	_test_defence_map(a, session)
	_test_planner(a)
	check_counters(a, session)
	await _test_commander(a, session)
	await _test_raid_waves(a, session)
	await _test_rival_attack(a, session)
	_test_save_load(a, session)
	await _test_scale(a, session)


## Raises `towers` towers whose centres lie in `sector` as seen from the keep.
func _tower_row(session: GameSession, towers: int, sector: int) -> int:
	var origin: Vector2i = session.config.get_vector2i("world.spawn_origin", Vector2i(59, 65))
	var keep: Vector2 = session.military_system.get_keep_position()
	var placed: int = 0
	for radius: int in range(4, 24):
		for y: int in range(origin.y - radius, origin.y + radius + 1):
			for x: int in range(origin.x - radius, origin.x + radius + 1):
				if placed >= towers or maxi(absi(x - origin.x), absi(y - origin.y)) != radius:
					continue
				var cell := Vector2i(x, y)
				if not bool(session.building_manager.validate_placement("tower", cell, 0).get("ok", false)):
					continue
				var instance: BuildingInstance = session.building_manager.add_building("tower", cell, 0, GameEnums.BuildingState.UNDER_CONSTRUCTION, true, 0.0)
				if instance == null:
					continue
				if DefenceMap.sector_of(session.military_system.building_centre(instance), keep) != sector:
					session.building_manager.remove_building(instance.id)
					continue
				if session.building_manager.complete_building(instance.id):
					placed += 1
	return placed


func _test_roles(a: TestAssertions, session: GameSession) -> void:
	a.section("AI: unit roles and counters")
	a.equal(UnitRoles.ALL.size(), 9, "nine fighting roles")
	a.approx(UnitRoles.taken_factor(UnitRoles.LIGHT_CAVALRY, "spear"), 1.8, 0.001, "spears hurt cavalry")
	a.approx(UnitRoles.taken_factor(UnitRoles.SHIELD, "ranged"), 0.4, 0.001, "shields blunt arrows")
	a.check(UnitRoles.taken_factor(UnitRoles.HEAVY, "ranged") < 0.6, "heavy infantry shrugs off arrows")
	a.check(UnitRoles.attack_factor(UnitRoles.LIGHT_CAVALRY, "ranged") > 1.4, "cavalry runs down archers")
	a.check(UnitRoles.attack_factor(UnitRoles.SPEARMAN, "cavalry") > 1.5, "spearmen stop riders")
	a.check(UnitRoles.is_ranged(UnitRoles.CROSSBOW) and UnitRoles.kind_for(UnitRoles.CROSSBOW) == "raider_archer", "ranged roles use the archer model")
	a.check(not UnitRoles.unlocked(UnitRoles.HEAVY_CAVALRY, 5, 0, 1) and UnitRoles.unlocked(UnitRoles.HEAVY_CAVALRY, 60, 2, 3), "heavy cavalry has to be unlocked by days, tier and barracks")
	a.equal(UnitRoles.available(0, 0, 0).size(), 2, "a new lord has militia and archers only")
	a.check(UnitRoles.available(60, 3, 3).size() == 9, "a late lord can field everything")
	# The same blow lands differently by role.
	var military: MilitarySystem = session.military_system
	military.clear()
	var horse: int = military.spawn_role(Vector2(500, 500), UnitRoles.LIGHT_CAVALRY)
	var footman: int = military.spawn_role(Vector2(520, 500), UnitRoles.MILITIA)
	var shield: int = military.spawn_role(Vector2(540, 500), UnitRoles.SHIELD)
	military.damage_enemy(horse, 10.0, -1, "spear")
	military.damage_enemy(footman, 10.0, -1, "spear")
	military.damage_enemy(shield, 10.0, -1, "ranged")
	a.approx(military.get_enemy(horse).max_health - military.get_enemy(horse).health, 18.0, 0.01, "a spear does 1.8x to cavalry")
	a.approx(military.get_enemy(footman).max_health - military.get_enemy(footman).health, 10.0, 0.01, "and 1x to militia")
	a.approx(military.get_enemy(shield).max_health - military.get_enemy(shield).health, 4.0, 0.01, "an arrow does 0.4x to shield infantry")
	a.approx(military.get_enemy(horse).max_health, 80.0, 0.01, "roles set their own health")
	military.clear()


func _test_profiles(a: TestAssertions) -> void:
	a.section("AI: skill levels and personalities")
	a.equal(AiProfile.level_count(), 6, "six skill levels")
	a.equal(AiProfile.PERSONALITIES.size(), 9, "nine personalities")
	var previous_counter: float = -1.0
	var smarter: bool = true
	for index: int in range(AiProfile.level_count()):
		var level: Dictionary = AiProfile.level(index)
		smarter = smarter and float(level["counter"]) >= previous_counter
		previous_counter = float(level["counter"])
	a.check(smarter, "each level counters your army at least as well as the one before")
	a.equal(int(AiProfile.level(0)["groups"]), 1, "Very Easy attacks in one column")
	a.check(int(AiProfile.level(5)["groups"]) >= 3, "Nightmare attacks from several sides")
	a.check(float(AiProfile.level(0)["retreat"]) == 0.0 and float(AiProfile.level(5)["retreat"]) > 0.5, "Nightmare retreats to save its army; Very Easy fights to the end")
	a.check(float(AiProfile.level(5)["reaction"]) < float(AiProfile.level(0)["reaction"]), "higher levels decide faster")
	a.equal(AiProfile.level_for_legacy(1), 2, "old Normal is the Normal level")
	var seen: Dictionary = {}
	for seed_value: int in range(1, 40):
		seen[AiProfile.pick_for(seed_value, 0)] = true
	a.check(seen.size() >= 6, "map seeds produce many different rival personalities (%d)" % seen.size())
	var taken: Array[String] = []
	for slot: int in range(3):
		taken.append(AiProfile.pick_for(7, slot, taken))
	a.equal(taken.size(), 3, "three lords get three personalities")
	a.check(taken[0] != taken[1] and taken[1] != taken[2] and taken[0] != taken[2], "and they are different")


func _test_defence_map(a: TestAssertions, session: GameSession) -> void:
	a.section("AI: reading the defences")
	session.start_new_game(1)
	var plain: DefenceMap = DefenceMap.assess(session.military_system)
	a.equal(plain.defence.size(), DefenceMap.SECTORS, "eight sectors")
	var placed: int = _tower_row(session, 3, 0)
	a.check(placed >= 2, "towers were raised on the east side (%d)" % placed)
	var east: DefenceMap = DefenceMap.assess(session.military_system)
	a.check(east.defence[0] + east.defence[1] + east.defence[7] > plain.defence[0] + plain.defence[1] + plain.defence[7] + 4.0, "the map sees the strong east")
	a.check(not east.weakest(2).has(0), "east is not among the weakest sectors (%s)" % str(east.defence))
	a.equal(east.towers, placed, "it counts towers")
	a.equal(DefenceMap.sector_of(Vector2(100, 0), Vector2.ZERO), 0, "east is sector 0")
	a.equal(DefenceMap.sector_of(Vector2(0, 100), Vector2.ZERO), 2, "south is sector 2")


func _fake_map(soldiers: int, archers: int, towers: int = 0, walls: int = 0) -> DefenceMap:
	var map := DefenceMap.new()
	for _i: int in range(DefenceMap.SECTORS):
		map.defence.append(1.0)
		map.economy.append(0.0)
	map.soldiers = soldiers
	map.archers = archers
	map.towers = towers
	map.walls = walls
	return map


func check_counters(a: TestAssertions, session: GameSession) -> void:
	a.section("Rivals counter horsemen and siege")
	var planner := AttackPlanner.new()
	planner.set_profile(3, "balanced")
	var roles: Array[String] = [UnitRoles.SPEARMAN, UnitRoles.LIGHT_CAVALRY, UnitRoles.ARCHER, UnitRoles.SHIELD]
	var plain: Dictionary = planner.role_weights(_fake_map(6, 3), roles)
	var mounted: DefenceMap = _fake_map(6, 3)
	mounted.cavalry = 4
	var against_horse: Dictionary = planner.role_weights(mounted, roles)
	a.check(float(against_horse[UnitRoles.SPEARMAN]) > float(plain[UnitRoles.SPEARMAN]), "spearmen are favoured against horsemen")
	a.check(float(against_horse[UnitRoles.LIGHT_CAVALRY]) < float(plain[UnitRoles.LIGHT_CAVALRY]), "riders are not sent against horsemen")
	var engines: DefenceMap = _fake_map(6, 3)
	engines.siege = 2
	var against_siege: Dictionary = planner.role_weights(engines, roles)
	a.check(float(against_siege[UnitRoles.LIGHT_CAVALRY]) > float(plain[UnitRoles.LIGHT_CAVALRY]), "riders are favoured against siege engines")
	a.equal(DefenceMap.assess(session.military_system).cavalry, session.military_system.cavalry.size(), "the map counts the player's horsemen")


func _roles_of(counts: Dictionary, wanted: Array[String]) -> int:
	var total: int = 0
	for role: String in wanted:
		total += int(counts.get(role, 0))
	return total


func _test_planner(a: TestAssertions) -> void:
	a.section("AI: planning an attack")
	var all_roles: Array[String] = UnitRoles.available(80, 3, 3)
	var planner := AttackPlanner.new()
	planner.set_profile(4, "balanced")
	var rng := RandomNumberGenerator.new()
	var horse_vs_archers: int = 0
	var horse_vs_spears: int = 0
	var shots_vs_spears: int = 0
	var shots_vs_archers: int = 0
	for seed_value: int in range(40):
		rng.seed = seed_value
		horse_vs_archers += _roles_of(planner.compose(30.0, _fake_map(10, 7), all_roles, rng), [UnitRoles.LIGHT_CAVALRY, UnitRoles.HEAVY_CAVALRY, UnitRoles.SHIELD])
		rng.seed = seed_value
		horse_vs_spears += _roles_of(planner.compose(30.0, _fake_map(10, 1), all_roles, rng), [UnitRoles.LIGHT_CAVALRY, UnitRoles.HEAVY_CAVALRY, UnitRoles.SHIELD])
		rng.seed = seed_value
		shots_vs_spears += _roles_of(planner.compose(30.0, _fake_map(10, 1), all_roles, rng), [UnitRoles.ARCHER, UnitRoles.CROSSBOW])
		rng.seed = seed_value
		shots_vs_archers += _roles_of(planner.compose(30.0, _fake_map(10, 7), all_roles, rng), [UnitRoles.ARCHER, UnitRoles.CROSSBOW])
	a.check(horse_vs_archers > horse_vs_spears * 1.5, "against many archers it brings cavalry and shields (%d vs %d)" % [horse_vs_archers, horse_vs_spears])
	a.check(shots_vs_spears > shots_vs_archers * 1.3, "against spearmen it brings archers and crossbows (%d vs %d)" % [shots_vs_spears, shots_vs_archers])
	# A lower level ignores what you field.
	planner.set_profile(0, "balanced")
	var blind_a: int = 0
	var blind_b: int = 0
	for seed_value: int in range(40):
		rng.seed = seed_value
		blind_a += _roles_of(planner.compose(30.0, _fake_map(10, 7), all_roles, rng), [UnitRoles.LIGHT_CAVALRY, UnitRoles.HEAVY_CAVALRY, UnitRoles.SHIELD])
		rng.seed = seed_value
		blind_b += _roles_of(planner.compose(30.0, _fake_map(10, 1), all_roles, rng), [UnitRoles.LIGHT_CAVALRY, UnitRoles.HEAVY_CAVALRY, UnitRoles.SHIELD])
	a.equal(blind_a, blind_b, "Very Easy does not adapt its troops to yours")
	# Budget is respected and roles cost points.
	planner.set_profile(3, "balanced")
	rng.seed = 5
	var spent: Dictionary = planner.compose(20.0, _fake_map(8, 3), all_roles, rng)
	a.check(AttackPlanner.power_of(spent) <= 20.001 and AttackPlanner.power_of(spent) > 17.0, "an army spends its budget and no more (%.1f)" % AttackPlanner.power_of(spent))
	# Sides: it finds the soft flank and the flank count follows the level.
	var map: DefenceMap = _fake_map(6, 2, 6, 6)
	map.defence = [9.0, 8.0, 7.0, 1.0, 6.0, 9.0, 8.0, 7.0] as Array[float]
	planner.set_profile(5, "tactical")
	var plan: Dictionary = planner.plan(map, Vector2(900, 0), 30.0, all_roles, 11)
	a.check((plan["groups"] as Array).size() >= 2, "Nightmare against a defended keep splits into groups")
	a.equal(int((plan["groups"] as Array)[0]["sector"]), 3, "and the main group hits the weakest side")
	var apart: bool = true
	var sectors: Array[int] = []
	for group: Dictionary in plan["groups"]:
		for other: int in sectors:
			apart = apart and mini(absi(int(group["sector"]) - other), 8 - absi(int(group["sector"]) - other)) >= 2
		sectors.append(int(group["sector"]))
	a.check(apart, "flanks come from different directions")
	planner.set_profile(0, "tactical")
	a.equal(((planner.plan(map, Vector2(900, 0), 30.0, all_roles, 11))["groups"] as Array).size(), 1, "Very Easy sends one column")
	# Blurry scouting on low levels: it often misses the weak side.
	var hit: int = 0
	for seed_value: int in range(60):
		rng.seed = seed_value
		planner.set_profile(0, "balanced")
		if planner.choose_sectors(map, Vector2(900, 0), 1, rng)[0] == 3:
			hit += 1
	var exact: int = 0
	for seed_value: int in range(60):
		rng.seed = seed_value
		planner.set_profile(4, "balanced")
		if planner.choose_sectors(map, Vector2(900, 0), 1, rng)[0] == 3:
			exact += 1
	a.equal(exact, 60, "an Expert always finds the weakest side")
	a.check(hit < 55, "a Very Easy lord does not always find it (%d/60)" % hit)
	# Memory: a side that cost an army is avoided, and the memory fades.
	planner.set_profile(4, "balanced")
	planner.record(3, 12, 2, 10)
	rng.seed = 1
	a.check(planner.choose_sectors(map, Vector2(900, 0), 1, rng)[0] != 3, "after a bloody defeat it picks another side")
	for _day: int in range(30):
		planner.on_day()
	rng.seed = 1
	a.equal(planner.choose_sectors(map, Vector2(900, 0), 1, rng)[0], 3, "and forgets after a few weeks")
	# Timing: it waits until it is strong enough for what it saw.
	var fortified: DefenceMap = _fake_map(12, 4, 8, 12)
	fortified.defence = [20.0, 20.0, 20.0, 20.0, 20.0, 20.0, 20.0, 20.0] as Array[float]
	planner.set_profile(4, "balanced")
	a.check(not planner.ready(6.0, fortified, 3.0, 0), "a small army does not attack a fortress")
	a.check(planner.ready(80.0, fortified, 3.0, 0), "a big one does")
	a.check(planner.ready(6.0, fortified, 3.0, AttackPlanner.PATIENCE_DAYS), "and a lord that has waited long enough goes anyway")
	planner.set_profile(4, "opportunist")
	a.check(planner.ready(planner.required_power(fortified, 3.0) * 0.7, fortified, 3.0, 0, true), "an opportunist attacks sooner when you are busy")


func _flush(session: GameSession, frames: int = 2) -> void:
	for _frame: int in range(frames):
		await session.get_tree().physics_frame


func _test_commander(a: TestAssertions, session: GameSession) -> void:
	a.section("AI: staging, flanks, retreat and regroup")
	session.start_new_game(1)
	var military: MilitarySystem = session.military_system
	military.clear()
	var planner := AttackPlanner.new()
	planner.set_profile(4, "tactical")
	var commander := AttackCommander.new()
	commander.setup(military, planner)
	commander.keep_survivors = true
	var keep: Vector2 = military.get_keep_position()
	var map: DefenceMap = DefenceMap.assess(military)
	var all_roles: Array[String] = UnitRoles.available(80, 3, 3)
	var plan: Dictionary = planner.plan(map, keep + Vector2(1200, 0), 30.0, all_roles, 3)
	var groups_planned: int = (plan["groups"] as Array).size()
	var spawned: Array[int] = commander.launch(plan, keep + Vector2(1200, 0))
	a.check(spawned.size() >= 8, "an army appears (%d)" % spawned.size())
	a.equal(commander.groups.size(), groups_planned, "one group per planned group")
	var staged: int = 0
	for id: int in spawned:
		if is_finite(military.get_enemy(id).approach.x):
			staged += 1
	a.equal(staged, spawned.size(), "every unit has a staging point")
	var roles: Dictionary = {}
	for id: int in spawned:
		roles[military.get_enemy(id).role] = true
	a.check(roles.size() >= 3, "the army mixes troops (%d roles)" % roles.size())
	if groups_planned >= 2:
		var stages: Dictionary = {}
		for group: Dictionary in commander.groups:
			stages[Vector2i((group["stage"] as Vector2) / 50.0)] = true
		a.check(stages.size() >= 2, "groups stage at different points")
	# They march to the staging point and wait for each other.
	var first: Raider = military.get_enemy(spawned[0])
	var stage: Vector2 = first.approach
	var start_gap: float = first.position.distance_to(stage)
	for _tick: int in range(40):
		military.on_simulation_tick(0.5)
		await _flush(session, 1)
	a.check(first.position.distance_to(stage) < start_gap - 100.0 or is_finite(first.approach.x) == false, "units walk toward the staging point")
	# Once released the units drop the staging point and attack.
	for group: Dictionary in commander.groups:
		group["release"] = military.clock - 1.0
		group["until"] = military.clock - 1.0
	commander.on_tick(1.0, 20)
	var attacking: int = 0
	for id: int in commander.all_ids():
		if not is_finite(military.get_enemy(id).approach.x):
			attacking += 1
	a.equal(attacking, commander.alive_count(), "after the release they all attack")
	# Heavy losses: retreat toward the edge and heat the side.
	var group: Dictionary = commander.groups[0]
	for candidate: Dictionary in commander.groups:
		if (candidate["ids"] as Array[int]).size() > (group["ids"] as Array[int]).size():
			group = candidate
	var ids: Array[int] = group["ids"]
	var kill: int = ids.size() - maxi(3, ids.size() / 2)
	var sector: int = int(group["sector"])
	var sent: int = int(group["start"])
	for _i: int in range(kill):
		military.kill_enemy((group["ids"] as Array[int]).pop_back())
	commander.on_tick(1.0, 20)
	a.equal(String(group["state"]), "retreat", "a group that lost most of its men falls back")
	var runner: Raider = military.get_enemy((group["ids"] as Array[int])[0])
	a.check(runner != null and runner.scout_goal.distance_to(group["origin"] as Vector2) < 1.0, "heading for where it came from")
	a.check(planner.heat[sector] > 0.0 or sent < 4, "and the planner remembers the bad side")
	# At the edge it regroups, then returns from another side.
	for id: int in group["ids"]:
		military.get_enemy(id).position = group["origin"] as Vector2
	commander.on_tick(1.0, 20)
	a.equal(String(group["state"]), "regroup", "survivors regroup at the edge")
	group["until"] = military.clock - 1.0
	var old_sector: int = int(group["sector"])
	commander.on_tick(1.0, 21)
	a.equal(String(group["state"]), "stage", "and march out again")
	a.equal(int(group["tries"]), 1, "counting the second try")
	a.check(is_finite(military.get_enemy((group["ids"] as Array[int])[0]).approach.x), "toward a new staging point")
	a.check(int(group["sector"]) != old_sector or planner.heat[old_sector] == 0.0, "from another side if the first was costly")
	# A lord that never retreats (Very Easy) fights on.
	planner.set_profile(0, "aggressive")
	military.clear()
	commander.reset()
	var easy_plan: Dictionary = planner.plan(map, keep + Vector2(1200, 0), 16.0, all_roles, 4)
	commander.launch(easy_plan, keep + Vector2(1200, 0))
	var easy_group: Dictionary = commander.groups[0]
	easy_group["state"] = "assault"
	while (easy_group["ids"] as Array[int]).size() > 1:
		military.kill_enemy((easy_group["ids"] as Array[int]).pop_back())
	commander.on_tick(1.0, 5)
	a.equal(String(easy_group["state"]), "assault", "Very Easy never retreats")
	military.clear()
	commander.reset()


func _test_raid_waves(a: TestAssertions, session: GameSession) -> void:
	a.section("AI: raid waves")
	session.start_new_game(1)
	var raids: RaidSystem = session.raid_system
	var military: MilitarySystem = session.military_system
	raids.enabled = true
	raids.set_difficulty(2)
	raids.set_ai_level(4)
	var placed: int = _tower_row(session, 4, 0)
	a.check(placed >= 3, "four towers guard the east (%d)" % placed)
	var directions: Dictionary = {}
	var role_kinds: Dictionary = {}
	var east_waves: int = 0
	for wave_index: int in range(8):
		military.clear()
		raids.commander.reset()
		raids._days = 30 + wave_index * 14
		var spawned: Array[int] = raids.launch_wave()
		a.check(spawned.size() >= 1, "wave %d spawns" % raids.wave)
		for group: Dictionary in raids.commander.groups:
			directions[int(group["sector"])] = true
			if int(group["sector"]) == 0:
				east_waves += 1
		for id: int in spawned:
			var unit: Raider = military.get_enemy(id)
			if unit != null and unit.role != "":
				role_kinds[unit.role] = true
	a.check(directions.size() >= 2, "raids do not all come the same way (%d sides)" % directions.size())
	a.check(east_waves <= 3, "an Expert raid avoids the towered east most of the time (%d of 8)" % east_waves)
	a.check(role_kinds.size() >= 3, "waves bring different troops (%d roles)" % role_kinds.size())
	# The day before: scouts show up, then the wave follows the plan they made.
	military.clear()
	raids.reset()
	raids.set_ai_level(3)
	raids.next_raid_day = 10
	for day: int in range(9):
		raids.on_day_passed(day, "spring", 1)
	var scouts: int = 0
	for id: Variant in military.enemies.keys():
		var unit: Raider = military.enemies[id] as Raider
		if unit != null and unit.role == UnitRoles.LIGHT_CAVALRY and is_finite(unit.scout_goal.x):
			scouts += 1
	a.equal(scouts, 1, "a scout looks the settlement over the day before")
	a.check(not raids._pending.is_empty(), "the wave is planned from what the scouts saw")
	var planned_sector: int = int((raids._pending["groups"] as Array)[0]["sector"])
	raids.on_day_passed(9, "spring", 1)
	a.check(raids.wave == 1 and raids.commander.groups.size() >= 1, "the wave arrives")
	a.equal(int(raids.commander.groups[0]["sector"]), planned_sector, "from the side the scouts chose")
	var scouts_left: int = 0
	for id: Variant in military.enemies.keys():
		var unit: Raider = military.enemies[id] as Raider
		if unit != null and unit.role == UnitRoles.LIGHT_CAVALRY and is_finite(unit.scout_goal.x):
			scouts_left += 1
	a.equal(scouts_left, 0, "the scout is gone when the wave comes")
	# Fleeing raiders count as a repelled wave.
	var before_gold: int = session.resource_manager.get_quantity("gold")
	for id: int in raids.commander.all_ids():
		military.dismiss_enemy(id)
	raids._prune_active()
	a.check(session.resource_manager.get_quantity("gold") > before_gold, "a wave that flees still pays the bounty")
	military.clear()
	raids.reset()


func _test_rival_attack(a: TestAssertions, session: GameSession) -> void:
	a.section("AI: rival lords")
	session.start_rival_game(4301, 2, 1, 5, "tactical")
	var lord: RivalLord = session.rival_lord
	a.equal(lord.ai_level, 5, "Nightmare is selected")
	a.equal(lord.personality_id, "tactical", "with the chosen personality")
	a.equal(lord.personality_label(), "Tactical", "which has a name")
	for index: int in range(3):
		session.rival_council.lords[index].personality_id = session.rival_council.lords[index].personality_id
	session.start_rival_game(4301, 1, 3)
	var personalities: Dictionary = {}
	for ruler: RivalLord in session.rival_council.lords:
		personalities[ruler.personality_id] = true
	a.equal(personalities.size(), 3, "three lords, three personalities")
	session.start_rival_game(4301, 2, 1, 5, "tactical")
	lord = session.rival_lord
	lord.base.structures.append({"id": -1, "type": "barracks", "x": lord.fort_position.x, "y": lord.fort_position.y, "left": 0, "total": 4})
	lord.days = 60
	lord.knows_keep = true
	lord.strength = 30.0
	lord.base.soldiers = 25
	var before: float = lord.strength
	var army: Array[int] = lord.launch_attack()
	a.check(army.size() >= 6, "a rich lord sends a real army (%d)" % army.size())
	a.check(lord.strength < before - 5.0, "the army is paid for out of its strength (%.1f left of %.1f)" % [lord.strength, before])
	a.check(lord.last_plan != "", "the plan is recorded: %s" % lord.last_plan)
	var roles: Dictionary = {}
	for id: int in army:
		roles[session.military_system.get_enemy(id).role] = true
	a.check(roles.size() >= 3, "the army mixes troops (%d roles)" % roles.size())
	a.check(lord.commander.is_active(), "the commander runs the groups")
	# A weak lord does not suicide into a fortress.
	session.military_system.clear()
	lord.commander.reset()
	lord.strength = 4.0
	lord.next_attack_day = lord.days
	var tower_placed: int = _tower_row(session, 6, 4)
	a.check(tower_placed >= 3, "defences stand (%d)" % tower_placed)
	var map: DefenceMap = DefenceMap.assess(session.military_system)
	a.check(not lord.planner.ready(lord.attack_points(), map, 3.0, 0), "4 strength points do not take a towered keep")
	session.start_new_game(1)


func _test_save_load(a: TestAssertions, session: GameSession) -> void:
	a.section("AI: save and load")
	session.start_rival_game(4302, 2, 1, 4, "siege_master")
	var lord: RivalLord = session.rival_lord
	lord.base.structures.append({"id": -1, "type": "barracks", "x": lord.fort_position.x, "y": lord.fort_position.y, "left": 0, "total": 4})
	lord.days = 70
	lord.knows_keep = true
	lord.strength = 28.0
	lord.base.soldiers = 20
	var army: Array[int] = lord.launch_attack()
	a.check(army.size() > 0, "an attack is out")
	lord.planner.record(2, 10, 1, 70)
	var raids: RaidSystem = session.raid_system
	raids.enabled = true
	raids.reset()
	raids.set_ai_level(4)
	raids.next_raid_day = 5
	for day: int in range(4):
		raids.on_day_passed(day, "spring", 1)
	var state: Dictionary = session.serialize()
	var group_count: int = lord.commander.groups.size()
	var roles_before: Dictionary = {}
	for id: int in army:
		roles_before[id] = session.military_system.get_enemy(id).role
	var heat: float = lord.planner.heat[2]
	var pending_groups: int = (raids._pending.get("groups", []) as Array).size()
	a.check(session.restore_state(SaveSerializer.pack(state)), "the session restores")
	lord = session.rival_lord
	a.equal(lord.ai_level, 4, "skill level survives a save")
	a.equal(lord.personality_id, "siege_master", "personality survives a save")
	a.equal(lord.commander.groups.size(), group_count, "the attack groups survive a save")
	a.approx(lord.planner.heat[2], heat, 0.001, "the memory of a bad side survives a save")
	var same_roles: bool = true
	for id: int in roles_before.keys():
		var unit: Raider = session.military_system.get_enemy(id)
		same_roles = same_roles and unit != null and unit.role == roles_before[id]
	a.check(same_roles, "every soldier keeps its role")
	var staged: int = 0
	for id: int in lord.commander.all_ids():
		if is_finite(session.military_system.get_enemy(id).approach.x) or String(lord.commander.groups[0]["state"]) != "stage":
			staged += 1
	a.check(staged > 0, "units keep their marching orders")
	a.equal(session.raid_system.ai_level, 4, "raid skill survives a save")
	a.equal((session.raid_system._pending.get("groups", []) as Array).size(), pending_groups, "a planned wave survives a save")
	# An old save (no AI keys) still loads.
	var old: Dictionary = state.duplicate(true)
	(old["events"]["rival"] as Dictionary).erase("ai_level")
	(old["events"]["rival"] as Dictionary).erase("commander")
	(old["events"]["rival"] as Dictionary).erase("planner")
	(old["raids"] as Dictionary).erase("commander")
	(old["raids"] as Dictionary).erase("ai_level")
	a.check(session.restore_state(SaveSerializer.pack(old)), "a save from before the new AI still loads")
	a.check(session.rival_lord.ai_level >= 0, "with a skill level derived from its difficulty")
	session.start_new_game(1)


func _test_scale(a: TestAssertions, session: GameSession) -> void:
	a.section("AI: many units")
	session.start_new_game(1)
	var military: MilitarySystem = session.military_system
	military.clear()
	var keep: Vector2 = military.get_keep_position()
	var roles: Array[String] = UnitRoles.ALL
	for index: int in range(200):
		var id: int = military.spawn_role(keep + Vector2.from_angle(float(index) * 0.7) * (900.0 + float(index % 20) * 10.0), roles[index % roles.size()])
		var unit: Raider = military.get_enemy(id)
		if unit != null and index % 3 == 0:
			unit.approach = keep + Vector2.from_angle(float(index)) * 700.0
			unit.hold_until = military.clock + 30.0
	var started: int = Time.get_ticks_usec()
	for _tick: int in range(30):
		military.on_simulation_tick(0.1)
	var per_tick: float = float(Time.get_ticks_usec() - started) / 30000.0
	print("PERF 200 raiders: %.2f ms per military tick (headless)" % per_tick)
	a.check(per_tick < 30.0, "200 raiders tick in %.2f ms" % per_tick)
	military.clear()
