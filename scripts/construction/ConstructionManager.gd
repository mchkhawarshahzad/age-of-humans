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
var _completion_guard: Dictionary = {}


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
	if not resource_manager.can_afford(definition.costs):
		return _invalid("Not enough resources for " + definition.display_name + ".")

	var order_id: int = id_generator.next_id()
	var transaction := ResourceTransaction.create(
		"construction_order:%d" % order_id, "Construction: " + definition.display_name
	)
	for resource_id: Variant in definition.costs.keys():
		transaction.add_debit(String(resource_id), int(definition.costs[resource_id]))
	var debit_result: Dictionary = resource_manager.try_apply(transaction)
	if not bool(debit_result.get("ok", false)):
		return _invalid(String(debit_result.get("error", "Resource deduction failed.")))

	var instance: BuildingInstance = building_manager.add_building(
		definition_id, origin, rotation, GameEnums.BuildingState.UNDER_CONSTRUCTION, true, 0.0
	)
	if instance == null:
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
	EventBus.notify("%s site placed." % definition.display_name, GameEnums.NotificationKind.INFO)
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
		var delta: float = step * float(builders) * labour_multiplier * seasonal_speed / duration
		instance.progress = clampf(instance.progress + delta, 0.0, 1.0)
		if instance.progress >= 1.0:
			_completion_guard[instance.id] = true
			if building_manager.complete_building(instance.id):
				var workers: Array = instance.assigned_workers.duplicate()
				population_manager.cancel_tasks(workers)
				var completed_workers: Array[int] = []
				building_manager.assign_workers(instance.id, completed_workers)
				EventBus.notify(
					"%s completed." % definition.display_name, GameEnums.NotificationKind.SUCCESS
				)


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
