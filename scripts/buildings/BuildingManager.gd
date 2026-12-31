class_name BuildingManager
extends Node

## Owns building instances, grid occupancy, navigation blocking and collision
## bodies. Construction progress is driven by ConstructionManager.

signal building_added(instance)
signal building_completed(instance)
signal building_removed(building_id)
## An age advance rebuilt this building in better materials (see BuildingUpgrades).
signal building_upgraded(building_id, tier)

const DEPOSIT_REACH: int = 2

var definitions: Dictionary = {}
var instances: Dictionary = {}
var grid: GridManager = null
var navigation: NavigationService = null
var world_manager: WorldManager = null
var world_view: WorldView = null
var id_generator: IdGenerator = null
var _obstacles: Dictionary = {}
var _count_cache: Dictionary = {}
## Military buildings that raiders walk past instead of having to break through.
const NON_BLOCKING: Array[String] = ["moat", "archery_range", "stable", "armory", "siege_workshop"]
## Returns the settlement's current age index (see AgeSystem); unset means no age limits.
var age_lookup: Callable = Callable()
## Optional: tech id -> bool, whether it has been researched.
var tech_lookup: Callable = Callable()
var upgrades: BuildingUpgrades = BuildingUpgrades.load_default()


func setup(
	building_definitions: Array[BuildingDefinition],
	grid_manager: GridManager,
	navigation_service: NavigationService,
	world: WorldManager,
	view: WorldView,
	ids: IdGenerator
) -> void:
	definitions.clear()
	for definition: BuildingDefinition in building_definitions:
		definitions[definition.id] = definition
	grid = grid_manager
	navigation = navigation_service
	world_manager = world
	world_view = view
	id_generator = ids


func get_definition(definition_id: String) -> BuildingDefinition:
	return definitions.get(definition_id, null) as BuildingDefinition


func get_buildable_definitions() -> Array[BuildingDefinition]:
	var result: Array[BuildingDefinition] = []
	for id: Variant in definitions.keys():
		var definition: BuildingDefinition = definitions[id] as BuildingDefinition
		if definition != null and definition.buildable:
			result.append(definition)
	return result


## Buildings that belong on or beside rock, or are meant to stand on a slope.
const SLOPE_EXEMPT: Array[String] = ["quarry", "iron_mine", "gold_mine", "wall", "gate", "tower", "guard_post", "moat", "road", "bridge", "platform", "dock", "shipyard", "fishing_hut", "wayside_shrine"]


## The ground at the foot of a mountain is too steep to raise a building on: any footprint cell within
## one cell of a mountain fails. (The 3D relief rises over exactly those cells, so this is the same slope.)
## Used when the player places something; saved games and the AI do not go through it.
func slope_check(definition_id: String, origin: Vector2i, rotation: int) -> Dictionary:
	var definition: BuildingDefinition = get_definition(definition_id)
	if definition == null or SLOPE_EXEMPT.has(definition_id) or world_manager == null:
		return {"ok": true}
	var footprint: Vector2i = definition.get_rotated_footprint(rotation)
	for y: int in range(-1, footprint.y + 1):
		for x: int in range(-1, footprint.x + 1):
			if world_manager.get_terrain_value(Vector2i(origin.x + x, origin.y + y)) == GameEnums.Terrain.MOUNTAIN:
				return {"ok": false, "reason": "The ground is too steep here.", "reason_code": "steep"}
	return {"ok": true}


