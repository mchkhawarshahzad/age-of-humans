class_name DecisionEvents
extends RefCounted

## A decision was put to the player.
signal event_raised(id)
## World events that ask you what to do: refugees at the gate, a merchant's offer, bandits
## demanding tribute, a rumour of fever. Each has two or three answers with real costs and
## consequences. One at a time, never more often than every MIN_GAP days; an unanswered event
## lapses to its default after EXPIRY_DAYS.

const MIN_GAP: int = 9
const CHANCE: float = 0.3
const FIRST_DAY: int = 8
const EXPIRY_DAYS: int = 4
const IDS: Array[String] = ["refugees", "merchant", "bandits", "fever_rumour", "feast", "veteran", "expedition"]

var resource_manager: ResourceManager = null
var population_manager: PopulationManager = null
var military_system: MilitarySystem = null
var random_events: RandomEventSystem = null
## Called with a request dictionary (see ChoiceDialog) so the interface can ask.
var present_callback: Callable = Callable()
var enabled: bool = true
var rng := RandomNumberGenerator.new()
var day: int = 0
var last_day: int = -100
## The event on screen: {"id", "params", "until"} or empty.
var pending: Dictionary = {}
var answered: int = 0
var history: Array[String] = []


func setup(resources: ResourceManager, population: PopulationManager, military: MilitarySystem, events: RandomEventSystem) -> void:
	resource_manager = resources
	population_manager = population
	military_system = military
	random_events = events
	rng.seed = 5150
	reset()


func reset() -> void:
	day = 0
	last_day = -100
	pending = {}
	answered = 0
	history.clear()


func on_day_passed(_day: Variant = 0, _season: Variant = "", _year: Variant = 0) -> void:
	day += 1
	if not pending.is_empty():
		if day >= int(pending["until"]):
			choose(int(describe(String(pending["id"]), pending["params"] as Dictionary)["default"]))
		return
	if not enabled or day < FIRST_DAY or day - last_day < MIN_GAP or rng.randf() > CHANCE:
		return
	trigger(IDS[rng.randi() % IDS.size()])


## Raises the event now (the daily roll and the tests both use this).
func trigger(id: String) -> bool:
	if not pending.is_empty() or not IDS.has(id):
		return false
	var params: Dictionary = _roll(id)
	pending = {"id": id, "params": params, "until": day + EXPIRY_DAYS}
	event_raised.emit(id)
	last_day = day
	_present()
	return true


func _roll(id: String) -> Dictionary:
	match id:
		"refugees":
			return {"count": rng.randi_range(3, 6)}
		"merchant":
			return {"wood": rng.randi_range(60, 100), "price": rng.randi_range(40, 70)}
		"bandits":
			return {"gold": rng.randi_range(40, 90), "raiders": rng.randi_range(4, 7)}
		"feast":
			return {"food": 40, "gold": 20}
		"veteran":
			return {"fee": 20}
		"expedition":
			return {"cost": 30, "prize": 90}
	return {}


func _present() -> void:
	if pending.is_empty() or not present_callback.is_valid():
		return
	var info: Dictionary = describe(String(pending["id"]), pending["params"] as Dictionary)
	present_callback.call({"title": info["title"], "body": Tx.t("%s\n\n(No answer in %d days counts as: %s)") % [info["body"], EXPIRY_DAYS, (info["options"] as Array)[int(info["default"])]["label"]],
		"options": info["options"], "default": info["default"], "on_choice": Callable(self, "choose")})


