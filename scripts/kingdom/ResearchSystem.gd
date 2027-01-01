class_name ResearchSystem
extends RefCounted

## A small technology tree. One technology is researched at a time; it takes a
## number of real simulation seconds (pause and game speed apply, day and night do not) and its cost is paid when research starts. Effects are plain
## multipliers read by the systems they affect.

const DATA_PATH: String = "res://data/technologies/technologies.json"

var resource_manager: ResourceManager = null
var technologies: Array[Dictionary] = []
var completed: Dictionary = {}
var current_id: String = ""
var days_done: int = 0
## Seconds of the simulation clock spent on the technology being researched.
var progress_seconds: float = 0.0
## The player researches against the simulation clock; a rival lord (which has no clock of its own) counts days.
var time_based: bool = true
## Optional `() -> bool`: true while a finished Technology Center stands. Unset means no building is needed.
var center_check: Callable = Callable()
var categories: Array[String] = []
## Optional `() -> int`: the settlement's current age index (see AgeSystem). Unset means no age limits.
var age_check: Callable = Callable()


func setup(resources: ResourceManager) -> void:
	resource_manager = resources
	technologies.clear()
	categories.clear()
	var file: FileAccess = FileAccess.open(DATA_PATH, FileAccess.READ)
	if file != null:
		var parsed: Variant = JSON.parse_string(file.get_as_text())
		file.close()
		if typeof(parsed) == TYPE_DICTIONARY:
			for category: Variant in (parsed as Dictionary).get("categories", []):
				categories.append(String(category))
			for entry: Variant in (parsed as Dictionary).get("technologies", []):
				if typeof(entry) == TYPE_DICTIONARY:
					technologies.append(entry)
	reset()


func reset() -> void:
	completed.clear()
	current_id = ""
	days_done = 0
	progress_seconds = 0.0


func get_tech(id: String) -> Dictionary:
	for entry: Dictionary in technologies:
		if String(entry.get("id", "")) == id:
			return entry
	return {}


func is_done(id: String) -> bool:
	return completed.has(id)


func is_unlocked(id: String) -> bool:
	for required: Variant in get_tech(id).get("requires", []):
		if not is_done(String(required)):
			return false
	return true


func can_start(id: String) -> Dictionary:
	var tech: Dictionary = get_tech(id)
	if tech.is_empty():
		return {"ok": false, "reason": Tx.t("Unknown technology.")}
	if is_done(id):
		return {"ok": false, "reason": Tx.t("Already researched.")}
	if age_check.is_valid() and int(tech.get("min_age", 0)) > int(age_check.call()):
		return {"ok": false, "reason": Tx.t("Your settlement has not reached the age for this technology.")}
	if center_check.is_valid() and not bool(center_check.call()):
		return {"ok": false, "reason": Tx.t("Build a Technology Center to research.")}
	if current_id != "":
		return {"ok": false, "reason": Tx.t("Another technology is being researched.")}
	if not is_unlocked(id):
		return {"ok": false, "reason": Tx.t("Research its prerequisite first.")}
	if resource_manager == null:
		if afford.is_valid() and not bool(afford.call(tech.get("cost", {}))):
			return {"ok": false, "reason": Tx.t("Not enough resources.")}
		return {"ok": true, "reason": ""}
	if not resource_manager.can_afford(tech.get("cost", {})):
		return {"ok": false, "reason": resource_manager.shortfall_text(tech.get("cost", {}))}
	return {"ok": true, "reason": ""}


func start(id: String) -> Dictionary:
	var check: Dictionary = can_start(id)
	if not bool(check["ok"]):
		return check
	var tech: Dictionary = get_tech(id)
	if resource_manager == null:
		if charge.is_valid():
			charge.call(tech.get("cost", {}))
		current_id = id
		days_done = 0
		progress_seconds = 0.0
		return {"ok": true, "reason": ""}
	var transaction := ResourceTransaction.create("research:%s:%d" % [id, Time.get_ticks_usec()], "Research " + id)
	var cost: Dictionary = tech.get("cost", {})
	for resource_id: Variant in cost.keys():
		transaction.add_debit(String(resource_id), int(cost[resource_id]))
	if not bool(resource_manager.try_apply(transaction).get("ok", false)):
		return {"ok": false, "reason": Tx.t("Not enough resources.")}
	current_id = id
	days_done = 0
	progress_seconds = 0.0
	return {"ok": true, "reason": ""}


## In-game days still to go for the technology being researched (0 when none).
func days_left() -> int:
	if current_id == "":
		return 0
	return maxi(0, int(get_tech(current_id).get("days", 1)) - days_done)