func validate_placement(
	definition_id: String, origin: Vector2i, rotation: int, allow_unbuildable: bool = false
) -> Dictionary:
	var definition: BuildingDefinition = get_definition(definition_id)
	if definition == null:
		return {
			"ok": false, "reason": "Unknown building definition.", "reason_code": "unknown_building"
		}
	if not definition.buildable and not allow_unbuildable:
		return {
			"ok": false,
			"reason": "This building is not available for construction.",
			"reason_code": "unbuildable"
		}
	if age_lookup.is_valid() and definition.min_age > int(age_lookup.call()):
		return {
			"ok": false, "reason": "Your settlement has not reached the age for this building.", "reason_code": "age_locked"
		}
	if not definition.requires_tech.is_empty() and tech_lookup.is_valid() and not bool(tech_lookup.call(definition.requires_tech)):
		return {
			"ok": false, "reason": "This building needs a technology you have not researched.", "reason_code": "tech_locked"
		}
	var footprint: Vector2i = definition.get_rotated_footprint(rotation)
	if not grid.is_inside(origin) or not grid.is_inside(origin + footprint - Vector2i.ONE):
		return {"ok": false, "reason": "Outside map boundaries.", "reason_code": "outside_map"}
	for y: int in range(footprint.y):
		for x: int in range(footprint.x):
			var cell := Vector2i(origin.x + x, origin.y + y)
			if grid.is_occupied(cell) and not (definition_id == "gate" and is_replaceable_wall(cell)):
				return {
					"ok": false,
					"reason": "A building already occupies this cell.",
					"reason_code": "occupied"
				}
			var terrain_id: String = world_manager.get_terrain_id(cell)
			if not definition.terrain_allows(world_manager.get_build_terrain_id(cell)):
				return {
					"ok": false,
					"reason": "Terrain is not suitable: " + terrain_id + ".",
					"reason_code": "terrain",
					"reason_params": {"terrain": terrain_id}
				}
			if world_manager.has_resource_node(cell):
				return {
					"ok": false,
					"reason": "Clear trees or stone before building here.",
					"reason_code": "resource_node"
				}
	if definition.spans_water and not _bridge_reaches_land(origin, footprint):
		return {
			"ok": false,
			"reason": "A bridge must start on the shore or at another bridge.",
			"reason_code": "bridge_anchor"
		}
	if definition.requires_shore and not _touches_water(origin, footprint):
		return {
			"ok": false,
			"reason": "A fishing hut must stand on the shore, touching water.",
			"reason_code": "shore"
		}
	if not definition.requires_deposit.is_empty() and not world_manager.deposit_near(origin, footprint, definition.requires_deposit, DEPOSIT_REACH):
		var deposit_name: String = {"stone": "stone", "iron": "iron ore", "gold": "gold"}.get(definition.requires_deposit, definition.requires_deposit)
		return {
			"ok": false,
			"reason": "%s must be built beside a %s deposit." % [definition.display_name, deposit_name],
			"reason_code": "deposit",
			"reason_params": {"deposit": definition.requires_deposit}
		}
	return {"ok": true, "reason": "", "footprint": footprint}


const REFUND_MIN: float = 0.5
const REFUND_MAX: float = 0.8


## Share of the build cost that comes back when a building is demolished: 80% for one in perfect
## repair, falling to 50% for a wreck. An unfinished site returns more the less was built.
func refund_fraction(instance: BuildingInstance) -> float:
	if instance == null:
		return REFUND_MIN
	var condition: float
	if instance.is_complete():
		condition = clampf(instance.health / maxf(1.0, max_health_of(instance.definition_id)), 0.0, 1.0)
	else:
		condition = 1.0 - clampf(instance.progress, 0.0, 1.0)
	return lerpf(REFUND_MIN, REFUND_MAX, condition)


## What demolishing returns: {resource_id: amount}.
func refund_for(instance: BuildingInstance) -> Dictionary:
	var result: Dictionary = {}
	var definition: BuildingDefinition = get_definition(instance.definition_id) if instance != null else null
	if definition == null or not (instance.is_complete() or instance.costs_deducted):
		return result
	var fraction: float = refund_fraction(instance)
	for resource_id: Variant in definition.costs.keys():
		var amount: int = int(floor(float(definition.costs[resource_id]) * fraction))
		if amount > 0:
			result[String(resource_id)] = amount
	return result


## A finished wall piece a gate may be built over (the wall is taken down to make room).
func is_replaceable_wall(cell: Vector2i) -> bool:
	var occupant: BuildingInstance = get_at_cell(cell)
	return occupant != null and occupant.definition_id == "wall" and occupant.is_complete()


## Finished walls under a footprint, each once.
func walls_under(origin: Vector2i, footprint: Vector2i) -> Array[BuildingInstance]:
	var found: Array[BuildingInstance] = []
	for y: int in range(footprint.y):
		for x: int in range(footprint.x):
			var cell := Vector2i(origin.x + x, origin.y + y)
			if is_replaceable_wall(cell):
				var wall: BuildingInstance = get_at_cell(cell)
				if not found.has(wall):
					found.append(wall)
	return found


## A bridge piece must touch (by an edge) walkable land or another bridge piece.
func _bridge_reaches_land(origin: Vector2i, footprint: Vector2i) -> bool:
	for y: int in range(origin.y - 1, origin.y + footprint.y + 1):
		for x: int in range(origin.x - 1, origin.x + footprint.x + 1):
			var in_x: bool = x >= origin.x and x < origin.x + footprint.x
			var in_y: bool = y >= origin.y and y < origin.y + footprint.y
			if in_x == in_y:
				continue
			var cell := Vector2i(x, y)
			if not grid.is_inside(cell):
				continue
			var neighbour: BuildingInstance = get_at_cell(cell)
			if neighbour != null:
				var other: BuildingDefinition = get_definition(neighbour.definition_id)
				if other != null and other.spans_water:
					return true
				continue
			if world_manager.is_walkable_terrain(cell):
				return true
	return false


