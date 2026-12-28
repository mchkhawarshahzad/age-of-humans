class_name BehaviorRecorder
extends Node

## Debug system that records what every villager is doing and warns about abnormal behaviour.
##
## Sampled from the simulation tick (never per frame), so it costs nothing when `enabled` is false.
## For each villager it keeps: the current state, the previous state, why the state changed, the
## current destination and assignment, and how long it has spent in each state. From the
## transitions it raises warnings: door cycles (leaving and re-entering a house while it is day),
## ping-pong between two states, units standing still with an order, workers idle with work
## around, and excessive state churn. `report()` turns it all into text for logs and tests.

const SAMPLE_SECONDS: float = 0.5
const WINDOW: float = 120.0  ## seconds of history the repeat detectors look at
const DOOR_ENTRIES_LIMIT: int = 3  ## entries into a house in broad daylight inside two game days
const PINGPONG_STAYS: int = 5  ## A,B,A,B,A with every stay short
const SHORT_STAY: float = 8.0  ## a third of a game day: a real round trip is longer, a flip-flop is not
const STILL_SECONDS: float = 30.0
const STILL_DISTANCE: float = 3.0
const CHURN_PER_WINDOW: int = 100  ## a working day has ~6-14 changes (fewer with sleep) and WINDOW spans five game days
const WARN_COOLDOWN: float = 240.0
const IDLE_WORK_SECONDS: float = 90.0
const MAX_WARNINGS: int = 400

var enabled: bool = false
var population_manager: PopulationManager = null
var building_manager: BuildingManager = null
var calendar: CalendarManager = null
var daily_life: DailyLifeSystem = null

var clock: float = 0.0
var tracks: Dictionary = {}  ## villager id -> track
var warnings: Array[Dictionary] = []
var transitions_total: int = 0
var _accumulator: float = 0.0
var _last_warning: Dictionary = {}  ## "id:kind" -> clock


func setup(population: PopulationManager, buildings: BuildingManager, calendar_manager: CalendarManager, life: DailyLifeSystem) -> void:
	population_manager = population
	building_manager = buildings
	calendar = calendar_manager
	daily_life = life
	SimulationManager.simulation_tick.connect(_on_tick)


func reset() -> void:
	tracks.clear()
	warnings.clear()
	_last_warning.clear()
	clock = 0.0
	transitions_total = 0
	_accumulator = 0.0


func _on_tick(delta: float) -> void:
	if not enabled or population_manager == null:
		return
	clock += delta
	_accumulator += delta
	if _accumulator < SAMPLE_SECONDS:
		return
	var step: float = _accumulator
	_accumulator = 0.0
	var alive: Dictionary = {}
	for node: Villager in population_manager.get_all_nodes():
		if node.data == null:
			continue
		alive[node.data.id] = true
		_sample(node.data, step)
	for id: Variant in tracks.keys().duplicate():
		if not alive.has(id):
			tracks.erase(id)


## The state the villager is in, as one readable string.
func state_of(data: VillagerData) -> String:
	if data.life_state != "":
		return data.life_state
	var task: VillagerTask = data.current_task
	var micro: bool = task == null or task.type == GameEnums.TaskType.NONE or task.completed or (task.type == GameEnums.TaskType.MOVE and task.target_id != DailyLifeSystem.MOVE_MARK)
	# An employed villager stepping between work spots (plots, trees, the delivery trip) is working;
	# those hand-offs are not behaviour changes.
	if data.workplace_id >= 0 and data.inside_id < 0 and micro:
		return "working"
	if task == null or task.type == GameEnums.TaskType.NONE or task.completed:
		return "idle"
	return "task:" + task.label


func destination_of(data: VillagerData) -> String:
	var task: VillagerTask = data.current_task
	if task == null or task.completed or task.type == GameEnums.TaskType.NONE:
		return "-"
	return "(%d,%d)" % [int(task.destination.x), int(task.destination.y)]


