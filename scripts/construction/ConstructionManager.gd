class_name ConstructionManager
extends Node

## Coordinates one atomic resource debit, one building instance, builder
## assignment, and deterministic construction progress.

var building_manager: BuildingManager = null
var resource_manager: ResourceManager = null
var population_manager: PopulationManager = null
var season_manager: SeasonManager = null
var id_generator: IdGenerator = null
var config: ConfigRepository = null
## Builders of a finished farm, mine, camp and so on stay on as its workers.
var workplace_system: WorkplaceSystem = null
var _completion_guard: Dictionary = {}


var research: ResearchSystem = null


func reset() -> void:
	_completion_guard.clear()


func setup(
	buildings: BuildingManager,
	resources: ResourceManager,
	population: PopulationManager,
	seasons: SeasonManager,
	ids: IdGenerator,
	game_config: ConfigRepository
) -> void:
	building_manager = buildings
	resource_manager = resources
	population_manager = population
	season_manager = seasons
	id_generator = ids
	config = game_config
	_completion_guard.clear()


func place_building(
	definition_id: String, origin: Vector2i, rotation: int, preferred_worker_ids: Array
) -> Dictionary:
	var definition: BuildingDefinition = building_manager.get_definition(definition_id)
	if definition == null:
		return _invalid("Unknown building definition.")
	var validation: Dictionary = building_manager.validate_placement(
		definition_id, origin, rotation
	)
	if not bool(validation.get("ok", false)):
		return _invalid(String(validation.get("reason", "Invalid placement.")))
	var slope: Dictionary = building_manager.slope_check(definition_id, origin, rotation)
	if not bool(slope["ok"]):
		return _invalid(String(slope["reason"]))
	if not resource_manager.can_afford(definition.costs):
		return _invalid(resource_manager.shortfall_text(definition.costs, "Not enough resources for " + definition.display_name))

	var order_id: int = id_generator.next_id()
	var transaction := ResourceTransaction.create(
		"construction_order:%d" % order_id, "Construction: " + definition.display_name
	)
	for resource_id: Variant in definition.costs.keys():
		transaction.add_debit(String(resource_id), int(definition.costs[resource_id]))
	var debit_result: Dictionary = resource_manager.try_apply(transaction)
	if not bool(debit_result.get("ok", false)):
		return _invalid(String(debit_result.get("error", "Resource deduction failed.")))

	# A gate built over existing wall takes those pieces down first (as converting a wall does).
	var taken_walls: Array[Dictionary] = []
	if definition_id == "gate":
		for wall: BuildingInstance in building_manager.walls_under(origin, definition.get_rotated_footprint(rotation)):
			taken_walls.append({"origin": wall.origin, "health": wall.health})
			for resource_id: Variant in building_manager.refund_for(wall).keys():
				var back_amount: int = mini(int(building_manager.refund_for(wall)[resource_id]), resource_manager.get_space(String(resource_id)))
				if back_amount > 0:
					resource_manager.credit(String(resource_id), back_amount, "gate_wall:%d:%s" % [wall.id, String(resource_id)])
			building_manager.remove_building(wall.id)
	var instance: BuildingInstance = building_manager.add_building(
		definition_id, origin, rotation, GameEnums.BuildingState.UNDER_CONSTRUCTION, true, 0.0
	)
	if instance == null:
		for entry: Dictionary in taken_walls:
			var back: BuildingInstance = building_manager.add_building(
				"wall", entry["origin"], 0, GameEnums.BuildingState.COMPLETE, true, 1.0
			)
			if back != null:
				back.health = float(entry["health"])
		_refund(definition.costs, order_id)
		return _invalid("Placement failed after resource deduction; resources were refunded.")
	# Placing a site never pulls working villagers off their jobs: only free
	# villagers (no workplace, not soldiers) from the selection start building.
	# A deliberate right-click on the site still reassigns anyone.
	var free_workers: Array = []
	for value: Variant in preferred_worker_ids:
		var candidate: VillagerData = population_manager.get_villager_data(int(value))
		if candidate != null and candidate.workplace_id < 0 and candidate.profession_id != "soldier":
			free_workers.append(int(value))
	assign_builders_to_building(instance.id, free_workers)
	EventBus.notify(Tx.t("%s site placed.") % Tx.building(definition.id, definition.display_name), GameEnums.NotificationKind.INFO)
	return {"ok": true, "instance_id": instance.id, "error": ""}


