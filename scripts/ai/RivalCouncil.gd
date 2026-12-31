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
var diplomacy: DiplomacySystem = null
var military_system: MilitarySystem = null
var ending_system: EndingSystem = null
var days: int = 0
var joint_offensives: int = 0
var maps_shared: int = 0
var trades: int = 0
## Goods on the road: {id (caravan unit), to (lord index), resource, amount}.
var caravans: Array[Dictionary] = []
var caravans_delivered: int = 0
var caravans_lost: int = 0
const TRADE_SHORT_BELOW: float = 40.0
const TRADE_SURPLUS_ABOVE: float = 140.0
const TRADE_KEEP: float = 100.0
const TRADE_MAX: float = 60.0
## Share of a shipment lost on the road.
const TRADE_TOLL: float = 0.1


func setup(military: MilitarySystem, ending: EndingSystem) -> void:
	military_system = military
	ending_system = ending
	military_system.caravan_arrived.connect(_on_caravan_arrived)
	military_system.enemy_killed.connect(_on_caravan_killed)
	for i: int in range(MAX_LORDS):
		var lord := RivalLord.new()
		lord.setup(military, ending)
		lord.index = i
		lord.civ = Civilizations.rival_civ(Civilizations.DEFAULT_ID, i)
		lord.fallen_callback = _on_lord_fallen
		lord.player_soldiers_probe = func() -> int: return military.get_soldier_ids().size()
		lord.peace_probe = func(lord_index: int) -> bool: return diplomacy != null and diplomacy.blocks_attacks(lord_index)
		lord.loss_callback = func(lord_index: int, amount: float) -> void:
			if diplomacy != null:
				diplomacy.note_losses(lord_index, amount)
		lords.append(lord)


## Gives every lord a civilization that is not the player's and differs from the other lords'.
func assign_civilizations(player_civ: String, seed_value: int) -> void:
	for lord: RivalLord in lords:
		lord.civ = Civilizations.rival_civ(player_civ, lord.index, seed_value)


## Whose fort or building is this enemy id? {"civ", "stage"}, empty when it belongs to nobody here.
func style_of(enemy_id: int) -> Dictionary:
	for lord: RivalLord in lords:
		if lord.fort_id == enemy_id or lord.base.has_structure(enemy_id):
			return {"civ": lord.civ, "stage": lord.stage()}
	return {}


## The civilization of the lord that fields this soldier ("" when it belongs to none: wolves, bandits).
func civ_of_unit(enemy_id: int) -> String:
	for lord: RivalLord in lords:
		if lord.field_ids.has(enemy_id) or lord.army_ids.has(enemy_id) or lord.scout_ids.has(enemy_id):
			return lord.civ
		for member: Dictionary in lord.base.garrison:
			if int(member.get("unit", -1)) == enemy_id:
				return lord.civ
	return ""


func set_site_check(check: Callable) -> void:
	for lord: RivalLord in lords:
		lord.set_site_check(check)


func set_naval_callback(callback: Callable) -> void:
	for lord: RivalLord in lords:
		lord.naval_launch = callback


func set_block_callback(callback: Callable) -> void:
	for lord: RivalLord in lords:
		lord.set_block_callback(callback)


func reset() -> void:
	for lord: RivalLord in lords:
		lord.reset()
	days = 0
	joint_offensives = 0
	caravans.clear()


## Founds one fortress per site (at most MAX_LORDS). False if the first fails.
func start(sites: Array[Vector2], level: int, skill_level: int = -1, first_personality: String = "", seed_value: int = 0) -> bool:
	reset()
	var count: int = clampi(sites.size(), 1, MAX_LORDS)
	var founded: int = 0
	var taken: Array[String] = []
	for i: int in range(count):
		# Every match has its own cast: personalities come from the map seed unless one is chosen.
		var personality: String = first_personality if (i == 0 and first_personality != "") else AiProfile.pick_for(seed_value, i, taken)
		taken.append(personality)
		if lords[i].start(sites[i], level, i, count == 1, skill_level, personality):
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
	var every: int = BORDER_RAID_EVERY_DAYS if (diplomacy == null or diplomacy.lord_wars.is_empty()) else BORDER_RAID_EVERY_DAYS / 2
	if days >= BORDER_RAID_FROM_DAY and days % every == 0:
		border_raid()


## Allied lords pool what they have explored: every living lord's map gains the others'.
## Returns how many cells were newly learned in total.
## Two lords that you set against each other neither trade nor share maps nor join attacks.
func _feud(a: int, b: int) -> bool:
	return diplomacy != null and diplomacy.lords_at_war(a, b)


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
			if giver != receiver and not _feud(giver.index, receiver.index):
				learned += receiver.intel.merge_explored(giver.intel)
		receiver.check_keep_known()
		if receiver.knows_keep and not before_known:
			EventBus.notify(Tx.t("%s learns where your keep lies from the other lords.") % receiver.lord_name(), GameEnums.NotificationKind.WARNING)
	maps_shared += 1
	return learned


