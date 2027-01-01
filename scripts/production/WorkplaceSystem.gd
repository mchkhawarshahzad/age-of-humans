class_name WorkplaceSystem
extends Node

## Building-linked production chains for Prototype 0.2.
##
## Each completed workplace has one static definition, a bounded list of assigned
## villagers and per-cycle progress. Every inventory change is a single atomic
## ResourceManager transaction; world-node harvests are refunded if a credit is
## rejected. The system owns no villager or building state.

signal workplace_progress(building_id, ratio)
## A production cycle finished and yielded goods (used for hunting visuals).
signal cycle_completed(building_id, definition_id, amount)

var ships: ShipSystem = null
var research: ResearchSystem = null
var definitions: Array[WorkplaceDefinition] = []
const MINING_REACH: float = 9.0

var world_manager: WorldManager = null
var population_manager: PopulationManager = null
var building_manager: BuildingManager = null
var resource_manager: ResourceManager = null
var season_manager: SeasonManager = null
var calendar_manager: CalendarManager = null
var _workplaces: Array[Dictionary] = []
# References the same dictionaries as _workplaces; not part of the save format.
var _workplaces_by_id: Dictionary = {}
var assignments: Dictionary = {}
var _progress: Dictionary = {}
var _cycle_counts: Dictionary = {}
var _produced: Dictionary = {}
var _waiting: Dictionary = {}  # building_id (str) -> Array of missing input ids
# Goods made but not yet carried to storage, per building id (String).
var _pending: Dictionary = {}
var hauling: HaulingSystem = null
var weather_system: WeatherSystem = null


func setup(
	workplace_definitions: Array[WorkplaceDefinition],
	world: WorldManager,
	population: PopulationManager,
	buildings: BuildingManager,
	resources: ResourceManager,
	seasons: SeasonManager,
	calendar: CalendarManager
) -> void:
	definitions.clear()
	for definition: WorkplaceDefinition in workplace_definitions:
		if definition != null and definition.is_valid():
			definitions.append(definition)
	world_manager = world
	population_manager = population
	building_manager = buildings
	resource_manager = resources
	season_manager = seasons
	calendar_manager = calendar
	if (
		building_manager != null
		and not building_manager.is_connected(
			"building_completed", Callable(self, "_on_building_completed")
		)
	):
		building_manager.building_completed.connect(_on_building_completed)
	limits.resource_manager = resource_manager
	limits.population_manager = population_manager
	reset_state()


## Player-set stock limits; producers whose output is at its limit wait ("limit").
var limits: ResourceLimits = ResourceLimits.new()
const LIMIT_GRACE: float = 20.0  ## seconds a workplace must sit at its limit before its workers move on
const REBALANCE_INTERVAL: float = 5.0
const REASSIGN_COOLDOWN: float = 60.0  ## a workplace staffed by the balancer keeps its people this long
var _limited_for: Dictionary = {}  ## building id -> seconds spent at the limit
var _staffed_at: Dictionary = {}  ## building id -> clock when the balancer last staffed it
var _parked: Array[int] = []  ## workers released from limited workplaces, waiting for new work
var _rebalance_clock: float = 0.0
var _clock: float = 0.0


func reset_state() -> void:
	limits.reset()
	_limited_for.clear()
	_staffed_at.clear()
	_parked.clear()
	if population_manager != null:
		for key: Variant in assignments.keys():
			population_manager.clear_workplace(int(key))
	assignments.clear()
	_progress.clear()
	_kills.clear()
	_exhausted_told.clear()
	_cycle_counts.clear()
	_produced.clear()
	_waiting.clear()
	_pending.clear()
	_workplaces.clear()
	_workplaces_by_id.clear()
	if building_manager == null:
		return
	for instance: BuildingInstance in building_manager.get_all():
		if instance != null and instance.state == GameEnums.BuildingState.COMPLETE:
			_register_building(instance)


func serialize() -> Dictionary:
	var saved_workplaces: Array = []
	for workplace: Dictionary in _workplaces:
		(
			saved_workplaces
			. append(
				{
					"building_id": int(workplace.get("building_id", -1)),
					"definition_id": String(workplace.get("definition_id", "")),
					"workers": (workplace.get("workers", []) as Array).duplicate(true),
				}
			)
		)
	return {
		"workplaces": saved_workplaces,
		"assignments": assignments.duplicate(true),
		"progress": _progress.duplicate(true),
		"cycle_counts": _cycle_counts.duplicate(true),
		"produced": _produced.duplicate(true),
		"pending": _pending.duplicate(true),
		"limits": limits.serialize(),
	}


