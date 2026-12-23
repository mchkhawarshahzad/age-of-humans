class_name TestModes
extends RefCounted

## Enemy fleets (NavalAi) and the extra game modes (ModeSystem).


func run(a: TestAssertions, session: GameSession) -> void:
	await _test_naval(a, session)
	_test_modes(a, session)
	_test_koth(a, session)
	_test_save(a, session)


## Builds a finished dock on the first shore cell found; returns its id or -1.
func _dock(session: GameSession) -> int:
	var origin: Vector2i = session.config.get_vector2i("world.spawn_origin", Vector2i(59, 65))
	for radius: int in range(6, 60):
		for y: int in range(origin.y - radius, origin.y + radius + 1):
			for x: int in range(origin.x - radius, origin.x + radius + 1):
				if maxi(absi(x - origin.x), absi(y - origin.y)) != radius:
					continue
				if bool(session.building_manager.validate_placement("dock", Vector2i(x, y), 0).get("ok", false)):
					var instance: BuildingInstance = session.building_manager.add_building("dock", Vector2i(x, y), 0, GameEnums.BuildingState.UNDER_CONSTRUCTION, true, 0.0)
					if instance != null and session.building_manager.complete_building(instance.id):
						var route: Dictionary = session.ship_system.route_for(instance.id)
						if not (route["berth"] as Array).is_empty():
							session.ship_system.ships[instance.id] = []
							return instance.id
	return -1


func _run(session: GameSession, seconds: float) -> void:
	var elapsed: float = 0.0
	while elapsed < seconds:
		session.ship_system.on_simulation_tick(0.5)
		elapsed += 0.5


func _test_naval(a: TestAssertions, session: GameSession) -> void:
	a.section("Naval AI")
	session.next_map_type = "lakes"
	session.start_new_game(11)
	var ships: ShipSystem = session.ship_system
	var navy: NavalAi = ships.naval
	a.check(not navy.has_target(), "with no harbour a fleet has nowhere to go")
	a.equal(navy.launch(0, 4, AiProfile.personality("naval"), 12.0), 0.0, "and none sails")
	var dock: int = _dock(session)
	a.check(dock >= 0, "a dock stands on the shore")
	if dock < 0:
		return
	a.check(navy.has_target(), "a harbour is a target")
	a.equal(NavalAi.kind_cost("transport"), 3.0, "ships cost strength points")
	var small: Array[String] = navy.compose(3.0, 2, AiProfile.personality("naval"))
	a.check(small.size() >= 1 and not small.has("transport"), "a weak lord sends only warships")
	var big: Array[String] = navy.compose(16.0, 4, AiProfile.personality("naval"))
	a.check(big.has("transport") and big.size() >= 4, "a strong lord sends warships and a transport (%s)" % str(big))
	var spent: float = navy.launch(0, 4, AiProfile.personality("naval"), 16.0)
	a.check(spent > 8.0 and spent <= 16.001, "launching spends points (%.1f)" % spent)
	a.equal(navy.active_count(), 1, "one fleet is out")
	var fleet_ships: int = 0
	for pirate: Dictionary in ships.pirates:
		if pirate.has("fleet"):
			fleet_ships += 1
	a.check(fleet_ships >= 4, "its ships are on the water (%d)" % fleet_ships)
	# Save and restore mid-voyage.
	var saved: Dictionary = ships.serialize()
	ships.restore(saved)
	a.equal(navy.active_count(), 1, "the fleet survives a save")
	var restored_ships: int = 0
	for pirate: Dictionary in ships.pirates:
		if pirate.has("fleet") and NavalAi.KINDS.has(String(pirate["kind"])):
			restored_ships += 1
	a.equal(restored_ships, fleet_ships, "with every ship and kind")
	# Sail in, bombard, land.
	var enemies_before: int = session.military_system.get_enemy_count()
	var wood_before: int = session.resource_manager.get_quantity("wood")
	var hp_before: float = 0.0
	for instance: BuildingInstance in session.building_manager.get_all():
		hp_before += instance.health
	_run(session, 90.0)
	var state: String = String(navy.fleets[0]["state"]) if not navy.fleets.is_empty() else "gone"
	a.check(["bombard", "land", "retreat", "gone"].has(state), "the fleet reached its firing position (%s)" % state)
	var hp_after: float = 0.0
	for instance: BuildingInstance in session.building_manager.get_all():
		hp_after += instance.health
	a.check(hp_after < hp_before or session.military_system.get_enemy_count() > enemies_before, "it bombarded the shore or landed troops")
	_run(session, 120.0)
	a.check(navy.landed_marines > 0 or navy.active_count() == 0, "marines landed (%d) or the fleet gave up" % navy.landed_marines)
	if navy.landed_marines > 0:
		a.check(session.military_system.get_enemy_count() > enemies_before, "enemy soldiers stand on the shore")
	# A fleet losing badly pulls out.
	session.military_system.clear()
	ships.pirates.clear()
	navy.fleets.clear()
	if not navy.has_target():
		dock = _dock(session)  # the bombardment may have destroyed the first one
		a.check(dock >= 0, "a new dock is built after the bombardment")
	navy.launch(0, 5, AiProfile.personality("naval"), 18.0)
	var fleet: Dictionary = navy.fleets[0]
	_run(session, 20.0)
	var members: Array[Dictionary] = navy._ships_of(int(fleet["id"]))
	var killed: int = 0
	for ship: Dictionary in members:
		if killed < members.size() - 1:
			ship["hp"] = 0.0
			killed += 1
	_run(session, 2.0)
	a.check(String(fleet["state"]) == "retreat" or navy.active_count() == 0, "a fleet that lost most of its ships retreats")
	a.check(navy.sunk >= 1, "sunk ships are counted (%d)" % navy.sunk)
	_run(session, 200.0)
	a.equal(navy.active_count(), 0, "the survivors get away and the fleet is over")
	a.check(float(navy.heat.get(dock, 0.0)) > 0.0, "it remembers that harbour hit it hard")
	# A harbour that hurt them is avoided: with two docks the clean one is chosen.
	var second: int = _dock(session)
	if second >= 0 and second != dock:
		navy.heat[dock] = 3.0
		var picks: int = 0
		for _i: int in range(10):
			if navy.choose_dock(5) == second:
				picks += 1
		a.check(picks >= 8, "an expert fleet avoids the harbour that sank its last fleet (%d/10)" % picks)
	# The rival lord pays for a fleet out of its own strength and its own stock.
	session.start_rival_game(4403, 2, 1, 4, "naval")
	var lord: RivalLord = session.rival_lord
	a.check(session.ship_system.naval.launched == 0, "no free fleet at the start")
	lord.days = 30
	lord.fleet_next_day = 0
	lord.strength = 20.0
	lord.base.stock["wood"] = 200.0
	lord.base.stock["stone"] = 100.0
	var launched_with: Array = []
	lord.naval_launch = func(index: int, level: int, personality: Dictionary, points: float) -> float:
		launched_with.append([index, level, String(personality["id"]), points])
		return 8.0
	lord._maybe_send_fleet()
	a.check(lord.shipyard and float(lord.base.stock["wood"]) < 200.0, "the lord builds a shipyard from its stock")
	a.check(launched_with.size() == 1 and launched_with[0][2] == "naval", "the Naval personality sends a fleet")
	a.approx(lord.strength, 12.0, 0.01, "and the fleet is paid for in strength")
	a.check(lord.fleet_next_day > lord.days, "the next fleet comes later")
	lord._maybe_send_fleet()
	a.equal(launched_with.size(), 1, "not every day")
	session.start_new_game(1)


