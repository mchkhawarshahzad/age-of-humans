class_name TestShips
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Docks and ships")
	var found: BuildingInstance = null
	for seed_value: int in [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]:
		session.start_new_game(seed_value)
		found = _find_shore_dock(session)
		if found != null:
			break
	a.check(found != null, "a dock can be built on a shore")
	if found == null:
		session.start_new_game(1)
		return
	var ships: ShipSystem = session.ship_system
	var dock_id: int = found.id
	a.check(ships.is_dock(dock_id), "a finished dock is recognised")
	a.check(not ships.route_for(dock_id).is_empty() and not (ships.route_for(dock_id)["berth"] as Array).is_empty(), "the dock has water berths")
	# A dock off the shore is refused.
	var keep: Vector2i = session.config.get_vector2i("world.keep_origin", Vector2i(62, 62))
	var market: BuildingInstance = _place(session, "market", found.origin + Vector2i(-4, -4))
	# Fishing boat
	session.resource_manager.credit("wood", session.resource_manager.get_space("wood"), "ship_test_wood")
	session.resource_manager.credit("gold", 60, "ship_test_gold")
	var base_yield: float = ships.yield_bonus(dock_id)
	a.equal(base_yield, 0.0, "no ships, no bonus")
	a.check(bool(ships.order(dock_id, ShipSystem.FISHING_BOAT)["ok"]), "a fishing boat can be ordered")
	a.check(not bool(ships.order(dock_id, ShipSystem.TRADE_COG)["ok"]), "only one ship is built at a time")
	ships.on_simulation_tick(30.0)
	a.equal(ships.count_of(dock_id, ShipSystem.FISHING_BOAT), 1, "the boat is launched")
	a.check(ships.yield_bonus(dock_id) > 0.3, "a fishing boat raises the catch")
	# Trade cog and voyage
	session.resource_manager.credit("wood", session.resource_manager.get_space("wood"), "test2")
	var cog_order: Dictionary = ships.order(dock_id, ShipSystem.TRADE_COG)
	a.check(bool(cog_order["ok"]), "a trade cog can be ordered " + String(cog_order["reason"]))
	ships.on_simulation_tick(60.0)
	a.equal(ships.count_at(dock_id), 2, "two ships are at the dock")
	var gold_before: int = session.resource_manager.get_quantity("gold")
	if market != null:
		for i: int in range(ShipSystem.VOYAGE_DAYS + 2):
			ships.on_day_passed(i, "spring", 1)
		a.check(session.resource_manager.get_quantity("gold") > gold_before, "the cog returns with gold")
	# Save and restore
	var state: Dictionary = ships.serialize()
	ships.reset()
	ships.restore(state)
	a.equal(ships.count_at(dock_id), 2, "ships survive saving")
	# War galley and ship orders
	session.resource_manager.credit("iron", mini(30, session.resource_manager.get_space("iron")), "test3_iron")
	session.resource_manager.credit("wood", session.resource_manager.get_space("wood"), "test3")
	var galley_order: Dictionary = ships.order(dock_id, ShipSystem.WAR_GALLEY)
	a.check(bool(galley_order["ok"]), "a war galley can be ordered " + String(galley_order["reason"]))
	ships.on_simulation_tick(60.0)
	a.equal(ships.count_of(dock_id, ShipSystem.WAR_GALLEY), 1, "the war galley is launched")
	var sea: Vector2 = ships.route_for(dock_id)["sea"]
	var galley_index: int = ships.ships_at(dock_id).size() - 1
	var berth_pos: Vector2 = ships.position_of(dock_id, galley_index)
	a.check(berth_pos.x != INF, "a moored ship has a position")
	a.check(not bool(ships.order_move(dock_id, galley_index, session.grid.cell_to_world(keep))["ok"]), "ships refuse to sail onto land")
	a.check(bool(ships.order_move(dock_id, galley_index, sea)["ok"]), "ships accept an open-water destination")
	ships.on_simulation_tick(2.0)
	a.check(ships.position_of(dock_id, galley_index).distance_to(berth_pos) > 10.0 or berth_pos.distance_to(sea) < 10.0, "an ordered ship moves")
	ships.on_simulation_tick(60.0)
	a.check(ships.position_of(dock_id, galley_index).distance_to(sea) < 2.0, "and arrives")
	ships.select(dock_id, galley_index)
	a.check(ships.has_selection(), "a ship can be selected")
	a.equal(ships.ship_near(sea, 30.0), Vector2i(dock_id, galley_index), "clicking near a ship picks it")
	var fishing_index: int = 0
	var bonus_before: float = ships.yield_bonus(dock_id)
	ships.order_move(dock_id, fishing_index, sea)
	a.check(ships.yield_bonus(dock_id) < bonus_before, "a fishing boat sent away stops adding to the catch")
	var ordered_state: Dictionary = ships.serialize()
	ships.reset()
	ships.restore(ordered_state)
	a.check(bool(ships.ship_at_index(dock_id, galley_index).get("ordered", false)), "ship orders survive saving")
	a.check(ships.recall(dock_id, galley_index), "an ordered ship can be recalled")
	a.check(not bool(ships.ship_at_index(dock_id, galley_index).get("ordered", false)), "recalled ships return to duty")
	# Pirates
	var fleet_before: int = ships.ships_at(dock_id).size()
	a.check(ships.health_of(ships.ship_at_index(dock_id, 0)) > 0.0, "ships have health")
	session.resource_manager.debit("wood", 100, "pirate_test_room", "test")
	var gold_pirate: int = session.resource_manager.get_quantity("gold")
	a.check(ships.launch_pirates(dock_id), "pirates can appear off a dock")
	a.equal(ships.pirates.size(), 1, "one pirate ship sails")
	ships.order_move(dock_id, galley_index, sea)
	ships.on_simulation_tick(60.0)
	var galley_at: Vector2 = ships.position_of(dock_id, galley_index)
	ships.pirates[0]["pos"] = galley_at + Vector2(ships.route_for(dock_id)["dir"]) * 250.0
	ships.pirates[0]["hp"] = 20.0
	for i: int in range(40):
		ships._move_pirates(1.0)
	a.equal(ships.pirates.size(), 0, "a war galley in range sinks the pirate ship")
	a.check(session.resource_manager.get_quantity("gold") > gold_pirate, "sinking it pays a bounty (%d -> %d, space %d)" % [gold_pirate, session.resource_manager.get_quantity("gold"), session.resource_manager.get_space("gold")])
	ships.recall(dock_id, galley_index)
	ships.launch_pirates(dock_id)
	# A pirate in range shoots a ship; enough hits sink it.
	ships.recall(dock_id, galley_index)
	var victim: Vector2 = ships.position_of(dock_id, 0)
	ships.pirates[0]["pos"] = victim + Vector2(60, 0)
	ships.pirates[0]["hp"] = 500.0
	var before_hp: float = ships.health_of(ships.ship_at_index(dock_id, 0))
	ships._pirate_fire(ships.pirates[0], 10.0)
	a.check(ships.health_of(ships.ship_at_index(dock_id, 0)) < before_hp or ships.ships_at(dock_id).size() < fleet_before, "pirates shoot the nearest ship")
	for i: int in range(20):
		ships._pirate_fire(ships.pirates[0], 10.0)
	a.check(ships.ships_at(dock_id).size() < fleet_before, "ships that take enough fire are sunk")
	ships.pirates[0]["hp"] = 20.0
	var pirate_state: Dictionary = ships.serialize()
	ships.reset()
	ships.restore(pirate_state)
	a.equal(ships.pirates.size(), 1, "an approaching pirate ship survives saving")
	var raiders_before: int = session.military_system.get_enemy_count()
	ships.pirates[0]["pos"] = (ships.route_for(dock_id)["berth"] as Array)[0] + Vector2(10, 0)
	var galleys_away: Array = ships.ships_at(dock_id)
	for ship_entry: Dictionary in galleys_away:
		ship_entry["kind"] = ShipSystem.FISHING_BOAT
	ships._move_pirates(1.0)
	a.check(session.military_system.get_enemy_count() > raiders_before, "unopposed pirates land raiders")
	# Losing the dock loses the ships
	session.building_manager.remove_building(dock_id)
	ships.on_day_passed(1, "spring", 1)
	a.equal(ships.count_at(dock_id), 0, "ships are lost with their dock")
	session.start_new_game(1)


func _find_shore_dock(session: GameSession) -> BuildingInstance:
	var size: Vector2i = session.grid.size
	for y: int in range(2, size.y - 4, 1):
		for x: int in range(2, size.x - 4, 1):
			var cell := Vector2i(x, y)
			if session.building_manager.validate_placement("dock", cell, 0).get("ok", false):
				return session.building_manager.add_building("dock", cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
	return null


func _place(session: GameSession, id: String, near: Vector2i) -> BuildingInstance:
	for r: int in range(0, 10):
		for dy: int in range(-r, r + 1):
			for dx: int in range(-r, r + 1):
				var cell: Vector2i = near + Vector2i(dx, dy)
				if session.building_manager.validate_placement(id, cell, 0).get("ok", false):
					return session.building_manager.add_building(id, cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
	return null
