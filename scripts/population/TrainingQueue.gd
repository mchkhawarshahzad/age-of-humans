class_name TrainingQueue
extends RefCounted
## People are not created instantly: training a villager at the keep or a
## soldier at a barracks takes time. Jobs wait in a per-building queue (one
## trains at a time) and the person appears, with a poof, when the timer ends.
## Costs are taken at completion by the callbacks, which also re-check them.

signal job_completed(job: Dictionary, result: Dictionary)
## A finished unit could not be created yet (no housing, food, wood...): it waits and retries.
signal job_blocked(job: Dictionary, reason: String)

const RETRY_SECONDS: float = 1.0

const VILLAGER_SECONDS: float = 8.0
const SPEARMAN_SECONDS: float = 10.0
const ARCHER_SECONDS: float = 12.0
const HORSEMAN_SECONDS: float = 16.0
const RAM_SECONDS: float = 22.0
const CATAPULT_SECONDS: float = 28.0
## Queues are long; what really limits them is wood, food and free housing, checked when each unit is queued and again when it finishes.
const MAX_PER_BUILDING: int = 20

## {"kind": "villager"|"spearman"|"archer", "building": id, "total": s, "left": s}
var jobs: Array[Dictionary] = []
## `finish(job) -> Dictionary` creates the person: {"ok": bool, "reason": String}.
var finish: Callable = Callable()
## Speed multiplier (a research or building bonus could change it later).
var speed: float = 1.0
## Per building: production paused by the player, why a finished unit is waiting, and the unit kind
## that is queued again whenever the queue runs dry (continuous production).
var paused: Dictionary = {}
var blocked: Dictionary = {}
var repeating: Dictionary = {}
var _retry_in: Dictionary = {}


func seconds_for(kind: String) -> float:
	if MilitarySystem.VARIANTS.has(kind):
		var variant: Dictionary = MilitarySystem.VARIANTS[kind] as Dictionary
		return seconds_for(String(variant["base"])) * float(variant["seconds"])
	match kind:
		"archer":
			return ARCHER_SECONDS
		"horseman":
			return HORSEMAN_SECONDS
		"ram":
			return RAM_SECONDS
		"catapult":
			return CATAPULT_SECONDS
		"spearman":
			return SPEARMAN_SECONDS
		_:
			return VILLAGER_SECONDS


func queued_at(building_id: int) -> int:
	var count: int = 0
	for job: Dictionary in jobs:
		if int(job["building"]) == building_id:
			count += 1
	return count


## Adds a job. False when that building's queue is full.
func enqueue(kind: String, building_id: int) -> bool:
	if queued_at(building_id) >= MAX_PER_BUILDING:
		return false
	var total: float = seconds_for(kind)
	jobs.append({"kind": kind, "building": building_id, "total": total, "left": total})
	return true


## Only the first job of each building progresses (unless the player paused that building). A unit
## that cannot be created yet (no housing, food or wood) stays at the front, ready, and is retried
## every second; the reason is kept in `blocked` so the panel can say why production stopped.
func on_simulation_tick(step: float) -> void:
	var working: Dictionary = {}
	var done: Array[Dictionary] = []
	for job: Dictionary in jobs:
		var building: int = int(job["building"])
		if working.has(building):
			continue
		working[building] = true
		if bool(paused.get(building, false)):
			continue
		if float(job["left"]) > 0.0:
			job["left"] = float(job["left"]) - step * speed
		if float(job["left"]) <= 0.0:
			_retry_in[building] = float(_retry_in.get(building, 0.0)) - step
			if float(_retry_in[building]) <= 0.0:
				_retry_in[building] = RETRY_SECONDS
				done.append(job)
	for job: Dictionary in done:
		var building_id: int = int(job["building"])
		var result: Dictionary = finish.call(job) if finish.is_valid() else {"ok": false, "reason": ""}
		if bool(result.get("ok", false)):
			jobs.erase(job)
			blocked.erase(building_id)
			_retry_in.erase(building_id)
			job_completed.emit(job, result)
			# Continuous production: queue the same unit again once the queue has run dry.
			if repeating.has(building_id) and queued_at(building_id) == 0:
				enqueue(String(repeating[building_id]), building_id)
		else:
			var reason: String = String(result.get("reason", ""))
			if not blocked.has(building_id) or String(blocked[building_id]) != reason:
				job_blocked.emit(job, reason)
			blocked[building_id] = reason


