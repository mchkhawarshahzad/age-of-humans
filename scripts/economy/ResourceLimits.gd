class_name ResourceLimits
extends RefCounted
## Player-set stock limits and priorities per resource. Producers stop when the stock they would
## add to is at its limit and resume (with hysteresis, so they do not flicker) once it is used.
## Nothing is ever discarded: limits only gate new work.

const UNLIMITED: int = 0
const FIXED: int = 1
const DISABLED: int = 2
const POPULATION: int = 3
const AUTO: int = 4
const MODE_NAMES: Array[String] = ["Unlimited", "Fixed limit", "Disabled", "Per villager", "Automatic"]
const MODE_HINTS: Array[String] = [
	"Gather as much as storage allows.",
	"Stop gathering once the stock reaches the limit.",
	"Do not gather this resource at all.",
	"The limit is the population times a number per villager (food: 5 each by default).",
	"The game balances the limit from population and storage room.",
]
const PRIORITY_MIN: int = 1
const PRIORITY_MAX: int = 5
const DEFAULT_PRIORITY: int = 3
const NO_LIMIT: int = 1073741824
const RESUME_FRACTION: float = 0.9
const FOOD_LIKE: Array[String] = ["food", "meat", "fish", "wheat", "bread", "apples", "milk", "cheese", "flour"]

var resource_manager: ResourceManager = null
var population_manager: PopulationManager = null
## resource id -> {"mode": int, "target": int, "per_head": int, "priority": int}
var entries: Dictionary = {}
var _held: Dictionary = {}  ## resource ids whose producers are currently paused at the limit


func reset() -> void:
	entries.clear()
	_held.clear()


func entry(resource_id: String) -> Dictionary:
	if not entries.has(resource_id):
		entries[resource_id] = {
			"mode": UNLIMITED,
			"target": 100,
			"per_head": 5 if FOOD_LIKE.has(resource_id) else 3,
			"priority": DEFAULT_PRIORITY,
		}
	return entries[resource_id]


func mode_of(resource_id: String) -> int:
	return int(entry(resource_id)["mode"]) if entries.has(resource_id) else UNLIMITED


func priority_of(resource_id: String) -> int:
	return int(entry(resource_id)["priority"]) if entries.has(resource_id) else DEFAULT_PRIORITY


func set_mode(resource_id: String, mode: int) -> void:
	entry(resource_id)["mode"] = clampi(mode, UNLIMITED, AUTO)
	_held.erase(resource_id)


func set_target(resource_id: String, target: int) -> void:
	entry(resource_id)["target"] = maxi(0, target)
	_held.erase(resource_id)


func set_per_head(resource_id: String, per_head: int) -> void:
	entry(resource_id)["per_head"] = maxi(0, per_head)
	_held.erase(resource_id)


func set_priority(resource_id: String, priority: int) -> void:
	entry(resource_id)["priority"] = clampi(priority, PRIORITY_MIN, PRIORITY_MAX)


## The stock level at which producers of this resource stop.
func cap_of(resource_id: String) -> int:
	if not entries.has(resource_id):
		return NO_LIMIT
	var data: Dictionary = entries[resource_id]
	var population: int = population_manager.get_population_count() if population_manager != null else 0
	match int(data["mode"]):
		FIXED:
			return int(data["target"])
		DISABLED:
			return 0
		POPULATION:
			return population * int(data["per_head"])
		AUTO:
			var wanted: int = maxi(20, population * int(data["per_head"]) * 2)
			if resource_manager != null:
				var room: int = resource_manager.get_group_capacity(ResourceManager.storage_group_of(resource_id))
				if room > 0 and room < NO_LIMIT:
					wanted = mini(wanted, int(float(room) * 0.9))
			return wanted
	return NO_LIMIT


## True while more of the resource is wanted. `incoming` counts goods already made but not yet stored
## (carried or waiting at the workplace), so nothing overshoots.
func wants_more(resource_id: String, incoming: int = 0) -> bool:
	if not entries.has(resource_id) or int(entries[resource_id]["mode"]) == UNLIMITED:
		return true
	var cap: int = cap_of(resource_id)
	if cap <= 0:
		return false
	var stock: int = (resource_manager.get_quantity(resource_id) if resource_manager != null else 0) + incoming
	if stock >= cap:
		_held[resource_id] = true
		return false
	if _held.has(resource_id):
		if float(stock) < float(cap) * RESUME_FRACTION:
			_held.erase(resource_id)
			return true
		return false
	return true


func is_limited(resource_id: String) -> bool:
	return entries.has(resource_id) and mode_of(resource_id) != UNLIMITED


func any_limited() -> bool:
	for resource_id: Variant in entries.keys():
		if mode_of(String(resource_id)) != UNLIMITED:
			return true
	return false


func serialize() -> Dictionary:
	return {"entries": entries.duplicate(true)}


func restore(state: Dictionary) -> void:
	reset()
	var saved: Variant = state.get("entries", {})
	if typeof(saved) != TYPE_DICTIONARY:
		return
	for key: Variant in (saved as Dictionary).keys():
		var data: Variant = (saved as Dictionary)[key]
		if typeof(data) != TYPE_DICTIONARY:
			continue
		var fresh: Dictionary = entry(String(key))
		fresh["mode"] = clampi(int((data as Dictionary).get("mode", UNLIMITED)), UNLIMITED, AUTO)
		fresh["target"] = maxi(0, int((data as Dictionary).get("target", 100)))
		fresh["per_head"] = maxi(0, int((data as Dictionary).get("per_head", 3)))
		fresh["priority"] = clampi(int((data as Dictionary).get("priority", DEFAULT_PRIORITY)), PRIORITY_MIN, PRIORITY_MAX)
