class_name DiplomacySystem
extends RefCounted

## A treaty was signed (lord index, new status).
signal treaty_changed(lord, status)
## Relations between you and each rival lord, and between the lords themselves.
##
## You and a lord are at war, in a ceasefire (30 days), at peace (90 days) or allied. A lord at
## ceasefire or better sends no armies and no fleets and recalls those it has out. Whether a lord
## agrees to a proposal is a plain sum (attitude, relative strength, war weariness, personality,
## skill level) that the diplomacy window shows as a mood, so the outcome is never a dice roll.
## Lords make offers and demands of their own, and the opportunistic ones break treaties when you
## look weak. Lords are allied with one another until you incite a war between two of them.

const WAR: String = "war"
const CEASEFIRE: String = "ceasefire"
const PEACE: String = "peace"
const ALLIANCE: String = "alliance"
const KINDS: Array[String] = [CEASEFIRE, PEACE, ALLIANCE]
const DURATION: Dictionary = {"ceasefire": 30, "peace": 90}
## Gold an ally pays into your treasury every day.
const ALLY_INCOME: int = 4
const GIFT_STEP: int = 50
const INCITE_COST: int = 80
const INCITE_DAYS: int = 40
const OFFER_DAYS: int = 3
const COOLDOWN_DAYS: int = 3
const MAX_LOG: int = 14
## Per personality: how it starts out toward you, and how ready it is to talk.
const TEMPER: Dictionary = {
	"aggressive": {"attitude": -22.0, "open": -15.0}, "defensive": {"attitude": 2.0, "open": 10.0},
	"economic": {"attitude": 14.0, "open": 15.0}, "balanced": {"attitude": 0.0, "open": 0.0},
	"expansionist": {"attitude": -6.0, "open": -4.0}, "tactical": {"attitude": -4.0, "open": 0.0},
	"opportunist": {"attitude": -10.0, "open": -8.0}, "siege_master": {"attitude": -10.0, "open": -10.0},
	"naval": {"attitude": -4.0, "open": 2.0},
}
const THRESHOLD: Dictionary = {"ceasefire": 0.0, "peace": 14.0, "alliance": 38.0}

var council: RivalCouncil = null
var military_system: MilitarySystem = null
var resource_manager: ResourceManager = null
var ship_system: ShipSystem = null
## Called with a pending offer dictionary so the interface can show it.
var offer_callback: Callable = Callable()

var day: int = 0
## Lord index -> {"status", "until"} (until < 0 means open-ended).
var treaties: Dictionary = {}
var attitude: Dictionary = {}
var weariness: Dictionary = {}
var _cooldown: Dictionary = {}
## "a:b" (a < b) -> day the war between those two lords ends.
var lord_wars: Dictionary = {}
var pending: Array[Dictionary] = []
var log: Array[String] = []
var treaties_signed: int = 0
var treaties_broken: int = 0
var tribute_paid: int = 0
var tribute_collected: int = 0
var _offer_serial: int = 0


func setup(rivals: RivalCouncil, military: MilitarySystem, resources: ResourceManager, ships: ShipSystem) -> void:
	council = rivals
	military_system = military
	resource_manager = resources
	ship_system = ships
	reset()


func reset() -> void:
	day = 0
	treaties.clear()
	attitude.clear()
	weariness.clear()
	_cooldown.clear()
	lord_wars.clear()
	pending.clear()
	log.clear()
	treaties_signed = 0
	treaties_broken = 0
	tribute_paid = 0
	tribute_collected = 0
	_offer_serial = 0


## A new skirmish: you are at war with every lord and each has its own opening mood.
func begin() -> void:
	reset()
	for lord: RivalLord in council.lords:
		if lord.started:
			treaties[lord.index] = {"status": WAR, "until": -1}
			attitude[lord.index] = float((TEMPER.get(lord.personality_id, TEMPER["balanced"]) as Dictionary)["attitude"])
			weariness[lord.index] = 0.0


func _lord(index: int) -> RivalLord:
	return council.lords[index] if index >= 0 and index < council.lords.size() else null


func is_lord_live(index: int) -> bool:
	var lord: RivalLord = _lord(index)
	return lord != null and lord.active and lord.fort_alive()


func status_of(index: int) -> String:
	return String((treaties.get(index, {"status": WAR}) as Dictionary)["status"])


func at_war(index: int) -> bool:
	return status_of(index) == WAR


## True when the lord must not send armies or ships against you.
func blocks_attacks(index: int) -> bool:
	return treaties.has(index) and status_of(index) != WAR


func attitude_of(index: int) -> float:
	return float(attitude.get(index, 0.0))