## Opens or closes the walking route a finished bridge or road gives (road speed, bridge crossing).
func _apply_link(instance: BuildingInstance, definition: BuildingDefinition, open: bool) -> void:
	var footprint: Vector2i = instance.get_footprint(definition)
	if definition.spans_water:
		navigation.mark_footprint(instance.origin, footprint, not open)
	if definition.id == "road" or definition.spans_water:
		var cells: Dictionary = world_manager.road_cells if definition.id == "road" else world_manager.bridge_cells
		for y: int in range(footprint.y):
			for x: int in range(footprint.x):
				var cell := Vector2i(instance.origin.x + x, instance.origin.y + y)
				if open:
					cells[cell] = true
				else:
					cells.erase(cell)


## True when any cell next to the footprint (diagonals included) is water.
func _touches_water(origin: Vector2i, footprint: Vector2i) -> bool:
	for y: int in range(origin.y - 1, origin.y + footprint.y + 1):
		for x: int in range(origin.x - 1, origin.x + footprint.x + 1):
			# Only the cells that share an edge with the footprint count. A corner touch used to pass,
			# which allowed docks with no water to launch ships from (no berth, never raided, useless).
			var in_x: bool = x >= origin.x and x < origin.x + footprint.x
			var in_y: bool = y >= origin.y and y < origin.y + footprint.y
			if not in_x and not in_y:
				continue
			var cell := Vector2i(x, y)
			if grid.is_inside(cell) and world_manager.get_terrain_id(cell) == "water":
				return true
	return false


func add_building(
	definition_id: String,
	origin: Vector2i,
	rotation: int,
	state: int,
	costs_deducted: bool,
	progress: float,
	forced_id: int = -1,
	allow_unbuildable: bool = false
) -> BuildingInstance:
	var validation: Dictionary = validate_placement(
		definition_id, origin, rotation, allow_unbuildable
	)
	if not bool(validation.get("ok", false)):
		return null
	var definition: BuildingDefinition = get_definition(definition_id)
	var footprint: Vector2i = validation["footprint"]
	var instance := BuildingInstance.new()
	instance.id = forced_id if forced_id > 0 else id_generator.next_id()
	id_generator.observe(instance.id)
	instance.definition_id = definition_id
	instance.origin = origin
	instance.rotation = clampi(rotation, 0, 3)
	instance.state = state
	instance.costs_deducted = costs_deducted
	instance.progress = clampf(progress, 0.0, 1.0)
	instance.completion_emitted = state == GameEnums.BuildingState.COMPLETE
	instance.health = max_health_of(definition_id)
	if not grid.occupy_footprint(origin, footprint, instance.id):
		return null
	world_manager.clear_saplings(origin, footprint)
	if not definition.passable:
		navigation.mark_footprint(origin, footprint, true)
	_create_obstacle(instance, footprint)
	instances[instance.id] = instance
	if state == GameEnums.BuildingState.COMPLETE:
		_apply_link(instance, definition, true)
	_refresh_view()
	building_added.emit(instance)
	EventBus.building_placed.emit(instance.id, definition_id)
	return instance


func _create_obstacle(instance: BuildingInstance, footprint: Vector2i) -> void:
	if world_view == null or world_view.obstacles_layer == null:
		return
	var body := StaticBody2D.new()
	body.name = "BuildingObstacle_%d" % instance.id
	body.collision_layer = 2
	body.collision_mask = 0
	var shape_node := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(footprint) * grid.cell_size * 0.9
	shape_node.shape = shape
	shape_node.position = Vector2(footprint) * grid.cell_size * 0.5
	body.add_child(shape_node)
	body.position = grid.cell_to_world_top_left(instance.origin)
	world_view.obstacles_layer.add_child(body)
	_obstacles[instance.id] = body
	var definition: BuildingDefinition = get_definition(instance.definition_id)
	if definition != null and definition.passable:
		# Gates let friends through; DefenseSystem turns the body on when sealed.
		set_obstacle_enabled(instance.id, false)


## Switches a building's physical collision on or off (gates when they open).
func set_obstacle_enabled(building_id: int, enabled: bool) -> void:
	var body: StaticBody2D = _obstacles.get(building_id, null) as StaticBody2D
	if body == null:
		return
	body.collision_layer = 2 if enabled else 0