## Lords with a surplus of wood, stone or food send a caravan to a lord that is short
## of it. The goods leave the sender at once; a tenth is lost on the road and the rest
## is delivered when the caravan reaches the receiver's gate. A caravan that is killed
## loses its cargo. Returns how many caravans set out.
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
			if float(needy.base.stock[resource]) >= TRADE_SHORT_BELOW or _caravan_heading(needy.index, resource):
				continue
			var best: RivalLord = null
			for giver: RivalLord in living:
				if giver == needy or _feud(giver.index, needy.index):
					continue
				if float(giver.base.stock[resource]) > TRADE_SURPLUS_ABOVE and (best == null or float(giver.base.stock[resource]) > float(best.base.stock[resource])):
					best = giver
			if best == null:
				continue
			var amount: float = minf(TRADE_MAX, float(best.base.stock[resource]) - TRADE_KEEP)
			var start: Vector2 = best.base.exit_point(best.fort_position)
			var id: int = military_system.spawn_raider(start, -1, -1.0, "caravan")
			if id < 0:
				continue
			var unit: Raider = military_system.get_enemy(id)
			unit.home = needy.base.exit_point(needy.fort_position)
			unit.job = resource
			unit.carrying = true
			best.base.stock[resource] = float(best.base.stock[resource]) - amount
			caravans.append({"id": id, "to": needy.index, "resource": resource, "amount": amount})
			shipments += 1
			trades += 1
			EventBus.notify(Tx.t("%s sends a caravan with %d %s to %s.") % [best.lord_name(), int(amount), resource, needy.lord_name()], GameEnums.NotificationKind.INFO)
	return shipments


func _caravan_heading(lord_index: int, resource: String) -> bool:
	for entry: Dictionary in caravans:
		if int(entry["to"]) == lord_index and String(entry["resource"]) == resource:
			return true
	return false


func _lord_by_index(lord_index: int) -> RivalLord:
	for lord: RivalLord in lords:
		if lord.index == lord_index:
			return lord
	return null


func _on_caravan_arrived(enemy_id: int) -> void:
	for i: int in range(caravans.size()):
		if int(caravans[i]["id"]) != enemy_id:
			continue
		var entry: Dictionary = caravans[i]
		caravans.remove_at(i)
		var receiver: RivalLord = _lord_by_index(int(entry["to"]))
		if receiver != null and receiver.active:
			var resource: String = String(entry["resource"])
			receiver.base.stock[resource] = float(receiver.base.stock[resource]) + float(entry["amount"]) * (1.0 - TRADE_TOLL)
			caravans_delivered += 1
			EventBus.notify(Tx.t("A caravan reaches %s with %d %s.") % [receiver.lord_name(), int(float(entry["amount"]) * (1.0 - TRADE_TOLL)), resource], GameEnums.NotificationKind.INFO)
		return


func _on_caravan_killed(enemy_id: int) -> void:
	for i: int in range(caravans.size()):
		if int(caravans[i]["id"]) == enemy_id:
			caravans.remove_at(i)
			caravans_lost += 1
			EventBus.notify(Tx.t("A rival caravan was destroyed - its cargo is lost!"), GameEnums.NotificationKind.SUCCESS)
			return


## The strongest idle lord sends raiders at a neighbour's outlying farms. True if launched.
func border_raid() -> bool:
	var raider_lord: RivalLord = null
	for lord: RivalLord in lords:
		if lord.fort_alive() and lord.strength >= 2.5 and (raider_lord == null or lord.strength > raider_lord.strength):
			raider_lord = lord
	if raider_lord == null:
		return false
	var feuding: bool = diplomacy != null and not diplomacy.lord_wars.is_empty()
	for lord: RivalLord in lords:
		if lord == raider_lord or not lord.fort_alive():
			continue
		if feuding and not _feud(raider_lord.index, lord.index):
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
		if lord.fort_alive() and lord.strength >= 3.0 and not lord.at_peace():
			lord.launch_attack()
			launched += 1
	if launched >= 2:
		joint_offensives += 1
		EventBus.notify(Tx.t("The rival lords join forces for a joint offensive!"), GameEnums.NotificationKind.ERROR)
	return launched


func _on_lord_fallen(lord: RivalLord) -> void:
	if not any_active():
		EventBus.notify(Tx.t("The rival stronghold has fallen! You have won the skirmish."), GameEnums.NotificationKind.SUCCESS)
		ending_system.declare_victory()
		return
	EventBus.notify(Tx.t("%s's stronghold has fallen!") % lord.lord_name(), GameEnums.NotificationKind.SUCCESS)
	EventBus.notify(Tx.t("Rival strongholds remaining: %d") % active_count(), GameEnums.NotificationKind.INFO)


func serialize() -> Dictionary:
	var list: Array = []
	for lord: RivalLord in lords:
		list.append(lord.serialize())
	return {"lords": list, "days": days, "joint": joint_offensives, "caravans": caravans.duplicate(true), "diplomacy": diplomacy.serialize() if diplomacy != null else {}}


func restore(state: Dictionary) -> void:
	reset()
	var list: Variant = state.get("lords", [])
	if typeof(list) == TYPE_ARRAY:
		for i: int in range(mini((list as Array).size(), lords.size())):
			if typeof((list as Array)[i]) == TYPE_DICTIONARY:
				lords[i].restore((list as Array)[i])
	if diplomacy != null:
		if typeof(state.get("diplomacy", null)) == TYPE_DICTIONARY and not (state["diplomacy"] as Dictionary).is_empty():
			diplomacy.restore(state["diplomacy"] as Dictionary)
		else:
			diplomacy.begin()
	days = int(state.get("days", 0))
	joint_offensives = int(state.get("joint", 0))
	var saved_caravans: Variant = state.get("caravans", [])
	if typeof(saved_caravans) == TYPE_ARRAY:
		for value: Variant in saved_caravans:
			if typeof(value) == TYPE_DICTIONARY:
				var entry: Dictionary = value
				caravans.append({"id": int(entry.get("id", -1)), "to": int(entry.get("to", 0)), "resource": String(entry.get("resource", "wood")), "amount": float(entry.get("amount", 0.0))})
				var cart: Raider = military_system.get_enemy(int(entry.get("id", -1)))
				if cart != null:
					cart.job = String(entry.get("resource", "wood"))
					cart.carrying = true
	ending_system.rival_mode = any_active()