func _sample(data: VillagerData, step: float) -> void:
	var track: Dictionary = tracks.get(data.id, {})
	var state: String = state_of(data)
	if track.is_empty():
		track = {"state": state, "previous": "-", "reason": "first seen", "since": clock, "time_in": {}, "history": [],
			"doors": [], "doors_all": [], "beds": [], "fires": [], "hides": [], "hidden": false, "jobs": [], "job": data.workplace_id, "inside": data.inside_id, "pos": data.position, "still": 0.0, "idle_work": 0.0, "changes": []}
		tracks[data.id] = track
	var time_in: Dictionary = track["time_in"]
	time_in[state] = float(time_in.get(state, 0.0)) + step
	# State transitions.
	if state != String(track["state"]):
		var stayed: float = clock - float(track["since"])
		(track["history"] as Array).append({"state": track["state"], "stayed": stayed, "at": clock, "dest": track.get("dest", "-"), "reason": track["reason"]})
		if (track["history"] as Array).size() > 12:
			(track["history"] as Array).pop_front()
		(track["changes"] as Array).append(clock)
		track["previous"] = track["state"]
		track["state"] = state
		track["since"] = clock
		track["dest"] = destination_of(data)
		if state == DailyLifeSystem.TO_BED:
			(track["beds"] as Array).append(clock)
		if state == DailyLifeSystem.TO_FIRE:
			(track["fires"] as Array).append(clock)
		track["reason"] = data.transition_reason if data.life_state != "" else "task: " + (data.current_task.label if data.current_task != null else "-")
		transitions_total += 1
		_check_pingpong(data, track)
	_trim(track["changes"] as Array)
	if (track["changes"] as Array).size() > CHURN_PER_WINDOW:
		_warn(data, track, "churn", "%d state changes in %d s" % [(track["changes"] as Array).size(), int(WINDOW)])
	# Door use: entering a house by day over and over is the "in and out" bug.
	if data.inside_id != int(track["inside"]):
		if data.inside_id >= 0:
			(track["doors_all"] as Array).append(clock)
		if data.inside_id >= 0 and _midday():
			(track["doors"] as Array).append(clock)
		track["inside"] = data.inside_id
	# Being moved between workplaces over and over (stock limits shuffling the crews) looks like
	# walking back and forth between the job, the village centre and home.
	if data.workplace_id != int(track["job"]):
		(track["jobs"] as Array).append(clock)
		track["job"] = data.workplace_id
	_trim(track["jobs"] as Array, _day_seconds() * 3.0)
	if (track["jobs"] as Array).size() >= 5:
		_warn(data, track, "job_shuffle", "changed workplace %d times in three days" % (track["jobs"] as Array).size())
	# Setting off for bed again and again is the "go home, go back to work, go home" loop, whether or
	# not the villager ever reaches the door.
	# Setting off for the fire again and again between jobs: the "walk to the fire, get called back
	# to work, walk to the fire" loop (a normal day has at most a trip or two).
	_trim(track["fires"] as Array, _day_seconds() * 1.5)
	if (track["fires"] as Array).size() >= 4:
		_warn(data, track, "fire_cycle", "set off for the fire %d times in a day and a half" % (track["fires"] as Array).size())
	_trim(track["beds"] as Array, _day_seconds() * 1.5)
	if (track["beds"] as Array).size() >= 3:
		_warn(data, track, "bed_walks", "set off for bed %d times in a day and a half" % (track["beds"] as Array).size())
	# Indoor workers vanish into their building each time they arrive: many arrivals in a short
	# time is the same "in and out" loop seen at the workplace.
	var node_now: Villager = population_manager.get_villager_node(data.id) if population_manager != null else null
	if node_now != null:
		var hidden_now: bool = not node_now.visible
		if hidden_now and not bool(track["hidden"]):
			(track["hides"] as Array).append(clock)
		track["hidden"] = hidden_now
	_trim(track["hides"] as Array, _day_seconds() * 1.5)
	if (track["hides"] as Array).size() >= 10:
		_warn(data, track, "workplace_in_and_out", "went indoors at the workplace %d times in a day and a half" % (track["hides"] as Array).size())
	_trim(track["doors"] as Array, _day_seconds() * 2.0)
	_trim(track["doors_all"] as Array, _day_seconds() * 1.5)
	# A normal day has one night indoors (and perhaps a meal). Four entries in a day and a half is the
	# "in and out of the house" behaviour, whatever the hour.
	if (track["doors_all"] as Array).size() >= 4:
		_warn(data, track, "house_in_and_out", "entered a house %d times in a day and a half" % (track["doors_all"] as Array).size())
	if (track["doors"] as Array).size() >= DOOR_ENTRIES_LIMIT:
		_warn(data, track, "door_cycle", "entered a house %d times in broad daylight within two days" % (track["doors"] as Array).size())
	# Standing still while carrying out an order.
	var moved: float = data.position.distance_to(track["pos"] as Vector2)
	var ordered: bool = data.current_task != null and data.current_task.type == GameEnums.TaskType.MOVE and not data.current_task.completed
	if ordered and data.inside_id < 0 and moved < STILL_DISTANCE:
		track["still"] = float(track["still"]) + step
	else:
		track["still"] = 0.0
	track["pos"] = data.position
	if float(track["still"]) >= STILL_SECONDS:
		_warn(data, track, "stuck", "has a move order but has not moved for %d s | %s" % [int(track["still"]), _stuck_diagnosis(data)])
		track["still"] = 0.0
	# Adults with a workplace that spend a long time idle outdoors in daylight.
	if state == "idle" and data.workplace_id >= 0 and data.inside_id < 0 and not _night():
		track["idle_work"] = float(track["idle_work"]) + step
		if float(track["idle_work"]) >= IDLE_WORK_SECONDS:
			_warn(data, track, "idle_with_workplace", "idle for %d s although assigned to building %d" % [int(track["idle_work"]), data.workplace_id])
			track["idle_work"] = 0.0
	else:
		track["idle_work"] = 0.0