## Title, text, options and default index for an event.
func describe(id: String, p: Dictionary) -> Dictionary:
	match id:
		"refugees":
			var n: int = int(p["count"])
			return {"title": Tx.t("Refugees at the gate"), "body": Tx.t("%d refugees, driven from their burnt farm, beg to stay. They are hungry and have nothing.") % n, "default": 2, "options": [
				{"label": Tx.t("Take them in (%d food)") % (n * 8), "tip": Tx.t("They become villagers.")},
				{"label": Tx.t("Take the strong ones as soldiers (%d food, %d gold)") % [n * 8, n * 5], "tip": Tx.t("Half of them train as soldiers.")},
				{"label": Tx.t("Turn them away"), "tip": Tx.t("Nothing happens.")}]}
		"merchant":
			return {"title": Tx.t("A merchant's offer"), "body": Tx.t("A wagon halts at your gate. The merchant offers %d wood for %d gold.") % [int(p["wood"]), int(p["price"])], "default": 2, "options": [
				{"label": Tx.t("Buy (%d gold)") % int(p["price"]), "tip": Tx.t("A fair price.")},
				{"label": Tx.t("Haggle"), "tip": Tx.t("Half the time he halves the price; otherwise he leaves in a huff.")},
				{"label": Tx.t("Decline"), "tip": Tx.t("Nothing happens.")}]}
		"bandits":
			return {"title": Tx.t("Bandits demand tribute"), "body": Tx.t("A band of outlaws sends word: %d gold, or they burn your outlying farms.") % int(p["gold"]), "default": 1, "options": [
				{"label": Tx.t("Pay %d gold") % int(p["gold"]), "tip": Tx.t("They go away, for now.")},
				{"label": Tx.t("Refuse"), "tip": Tx.t("%d bandits attack.") % int(p["raiders"])},
				{"label": Tx.t("Bribe their captain (%d gold)") % (int(p["gold"]) / 2), "tip": Tx.t("Works two times in three; if not, they attack anyway.")}]}
		"fever_rumour":
			return {"title": Tx.t("Fever in the lanes"), "body": Tx.t("Villagers whisper that a fever has come with the last travellers. The healer asks how to proceed."), "default": 1, "options": [
				{"label": Tx.t("Quarantine the sick (30 food, 20 wood)"), "tip": Tx.t("No one dies.")},
				{"label": Tx.t("Do nothing"), "tip": Tx.t("The fever may spread.")}]}
		"feast":
			return {"title": Tx.t("The villagers ask for a feast"), "body": Tx.t("A good season, they say, deserves a feast. It would cost %d food and %d gold.") % [int(p["food"]), int(p["gold"])], "default": 1, "options": [
				{"label": Tx.t("Hold the feast"), "tip": Tx.t("Starts a festival: people are happier.")},
				{"label": Tx.t("Not now"), "tip": Tx.t("Nothing happens.")}]}
		"veteran":
			return {"title": Tx.t("A veteran asks to serve"), "body": Tx.t("A scarred soldier, late of the king's army, offers his sword for a fee of %d gold.") % int(p["fee"]), "default": 1, "options": [
				{"label": Tx.t("Hire him (%d gold)") % int(p["fee"]), "tip": Tx.t("He joins as a soldier.")},
				{"label": Tx.t("Send him on his way"), "tip": Tx.t("Nothing happens.")}]}
		"expedition":
			return {"title": Tx.t("An old map"), "body": Tx.t("A pedlar sells a map to a lost cache. An expedition would cost %d gold and might bring back %d.") % [int(p["cost"]), int(p["prize"])], "default": 1, "options": [
				{"label": Tx.t("Fund the expedition (%d gold)") % int(p["cost"]), "tip": Tx.t("About one chance in two.")},
				{"label": Tx.t("Ignore it"), "tip": Tx.t("Nothing happens.")}]}
	return {"title": "", "body": "", "default": 0, "options": []}


## Applies option `index` of the pending event. Returns what happened.
func choose(index: int) -> String:
	if pending.is_empty():
		return ""
	var id: String = String(pending["id"])
	var p: Dictionary = pending["params"] as Dictionary
	pending = {}
	answered += 1
	var result: String = _apply(id, index, p)
	history.append(Tx.t("Day %d: %s") % [day, result])
	if history.size() > 12:
		history = history.slice(history.size() - 12)
	if result != "":
		EventBus.notify(result, GameEnums.NotificationKind.INFO)
	return result


func _spend(resource: String, amount: int) -> bool:
	return amount <= 0 or resource_manager.debit(resource, amount, "decision:%s:%d:%d" % [resource, day, Time.get_ticks_usec()])


func _gain(resource: String, amount: int) -> void:
	resource_manager.credit(resource, amount, "decision:%s:%d:%d" % [resource, day, Time.get_ticks_usec()])