func assign_builders_to_building(building_id: int, preferred_worker_ids: Array) -> int:
	var instance: BuildingInstance = building_manager.get_instance(building_id)
	if instance == null or instance.state != GameEnums.BuildingState.UNDER_CONSTRUCTION:
		return 0
	var definition: BuildingDefinition = building_manager.get_definition(instance.definition_id)
	if definition == null:
		return 0
	var footprint: Vector2i = instance.get_footprint(definition)
	var assigned: int = population_manager.assign_builders(
		building_id,
		preferred_worker_ids,
		maxi(1, definition.required_workers),
		instance.origin,
		footprint
	)
	reconcile_assignments()
	return assigned


func reconcile_assignments() -> void:
	for instance: BuildingInstance in building_manager.get_all():
		if instance.state == GameEnums.BuildingState.UNDER_CONSTRUCTION:
			building_manager.assign_workers(
				instance.id, population_manager.get_assigned_builder_ids(instance.id)
			)
		else:
			var empty_workers: Array[int] = []
			building_manager.assign_workers(instance.id, empty_workers)


func on_simulation_tick(step: float) -> void:
	if building_manager == null or population_manager == null or season_manager == null:
		return
	var seasonal_speed: float = season_manager.get_modifier("construction_speed", 1.0)
	var labour_multiplier: float = config.get_float("construction.labour_multiplier", 1.0)
	for instance: BuildingInstance in building_manager.get_all():
		if (
			instance.state != GameEnums.BuildingState.UNDER_CONSTRUCTION
			or _completion_guard.has(instance.id)
		):
			continue
		var builders: int = population_manager.get_active_builder_count(instance.id)
		if builders <= 0:
			continue
		var definition: BuildingDefinition = building_manager.get_definition(instance.definition_id)
		if definition == null:
			continue
		var duration: float = maxf(0.1, definition.construction_time)
		var delta: float = step * float(builders) * labour_multiplier * seasonal_speed * (1.0 + (research.bonus("build_speed") if research != null else 0.0)) / duration
		instance.progress = clampf(instance.progress + delta, 0.0, 1.0)
		if instance.progress >= 1.0:
			_completion_guard[instance.id] = true
			if building_manager.complete_building(instance.id):
				var workers: Array = instance.assigned_workers.duplicate()
				population_manager.cancel_tasks(workers)
				var unassigned: Array = _staff_new_workplace(workers, instance)
				_continue_to_next_site(unassigned, instance)
				var completed_workers: Array[int] = []
				building_manager.assign_workers(instance.id, completed_workers)
				EventBus.notify(
					Tx.t("%s completed.") % Tx.building(definition.id, definition.display_name), GameEnums.NotificationKind.SUCCESS
				)


## Builders who finished a workplace become its workers (up to its capacity);
## returns the ones that were not needed.
func _staff_new_workplace(workers: Array, finished: BuildingInstance) -> Array:
	if workplace_system == null or workplace_system.get_workplace(finished.id).is_empty():
		return workers
	var leftover: Array = []
	for value: Variant in workers:
		var result: Dictionary = workplace_system.assign(finished.id, int(value))
		if not bool(result.get("ok", false)):
			leftover.append(value)
	return leftover


## Builders who finish a site move on to the nearest unattended one, so a row
## of walls gets built end to end without re-ordering them.
func _continue_to_next_site(workers: Array, finished: BuildingInstance) -> void:
	var radius: float = float(config.get_int("construction.builder_assign_radius_cells", 24))
	for value: Variant in workers:
		var worker_id: int = int(value)
		var best: BuildingInstance = null
		var best_distance: float = radius
		for site: BuildingInstance in building_manager.get_all():
			if site.id == finished.id or site.state != GameEnums.BuildingState.UNDER_CONSTRUCTION:
				continue
			if population_manager.get_assigned_builder_ids(site.id).size() >= 2:
				continue
			var distance: float = Vector2(site.origin).distance_to(Vector2(finished.origin))
			if distance < best_distance:
				best_distance = distance
				best = site
		if best == null:
			continue
		var definition: BuildingDefinition = building_manager.get_definition(best.definition_id)
		if definition == null:
			continue
		population_manager.assign_builders(best.id, [worker_id], 1, best.origin, best.get_footprint(definition))
	reconcile_assignments()


func _refund(costs: Dictionary, order_id: int) -> void:
	var refund := ResourceTransaction.create(
		"refund:construction_order:%d" % order_id, "Construction refund"
	)
	for resource_id: Variant in costs.keys():
		refund.add_credit(String(resource_id), int(costs[resource_id]))
	resource_manager.try_apply(refund)


func _invalid(reason: String) -> Dictionary:
	EventBus.placement_invalid.emit(reason)
	EventBus.notify(reason, GameEnums.NotificationKind.WARNING)
	return {"ok": false, "instance_id": -1, "error": reason}