func restore(state: Dictionary) -> void:
	reset_state()
	limits.restore(state.get("limits", {}) as Dictionary if typeof(state.get("limits", {})) == TYPE_DICTIONARY else {})
	var saved_workplaces: Variant = state.get("workplaces", [])
	if typeof(saved_workplaces) == TYPE_ARRAY:
		for entry: Variant in saved_workplaces:
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			var saved: Dictionary = entry
			var building_id: int = int(saved.get("building_id", -1))
			var workplace: Dictionary = get_workplace(building_id)
			if workplace.is_empty():
				continue
			var workers: Variant = saved.get("workers", [])
			if typeof(workers) == TYPE_ARRAY:
				var normalized_workers: Array = []
				for value: Variant in workers:
					normalized_workers.append(int(value))
				workplace["workers"] = normalized_workers
				var definition: WorkplaceDefinition = get_definition(
					String(workplace.get("definition_id", ""))
				)
				for value: Variant in normalized_workers:
					var villager_id: int = int(value)
					assignments[str(villager_id)] = building_id
					if (
						definition != null
						and population_manager != null
						and population_manager.has_villager(villager_id)
					):
						population_manager.assign_workplace(
							villager_id, building_id, definition.profession_id
						)
	var raw_progress: Variant = state.get("progress", {})
	if typeof(raw_progress) == TYPE_DICTIONARY:
		_progress = (raw_progress as Dictionary).duplicate(true)
	var raw_cycles: Variant = state.get("cycle_counts", {})
	if typeof(raw_cycles) == TYPE_DICTIONARY:
		for key: Variant in raw_cycles:
			_cycle_counts[String(key)] = int(raw_cycles[key])
	var raw_produced: Variant = state.get("produced", {})
	if typeof(raw_produced) == TYPE_DICTIONARY:
		for key: Variant in raw_produced:
			_produced[String(key)] = int(raw_produced[key])
	var raw_pending: Variant = state.get("pending", {})
	if typeof(raw_pending) == TYPE_DICTIONARY:
		for key: Variant in raw_pending:
			_pending[String(key)] = maxi(0, int(raw_pending[key]))
	reconcile_assignments()


func reconcile_assignments() -> void:
	var stale: Array[int] = []
	for key: Variant in assignments.keys():
		var villager_id: int = int(key)
		var building_id: int = int(assignments[key])
		var workplace: Dictionary = get_workplace(building_id)
		if population_manager == null or not population_manager.has_villager(villager_id):
			stale.append(villager_id)
			continue
		var data: VillagerData = population_manager.get_villager_data(villager_id)
		if data == null or workplace.is_empty() or data.workplace_id != building_id:
			stale.append(villager_id)
	for villager_id: int in stale:
		unassign(villager_id)


func get_snapshot() -> Dictionary:
	return {
		"definitions": definitions.size(),
		"workplaces": get_workplaces(),
		"assignments": assignments.duplicate(true),
		"progress": _progress.duplicate(true),
		"cycle_counts": _cycle_counts.duplicate(true),
		"produced": _produced.duplicate(true),
	}


func get_definition(definition_id: String) -> WorkplaceDefinition:
	for definition: WorkplaceDefinition in definitions:
		if definition.id == definition_id:
			return definition
	return null


func get_workplaces() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for workplace: Dictionary in _workplaces:
		result.append(workplace.duplicate(true))
	return result


func get_workplace(building_id: int) -> Dictionary:
	return _workplaces_by_id.get(building_id, {}) as Dictionary


func get_workplace_info(building_id: int) -> Dictionary:
	var workplace: Dictionary = get_workplace(building_id)
	if workplace.is_empty():
		return {}
	var definition: WorkplaceDefinition = get_definition(String(workplace.get("definition_id", "")))
	if definition == null:
		return {}
	return {
		"building_id": building_id,
		"display_name": definition.display_name,
		"definition_id": definition.id,
		"profession_id": definition.profession_id,
		"output_id": definition.output_id,
		"workers": (workplace.get("workers", []) as Array).duplicate(true),
		"max_workers": definition.max_workers,
		"progress": get_progress(building_id),
		"cycle_seconds": definition.cycle_seconds,
		"produced": int(_produced.get(str(building_id), 0)),
		"waiting_for": (_waiting.get(str(building_id), []) as Array).duplicate(),
		"environment_rate": get_environment_rate(building_id, definition),
		"shift_start_hour": definition.shift_start_hour,
		"shift_end_hour": definition.shift_end_hour,
		"on_shift":
		(
			definition.is_on_shift(calendar_manager.clock.get_day_progress())
			if calendar_manager != null and calendar_manager.clock != null
			else false
		),
	}


