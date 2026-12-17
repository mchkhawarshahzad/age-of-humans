class_name RivalCouncil
extends RefCounted
## Up to three computer lords playing against the player at once. Each lord has
## its own fortress, economy, personality and troop tier; the player wins only
## when every stronghold has fallen. While two or more lords live they
## occasionally strike together in a joint offensive.

const MAX_LORDS: int = 3
const JOINT_EVERY_DAYS: int = 35
## Lords raid each other's outlying farms and woodcutters this often (after the first month).
const BORDER_RAID_EVERY_DAYS: int = 14
const BORDER_RAID_FROM_DAY: int = 20

var lords: Array[RivalLord] = []
var military_system: MilitarySystem = null
var ending_system: EndingSystem = null
var days: int = 0
var joint_offensives: int = 0
var maps_shared: int = 0
var trades: int = 0
const TRADE_SHORT_BELOW: float = 40.0
const TRADE_SURPLUS_ABOVE: float = 140.0
const TRADE_KEEP: float = 100.0
const TRADE_MAX: float = 60.0
## Share of a shipment lost on the road.
const TRADE_TOLL: float = 0.1


func setup(military: MilitarySystem, ending: EndingSystem) -> void:
	military_system = military
	ending_system = ending
	for i: int in range(MAX_LORDS):
		var lord := RivalLord.new()
		lord.setup(military, ending)
		lord.index = i
		lord.fallen_callback = _on_lord_fallen
		lords.append(lord)


func set_site_check(check: Callable) -> void:
	for lord: RivalLord in lords:
		lord.set_site_check(check)


func set_block_callback(callback: Callable) -> void:
	for lord: RivalLord in lords:
		lord.set_block_callback(callback)


func reset() -> void:
	for lord: RivalLord in lords:
		lord.reset()
	days = 0
	joint_offensives = 0


## Founds one fortress per site (at most MAX_LORDS). False if the first fails.
func start(sites: Array[Vector2], level: int) -> bool:
	reset()
	var count: int = clampi(sites.size(), 1, MAX_LORDS)
	var founded: int = 0
	for i: int in range(count):
		if lords[i].start(sites[i], level, i, count == 1):
			founded += 1
	for lord: RivalLord in lords:
		lord.lone = founded <= 1
	return founded > 0


func any_active() -> bool:
	for lord: RivalLord in lords:
		if lord.active:
			return true
	return false


func active_count() -> int:
	var total: int = 0
	for lord: RivalLord in lords:
		if lord.active:
			total += 1
	return total


func started_count() -> int:
	var total: int = 0
	for lord: RivalLord in lords:
		if lord.started:
			total += 1
	return total


## Every lord that was founded this game has fallen.
func all_fallen() -> bool:
	return started_count() > 0 and not any_active()


func is_fort(enemy_id: int) -> bool:
	for lord: RivalLord in lords:
		if lord.started and lord.fort_id == enemy_id:
			return true
	return false


## The living lord whose fortress is closest to `position`, or null.
func nearest(position: Vector2) -> RivalLord:
	var best: RivalLord = null
	for lord: RivalLord in lords:
		if lord.fort_alive() and (best == null or lord.fort_position.distance_to(position) < best.fort_position.distance_to(position)):
			best = lord
	return best


func on_tick(step: float) -> void:
	for lord: RivalLord in lords:
		lord.on_tick(step)


func on_day_passed(_day: Variant = 0, _season: Variant = "", _year: Variant = 0) -> void:
	for lord: RivalLord in lords:
		lord.on_day_passed()
	share_maps()
	trade_resources()
	if active_count() < 2:
		return
	days += 1
	if days % JOINT_EVERY_DAYS == 0:
		joint_offensive()
	if days >= BORDER_RAID_FROM_DAY and days % BORDER_RAID_EVERY_DAYS == 0:
		border_raid()