func lords_at_war(a: int, b: int) -> bool:
	return lord_wars.has(_pair(a, b))


static func _pair(a: int, b: int) -> String:
	return "%d:%d" % [mini(a, b), maxi(a, b)]


func _say(text: String, kind: int = GameEnums.NotificationKind.INFO) -> void:
	log.append("Day %d: %s" % [day, text])
	if log.size() > MAX_LOG:
		log = log.slice(log.size() - MAX_LOG)
	EventBus.notify(text, kind)


func player_power() -> float:
	return DefenceMap.assess(military_system).total() * 0.5 + float(military_system.get_soldier_ids().size()) * 2.0


func lord_power(index: int) -> float:
	var lord: RivalLord = _lord(index)
	if lord == null:
		return 1.0
	return maxf(1.0, lord.strength + float(lord.base.soldiers) * 1.5 + 2.0 * float(lord.commander.alive_count()))


func power_ratio(index: int) -> float:
	return player_power() / lord_power(index)


## How far above (+) or below (-) the lord's line a proposal of `kind` lies.
func margin(index: int, kind: String) -> float:
	var lord: RivalLord = _lord(index)
	if lord == null:
		return -100.0
	var temper: Dictionary = TEMPER.get(lord.personality_id, TEMPER["balanced"])
	var score: float = attitude_of(index) + float(temper["open"])
	score += clampf((power_ratio(index) - 1.0) * 10.0, -15.0, 15.0)
	score += float(weariness.get(index, 0.0)) * 12.0
	score -= 3.0 * float(maxi(0, lord.ai_level - 2))
	return score - float(THRESHOLD[kind])


## A word for the diplomacy window.
func mood(index: int, kind: String) -> String:
	var m: float = margin(index, kind)
	if m >= 12.0:
		return "eager"
	if m >= 0.0:
		return "open"
	if m >= -15.0:
		return "reluctant"
	return "hostile"


## Why a proposal cannot even be made, or "".
func blocker(index: int, kind: String) -> String:
	if not is_lord_live(index):
		return Tx.t("Their stronghold has fallen.")
	if int(_cooldown.get(index, 0)) > day:
		return Tx.t("They will not talk again so soon.")
	var status: String = status_of(index)
	match kind:
		CEASEFIRE:
			if status != WAR:
				return Tx.t("Already at %s.") % Tx.t(status)
		PEACE:
			if status != CEASEFIRE:
				return Tx.t("Needs a ceasefire first.")
		ALLIANCE:
			if status != PEACE:
				return Tx.t("Needs a peace treaty first.")
	return ""


func propose(index: int, kind: String) -> Dictionary:
	var reason: String = blocker(index, kind)
	if reason != "":
		return {"ok": false, "message": reason}
	var lord: RivalLord = _lord(index)
	if margin(index, kind) >= 0.0:
		_sign(index, kind)
		attitude[index] = clampf(attitude_of(index) + 8.0, -100.0, 100.0)
		return {"ok": true, "message": Tx.t("%s accepts a %s.") % [lord.lord_name(), Tx.t(kind)]}
	attitude[index] = clampf(attitude_of(index) - 3.0, -100.0, 100.0)
	_cooldown[index] = day + COOLDOWN_DAYS
	_say(Tx.t("%s rejects your offer of a %s.") % [lord.lord_name(), Tx.t(kind)], GameEnums.NotificationKind.WARNING)
	return {"ok": false, "message": Tx.t("%s rejects your offer.") % lord.lord_name()}


func _sign(index: int, kind: String) -> void:
	var until: int = day + int(DURATION[kind]) if DURATION.has(kind) else -1
	treaties[index] = {"status": kind, "until": until}
	weariness[index] = 0.0
	treaties_signed += 1
	treaty_changed.emit(index, kind)
	var lord: RivalLord = _lord(index)
	lord.recall_forces()
	if ship_system != null:
		ship_system.naval.recall_lord(index)
	_say(Tx.t("%s: %s signed.") % [lord.lord_name(), Tx.t(kind).capitalize()], GameEnums.NotificationKind.SUCCESS)


func gift(index: int, gold: int = GIFT_STEP) -> Dictionary:
	if not is_lord_live(index):
		return {"ok": false, "message": Tx.t("Their stronghold has fallen.")}
	if not resource_manager.debit("gold", gold, "gift:%d:%d:%d" % [index, day, Time.get_ticks_usec()]):
		return {"ok": false, "message": Tx.t("Not enough gold.")}
	var lord: RivalLord = _lord(index)
	var worth: float = float(gold) / 6.0 * (1.3 if lord.personality_id == "economic" else 1.0)
	attitude[index] = clampf(attitude_of(index) + worth, -100.0, 100.0)
	lord.strength += float(gold) / 40.0
	_say(Tx.t("%s is pleased with your gift of %d gold.") % [lord.lord_name(), gold])
	return {"ok": true, "message": Tx.t("Gift sent (+%d attitude).") % int(worth)}