## Why a finished workplace is not producing: {"kind": "", "items": []} when it
## is fine. Kinds: "no_worker", "missing", "storage", "season".
func get_stop_reason(building_id: int) -> Dictionary:
	var workplace: Dictionary = get_workplace(building_id)
	if workplace.is_empty():
		return {"kind": "", "items": []}
	var definition: WorkplaceDefinition = get_definition(String(workplace.get("definition_id", "")))
	if definition == null:
		return {"kind": "", "items": []}
	if (workplace.get("workers", []) as Array).is_empty():
		return {"kind": "no_worker", "items": []}
	var missing: Array = _missing_inputs(definition, building_id)
	if not missing.is_empty():
		if missing.has("limit"):
			return {"kind": "limit", "items": [definition.output_id]}
		if missing.has("storage"):
			return {"kind": "storage", "items": []}
		return {"kind": "missing", "items": missing}
	if season_manager != null and season_manager.get_modifier(definition.season_modifier, 1.0) <= 0.0:
		return {"kind": "season", "items": []}
	return {"kind": "", "items": []}


## Ingredient ids the workplace lacks right now, or "storage" when the finished
## goods would have nowhere to go.
func _missing_inputs(definition: WorkplaceDefinition, building_id: int = -1) -> Array:
	var missing: Array = []
	if definition.source_kind == "game" and building_id >= 0 and game_in_reach(building_id) <= 0:
		missing.append("game")
	if definition.source_kind == "stone" and building_id >= 0 and world_manager != null and _deposits_for(definition, building_id).is_empty():
		# The rock face is worked out: the quarry or mine has nothing left to dig.
		missing.append("deposit")
		if not _exhausted_told.has(building_id):
			_exhausted_told[building_id] = true
			EventBus.notify(Tx.t("%s has run out of rock to work. Build a new one near a fresh deposit.") % Tx.building(definition.id, definition.display_name), GameEnums.NotificationKind.WARNING)
	for resource_id: Variant in definition.inputs.keys():
		if resource_manager.get_quantity(String(resource_id)) < int(definition.inputs[resource_id]):
			missing.append(String(resource_id))
	if missing.is_empty() and not limits.wants_more(definition.output_id, get_pending(building_id) if building_id >= 0 else 0):
		missing.append("limit")
		return missing
	# No room for the goods (counting what is already waiting at the workplace): stop working
	# until storage is freed or a new store is built, instead of piling up output.
	if missing.is_empty() and definition.source_kind == "trees":
		# Woodcutters fell trees themselves; with no room for wood they wait at the camp.
		if resource_manager.get_space(definition.output_id) <= 0:
			missing.append("storage")
	elif missing.is_empty():
		var waiting: int = get_pending(building_id) if building_id >= 0 else 0
		if resource_manager.get_space(definition.output_id) - waiting < _yield_of(definition, building_id):
			missing.append("storage")
	return missing


## How many game animals a hunting lodge can reach.
const HUNT_REACH: float = 26.0


func game_in_reach(building_id: int) -> int:
	var instance: BuildingInstance = building_manager.get_instance(building_id) if building_manager != null else null
	if instance == null or world_manager == null:
		return 0
	return world_manager.wildlife.game_near(Vector2(instance.origin) + Vector2.ONE, HUNT_REACH)


## Terrain under the building and the weather scale how fast it produces.
func get_environment_rate(building_id: int, definition: WorkplaceDefinition) -> float:
	var farming: bool = definition.season_modifier == "agriculture"
	var mining: bool = definition.source_kind == "stone"
	if definition.source_kind == "game":
		# Thinned-out woods mean longer hunts: full speed with four or more animals in reach.
		return clampf(float(game_in_reach(building_id)) / 4.0, 0.3, 1.0)
	if not farming and not mining:
		return 1.0
	var rate: float = 1.0
	var instance: BuildingInstance = building_manager.get_instance(building_id)
	if instance != null and world_manager != null:
		var footprint: Vector2i = instance.get_footprint(
			building_manager.get_definition(instance.definition_id)
		)
		rate *= world_manager.get_footprint_yield(
			instance.origin, footprint, "farm" if farming else "mine"
		)
	if farming and weather_system != null:
		rate *= weather_system.get_farm_factor()
	if farming:
		rate *= irrigation_factor(building_id)
	return rate