func _check_pingpong(data: VillagerData, track: Dictionary) -> void:
	var history: Array = track["history"]
	if history.size() < PINGPONG_STAYS - 1:
		return
	var recent: Array = history.slice(history.size() - (PINGPONG_STAYS - 1))
	var a: String = String(recent[0]["state"])
	var b: String = String(recent[1]["state"])
	if a == b:
		return
	# A soldier moving, pausing and moving again is a patrol, a chase or a formation settling: orders
	# the player gave, not the villager flip-flop this detector exists for.
	if data.profession_id == "soldier":
		return
	# Gather <-> carry is the work loop itself (fell, carry, fell again), not a flip-flop.
	if (a.begins_with("task:") or a == "working") and (b.begins_with("task:") or b == "working"):
		return
	for i: int in range(recent.size()):
		var expected: String = a if i % 2 == 0 else b
		if String((recent[i] as Dictionary)["state"]) != expected or float((recent[i] as Dictionary)["stayed"]) > SHORT_STAY:
			return
	if String(track["state"]) != a:
		return
	if clock - float((recent[0] as Dictionary)["at"]) > WINDOW:
		return
	_warn(data, track, "ping_pong", "alternating %s <-> %s" % [a, b])


## Why a unit with a move order is not moving: where it stands, where it is going, what the path
## finder says right now, and whether its own cell is walkable.
func _stuck_diagnosis(data: VillagerData) -> String:
	var node: Villager = population_manager.get_villager_node(data.id) if population_manager != null else null
	var navigation: Variant = population_manager.navigation if population_manager != null else null
	if node == null or navigation == null:
		return "no node/navigation"
	var task: VillagerTask = data.current_task
	var dest: Vector2 = task.destination if task != null else Vector2.ZERO
	var here_cell: Vector2i = navigation.world_to_cell(node.global_position)
	var parts: PackedStringArray = PackedStringArray()
	parts.append("pos=(%d,%d) cell=%s dest=(%d,%d) activity=%d" % [node.global_position.x, node.global_position.y, here_cell, dest.x, dest.y, data.activity])
	parts.append("own_cell_walkable=%s remaining_path=%d visible=%s layer=%d inside=%d" % [navigation.is_walkable_cell(here_cell), node.remaining_path().size(), node.visible, node.collision_layer, data.inside_id])
	parts.append("can_request_path=%s" % navigation.can_request_path())
	var path: PackedVector2Array = navigation.find_path(node.global_position, dest)
	parts.append("fresh_path=%d end=%s" % [path.size(), path[path.size() - 1] if path.size() > 0 else "none"])
	var work: BuildingInstance = building_manager.get_instance(data.workplace_id) if building_manager != null else null
	if work != null:
		parts.append("workplace=%s@%s" % [work.definition_id, work.origin])
	return " ".join(parts)


func _night() -> bool:
	return daily_life != null and daily_life.is_night()


## Broad daylight: well clear of the dusk and dawn hours when going indoors is normal.
func _midday() -> bool:
	if daily_life == null:
		return false
	var p: float = daily_life.day_progress()
	return p > DailyLifeSystem.NIGHT_END + 0.1 and p < DailyLifeSystem.NIGHT_START - 0.12


func _day_seconds() -> float:
	return calendar.clock.seconds_per_day if calendar != null else 24.0


func _trim(times: Array, window: float = WINDOW) -> void:
	while not times.is_empty() and clock - float(times[0]) > window:
		times.pop_front()