## A strong player can squeeze goods out of a lord at war.
func demand_tribute(index: int) -> Dictionary:
	if not is_lord_live(index):
		return {"ok": false, "message": Tx.t("Their stronghold has fallen.")}
	if not at_war(index):
		return {"ok": false, "message": Tx.t("Only a lord at war pays tribute.")}
	var lord: RivalLord = _lord(index)
	if power_ratio(index) < 1.5:
		attitude[index] = clampf(attitude_of(index) - 12.0, -100.0, 100.0)
		return {"ok": false, "message": Tx.t("%s laughs at the demand.") % lord.lord_name()}
	var wood: float = minf(60.0, float(lord.base.stock["wood"]) * 0.3)
	var stone: float = minf(30.0, float(lord.base.stock["stone"]) * 0.3)
	lord.base.stock["wood"] = float(lord.base.stock["wood"]) - wood
	lord.base.stock["stone"] = float(lord.base.stock["stone"]) - stone
	resource_manager.credit("wood", int(wood), "tribute:%d:%d:%d" % [index, day, Time.get_ticks_usec()])
	resource_manager.credit("stone", int(stone), "tribute:%d:%d:%d" % [index, day, Time.get_ticks_usec()])
	attitude[index] = clampf(attitude_of(index) - 10.0, -100.0, 100.0)
	tribute_collected += 1
	_say(Tx.t("%s pays tribute: %d wood and %d stone.") % [lord.lord_name(), int(wood), int(stone)], GameEnums.NotificationKind.SUCCESS)
	return {"ok": true, "message": Tx.t("Tribute paid.")}


func declare_war(index: int) -> Dictionary:
	if not is_lord_live(index) or at_war(index):
		return {"ok": false, "message": Tx.t("Already at war.")}
	var was: String = status_of(index)
	treaties[index] = {"status": WAR, "until": -1}
	treaties_broken += 1
	attitude[index] = clampf(attitude_of(index) - (60.0 if was == ALLIANCE else 40.0), -100.0, 100.0)
	for other: RivalLord in council.lords:
		if other.index != index and other.started:
			attitude[other.index] = clampf(attitude_of(other.index) - 8.0, -100.0, 100.0)
	_say(Tx.t("You declare war on %s, breaking the %s. The other lords take note.") % [_lord(index).lord_name(), Tx.t(was)], GameEnums.NotificationKind.WARNING)
	return {"ok": true, "message": Tx.t("War.")}


## Called when your troops attack a lord that you have a treaty with.
func on_player_aggression(index: int) -> void:
	if treaties.has(index) and status_of(index) != WAR:
		declare_war(index)


## Pay a lord to fall out with another one; they stop trading and sharing maps and raid each other.
func incite(a: int, b: int) -> Dictionary:
	if a == b or not is_lord_live(a) or not is_lord_live(b):
		return {"ok": false, "message": Tx.t("Both lords must be alive.")}
	if lords_at_war(a, b):
		return {"ok": false, "message": Tx.t("They are already at war.")}
	if not resource_manager.debit("gold", INCITE_COST, "incite:%d:%d:%d" % [a, day, Time.get_ticks_usec()]):
		return {"ok": false, "message": Tx.t("Not enough gold.")}
	lord_wars[_pair(a, b)] = day + INCITE_DAYS
	_say(Tx.t("%s and %s are now at war with each other!") % [_lord(a).lord_name(), _lord(b).lord_name()], GameEnums.NotificationKind.SUCCESS)
	return {"ok": true, "message": Tx.t("Your gold sowed distrust.")}


## The army a lord lost or the stronghold it saw hurt makes it readier to talk.
func note_losses(index: int, amount: float) -> void:
	weariness[index] = minf(3.0, float(weariness.get(index, 0.0)) + amount)