## Fields near a finished well are watered by hand and yield more.
## Cells between the edge of the well and the edge of the field (they must be next door).
const WELL_REACH_CELLS: int = 2
const WELL_FARM_BONUS: float = 0.2


## True when a finished well stands within two cells of the building.
func has_water_near(building_id: int) -> bool:
	var instance: BuildingInstance = building_manager.get_instance(building_id) if building_manager != null else null
	if instance == null:
		return false
	var mine: Rect2i = Rect2i(instance.origin, instance.get_footprint(building_manager.get_definition(instance.definition_id)))
	for other: BuildingInstance in building_manager.get_all():
		if other.definition_id == "well" and other.is_complete():
			var theirs := Rect2i(other.origin, other.get_footprint(building_manager.get_definition("well")))
			if mine.grow(WELL_REACH_CELLS).intersects(theirs):
				return true
	return false


func irrigation_factor(building_id: int) -> float:
	return 1.0 + WELL_FARM_BONUS if has_water_near(building_id) else 1.0


## Happy workers work faster: 0.7x at zero morale, 1.0x at 60, 1.2x at 100.
static func morale_factor(morale: float) -> float:
	return 0.7 + clampf(morale, 0.0, 100.0) * 0.005


## How far through its cycle a workplace is, 0..1.
func progress_fraction(building_id: int) -> float:
	var workplace: Dictionary = get_workplace(building_id)
	var definition: WorkplaceDefinition = get_definition(String(workplace.get("definition_id", ""))) if not workplace.is_empty() else null
	if definition == null or definition.cycle_seconds <= 0.0:
		return 0.0
	return clampf(get_progress(building_id) / definition.cycle_seconds, 0.0, 1.0)


func get_progress(building_id: int) -> float:
	return float(_progress.get(str(building_id), 0.0))


## Puts idle villagers to work in finished workplaces that have none, then fills
## half-staffed ones. Returns how many villagers were assigned.
func auto_staff() -> int:
	if population_manager == null:
		return 0
	var idle: Array[int] = population_manager.get_idle_ids()
	var placed: int = 0
	for pass_number: int in range(2):
		for workplace: Dictionary in _workplaces:
			var building_id: int = int(workplace.get("building_id", -1))
			var definition: WorkplaceDefinition = get_definition(String(workplace.get("definition_id", "")))
			if definition == null or idle.is_empty():
				continue
			var count: int = (workplace.get("workers", []) as Array).size()
			if (pass_number == 0 and count > 0) or count >= definition.max_workers:
				continue
			while not idle.is_empty() and (workplace.get("workers", []) as Array).size() < definition.max_workers:
				var result: Dictionary = assign(building_id, idle[0])
				idle.remove_at(0)
				if bool(result.get("ok", false)):
					placed += 1
					if pass_number == 0:
						break
	return placed


## Moves workers off workplaces that sit at their stock limit and onto the ones whose resource is
## wanted, most important first. Only people the balancer itself released are moved, a workplace
## has to wait out LIMIT_GRACE before it loses anyone and keeps new staff for REASSIGN_COOLDOWN,
## so workers do not flip back and forth.
func rebalance(step: float) -> int:
	if not limits.any_limited():
		_limited_for.clear()
		return 0
	var moved: int = 0
	for workplace: Dictionary in _workplaces:
		var building_id: int = int(workplace.get("building_id", -1))
		var workers: Array = workplace.get("workers", [])
		var definition: WorkplaceDefinition = get_definition(String(workplace.get("definition_id", "")))
		if definition == null or workers.is_empty():
			_limited_for.erase(building_id)
			continue
		if limits.wants_more(definition.output_id, get_pending(building_id)):
			_limited_for.erase(building_id)
			continue
		var waited: float = float(_limited_for.get(building_id, 0.0)) + step
		_limited_for[building_id] = waited
		if waited < LIMIT_GRACE or _clock - float(_staffed_at.get(building_id, -REASSIGN_COOLDOWN)) < REASSIGN_COOLDOWN:
			continue
		# Leave one person at the workplace so it restarts the moment stock is used.
		for index: int in range(workers.size() - 1, 0, -1):
			var worker_id: int = int(workers[index])
			if unassign(worker_id):
				_parked.append(worker_id)
				moved += 1
	return moved + _restaff_parked()


