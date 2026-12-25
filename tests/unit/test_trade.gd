class_name TestTrade
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Market trading")
	session.start_new_game(7272)
	var trade: TradeSystem = session.trade_system
	var resources: ResourceManager = session.resource_manager
	a.check(trade != null, "trade system exists")
	a.check(trade.sell_price("wood") < trade.buy_price("wood"), "selling pays less than buying costs")
	if trade.has_market():
		a.check(true, "a market already stands")
	else:
		a.check(not bool(trade.buy("wood")["ok"]), "trading needs a market")
		var cell: Vector2i = Vector2i(-1, -1)
		for y: int in range(40, 90):
			for x: int in range(40, 90):
				if cell.x < 0 and bool(session.building_manager.validate_placement("market", Vector2i(x, y), 0).get("ok", false)):
					cell = Vector2i(x, y)
		a.check(cell.x >= 0, "found land for a market")
		if cell.x < 0:
			return
		session.building_manager.add_building("market", cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
	a.check(trade.has_market(), "a completed market enables trade")
	resources.credit("gold", 100, "test:trade:gold")
	var wood_before: int = resources.get_quantity("wood")
	var gold_before: int = resources.get_quantity("gold")
	a.check(bool(trade.buy("wood")["ok"]), "buying a lot of wood works")
	a.equal(resources.get_quantity("gold"), gold_before - trade.buy_price("wood"), "buying spends gold")
	a.equal(resources.get_quantity("wood"), wood_before + trade.lot_size, "buying adds goods")
	gold_before = resources.get_quantity("gold")
	a.check(bool(trade.sell("wood")["ok"]), "selling a lot of wood works")
	a.equal(resources.get_quantity("gold"), gold_before + trade.sell_price("wood"), "selling pays gold")