func set_paused(building_id: int, value: bool) -> void:
	if value:
		paused[building_id] = true
	else:
		paused.erase(building_id)


func is_paused(building_id: int) -> bool:
	return bool(paused.get(building_id, false))


## Why a building is not producing right now ("" while it is): paused, or the reason the last unit could not be made.
func status_reason(building_id: int, paused_text: String) -> String:
	if is_paused(building_id) and queued_at(building_id) > 0:
		return paused_text
	return String(blocked.get(building_id, "")) if queued_at(building_id) > 0 else ""


## Continuous production: when the queue empties, the same unit is queued again.
func set_repeating(building_id: int, kind: String) -> void:
	if kind.is_empty():
		repeating.erase(building_id)
	else:
		repeating[building_id] = kind


func is_repeating(building_id: int) -> bool:
	return repeating.has(building_id)


## The jobs waiting at one building, in order (index 0 is the one being trained).
func jobs_at(building_id: int) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for job: Dictionary in jobs:
		if int(job["building"]) == building_id:
			list.append(job)
	return list


## Cancels the `index`-th job of a building (0 = the one in progress, whose progress is lost).
## Costs are only taken when a job finishes, so nothing needs refunding.
func cancel_job(building_id: int, index: int) -> bool:
	var seen: int = 0
	for job: Dictionary in jobs:
		if int(job["building"]) != building_id:
			continue
		if seen == index:
			jobs.erase(job)
			blocked.erase(building_id)
			if queued_at(building_id) == 0:
				repeating.erase(building_id)  # emptying the queue by hand also ends continuous production
			return true
		seen += 1
	return false


func cancel_building(building_id: int) -> int:
	paused.erase(building_id)
	blocked.erase(building_id)
	repeating.erase(building_id)
	var kept: Array[Dictionary] = []
	var removed: int = 0
	for job: Dictionary in jobs:
		if int(job["building"]) == building_id:
			removed += 1
		else:
			kept.append(job)
	jobs = kept
	return removed


## Seconds until the first job at `building_id` finishes, or 0 with no job.
func seconds_left(building_id: int) -> float:
	for job: Dictionary in jobs:
		if int(job["building"]) == building_id:
			return maxf(0.0, float(job["left"]))
	return 0.0


func reset() -> void:
	jobs.clear()
	paused.clear()
	blocked.clear()
	repeating.clear()
	_retry_in.clear()


## Pause and repeat settings travel with the save next to the job list.
func serialize_state() -> Dictionary:
	return {"paused": paused.keys(), "repeating": repeating.duplicate()}


func restore_state(raw: Variant) -> void:
	paused.clear()
	repeating.clear()
	if typeof(raw) != TYPE_DICTIONARY:
		return
	for id: Variant in (raw as Dictionary).get("paused", []) as Array:
		paused[int(id)] = true
	var rep: Dictionary = (raw as Dictionary).get("repeating", {}) as Dictionary
	for id: Variant in rep.keys():
		repeating[int(id)] = String(rep[id])


func serialize() -> Array:
	var list: Array = []
	for job: Dictionary in jobs:
		list.append(job.duplicate())
	return list


func restore(raw: Variant) -> void:
	jobs.clear()
	if typeof(raw) != TYPE_ARRAY:
		return
	for entry: Variant in raw as Array:
		if typeof(entry) == TYPE_DICTIONARY and (entry as Dictionary).has("kind"):
			var job: Dictionary = entry as Dictionary
			jobs.append({"kind": String(job["kind"]), "building": int(job.get("building", -1)), "total": float(job.get("total", 8.0)), "left": float(job.get("left", 8.0))})