func _test_modes(a: TestAssertions, session: GameSession) -> void:
	a.section("Game modes")
	a.equal(ModeSystem.IDS.size(), 8, "eight modes")
	var defaults_first: int = session.raid_system.first_raid_day
	# Survival.
	a.check(session.start_mode(ModeSystem.SURVIVAL, 21, 1, 1, 2, "", 1), "Survival starts")
	var modes: ModeSystem = session.mode_system
	a.equal(modes.mode, ModeSystem.SURVIVAL, "the mode is set")
	a.check(session.raid_system.enabled and session.raid_system.first_raid_day < defaults_first, "raids start early")
	a.check(not session.goal_lines().is_empty(), "there is a goal line")
	for _day: int in range(59):
		modes.on_day_passed()
	a.check(not session.ending_system.ended, "59 days is not enough")
	modes.on_day_passed()
	a.check(session.ending_system.ended and session.ending_system.victory, "surviving 60 days wins")
	# A new normal game undoes the rule changes.
	session.start_new_game(2)
	a.equal(session.mode_system.mode, ModeSystem.CUSTOM, "a new game is a normal game again")
	a.equal(session.raid_system.first_raid_day, defaults_first, "raid timing is restored")
	# Fortress.
	a.check(session.start_mode(ModeSystem.FORTRESS, 22, 1, 1, 3, "", 1), "Fortress Defense starts")
	a.check(session.raid_system.first_raid_day <= 6 and session.raid_system.interval_days <= 6, "waves are early and frequent")
	a.equal(session.ending_system.victory_waves, 12, "twelve waves to repel")
	a.check(session.resource_manager.get_quantity("wood") >= 120, "a rich start")
	session.start_new_game(3)
	a.equal(session.ending_system.victory_waves, 3, "the normal wave goal is restored")
	# Economic.
	a.check(session.start_mode(ModeSystem.ECONOMIC, 23, 1, 1, 2, "", 1), "Economic Victory starts")
	a.check(not session.raid_system.enabled, "no raids")
	a.check(not session.mode_system._economic_met(), "the goals are not met at the start")
	session.resource_manager.credit("gold", 500, "test")
	a.check(not session.mode_system._economic_met(), "gold alone is not enough")
	a.equal(session.goal_lines().size() >= 3, true, "three goal lines")
	# Free building: a peaceful sandbox that cannot be lost.
	a.check(session.start_mode(ModeSystem.FREE, 24, 1, 1, 2, "", 1), "Free Building starts")
	a.check(session.ending_system.dismissed, "there is no end to it")
	session.ending_system.on_day_passed(1, "spring", 1)
	a.check(not session.ending_system.ended, "and no defeat")
	# Conquest.
	a.check(session.start_mode(ModeSystem.CONQUEST, 25, 1, 2, 3, "", 1), "Conquest starts")
	a.equal(session.rival_council.active_count(), 2, "with two rival lords")
	# Naval.
	a.check(session.start_mode(ModeSystem.NAVAL, 26, 1, 2, 3, "", 1), "Naval Conquest starts")
	a.equal(session.rival_council.lords[0].personality_id, "naval", "the first lord is a Naval one")
	a.equal(session.mode_system.mode, ModeSystem.NAVAL, "the mode is set")
	session.ship_system.naval.sunk = 10
	session.mode_system.on_day_passed()
	a.check(session.ending_system.ended and session.ending_system.victory, "sinking enough ships wins")
	a.check(not session.start_mode("nonsense", 1, 1, 1, 2, "", 1), "an unknown mode does not start")
	session.start_new_game(1)


