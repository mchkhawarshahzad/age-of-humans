class_name TradeSystem
extends RefCounted

## Buying and selling goods for gold in lots, once a market is standing.
## Buying costs the full lot price; selling pays `sell_ratio` of it.

var resource_manager: ResourceManager = null
var building_manager: BuildingManager = null
var lot_size: int = 10
var sell_ratio: float = 0.5
var research: ResearchSystem = null
var prices: Dictionary = {"wood": 20, "stone": 30, "iron": 60, "food": 15, "bread": 30, "meat": 30}


func setup(config: ConfigRepository, resources: ResourceManager, buildings: BuildingManager) -> void:
	resource_manager = resources
	building_manager = buildings
	lot_size = maxi(1, config.get_int("trade.lot_size", 10))
	sell_ratio = clampf(config.get_float("trade.sell_ratio", 0.5), 0.1, 1.0)
	for id: String in prices.keys():
		prices[id] = maxi(1, config.get_int("trade.prices." + id, int(prices[id])))


func has_market() -> bool:
	for instance: BuildingInstance in building_manager.get_all():
		if instance.definition_id == "market" and instance.is_complete():
			return true
	return false


func buy_price(resource_id: String) -> int:
	return int(prices.get(resource_id, 0))


func sell_price(resource_id: String) -> int:
	var posts: int = mini(building_manager.complete_count("trading_post"), 3)
	var ratio: float = clampf(sell_ratio + 0.05 * float(posts) + (research.bonus("trade_sell") if research != null else 0.0), 0.1, 0.95)
	return maxi(1, int(floor(float(buy_price(resource_id)) * ratio)))


func buy(resource_id: String) -> Dictionary:
	if not has_market():
		return {"ok": false, "reason": Tx.t("Build a Market to trade.")}
	if not prices.has(resource_id):
		return {"ok": false, "reason": Tx.t("That cannot be traded.")}
	var transaction := ResourceTransaction.create("trade:buy:%s:%d" % [resource_id, Time.get_ticks_usec()], "Trade")
	transaction.add_debit("gold", buy_price(resource_id))
	transaction.add_credit(resource_id, lot_size)
	if not resource_manager.can_afford({"gold": buy_price(resource_id)}):
		return {"ok": false, "reason": Tx.t("Not enough gold.")}
	if not bool(resource_manager.try_apply(transaction).get("ok", false)):
		return {"ok": false, "reason": Tx.t("Storage is full.")}
	return {"ok": true, "reason": ""}


func sell(resource_id: String) -> Dictionary:
	if not has_market():
		return {"ok": false, "reason": Tx.t("Build a Market to trade.")}
	if not prices.has(resource_id):
		return {"ok": false, "reason": Tx.t("That cannot be traded.")}
	if not resource_manager.can_afford({resource_id: lot_size}):
		return {"ok": false, "reason": Tx.t("Not enough goods to sell.")}
	var transaction := ResourceTransaction.create("trade:sell:%s:%d" % [resource_id, Time.get_ticks_usec()], "Trade")
	transaction.add_debit(resource_id, lot_size)
	transaction.add_credit("gold", sell_price(resource_id))
	if not bool(resource_manager.try_apply(transaction).get("ok", false)):
		return {"ok": false, "reason": Tx.t("Could not complete the sale.")}
	return {"ok": true, "reason": ""}