## Allied lords pool what they have explored: every living lord's map gains the others'.
## Returns how many cells were newly learned in total.
func share_maps() -> int:
	var living: Array[RivalLord] = []
	for lord: RivalLord in lords:
		if lord.active and lord.fort_alive():
			living.append(lord)
	if living.size() < 2:
		return 0
	var learned: int = 0
	for receiver: RivalLord in living:
		var before_known: bool = receiver.knows_keep
		for giver: RivalLord in living:
			if giver != receiver:
				learned += receiver.intel.merge_explored(giver.intel)
		receiver.check_keep_known()
		if receiver.knows_keep and not before_known:
			EventBus.notify("%s learns where your keep lies from the other lords." % receiver.lord_name(), GameEnums.NotificationKind.WARNING)
	maps_shared += 1
	return learned


## Lords with a surplus of wood, stone or food send some to a lord that is short of it
## (a tenth is lost on the road). Returns how many shipments were made.
func trade_resources() -> int:
	var living: Array[RivalLord] = []
	for lord: RivalLord in lords:
		if lord.active and lord.fort_alive():
			living.append(lord)
	if living.size() < 2:
		return 0
	var shipments: int = 0
	for resource: String in ["wood", "stone", "food"]:
		for needy: RivalLord in living:
			if float(needy.base.stock[resource]) >= TRADE_SHORT_BELOW:
				continue
			var best: RivalLord = null
			for giver: RivalLord in living:
				if giver == needy:
					continue
				if float(giver.base.stock[resource]) > TRADE_SURPLUS_ABOVE and (best == null or float(giver.base.stock[resource]) > float(best.base.stock[resource])):
					best = giver
			if best == null:
				continue
			var amount: float = minf(TRADE_MAX, float(best.base.stock[resource]) - TRADE_KEEP)
			best.base.stock[resource] = float(best.base.stock[resource]) - amount
			needy.base.stock[resource] = float(needy.base.stock[resource]) + amount * (1.0 - TRADE_TOLL)
			shipments += 1
			trades += 1
			EventBus.notify("%s sends %d %s to %s." % [best.lord_name(), int(amount), resource, needy.lord_name()], GameEnums.NotificationKind.INFO)
	return shipments


## The strongest idle lord sends raiders at a neighbour's outlying farms. True if launched.
func border_raid() -> bool:
	var raider_lord: RivalLord = null
	for lord: RivalLord in lords:
		if lord.fort_alive() and lord.strength >= 2.5 and (raider_lord == null or lord.strength > raider_lord.strength):
			raider_lord = lord
	if raider_lord == null:
		return false
	for lord: RivalLord in lords:
		if lord == raider_lord or not lord.fort_alive():
			continue
		var targets: Array[int] = lord.outlying_ids()
		if targets.is_empty():
			continue
		raider_lord.launch_border_raid(targets, lord.lord_name())
		return true
	return false


## All living lords attack at once. Returns how many launched.
func joint_offensive() -> int:
	var launched: int = 0
	for lord: RivalLord in lords:
		if lord.fort_alive() and lord.strength >= 3.0:
			lord.launch_attack()
			launched += 1
	if launched >= 2:
		joint_offensives += 1
		EventBus.notify("The rival lords join forces for a joint offensive!", GameEnums.NotificationKind.ERROR)
	return launched


func _on_lord_fallen(lord: RivalLord) -> void:
	if not any_active():
		EventBus.notify("The rival stronghold has fallen! You have won the skirmish.", GameEnums.NotificationKind.SUCCESS)
		ending_system.declare_victory()
		return
	EventBus.notify("%s's stronghold has fallen!" % lord.lord_name(), GameEnums.NotificationKind.SUCCESS)
	EventBus.notify("Rival strongholds remaining: %d" % active_count(), GameEnums.NotificationKind.INFO)


func serialize() -> Dictionary:
	var list: Array = []
	for lord: RivalLord in lords:
		list.append(lord.serialize())
	return {"lords": list, "days": days, "joint": joint_offensives}


func restore(state: Dictionary) -> void:
	reset()
	var list: Variant = state.get("lords", [])
	if typeof(list) == TYPE_ARRAY:
		for i: int in range(mini((list as Array).size(), lords.size())):
			if typeof((list as Array)[i]) == TYPE_DICTIONARY:
				lords[i].restore((list as Array)[i])
	days = int(state.get("days", 0))
	joint_offensives = int(state.get("joint", 0))
	ending_system.rival_mode = any_active()