func _test_koth(a: TestAssertions, session: GameSession) -> void:
	a.section("King of the Hill")
	a.check(session.start_mode(ModeSystem.KOTH, 31, 1, 2, 3, "", 1), "King of the Hill starts")
	var modes: ModeSystem = session.mode_system
	a.check(is_finite(modes.hill.x), "a hill is marked")
	a.check(modes.hill.distance_to(session.military_system.get_keep_position()) >= 600.0, "away from your keep")
	a.check(session.military_system.hill == modes.hill, "raiders know where it is")
	var counts: Vector2i = modes.hill_counts()
	a.check(counts.y >= 4, "a warband holds it (%d)" % counts.y)
	modes.on_day_passed()
	a.equal(modes.held, 0, "nothing is held while the enemy is on it")
	# Raiders go to the hill, not the keep.
	var military: MilitarySystem = session.military_system
	var scout: int = military.spawn_role(military.get_keep_position() + Vector2(300, 0), UnitRoles.MILITIA)
	var start: float = military.get_enemy(scout).position.distance_to(modes.hill)
	for _tick: int in range(40):
		military.on_simulation_tick(0.5)
	var unit: Raider = military.get_enemy(scout)
	a.check(unit == null or unit.position.distance_to(modes.hill) < start - 100.0, "enemy troops march to the hill")
	# Clear the hill and put soldiers on it.
	for key: Variant in military.enemies.keys().duplicate():
		var raider: Raider = military.enemies[key] as Raider
		if raider != null and raider.kind != "fort" and not session.rival_council.is_fort(int(key)):
			military.kill_enemy(int(key))
	for i: int in range(4):
		var id: int = session.population_manager.create_villager(-1, modes.hill + Vector2(20.0 * i, 0))
		session.population_manager.get_villager_data(id).profession_id = "soldier"
	a.equal(modes.hill_counts().x, 4, "four of your soldiers stand on it")
	var days_needed: int = int(ModeSystem.DEFS["koth"]["days"])
	for _day: int in range(days_needed - 1):
		modes.on_day_passed()
	a.equal(modes.held, days_needed - 1, "each quiet day counts")
	a.check(not session.ending_system.ended, "one day short")
	modes.on_day_passed()
	a.check(session.ending_system.ended and session.ending_system.victory, "holding it long enough wins")
	session.start_new_game(1)
	a.check(not is_finite(session.military_system.hill.x), "a new game clears the hill")


func _test_save(a: TestAssertions, session: GameSession) -> void:
	a.section("Modes: save and load")
	session.start_mode(ModeSystem.KOTH, 32, 1, 2, 3, "", 1)
	session.mode_system.held = 5
	session.mode_system.days_in_mode = 9
	var hill: Vector2 = session.mode_system.hill
	var state: Dictionary = session.serialize()
	session.start_new_game(1)
	a.equal(session.mode_system.mode, ModeSystem.CUSTOM, "a fresh game has no mode")
	a.check(session.restore_state(SaveSerializer.pack(state)), "the save loads")
	a.equal(session.mode_system.mode, ModeSystem.KOTH, "the mode survives a save")
	a.equal(session.mode_system.held, 5, "with the days held")
	a.check(session.mode_system.hill.distance_to(hill) < 1.0, "and the hill")
	a.check(session.military_system.hill.distance_to(hill) < 1.0, "which the raiders know")
	a.check(session.ending_system.rival_mode, "the clock still decides victory")
	var old: Dictionary = state.duplicate(true)
	(old["events"] as Dictionary).erase("mode")
	a.check(session.restore_state(SaveSerializer.pack(old)), "a save from before the modes loads")
	a.equal(session.mode_system.mode, ModeSystem.CUSTOM, "as a normal game")
	session.start_new_game(1)