func complete_building(building_id: int) -> bool:
	var instance: BuildingInstance = get_instance(building_id)
	if (
		instance == null
		or instance.state == GameEnums.BuildingState.COMPLETE
		or instance.completion_emitted
	):
		return false
	instance.state = GameEnums.BuildingState.COMPLETE
	instance.progress = 1.0
	instance.completion_emitted = true
	var finished_definition: BuildingDefinition = get_definition(instance.definition_id)
	if finished_definition != null:
		_apply_link(instance, finished_definition, true)
	_refresh_view()
	building_completed.emit(instance)
	EventBus.building_completed.emit(building_id)
	return true


## Demolishes a building: frees its tiles, navigation block and collision body.
func remove_building(building_id: int) -> bool:
	var instance: BuildingInstance = get_instance(building_id)
	if instance == null:
		return false
	var definition: BuildingDefinition = get_definition(instance.definition_id)
	if definition != null:
		var footprint: Vector2i = instance.get_footprint(definition)
		grid.clear_footprint(instance.origin, footprint, instance.id)
		navigation.mark_footprint(instance.origin, footprint, definition.spans_water)
		_apply_link(instance, definition, false)
	var body: StaticBody2D = _obstacles.get(building_id, null) as StaticBody2D
	if body != null and is_instance_valid(body):
		body.queue_free()
	_obstacles.erase(building_id)
	instances.erase(building_id)
	_refresh_view()
	building_removed.emit(building_id)
	return true


func assign_workers(building_id: int, worker_ids: Array[int]) -> bool:
	var instance: BuildingInstance = get_instance(building_id)
	if instance == null:
		return false
	instance.assigned_workers = worker_ids.duplicate()
	_refresh_view()
	return true


## True for finished defensive structures that raiders cannot walk through.
func is_blocking_at(cell: Vector2i) -> BuildingInstance:
	var instance: BuildingInstance = get_at_cell(cell)
	if instance == null or not instance.is_complete():
		return null
	var definition: BuildingDefinition = get_definition(instance.definition_id)
	if definition == null or definition.category != "defense" or NON_BLOCKING.has(instance.definition_id):
		return null
	return instance


## Upgrade levels live in DefenseSystem; this callable maps definition id -> level.
var level_lookup: Callable = Callable()
var health_per_level: float = 0.6
## Extra health fraction from technologies (set by the session).
var health_bonus: float = 0.0  ## research bonus; applies to DEFENCE_IDS only
const DEFENCE_IDS: Array[String] = ["wall", "gate", "tower"]
## Research: extra storage capacity share (Better Storehouses).
var storage_bonus: float = 0.0


func level_of(definition_id: String) -> int:
	if level_lookup.is_valid():
		return maxi(1, int(level_lookup.call(definition_id)))
	return 1


func max_health_of(definition_id: String, age: int = -1) -> float:
	var definition: BuildingDefinition = get_definition(definition_id)
	if definition == null:
		return 100.0
	var bonus: float = health_bonus if DEFENCE_IDS.has(definition_id) else 0.0
	return definition.max_health * (1.0 + health_per_level * float(level_of(definition_id) - 1)) * (1.0 + bonus) * upgrades.health_multiplier(definition_id, _age(age))


## The one health policy for every change of maximum health (age tier, level upgrade, research):
## the percentage is kept, so a healthy building ends full and a damaged one stays as damaged.
func rescale_health(instance: BuildingInstance, old_max: float, new_max: float) -> void:
	if instance.health >= old_max - 0.001:
		instance.health = new_max
	else:
		instance.health = clampf(instance.health / maxf(1.0, old_max) * new_max, minf(1.0, new_max), new_max)


## Current health may never exceed the maximum (after loading, or any rule change).
func clamp_all_health() -> void:
	for instance: BuildingInstance in get_all():
		instance.health = minf(instance.health, max_health_of(instance.definition_id))


func _age(age: int) -> int:
	if age >= 0:
		return age
	return int(age_lookup.call()) if age_lookup.is_valid() else 0


## Age tier (0 = original) of buildings of this type right now.
func age_tier_of(definition_id: String) -> int:
	return upgrades.tier_at(definition_id, _age(-1))


## The settlement just moved from `previous_age`: every building whose tier changed is upgraded in
## place. Health keeps its percentage. Returns how many buildings changed.
func apply_age_upgrades(previous_age: int) -> int:
	var changed: int = 0
	for instance: BuildingInstance in get_all():
		var before: int = upgrades.tier_at(instance.definition_id, previous_age)
		var after: int = age_tier_of(instance.definition_id)
		if after == before:
			continue
		var old_max: float = max_health_of(instance.definition_id, previous_age)
		var new_max: float = max_health_of(instance.definition_id)
		rescale_health(instance, old_max, new_max)
		building_upgraded.emit(instance.id, after)
		changed += 1
	if changed > 0:
		_refresh_view()
	return changed