func _restaff_parked() -> int:
	var placed: int = 0
	var candidates: Array[Dictionary] = []
	for workplace: Dictionary in _workplaces:
		var building_id: int = int(workplace.get("building_id", -1))
		var definition: WorkplaceDefinition = get_definition(String(workplace.get("definition_id", "")))
		if definition == null or free_slots(building_id) <= 0 or not limits.wants_more(definition.output_id, get_pending(building_id)):
			continue
		candidates.append({"building": building_id, "priority": limits.priority_of(definition.output_id), "profession": definition.profession_id})
	candidates.sort_custom(func(first: Dictionary, second: Dictionary) -> bool: return int(first["priority"]) > int(second["priority"]))
	var remaining: Array[int] = []
	for worker_id: int in _parked:
		var data: VillagerData = population_manager.get_villager_data(worker_id)
		if data == null or get_assignment(worker_id) >= 0:
			continue
		var done: bool = false
		for candidate: Dictionary in candidates:
			if free_slots(int(candidate["building"])) <= 0:
				continue
			if bool(assign(int(candidate["building"]), worker_id).get("ok", false)):
				_staffed_at[int(candidate["building"])] = _clock
				placed += 1
				done = true
				break
		if not done:
			remaining.append(worker_id)
	_parked = remaining
	return placed


func get_assignment(villager_id: int) -> int:
	return int(assignments.get(str(villager_id), -1))


## Open worker places at a completed workplace.
func free_slots(building_id: int) -> int:
	var workplace: Dictionary = get_workplace(building_id)
	if workplace.is_empty():
		return 0
	var definition: WorkplaceDefinition = get_definition(String(workplace.get("definition_id", "")))
	if definition == null:
		return 0
	return maxi(0, definition.max_workers - (workplace.get("workers", []) as Array).size())


func assign(building_id: int, villager_id: int) -> Dictionary:
	var workplace: Dictionary = get_workplace(building_id)
	if workplace.is_empty():
		return {"ok": false, "reason": Tx.t("No completed workplace at this building.")}
	var definition: WorkplaceDefinition = get_definition(String(workplace.get("definition_id", "")))
	if definition == null or population_manager == null:
		return {"ok": false, "reason": Tx.t("Workplace is unavailable.")}
	if not population_manager.has_villager(villager_id):
		return {"ok": false, "reason": Tx.t("Villager not found.")}
	var worker: VillagerData = population_manager.get_villager_data(villager_id)
	if worker != null and worker.life_stage == GameEnums.LifeStage.CHILD:
		return {"ok": false, "reason": Tx.t("Children are too young to work.")}
	if worker != null and worker.life_stage == GameEnums.LifeStage.ELDER:
		return {"ok": false, "reason": Tx.t("Elders have retired from work.")}
	if get_assignment(villager_id) >= 0:
		return {"ok": false, "reason": Tx.t("Villager already has a workplace.")}
	var workers: Array = workplace.get("workers", [])
	if workers.size() >= definition.max_workers:
		return {"ok": false, "reason": Tx.t("Workplace is at capacity.")}
	population_manager.cancel_tasks([villager_id])
	if not population_manager.assign_workplace(villager_id, building_id, definition.profession_id):
		return {"ok": false, "reason": Tx.t("Could not assign villager.")}
	workers.append(villager_id)
	workplace["workers"] = workers
	assignments[str(villager_id)] = building_id
	_progress[str(building_id)] = get_progress(building_id)
	if hauling != null:
		hauling.send_to_workplace(villager_id, building_id)
	return {"ok": true, "reason": ""}


## Goods that are waiting at a workplace for someone to carry them away.
func get_pending(building_id: int) -> int:
	return int(_pending.get(str(building_id), 0))


func stash(building_id: int, amount: int) -> void:
	if amount > 0:
		_pending[str(building_id)] = get_pending(building_id) + amount


## True while at least one worker is assigned and the shift is running.
func is_working(building_id: int) -> bool:
	var workplace: Dictionary = get_workplace(building_id)
	if workplace.is_empty() or (workplace.get("workers", []) as Array).is_empty():
		return false
	var definition: WorkplaceDefinition = get_definition(String(workplace.get("definition_id", "")))
	if definition == null:
		return false
	if calendar_manager == null or calendar_manager.clock == null:
		return true
	return definition.is_on_shift(calendar_manager.clock.get_day_progress())