func on_day_passed(_day: Variant = 0, _season: Variant = "", _year: Variant = 0) -> void:
	if council == null or not council.any_active():
		return
	day += 1
	for key: Variant in lord_wars.keys().duplicate():
		if int(lord_wars[key]) <= day:
			lord_wars.erase(key)
	for lord: RivalLord in council.lords:
		if not lord.started or not treaties.has(lord.index):
			continue
		var i: int = lord.index
		if not is_lord_live(i):
			continue
		weariness[i] = float(weariness.get(i, 0.0)) * 0.97
		var status: String = status_of(i)
		var drift: float = 0.3 if status == PEACE or status == ALLIANCE else (0.0 if status == CEASEFIRE else 0.4)
		attitude[i] = attitude_of(i) + (drift if attitude_of(i) < 0.0 else -0.2)
		attitude[i] = clampf(attitude_of(i), -100.0, 100.0)
		if status == ALLIANCE:
			resource_manager.credit("gold", ALLY_INCOME, "ally:%d:%d:%d" % [i, day, Time.get_ticks_usec()], "allied trade")
		var until: int = int((treaties[i] as Dictionary)["until"])
		if until >= 0 and day >= until:
			_expire(i)
			continue
		_lord_initiative(lord)
	_expire_offers()


func _expire(index: int) -> void:
	var lord: RivalLord = _lord(index)
	var status: String = status_of(index)
	if attitude_of(index) >= 5.0 and status == CEASEFIRE:
		_offer(index, "renew", Tx.t("%s offers to extend the ceasefire") % lord.lord_name(), Tx.t("The ceasefire is about to end. %s would rather keep the peace for another %d days.") % [lord.lord_name(), int(DURATION[CEASEFIRE])])
		(treaties[index] as Dictionary)["until"] = day + OFFER_DAYS
		return
	treaties[index] = {"status": WAR, "until": -1}
	_say(Tx.t("The %s with %s has ended. You are at war again.") % [Tx.t(status), lord.lord_name()], GameEnums.NotificationKind.WARNING)


## Lords act on their own: sue for peace when worn out, demand tribute when strong, break
## treaties when you look weak.
func _lord_initiative(lord: RivalLord) -> void:
	var i: int = lord.index
	if int(_cooldown.get(i, 0)) > day:
		return
	var status: String = status_of(i)
	var ratio: float = power_ratio(i)
	if status == WAR:
		if float(weariness.get(i, 0.0)) >= 1.5 and attitude_of(i) > -45.0:
			_offer(i, CEASEFIRE, Tx.t("%s asks for a ceasefire") % lord.lord_name(), Tx.t("Weary of war, %s proposes a ceasefire of %d days.") % [lord.lord_name(), int(DURATION[CEASEFIRE])])
		elif ratio <= 0.6 and ["aggressive", "opportunist", "siege_master", "expansionist"].has(lord.personality_id) and lord.days > 12:
			_offer(i, "tribute", Tx.t("%s demands tribute") % lord.lord_name(), Tx.t("\"Pay %d gold and I will hold my armies for 15 days. Refuse, and they march at once.\"") % _tribute_amount(lord))
	elif status != ALLIANCE and ratio <= 0.35 and lord.personality_id == "opportunist" and lord.days > 25 and day > 20:
		treaties[i] = {"status": WAR, "until": -1}
		treaties_broken += 1
		attitude[i] = clampf(attitude_of(i) - 25.0, -100.0, 100.0)
		lord.next_attack_day = mini(lord.next_attack_day, lord.days + 1)
		_say(Tx.t("%s breaks the %s: it thinks you are weak!") % [lord.lord_name(), Tx.t(status)], GameEnums.NotificationKind.ERROR)


func _tribute_amount(lord: RivalLord) -> int:
	return 40 + 10 * lord.tier()


func _offer(index: int, kind: String, title: String, body: String) -> void:
	for entry: Dictionary in pending:
		if int(entry["lord"]) == index:
			return
	_offer_serial += 1
	var entry: Dictionary = {"id": _offer_serial, "lord": index, "kind": kind, "title": title, "body": body, "until": day + OFFER_DAYS}
	pending.append(entry)
	_cooldown[index] = day + COOLDOWN_DAYS
	if offer_callback.is_valid():
		offer_callback.call(entry)


func _expire_offers() -> void:
	for entry: Dictionary in pending.duplicate():
		if int(entry["until"]) <= day:
			answer(int(entry["id"]), false)


