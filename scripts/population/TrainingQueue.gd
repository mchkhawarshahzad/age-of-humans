class_name TrainingQueue
extends RefCounted
## People are not created instantly: training a villager at the keep or a
## soldier at a barracks takes time. Jobs wait in a per-building queue (one
## trains at a time) and the person appears, with a poof, when the timer ends.
## Costs are taken at completion by the callbacks, which also re-check them.

signal job_completed(job: Dictionary, result: Dictionary)

const VILLAGER_SECONDS: float = 8.0
const SPEARMAN_SECONDS: float = 10.0
const ARCHER_SECONDS: float = 12.0
## Queues are long; what really limits them is wood, food and free housing, checked when each unit is queued and again when it finishes.
const MAX_PER_BUILDING: int = 20

## {"kind": "villager"|"spearman"|"archer", "building": id, "total": s, "left": s}
var jobs: Array[Dictionary] = []
## `finish(job) -> Dictionary` creates the person: {"ok": bool, "reason": String}.
var finish: Callable = Callable()
## Speed multiplier (a research or building bonus could change it later).
var speed: float = 1.0


func seconds_for(kind: String) -> float:
	match kind:
		"archer":
			return ARCHER_SECONDS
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


## Only the first job of each building progresses.
func on_simulation_tick(step: float) -> void:
	var working: Dictionary = {}
	var done: Array[Dictionary] = []
	for job: Dictionary in jobs:
		var building: int = int(job["building"])
		if working.has(building):
			continue
		working[building] = true
		job["left"] = float(job["left"]) - step * speed
		if float(job["left"]) <= 0.0:
			done.append(job)
	for job: Dictionary in done:
		jobs.erase(job)
		var result: Dictionary = finish.call(job) if finish.is_valid() else {"ok": false, "reason": ""}
		job_completed.emit(job, result)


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
			return true
		seen += 1
	return false


func cancel_building(building_id: int) -> int:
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