## Releases every worker and forgets the workplace (used when demolished).
func remove_building(building_id: int) -> void:
	var workplace: Dictionary = get_workplace(building_id)
	if workplace.is_empty():
		return
	for worker_id: Variant in (workplace.get("workers", []) as Array).duplicate():
		unassign(int(worker_id))
	var leftover: int = get_pending(building_id)
	if leftover > 0:
		var definition: WorkplaceDefinition = get_definition(String(workplace.get("definition_id", "")))
		if definition != null and resource_manager != null:
			resource_manager.credit(
				definition.output_id,
				mini(leftover, resource_manager.get_space(definition.output_id)),
				"workplace_closed:%d:%d" % [building_id, Time.get_ticks_usec()]
			)
	_pending.erase(str(building_id))
	_workplaces.erase(workplace)
	_workplaces_by_id.erase(building_id)
	_progress.erase(str(building_id))
	_cycle_counts.erase(str(building_id))
	_produced.erase(str(building_id))


func unassign(villager_id: int) -> bool:
	var key: String = str(villager_id)
	if not assignments.has(key):
		return false
	var building_id: int = int(assignments[key])
	var workplace: Dictionary = get_workplace(building_id)
	if not workplace.is_empty():
		var workers: Array = workplace.get("workers", [])
		workers.erase(villager_id)
		workplace["workers"] = workers
	assignments.erase(key)
	if hauling != null:
		hauling.flush(villager_id)
	if population_manager != null:
		population_manager.clear_workplace(villager_id)
	return true


func on_simulation_tick(delta: float, start_day_progress: float, seconds_per_day: float) -> void:
	if resource_manager == null or population_manager == null or definitions.is_empty():
		return
	_clock += delta
	_rebalance_clock += delta
	if _rebalance_clock >= REBALANCE_INTERVAL:
		rebalance(_rebalance_clock)
		_rebalance_clock = 0.0
	for workplace: Dictionary in _workplaces:
		var workers: Array = workplace.get("workers", [])
		if workers.is_empty():
			continue
		var building_id: int = int(workplace.get("building_id", -1))
		var definition: WorkplaceDefinition = get_definition(
			String(workplace.get("definition_id", ""))
		)
		if definition == null:
			continue
		var active_workers: int = 0
		var worker_power: float = 0.0
		for worker_id: Variant in workers:
			var data: VillagerData = population_manager.get_villager_data(int(worker_id))
			if (
				data != null
				and data.workplace_id == building_id
				and data.profession_id == definition.profession_id
				and data.activity == GameEnums.Activity.IDLE
			):
				active_workers += 1
				worker_power += morale_factor(data.morale)
		if active_workers == 0:
			continue
		# Without ingredients (or room for the output) the work simply waits: no
		# progress is made and no empty cycle is counted.
		var missing: Array = _missing_inputs(definition, building_id)
		_waiting[str(building_id)] = missing
		if not missing.is_empty():
			continue
		var active_seconds: float = definition.work_seconds(
			start_day_progress, delta, seconds_per_day
		)
		if active_seconds <= 0.0:
			continue
		var seasonal_rate: float = (
			season_manager.get_modifier(definition.season_modifier, 1.0)
			if season_manager != null
			else 1.0
		)
		var cycle: float = definition.cycle_seconds
		var current: float = get_progress(building_id)
		current += (
			active_seconds
			* definition.work_rate
			* (1.0 + (research.bonus("work_speed", definition.output_id) if research != null else 0.0))
			* maxf(0.0, seasonal_rate)
			* get_environment_rate(building_id, definition)
			* worker_power
		)
		if definition.source_kind == "game" and world_manager != null:
			_hunt_progress(building_id, current / cycle)
		var cycles: int = 0
		while current >= cycle and cycles < 4:
			current -= cycle
			cycles += 1
			var next_cycle: int = int(_cycle_counts.get(str(building_id), 0)) + 1
			_cycle_counts[str(building_id)] = next_cycle
			var amount: int = _produce(definition, building_id, next_cycle)
			if amount > 0:
				_produced[str(building_id)] = int(_produced.get(str(building_id), 0)) + amount
				cycle_completed.emit(building_id, definition.id, amount)
		_progress[str(building_id)] = current
		_dispatch_pending(building_id, definition, workers)
		workplace_progress.emit(building_id, clampf(current / cycle, 0.0, 1.0))