## Your reply to a lord's offer or demand. Returns a message.
func answer(offer_id: int, accept: bool) -> String:
	var found: Dictionary = {}
	for entry: Dictionary in pending:
		if int(entry["id"]) == offer_id:
			found = entry
	if found.is_empty():
		return ""
	pending.erase(found)
	var index: int = int(found["lord"])
	var lord: RivalLord = _lord(index)
	if lord == null or not is_lord_live(index):
		return ""
	match String(found["kind"]):
		CEASEFIRE:
			if accept and at_war(index):
				_sign(index, CEASEFIRE)
				return Tx.t("Ceasefire.")
			attitude[index] = clampf(attitude_of(index) - 2.0, -100.0, 100.0)
		"renew":
			if accept:
				_sign(index, CEASEFIRE)
				return Tx.t("Ceasefire extended.")
			treaties[index] = {"status": WAR, "until": -1}
			_say(Tx.t("%s ends the ceasefire.") % lord.lord_name(), GameEnums.NotificationKind.WARNING)
		"tribute":
			var amount: int = _tribute_amount(lord)
			if accept and resource_manager.debit("gold", amount, "tribute_paid:%d:%d:%d" % [index, day, Time.get_ticks_usec()]):
				tribute_paid += 1
				lord.strength += float(amount) / 20.0
				attitude[index] = clampf(attitude_of(index) + 5.0, -100.0, 100.0)
				treaties[index] = {"status": CEASEFIRE, "until": day + 15}
				treaties_signed += 1
				lord.recall_forces()
				_say(Tx.t("You pay %s %d gold; its armies stand down for 15 days.") % [lord.lord_name(), amount], GameEnums.NotificationKind.INFO)
				return Tx.t("Paid.")
			attitude[index] = clampf(attitude_of(index) - 5.0, -100.0, 100.0)
			lord.next_attack_day = mini(lord.next_attack_day, lord.days + 2)
			_say(Tx.t("%s will not forget the insult: its army is coming.") % lord.lord_name(), GameEnums.NotificationKind.WARNING)
	return Tx.t("Declined.")


func status_text(index: int) -> String:
	var info: Dictionary = treaties.get(index, {"status": WAR, "until": -1})
	var status: String = String(info["status"])
	if int(info["until"]) >= 0:
		return Tx.t("%s (%d days left)") % [Tx.t(status), maxi(0, int(info["until"]) - day)]
	return Tx.t(status)


func serialize() -> Dictionary:
	var saved_treaties: Dictionary = {}
	for key: Variant in treaties.keys():
		saved_treaties[str(key)] = (treaties[key] as Dictionary).duplicate()
	var saved_att: Dictionary = {}
	for key: Variant in attitude.keys():
		saved_att[str(key)] = attitude[key]
	var saved_weary: Dictionary = {}
	for key: Variant in weariness.keys():
		saved_weary[str(key)] = weariness[key]
	var saved_cool: Dictionary = {}
	for key: Variant in _cooldown.keys():
		saved_cool[str(key)] = _cooldown[key]
	return {"day": day, "treaties": saved_treaties, "attitude": saved_att, "weariness": saved_weary, "cooldown": saved_cool, "wars": lord_wars.duplicate(),
		"pending": pending.duplicate(true), "log": log.duplicate(), "signed": treaties_signed, "broken": treaties_broken, "paid": tribute_paid, "collected": tribute_collected, "serial": _offer_serial}


func restore(state: Dictionary) -> void:
	reset()
	day = int(state.get("day", 0))
	_offer_serial = int(state.get("serial", 0))
	treaties_signed = int(state.get("signed", 0))
	treaties_broken = int(state.get("broken", 0))
	tribute_paid = int(state.get("paid", 0))
	tribute_collected = int(state.get("collected", 0))
	for source: Array in [["treaties", treaties], ["attitude", attitude], ["weariness", weariness], ["cooldown", _cooldown]]:
		var raw: Variant = state.get(String(source[0]), {})
		if typeof(raw) == TYPE_DICTIONARY:
			for key: Variant in (raw as Dictionary).keys():
				var value: Variant = (raw as Dictionary)[key]
				if String(source[0]) == "treaties":
					if typeof(value) == TYPE_DICTIONARY:
						(source[1] as Dictionary)[int(key)] = {"status": String((value as Dictionary).get("status", WAR)), "until": int((value as Dictionary).get("until", -1))}
				elif String(source[0]) == "cooldown":
					(source[1] as Dictionary)[int(key)] = int(value)
				else:
					(source[1] as Dictionary)[int(key)] = float(value)
	var raw_wars: Variant = state.get("wars", {})
	if typeof(raw_wars) == TYPE_DICTIONARY:
		for key: Variant in (raw_wars as Dictionary).keys():
			lord_wars[String(key)] = int((raw_wars as Dictionary)[key])
	var raw_pending: Variant = state.get("pending", [])
	if typeof(raw_pending) == TYPE_ARRAY:
		for entry: Variant in raw_pending:
			if typeof(entry) == TYPE_DICTIONARY:
				pending.append((entry as Dictionary).duplicate())
	var raw_log: Variant = state.get("log", [])
	if typeof(raw_log) == TYPE_ARRAY:
		for line: Variant in raw_log:
			log.append(String(line))