func get_instance(building_id: int) -> BuildingInstance:
	return instances.get(building_id, null) as BuildingInstance


func get_at_cell(cell: Vector2i) -> BuildingInstance:
	var building_id: int = grid.get_occupant(cell)
	return get_instance(building_id) if building_id >= 0 else null


func get_all() -> Array[BuildingInstance]:
	var result: Array[BuildingInstance] = []
	for id: Variant in instances.keys():
		var instance: BuildingInstance = instances[id] as BuildingInstance
		if instance != null:
			result.append(instance)
	return result


func get_count() -> int:
	return instances.size()


func get_total_housing_capacity() -> int:
	var total: int = 0
	for instance: BuildingInstance in get_all():
		if instance.state != GameEnums.BuildingState.COMPLETE:
			continue
		var definition: BuildingDefinition = get_definition(instance.definition_id)
		if definition != null:
			total += definition.housing_capacity
	return total


## Total capacity of one storage group across completed buildings.
func get_storage_capacity(group: String) -> int:
	var total: int = 0
	for instance: BuildingInstance in get_all():
		if instance.state != GameEnums.BuildingState.COMPLETE:
			continue
		var definition: BuildingDefinition = get_definition(instance.definition_id)
		if definition != null:
			total += int(definition.storage_capacity.get(group, 0))
	return int(round(float(total) * (1.0 + storage_bonus)))


func get_building_info(building_id: int) -> Dictionary:
	var instance: BuildingInstance = get_instance(building_id)
	if instance == null:
		return {}
	var definition: BuildingDefinition = get_definition(instance.definition_id)
	return {
		"id": instance.id,
		"name": definition.display_name if definition != null else instance.definition_id,
		"definition_id": instance.definition_id,
		"state": instance.state,
		"progress": instance.progress,
		"health": instance.health,
		"max_health": max_health_of(instance.definition_id),
		"workers": instance.assigned_workers.duplicate(),
		"origin": [instance.origin.x, instance.origin.y],
		"rotation": instance.rotation,
	}


func clear() -> void:
	for id: Variant in instances.keys():
		var instance: BuildingInstance = instances[id] as BuildingInstance
		if instance == null:
			continue
		var definition: BuildingDefinition = get_definition(instance.definition_id)
		if definition != null:
			var footprint: Vector2i = instance.get_footprint(definition)
			grid.clear_footprint(instance.origin, footprint, instance.id)
			navigation.mark_footprint(instance.origin, footprint, definition.spans_water)
	world_manager.road_cells.clear()
	world_manager.bridge_cells.clear()
	for id: Variant in _obstacles.keys():
		var body: StaticBody2D = _obstacles[id] as StaticBody2D
		if body != null and is_instance_valid(body):
			body.queue_free()
	_obstacles.clear()
	instances.clear()
	_refresh_view()


## Finished buildings of a kind (cached until the building set changes).
func complete_count(definition_id: String) -> int:
	if _count_cache.has(definition_id):
		return int(_count_cache[definition_id])
	var total: int = 0
	for key: Variant in instances.keys():
		var instance: BuildingInstance = instances[key] as BuildingInstance
		if instance != null and instance.definition_id == definition_id and instance.is_complete():
			total += 1
	_count_cache[definition_id] = total
	return total


func _refresh_view() -> void:
	_count_cache.clear()
	if world_view != null:
		world_view.render_buildings(get_all())


func serialize() -> Array:
	var result: Array = []
	for instance: BuildingInstance in get_all():
		result.append(instance.serialize())
	return result


func restore(state: Variant) -> bool:
	if typeof(state) != TYPE_ARRAY:
		return false
	clear()
	for entry: Variant in state:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var saved: BuildingInstance = BuildingInstance.from_dictionary(entry)
		var definition: BuildingDefinition = get_definition(saved.definition_id)
		if definition == null:
			continue
		var instance: BuildingInstance = add_building(
			saved.definition_id,
			saved.origin,
			saved.rotation,
			saved.state,
			saved.costs_deducted,
			saved.progress,
			saved.id,
			true
		)
		if instance == null:
			continue
		instance.health = saved.health
		instance.assigned_workers = saved.assigned_workers.duplicate()
		instance.completion_emitted = saved.completion_emitted
	_refresh_view()
	return true