## One idle worker carries the finished goods to storage, then walks back inside.
func _dispatch_pending(
	building_id: int, definition: WorkplaceDefinition, workers: Array
) -> void:
	if hauling == null or hauling.instant:
		return
	var pending: int = get_pending(building_id)
	if pending < _batch_size(definition):
		return
	if resource_manager.get_space(definition.output_id) <= 0:
		return
	for worker_id: Variant in workers:
		var data: VillagerData = population_manager.get_villager_data(int(worker_id))
		if (
			data == null
			or data.workplace_id != building_id
			or data.activity != GameEnums.Activity.IDLE
			or hauling.is_hauling(int(worker_id))
		):
			continue
		hauling.pick_up(int(worker_id), definition.output_id, pending)
		var info: Dictionary = {"kind": "workplace", "building_id": building_id}
		if hauling.dispatch(int(worker_id), info):
			_pending[str(building_id)] = 0
		else:
			hauling.flush(int(worker_id))
		return


## Small yields wait until a worthwhile load has built up.
func _batch_size(definition: WorkplaceDefinition) -> int:
	return definition.yield_amount if definition.yield_amount >= 4 else 6


func _register_building(instance: BuildingInstance) -> void:
	if instance == null or building_manager == null:
		return
	for definition: WorkplaceDefinition in definitions:
		if definition.building_id != instance.definition_id:
			continue
		if not get_workplace(instance.id).is_empty():
			return
		var workplace: Dictionary = {
			"building_id": instance.id,
			"definition_id": definition.id,
			"state": instance.state,
			"workers": [],
		}
		_workplaces.append(workplace)
		_workplaces_by_id[instance.id] = workplace
		return


func _on_building_completed(instance: BuildingInstance) -> void:
	if instance == null:
		return
	var workplace: Dictionary = get_workplace(instance.id)
	if workplace.is_empty():
		_register_building(instance)
	else:
		workplace["state"] = instance.state


func _is_hauled() -> bool:
	return hauling != null and not hauling.instant


## Yield per cycle, including technology bonuses.
func _yield_of(definition: WorkplaceDefinition, building_id: int = -1) -> int:
	var bonus: float = research.bonus("yield", definition.output_id) if research != null else 0.0
	if ships != null and building_id >= 0:
		bonus += ships.yield_bonus(building_id)
	return maxi(1, int(round(float(definition.yield_amount) * (1.0 + bonus))))


func _produce(definition: WorkplaceDefinition, building_id: int, cycle_count: int) -> int:
	if definition.source_kind == "trees":
		# Woodcutters bring wood in by felling real trees (see HaulingSystem), not by the cycle timer.
		return 0
	if definition.source_kind == "stone":
		return _produce_from_stone(definition, building_id, cycle_count)
	if definition.source_kind == "game":
		return _produce_from_game(definition, building_id, cycle_count)
	return _produce_from_inventory(definition, building_id, cycle_count)


## What the hunter's shot at half-cycle brought down, waiting for the end of the cycle.
var _kills: Dictionary = {}
var _exhausted_told: Dictionary = {}


## The hunter picks a target at the start of a hunt and the shot lands halfway through it, so
## the animal visibly falls where the hunter walked to.
func _hunt_progress(building_id: int, fraction: float) -> void:
	var instance: BuildingInstance = building_manager.get_instance(building_id) if building_manager != null else null
	if instance == null:
		return
	var lodge: Vector2 = Vector2(instance.origin) + Vector2.ONE
	var wildlife: WildlifeSystem = world_manager.wildlife
	if fraction < 0.5:
		wildlife.hunt_target(building_id, lodge, HUNT_REACH)
	elif not _kills.has(building_id) and wildlife.hunt_marks.has(building_id):
		_kills[building_id] = wildlife.kill_marked(building_id)