## Length of a technology in seconds of the simulation clock.
func seconds_of(id: String) -> float:
	var tech: Dictionary = get_tech(id)
	if tech.has("seconds"):
		return maxf(1.0, float(tech["seconds"]))
	return maxf(1.0, float(int(tech.get("days", 4))) * 8.0)


func seconds_left() -> float:
	if current_id == "":
		return 0.0
	return maxf(0.0, seconds_of(current_id) - progress_seconds)


## 0..1 of the technology being researched.
func fraction() -> float:
	if current_id == "":
		return 0.0
	if not time_based:
		return clampf(float(days_done) / float(maxi(1, int(get_tech(current_id).get("days", 1)))), 0.0, 1.0)
	return clampf(progress_seconds / seconds_of(current_id), 0.0, 1.0)


## Advances research by `step` seconds of the simulation clock (already scaled by pause and game speed).
func advance(step: float) -> void:
	if current_id == "" or not time_based or step <= 0.0:
		return
	progress_seconds += step
	if progress_seconds >= seconds_of(current_id):
		_finish()


func _finish() -> void:
	var finished: String = current_id
	completed[finished] = true
	current_id = ""
	days_done = 0
	progress_seconds = 0.0
	EventBus.research_completed.emit(finished)


## Rival lords count days; the player's research ignores them.
func on_day_passed(_day: int, _season_id: String, _year: int) -> void:
	if current_id == "" or time_based:
		return
	days_done += 1
	if days_done >= int(get_tech(current_id).get("days", 1)):
		_finish()


## Optional Callable returning the work-speed bonus from fear (set by the session).
var fear_work_source: Callable = Callable()


## Summed effect value of one kind (for "yield" the resource id must match).
## A rival lord's research has no resource manager: these two callables pay for it from the lord's own
## stockpile (`afford(cost) -> bool`, `charge(cost)`). Every other rule is the player's.
var afford: Callable = Callable()
var charge: Callable = Callable()

## `() -> String`: the player's civilization, whose own small bonus counts like a technology.
var civ_source: Callable = Callable()


func bonus(kind: String, resource_id: String = "") -> float:
	var total: float = 0.0
	if civ_source.is_valid():
		var civ_id: String = String(civ_source.call())
		if civ_id != "":
			total += Civilizations.yields_more(civ_id, resource_id) if kind == "yield" else Civilizations.bonus(civ_id, kind)
	if kind == "work_speed" and fear_work_source.is_valid():
		total += float(fear_work_source.call())
	for id: Variant in completed.keys():
		var effect: Dictionary = get_tech(String(id)).get("effect", {})
		if String(effect.get("type", "")) != kind:
			continue
		var targets: Array = effect.get("resources", []) as Array
		if not targets.is_empty() and not (targets.has("*") or targets.has(resource_id)):
			continue
		total += float(effect.get("value", 0.0))
	return total


## Technologies of one category in tier order.
func in_category(category: String) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for entry: Dictionary in technologies:
		if String(entry.get("category", "")) == category:
			list.append(entry)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("tier", 1)) < int(b.get("tier", 1)))
	return list


## How many finished technologies change how buildings look (masonry, mortar...).
func visual_tier() -> int:
	var count: int = 0
	for id: Variant in completed.keys():
		if bool(get_tech(String(id)).get("effect", {}).get("visual", false)):
			count += 1
	return count


func tier_progress(category: String) -> Vector2i:
	var all: Array[Dictionary] = in_category(category)
	var done: int = 0
	for entry: Dictionary in all:
		if is_done(String(entry["id"])):
			done += 1
	return Vector2i(done, all.size())


func serialize() -> Dictionary:
	return {"completed": completed.keys(), "current": current_id, "days": days_done, "seconds": progress_seconds}


func restore(state: Dictionary) -> void:
	reset()
	var done: Variant = state.get("completed", [])
	if typeof(done) == TYPE_ARRAY:
		for id: Variant in done:
			if not get_tech(String(id)).is_empty():
				completed[String(id)] = true
	var current: String = String(state.get("current", ""))
	if current != "" and not get_tech(current).is_empty() and not is_done(current):
		current_id = current
		# Older saves may hold a float or an out-of-range value: keep it inside the technology's own length.
		days_done = clampi(int(float(state.get("days", 0))), 0, maxi(1, int(get_tech(current).get("days", 1))))
		if state.has("seconds"):
			progress_seconds = clampf(float(state["seconds"]), 0.0, seconds_of(current))
		else:
			# A save from the day-counting version: keep the share of the technology that was done.
			progress_seconds = seconds_of(current) * float(days_done) / float(maxi(1, int(get_tech(current).get("days", 1))))