func _warn(data: VillagerData, track: Dictionary, kind: String, detail: String) -> void:
	var key: String = "%d:%s" % [data.id, kind]
	if clock - float(_last_warning.get(key, -1.0e9)) < WARN_COOLDOWN:
		return
	_last_warning[key] = clock
	if warnings.size() >= MAX_WARNINGS:
		return
	if live_log:
		_write_live(data, kind, detail)
	warnings.append({
		"kind": kind, "id": data.id, "name": data.villager_name, "t": clock,
		"day": calendar.clock.total_days if calendar != null else 0,
		"state": String(track["state"]), "previous": String(track["previous"]), "reason": String(track["reason"]),
		"destination": destination_of(data), "workplace": data.workplace_id, "home": data.home_id,
		"profession": data.profession_id, "detail": detail,
		"recent": _recent_text(track), "routine_log": _routine_log(data.id),
	})


## The daily-life system's own record of why this villager changed routine (newest last).
func _routine_log(villager_id: int) -> String:
	if daily_life == null:
		return ""
	var parts: PackedStringArray = PackedStringArray()
	for entry: Dictionary in daily_life.transition_log:
		if int(entry["id"]) == villager_id:
			parts.append("d%d@%.2f %s>%s (%s)" % [int(entry["day"]), float(entry["progress"]), entry["from"], entry["to"], entry["reason"]])
	return " | ".join(parts.slice(maxi(0, parts.size() - 6)))


## The last few states with how long each lasted, newest last, for a warning's context.
func _recent_text(track: Dictionary) -> String:
	var parts: PackedStringArray = PackedStringArray()
	var history: Array = track["history"]
	for entry: Dictionary in history.slice(maxi(0, history.size() - 8)):
		parts.append("%s %.0fs@%s" % [entry["state"], float(entry["stayed"]), entry.get("dest", "-")])
	parts.append("NOW %s" % String(track["state"]))
	return " > ".join(parts)


## Debug builds with a window write each warning to the console and `user://behavior_warnings.log`,
## so a behaviour problem seen while playing leaves evidence (who, what state, why, recent history).
var live_log: bool = false


func _write_live(data: VillagerData, kind: String, detail: String) -> void:
	var track: Dictionary = tracks.get(data.id, {})
	var line: String = "[behavior] day %d %s #%d %s: %s | now=%s reason='%s' | recent: %s | routine: %s" % [
		calendar.clock.total_days if calendar != null else 0, kind, data.id, data.profession_id, detail,
		String(track.get("state", "?")), String(track.get("reason", "")), _recent_text(track) if not track.is_empty() else "", _routine_log(data.id)]
	print(line)
	var file: FileAccess = FileAccess.open("user://behavior_warnings.log", FileAccess.READ_WRITE if FileAccess.file_exists("user://behavior_warnings.log") else FileAccess.WRITE)
	if file != null:
		file.seek_end()
		file.store_line(line)
		file.close()


func warnings_of(kind: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for warning: Dictionary in warnings:
		if String(warning["kind"]) == kind:
			found.append(warning)
	return found


## Seconds each state accounted for across all villagers, largest first.
func time_by_state() -> Array:
	var sums: Dictionary = {}
	for track: Dictionary in tracks.values():
		for state: Variant in (track["time_in"] as Dictionary).keys():
			var key: String = String(state)
			if key.begins_with("task:"):
				key = "task"
			sums[key] = float(sums.get(key, 0.0)) + float((track["time_in"] as Dictionary)[state])
	var rows: Array = []
	for state: Variant in sums.keys():
		rows.append([String(state), float(sums[state])])
	rows.sort_custom(func(x: Array, y: Array) -> bool: return float(x[1]) > float(y[1]))
	return rows


func report(max_warnings: int = 12) -> String:
	var lines: PackedStringArray = PackedStringArray()
	var counts: Dictionary = {}
	for warning: Dictionary in warnings:
		counts[warning["kind"]] = int(counts.get(warning["kind"], 0)) + 1
	lines.append("villagers=%d transitions=%d warnings=%s" % [tracks.size(), transitions_total, str(counts)])
	var shown: int = 0
	for warning: Dictionary in warnings:
		if shown >= max_warnings:
			break
		shown += 1
		lines.append("  [%s] #%d %s day %d: %s | state=%s prev=%s reason='%s' dest=%s work=%d home=%d" % [
			warning["kind"], warning["id"], warning["profession"], warning["day"], warning["detail"],
			warning["state"], warning["previous"], warning["reason"], warning["destination"], warning["workplace"], warning["home"]])
		lines.append("      history: " + String(warning.get("recent", "")))
		lines.append("      routine: " + String(warning.get("routine_log", "")))
	return "\n".join(lines)