## A hunt ends with one animal brought down; the meat depends on the animal.
func _produce_from_game(definition: WorkplaceDefinition, building_id: int, cycle_count: int) -> int:
	var instance: BuildingInstance = building_manager.get_instance(building_id) if building_manager != null else null
	if instance == null or world_manager == null:
		return 0
	var kill: Dictionary = _kills.get(building_id, {}) as Dictionary
	_kills.erase(building_id)
	world_manager.wildlife.clear_hunt(building_id)
	if kill.is_empty():
		kill = world_manager.wildlife.take_nearest(Vector2(instance.origin) + Vector2.ONE, HUNT_REACH)
	if kill.is_empty():
		return 0
	var meat: int = maxi(1, int(round(float(int(kill["meat"])) * (1.0 + (research.bonus("yield", definition.output_id) if research != null else 0.0)))))
	if _is_hauled():
		stash(building_id, meat)
		return meat
	var transaction := ResourceTransaction.create("workplace:%s:%d:%d" % [definition.id, building_id, cycle_count], definition.display_name)
	if transaction.add_credit(definition.output_id, meat) and bool(resource_manager.try_apply(transaction).get("ok", false)):
		EventBus.resource_gained.emit(definition.output_id, meat, definition.display_name)
		return meat
	return 0


func _produce_from_inventory(
	definition: WorkplaceDefinition, building_id: int, cycle_count: int
) -> int:
	var source_id: String = "workplace:%s:%d:%d" % [definition.id, building_id, cycle_count]
	var transaction := ResourceTransaction.create(source_id, definition.display_name)
	for resource_id: Variant in definition.inputs.keys():
		if not transaction.add_debit(String(resource_id), int(definition.inputs[resource_id])):
			return 0
	if _is_hauled():
		# Finished goods wait at the workplace until a worker carries them away.
		if not definition.inputs.is_empty():
			var spent: Dictionary = resource_manager.try_apply(transaction)
			if not bool(spent.get("ok", false)):
				return 0
		stash(building_id, _yield_of(definition, building_id))
		return _yield_of(definition, building_id)
	if not transaction.add_credit(definition.output_id, _yield_of(definition, building_id)):
		return 0
	var result: Dictionary = resource_manager.try_apply(transaction)
	if not bool(result.get("ok", false)):
		return 0
	EventBus.resource_gained.emit(
		definition.output_id, _yield_of(definition, building_id), definition.display_name
	)
	return _yield_of(definition, building_id)


## Live deposits of the workplace's output kind near the building, nearest first.
## Falls back to every deposit of that kind when the building is unknown.
func _deposits_for(definition: WorkplaceDefinition, building_id: int) -> Array[ResourceNode]:
	var wanted: Array[ResourceNode] = []
	for node: ResourceNode in world_manager.get_all_stones():
		if node != null and not node.is_depleted() and node.resource_id == definition.output_id:
			wanted.append(node)
	var instance: BuildingInstance = building_manager.get_instance(building_id) if building_manager != null else null
	if instance == null:
		return wanted
	var origin := Vector2(instance.origin)
	var near: Array[ResourceNode] = []
	for node: ResourceNode in wanted:
		if Vector2(node.cell).distance_to(origin) <= MINING_REACH:
			near.append(node)
	near.sort_custom(func(a: ResourceNode, b: ResourceNode) -> bool:
		return Vector2(a.cell).distance_to(origin) < Vector2(b.cell).distance_to(origin))
	return near


func _produce_from_stone(
	definition: WorkplaceDefinition, building_id: int, cycle_count: int
) -> int:
	if world_manager == null:
		return 0
	for node: ResourceNode in _deposits_for(definition, building_id):
		if node == null or node.is_depleted():
			continue
		var previous_harvest_count: int = node.harvest_count
		var source_id: String = (
			"workplace:%s:%d,%d:%d"
			% [definition.id, node.cell.x, node.cell.y, previous_harvest_count + 1]
		)
		if resource_manager.has_applied_source(source_id):
			return 0
		var harvested: int = world_manager.harvest_stone(node.cell, 1)
		if harvested <= 0:
			continue
		if _is_hauled():
			stash(building_id, _yield_of(definition, building_id))
			return _yield_of(definition, building_id)
		var transaction := ResourceTransaction.create(source_id, definition.display_name)
		if not transaction.add_credit(definition.output_id, _yield_of(definition, building_id)):
			world_manager.refund_stone(node.cell, harvested, previous_harvest_count)
			return 0
		var result: Dictionary = resource_manager.try_apply(transaction)
		if not bool(result.get("ok", false)):
			world_manager.refund_stone(node.cell, harvested, previous_harvest_count)
			return 0
		EventBus.resource_gained.emit(
			definition.output_id, _yield_of(definition, building_id), definition.display_name
		)
		return _yield_of(definition, building_id)
	return 0