func _newcomers(count: int, soldiers: int) -> void:
	var keep: Vector2 = military_system.get_keep_position()
	for i: int in range(count):
		var id: int = population_manager.create_villager(-1, keep + Vector2(60.0 + 14.0 * float(i), 40.0))
		if i < soldiers and id >= 0:
			population_manager.get_villager_data(id).profession_id = "soldier"


func _bandit_raid(count: int) -> void:
	military_system.spawn_raid(count, rng.randf() * TAU, count / 3)


func _apply(id: String, index: int, p: Dictionary) -> String:
	match id:
		"refugees":
			var n: int = int(p["count"])
			if index == 0 and _spend("food", n * 8):
				_newcomers(n, 0)
				return Tx.t("%d refugees join your settlement.") % n
			if index == 1 and _spend("food", n * 8) and _spend("gold", n * 5):
				_newcomers(n, n / 2)
				return Tx.t("%d refugees settle; %d of them take up arms.") % [n, n / 2]
			return Tx.t("The refugees move on.")
		"merchant":
			if index == 0 and _spend("gold", int(p["price"])):
				_gain("wood", int(p["wood"]))
				return Tx.t("You buy %d wood.") % int(p["wood"])
			if index == 1:
				if rng.randf() < 0.5 and _spend("gold", int(p["price"]) / 2):
					_gain("wood", int(p["wood"]))
					return Tx.t("The merchant gives way: %d wood for half the price.") % int(p["wood"])
				return Tx.t("The merchant storms off.")
			return Tx.t("The wagon rolls on.")
		"bandits":
			if index == 0 and _spend("gold", int(p["gold"])):
				return Tx.t("The bandits take their gold and vanish.")
			if index == 2 and _spend("gold", int(p["gold"]) / 2):
				if rng.randf() < 0.67:
					return Tx.t("The captain pockets the bribe and leads his men away.")
				_bandit_raid(int(p["raiders"]))
				return Tx.t("The captain takes your gold and attacks anyway!")
			_bandit_raid(int(p["raiders"]))
			return Tx.t("The bandits attack!")
		"fever_rumour":
			if index == 0 and _spend("food", 30) and _spend("wood", 20):
				return Tx.t("The sick are kept apart; the fever dies out.")
			random_events.trigger("fever", day)
			return Tx.t("The fever spreads through the village.")
		"feast":
			if index == 0 and _spend("food", int(p["food"])) and _spend("gold", int(p["gold"])):
				EventBus.command_hold_festival.emit()
				return Tx.t("The villagers feast.")
			return Tx.t("The villagers grumble.")
		"veteran":
			if index == 0 and _spend("gold", int(p["fee"])):
				_newcomers(1, 1)
				return Tx.t("The veteran joins your soldiers.")
			return Tx.t("The veteran leaves.")
		"expedition":
			if index == 0 and _spend("gold", int(p["cost"])):
				if rng.randf() < 0.5:
					_gain("gold", int(p["prize"]))
					return Tx.t("The expedition returns with %d gold!") % int(p["prize"])
				return Tx.t("The expedition finds nothing and returns.")
			return Tx.t("You ignore the map.")
	return ""


func serialize() -> Dictionary:
	return {"day": day, "last": last_day, "pending": pending.duplicate(true), "answered": answered, "history": history.duplicate()}


func restore(state: Dictionary) -> void:
	reset()
	day = int(state.get("day", 0))
	last_day = int(state.get("last", -100))
	answered = int(state.get("answered", 0))
	var saved: Variant = state.get("pending", {})
	if typeof(saved) == TYPE_DICTIONARY and not (saved as Dictionary).is_empty() and IDS.has(String((saved as Dictionary).get("id", ""))):
		pending = {"id": String(saved["id"]), "params": (saved["params"] as Dictionary).duplicate(), "until": int(saved.get("until", day + EXPIRY_DAYS))}
		_present()
	var past: Variant = state.get("history", [])
	if typeof(past) == TYPE_ARRAY:
		for line: Variant in past:
			history.append(String(line))
