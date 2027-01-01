class_name DailyLifeSystem
extends Node

## The daily routine of free villagers: gathering at the fire pit when there is no work, eating and
## drinking when hungry or thirsty (with real stock accounting), and sleeping in their houses at night.
##
## One owner for it all: needs (hunger, thirst, fatigue) live on VillagerData, the routine a villager
## is in is `data.life_state`, and the task system moves them (VillagerTask.move). Nothing here
## walks a villager by itself, and nothing is re-planned every frame: villagers are thought about
## once per SLICE seconds of simulated time, and at most PATH_BUDGET paths are requested per slice.
##
## Employed villagers (those with a workplace) keep their shifts: their needs are met at the post,
## without a trip. Soldiers and children are not part of this routine yet.

const SLICE: float = 1.0
const PATH_BUDGET: int = 8
const FIRE_PIT_ID: int = -77  ## grid occupant of the fire pit's cells
const STAND_SLOTS: int = 10
const SIT_SLOTS: int = 4
const FIRE_REACH_CELLS: float = 4.0  ## "at the fire" when this close
## Seconds without work before heading to the fire. It must clearly exceed how often idle people are
## handed work (WorkAreaSystem.DISPATCH_INTERVAL is 3 s): at 3 s a villager between two jobs set off for
## the fire just as the next job arrived, walked a few steps and was called back, again and again.
const IDLE_BEFORE_FIRE: float = 12.0
## A fire trip cut short by work within this many seconds counts as an interruption; each one makes
## the next trip wait twice as long (up to FIRE_BACKOFF_MAX times), and a proper rest resets it.
const FIRE_MIN_STAY: int = 60
const FIRE_BACKOFF_MAX: int = 8
const TRIP_TIMEOUT: float = 45.0  ## a walk that takes longer is abandoned (blocked path)
const EAT_AT: float = 60.0
const EAT_RELIEF: float = 60.0
const EAT_SECONDS: float = 4.0
const DRINK_AT: float = 60.0
const DRINK_SECONDS: float = 3.0
const HUNGER_PER_DAY: float = 5.0  ## a meal about every 12 days (a day lasts seconds_per_day, 24 s by default)
const THIRST_PER_DAY: float = 12.0
const FATIGUE_PER_DAY: float = 15.0
const SLEEP_RECOVERY_PER_DAY: float = 240.0
const HOUSE_FOOD_CAPACITY: int = 8
const HOUSE_WATER_CAPACITY: int = 8
const WATER_TRIP: int = 3  ## containers of water carried home per trip
const STOCK_TRIP: int = 3  ## food units a villager brings home per visit
const COMMUNAL_RESERVE: int = 12  ## households never drain the stores below this
const WELL_CAPACITY: float = 40.0
const WELL_REFILL_PER_DAY: float = 30.0
const NIGHT_START: float = 0.88
const NIGHT_END: float = 0.12
const WATER_NEAR_CELLS: float = 10.0  ## a well this much farther than the shore is still preferred

const TO_FIRE: String = "to_fire"
const AT_FIRE: String = "at_fire"
const TO_EAT: String = "to_eat"
const EATING: String = "eating"
const TO_DRINK: String = "to_drink"
const DRINKING: String = "drinking"
const TO_STORE_WATER: String = "to_store_water"
const TO_BED: String = "to_bed"
const SLEEPING: String = "sleeping"
const WAKING: String = "waking"
## VillagerTask.target_id of the move tasks this system creates (so status code can name them).
const MOVE_MARK: int = 7002
## Routines that own a villager: automated work must not hand them a job meanwhile.
const OFF_DUTY_STATES: Array[String] = [TO_EAT, EATING, TO_DRINK, DRINKING, TO_STORE_WATER, TO_BED, SLEEPING]

signal slept(villager_id: int, building_id: int)
signal door_used(building_id: int, entering: bool)

var population_manager: PopulationManager = null
var building_manager: BuildingManager = null
var world_manager: WorldManager = null
var resource_manager: ResourceManager = null
var military_system: MilitarySystem = null
var subsistence: SubsistenceSystem = null
var calendar: CalendarManager = null
var hauling: HaulingSystem = null

## Whether villagers walk home to eat, drink, stock the larder and sleep. Off by default (the player
## switches it on in Settings): people then eat and drink where they work or at the fire, and rest at
## their workplace or by the fire at night. House ownership, capacity and families are unaffected.
const HOME_VISITS_PREFERENCE: String = "auto_home_visits"
var auto_home_visits: bool = false

## Whether villagers sleep at night at all. Off by default (the player switches it on in Settings):
## nobody goes to bed, fatigue stays at zero, and the night is just another working shift.
const SLEEP_PREFERENCE: String = "villagers_sleep"
var sleep_enabled: bool = false

var fire_pit_cell: Vector2i = Vector2i(-1, -1)
var fire_pit_position: Vector2 = Vector2.ZERO
var household_food: Dictionary = {}  ## house id -> {resource id -> units}
var household_water: Dictionary = {}  ## house id -> containers
var wells: Dictionary = {}  ## well building id -> water left
var ration_pool: float = 0.0  ## rations from a food unit already taken out of stock
var eaten_today: int = 0
var meals_total: int = 0
var _tree_cells: Dictionary = {}
var drinks_total: int = 0

var _clock: float = 0.0
var _slice_count: int = 0
var _budget: int = 0
var _slot_owner: Dictionary = {}  ## slot index -> villager id
var _idle_for: Dictionary = {}  ## villager id -> seconds idle
var _fire_since: Dictionary = {}  ## villager id -> slice count when the current fire trip began
var _fire_backoff: Dictionary = {}  ## villager id -> multiplier on IDLE_BEFORE_FIRE (1 = none)
var fire_interruptions: int = 0
var _shore: PackedVector2Array = PackedVector2Array()
var _last_progress: float = 0.0


func setup(
	population: PopulationManager,
	buildings: BuildingManager,
	world: WorldManager,
	resources: ResourceManager,
	military: MilitarySystem,
	subsistence_system: SubsistenceSystem,
	calendar_manager: CalendarManager
) -> void:
	population_manager = population
	building_manager = buildings
	world_manager = world
	resource_manager = resources
	military_system = military
	subsistence = subsistence_system
	calendar = calendar_manager
	if subsistence != null:
		subsistence.prepaid_hook = Callable(self, "prepaid_rations")


func reset() -> void:
	_release_pit()
	fire_pit_cell = Vector2i(-1, -1)
	household_food.clear()
	household_water.clear()
	wells.clear()
	ration_pool = 0.0
	eaten_today = 0
	meals_total = 0
	drinks_total = 0
	_clock = 0.0
	_slice_count = 0
	_slot_owner.clear()
	_idle_for.clear()
	_fire_since.clear()
	_fire_backoff.clear()
	fire_interruptions = 0
	_shore = PackedVector2Array()


# --- Fire pit ---------------------------------------------------------------------------------


## Chooses and reserves the fire pit's ground: in front of (south of) the keep, on free walkable
## cells. Does nothing when there is no keep. Returns true when a pit stands.
func place_fire_pit() -> bool:
	var keep: BuildingInstance = _keep()
	if keep == null:
		return false
	var grid: GridManager = world_manager.grid
	var definition: BuildingDefinition = building_manager.get_definition(keep.definition_id)
	var footprint: Vector2i = keep.get_footprint(definition)
	var preferred := Vector2i(keep.origin.x + footprint.x / 2, keep.origin.y + footprint.y + 8)
	_tree_cells.clear()
	for tree: ResourceNode in world_manager.get_all_trees():
		if not tree.is_depleted():
			_tree_cells[tree.cell] = true
	# First choice: an open clearing (no trees within 3 cells); then anywhere that is free.
	for clearance: int in [3, 1, 0]:
		for radius: int in range(0, 13):
			for dy: int in range(-radius, radius + 1):
				for dx: int in range(-radius, radius + 1):
					if maxi(absi(dx), absi(dy)) != radius:
						continue
					var centre: Vector2i = preferred + Vector2i(dx, dy)
					if _pit_site_ok(centre, keep, footprint, clearance):
						_occupy_pit(centre)
						return true
	return false


func _pit_site_ok(centre: Vector2i, keep: BuildingInstance, keep_footprint: Vector2i, clearance: int = 0) -> bool:
	var grid: GridManager = world_manager.grid
	# The road from the keep's door stays clear: the pit may not stand in the corridor in front of it.
	var corridor_x: int = keep.origin.x + keep_footprint.x / 2
	var door_row: int = keep.origin.y + keep_footprint.y
	if absi(centre.x - corridor_x) <= 3 and centre.y - 1 < door_row + 6:
		return false
	for y: int in range(-1, 2):
		for x: int in range(-1, 2):
			var cell: Vector2i = centre + Vector2i(x, y)
			if not grid.is_inside(cell) or grid.is_occupied(cell) or not world_manager.is_walkable_terrain(cell):
				return false
	if clearance > 0:
		for y: int in range(-1 - clearance, 2 + clearance):
			for x: int in range(-1 - clearance, 2 + clearance):
				if _tree_cells.has(centre + Vector2i(x, y)):
					return false
	return true


func _occupy_pit(centre: Vector2i) -> void:
	var grid: GridManager = world_manager.grid
	fire_pit_cell = centre
	fire_pit_position = grid.cell_to_world(centre)
	for y: int in range(-1, 2):
		for x: int in range(-1, 2):
			grid.set_occupant(centre + Vector2i(x, y), FIRE_PIT_ID)
	if world_manager.navigation != null:
		world_manager.navigation.set_solid(centre, true)


func _release_pit() -> void:
	if fire_pit_cell.x < 0 or world_manager == null:
		return
	for y: int in range(-1, 2):
		for x: int in range(-1, 2):
			world_manager.grid.clear_occupant(fire_pit_cell + Vector2i(x, y), FIRE_PIT_ID)
	if world_manager.navigation != null:
		world_manager.navigation.set_solid(fire_pit_cell, false)


func has_fire_pit() -> bool:
	return fire_pit_cell.x >= 0


## Where a villager stands (slot < STAND_SLOTS) or sits (the benches) around the fire.
func slot_position(slot: int) -> Vector2:
	var cell_size: float = world_manager.grid.cell_size
	if slot < STAND_SLOTS:
		var angle: float = TAU * float(slot) / float(STAND_SLOTS) + 0.3
		return fire_pit_position + Vector2.from_angle(angle) * cell_size * 2.4
	var bench: int = slot - STAND_SLOTS
	var bench_angle: float = TAU * float(bench) / float(SIT_SLOTS) + 0.78
	return fire_pit_position + Vector2.from_angle(bench_angle) * cell_size * 1.7


func slot_is_seat(slot: int) -> bool:
	return slot >= STAND_SLOTS


func _claim_slot(villager_id: int) -> int:
	for slot: int in range(STAND_SLOTS + SIT_SLOTS):
		if not _slot_owner.has(slot):
			_slot_owner[slot] = villager_id
			return slot
	return -1


func _release_slot(data: VillagerData) -> void:
	if data.slot >= 0 and int(_slot_owner.get(data.slot, -1)) == data.id:
		_slot_owner.erase(data.slot)
	data.slot = -1
	data.pose = ""


func fire_slots_in_use() -> int:
	return _slot_owner.size()


# --- Houses and doors -------------------------------------------------------------------------


func _keep() -> BuildingInstance:
	for instance: BuildingInstance in building_manager.get_all():
		if instance.definition_id == "keep":
			return instance
	return null


func housing_capacity_of(instance: BuildingInstance) -> int:
	var definition: BuildingDefinition = building_manager.get_definition(instance.definition_id)
	return definition.housing_capacity if definition != null and instance.is_complete() else 0


func occupants_of(building_id: int) -> Array[int]:
	var result: Array[int] = []
	for id: Variant in population_manager.villagers.keys():
		var data: VillagerData = population_manager.villagers[id] as VillagerData
		if data != null and data.home_id == building_id:
			result.append(int(id))
	result.sort()
	return result


## Gives every adult a home with room; a home that was demolished, is unfinished or is overfull is
## replaced. Returns how many villagers changed home.
func assign_homes() -> int:
	var capacity: Dictionary = {}
	var load: Dictionary = {}
	for instance: BuildingInstance in building_manager.get_all():
		var room: int = housing_capacity_of(instance)
		if room > 0:
			capacity[instance.id] = room
			load[instance.id] = 0
	var changed: int = 0
	var homeless: Array[VillagerData] = []
	var ids: Array = population_manager.villagers.keys()
	ids.sort()
	for id: Variant in ids:
		var data: VillagerData = population_manager.villagers[id] as VillagerData
		if data == null:
			continue
		if capacity.has(data.home_id) and int(load[data.home_id]) < int(capacity[data.home_id]):
			load[data.home_id] = int(load[data.home_id]) + 1
		else:
			homeless.append(data)
	for data: VillagerData in homeless:
		var best: int = -1
		var best_distance: float = INF
		# The house nearest the job (or where the villager stands, if jobless): short walks home.
		var anchor: Vector2 = _home_anchor(data)
		for house_id: Variant in capacity.keys():
			var free: int = int(capacity[house_id]) - int(load[house_id])
			if free <= 0 or _is_blocked_home(data.id, int(house_id)):
				continue
			var house: BuildingInstance = building_manager.get_instance(int(house_id))
			var distance: float = anchor.distance_to(world_manager.grid.cell_to_world(house.origin)) if house != null else INF
			if best < 0 or distance < best_distance - 0.5 or (absf(distance - best_distance) <= 0.5 and int(house_id) < best):
				best = int(house_id)
				best_distance = distance
		if best >= 0:
			load[best] = int(load[best]) + 1
		if data.home_id != best:
			data.home_id = best
			changed += 1
	return changed


func _home_anchor(data: VillagerData) -> Vector2:
	if data.workplace_id >= 0:
		var work: BuildingInstance = building_manager.get_instance(data.workplace_id)
		if work != null:
			return world_manager.grid.cell_to_world(work.origin)
	var node: Villager = population_manager.get_villager_node(data.id)
	return node.global_position if node != null else Vector2.ZERO


## The spot in front of a building's door (south side), on walkable ground.
func door_position(building_id: int) -> Vector2:
	var instance: BuildingInstance = building_manager.get_instance(building_id)
	if instance == null:
		return Vector2.ZERO
	var definition: BuildingDefinition = building_manager.get_definition(instance.definition_id)
	var footprint: Vector2i = instance.get_footprint(definition)
	var grid: GridManager = world_manager.grid
	var centre := Vector2(float(footprint.x), float(footprint.y)) * 0.5
	var front: Vector2i = instance.front_dir()
	var offset: Vector2 = centre
	# The middle of the front side, 0.6 of a cell out from the wall.
	if front.y == 1:
		offset = Vector2(centre.x, float(footprint.y) + 0.6)
	elif front.y == -1:
		offset = Vector2(centre.x, -0.6)
	elif front.x == -1:
		offset = Vector2(-0.6, centre.y)
	else:
		offset = Vector2(float(footprint.x) + 0.6, centre.y)
	var spot: Vector2 = grid.cell_to_world_top_left(instance.origin) + offset * grid.cell_size
	return world_manager.navigation.get_nearest_walkable_world(spot) if world_manager.navigation != null else spot


# --- Stores and water ---------------------------------------------------------------------------


func food_of(house_id: int) -> int:
	var total: int = 0
	for units: Variant in (household_food.get(house_id, {}) as Dictionary).values():
		total += int(units)
	return total


func water_of(house_id: int) -> int:
	return int(household_water.get(house_id, 0))


func food_capacity() -> int:
	return HOUSE_FOOD_CAPACITY


func water_capacity() -> int:
	return HOUSE_WATER_CAPACITY


## Moves up to `amount` food units from the settlement's stores into a house. Real transfer:
## the stores are debited, the household credited, nothing is created. Returns units moved.
func stock_household(house_id: int, amount: int) -> int:
	var moved: int = 0
	var room: int = HOUSE_FOOD_CAPACITY - food_of(house_id)
	for resource_id: String in ResourceManager.RATION_ORDER:
		if moved >= amount or room - moved <= 0:
			break
		if subsistence != null and not subsistence.is_eating(resource_id):
			continue
		var spare: int = resource_manager.get_quantity(resource_id) - COMMUNAL_RESERVE
		var units: int = mini(mini(spare, amount - moved), room - moved)
		if units <= 0:
			continue
		var source_id: String = "household:%d:%d:%s" % [house_id, meals_total + moved + _slice_count * 100, resource_id]
		if resource_manager.debit(resource_id, units, source_id, "Household stores"):
			var held: Dictionary = household_food.get(house_id, {})
			held[resource_id] = int(held.get(resource_id, 0)) + units
			household_food[house_id] = held
			moved += units
	return moved


func _take_household_unit(house_id: int) -> String:
	var held: Dictionary = household_food.get(house_id, {})
	for resource_id: String in ResourceManager.RATION_ORDER:
		if int(held.get(resource_id, 0)) > 0:
			held[resource_id] = int(held[resource_id]) - 1
			household_food[house_id] = held
			return resource_id
	return ""


## A meal prepays the rations the settlement would otherwise eat over the days until the next one:
## food units are taken (from `house_id`'s stores when it has any, otherwise the settlement's) until
## `rations` are covered. What is left over stays in `ration_pool`, a credit the end-of-day count
## uses first. Returns the rations actually paid (0 = nothing to eat).
func pay_meal(house_id: int, rations: int) -> int:
	var paid: int = 0
	while float(paid) + ration_pool < float(rations):
		var unit: String = _take_household_unit(house_id) if house_id >= 0 else ""
		if unit == "":
			for resource_id: String in ResourceManager.RATION_ORDER:
				if subsistence != null and not subsistence.is_eating(resource_id):
					continue
				if resource_manager.get_quantity(resource_id) <= 0:
					continue
				meals_total += 1
				if resource_manager.debit(resource_id, 1, "meal:%d:%d" % [meals_total, _slice_count], "A meal"):
					unit = resource_id
					break
		if unit == "":
			break
		ration_pool += float(ResourceManager.RATION_VALUES.get(unit, 1))
		paid += int(ResourceManager.RATION_VALUES.get(unit, 1))
	return paid + int(ration_pool) if paid + int(ration_pool) > 0 else 0


## How many rations one meal is worth: what the villager would eat before getting hungry again.
func meal_rations(rations_per_day: float) -> int:
	return maxi(1, int(round(EAT_RELIEF / HUNGER_PER_DAY * rations_per_day)))


func food_available(house_id: int) -> bool:
	if house_id >= 0 and food_of(house_id) > 0:
		return true
	for resource_id: String in ResourceManager.RATION_ORDER:
		if (subsistence == null or subsistence.is_eating(resource_id)) and resource_manager.get_quantity(resource_id) > 0:
			return true
	return false


## SubsistenceSystem asks, at the end of a day, how many of its rations were already paid at meals.
func prepaid_rations(needed: int) -> int:
	var paid: int = mini(needed, int(ration_pool))
	ration_pool -= float(paid)
	return paid


func well_water(well_id: int) -> float:
	return float(wells.get(well_id, 0.0))


func _sync_wells(step: float) -> void:
	var live: Dictionary = {}
	for instance: BuildingInstance in building_manager.get_all():
		if instance.definition_id == "well" and instance.is_complete():
			live[instance.id] = true
			if not wells.has(instance.id):
				wells[instance.id] = WELL_CAPACITY
			elif float(wells[instance.id]) < WELL_CAPACITY:
				wells[instance.id] = minf(WELL_CAPACITY, float(wells[instance.id]) + WELL_REFILL_PER_DAY * step / _seconds_per_day())
	for id: Variant in wells.keys():
		if not live.has(id):
			wells.erase(id)


## The water to walk to: {kind "well"|"shore", position, id} or {} when none is reachable.
func nearest_water(from: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var best_distance: float = INF
	for well_id: Variant in wells.keys():
		if float(wells[well_id]) < 1.0:
			continue
		var at: Vector2 = door_position(int(well_id))
		var distance: float = from.distance_to(at)
		if distance < best_distance:
			best_distance = distance
			best = {"kind": "well", "position": at, "id": int(well_id)}
	var margin: float = WATER_NEAR_CELLS * world_manager.grid.cell_size
	if _shore.is_empty():
		_scan_shore()
	var shore_best: Vector2 = Vector2.INF
	var shore_distance: float = INF
	for point: Vector2 in _shore:
		var distance: float = from.distance_to(point)
		if distance < shore_distance:
			shore_distance = distance
			shore_best = point
	if shore_best != Vector2.INF and (best.is_empty() or shore_distance + margin < best_distance):
		best = {"kind": "shore", "position": shore_best, "id": -1}
	return best


func _scan_shore() -> void:
	var grid: GridManager = world_manager.grid
	var points := PackedVector2Array()
	var step: int = 2  # every other cell: plenty of drinking spots, a short list
	for y: int in range(0, grid.size.y, step):
		for x: int in range(0, grid.size.x, step):
			var cell := Vector2i(x, y)
			if not world_manager.is_walkable_terrain(cell) or grid.is_occupied(cell):
				continue
			for offset: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var next: Vector2i = cell + offset
				if grid.is_inside(next) and int(world_manager.terrain[grid.index(next)]) == GameEnums.Terrain.WATER:
					points.append(grid.cell_to_world(cell))
					break
	_shore = points


# --- Time -----------------------------------------------------------------------------------------


func _seconds_per_day() -> float:
	return calendar.clock.seconds_per_day if calendar != null else 24.0


func day_progress() -> float:
	return calendar.clock.get_day_progress() if calendar != null else 0.5


func is_night(progress: float = -1.0) -> bool:
	var p: float = day_progress() if progress < 0.0 else progress
	return p >= NIGHT_START or p < NIGHT_END


## Each villager has their own bedtime and waking hour so the village does not vanish at once.
func bedtime_of(villager_id: int) -> float:
	return NIGHT_START - 0.04 + float(villager_id % 7) * 0.012


func wake_of(villager_id: int) -> float:
	return NIGHT_END + float(villager_id % 5) * 0.012


func _is_asleep_hour(villager_id: int, progress: float) -> bool:
	return progress >= bedtime_of(villager_id) or progress < wake_of(villager_id)


## A real threat: raiders (not far-off wolves or a distant camp) within ALARM_RANGE of the keep or any house.
const ALARM_RANGE: float = 640.0


func emergency() -> bool:
	if military_system == null or military_system.get_enemy_count() <= 0:
		return false
	var anchors: Array[Vector2] = [military_system.get_keep_position()]
	for instance: BuildingInstance in building_manager.get_all():
		if housing_capacity_of(instance) > 0:
			anchors.append(world_manager.grid.cell_to_world(instance.origin))
	for raider: Variant in military_system.enemies.values():
		var enemy: Raider = raider as Raider
		if enemy == null or enemy.is_structure() or enemy.is_garrison():
			continue
		for anchor: Vector2 in anchors:
			if enemy.global_position.distance_to(anchor) <= ALARM_RANGE:
				return true
	return false


# --- The simulation -------------------------------------------------------------------------------


func on_simulation_tick(step: float) -> void:
	if population_manager == null or building_manager == null:
		return
	var per_day: float = step / _seconds_per_day()
	var rations_each: float = 1.0
	if subsistence != null and population_manager.get_population_count() > 0:
		rations_each = subsistence.daily_demand() / float(population_manager.get_population_count())
	for id: Variant in population_manager.villagers.keys():
		var data: VillagerData = population_manager.villagers[id] as VillagerData
		if data == null or data.life_stage == GameEnums.LifeStage.CHILD:
			continue
		if not sleep_enabled:
			data.fatigue = 0.0
			data.thirst = minf(100.0, data.thirst + THIRST_PER_DAY * per_day)
			data.hunger = minf(100.0, data.hunger + HUNGER_PER_DAY * per_day * rations_each)
		elif data.life_state == SLEEPING:
			data.fatigue = maxf(0.0, data.fatigue - SLEEP_RECOVERY_PER_DAY * per_day)
			data.thirst = minf(100.0, data.thirst + THIRST_PER_DAY * per_day * 0.2)
			data.hunger = minf(100.0, data.hunger + HUNGER_PER_DAY * per_day * rations_each * 0.3)
		else:
			data.fatigue = minf(100.0, data.fatigue + FATIGUE_PER_DAY * per_day)
			data.thirst = minf(100.0, data.thirst + THIRST_PER_DAY * per_day)
			data.hunger = minf(100.0, data.hunger + HUNGER_PER_DAY * per_day * rations_each)
	_sync_wells(step)
	_clock += step
	if _clock < SLICE:
		return
	_clock = 0.0
	_slice()


func _slice() -> void:
	_slice_count += 1
	_budget = PATH_BUDGET
	if not has_fire_pit():
		place_fire_pit()
	if _slice_count % 5 == 1:
		assign_homes()
	var progress: float = day_progress()
	var alarm: bool = emergency()
	var ids: Array = population_manager.villagers.keys()
	ids.sort()
	if ids.is_empty():
		return
	# Rotate the start so a spent path budget does not always starve the same villagers.
	var start: int = _slice_count % ids.size()
	for offset: int in range(ids.size()):
		var id: int = int(ids[(start + offset) % ids.size()])
		var data: VillagerData = population_manager.villagers.get(id) as VillagerData
		var node: Villager = population_manager.get_villager_node(id)
		if data == null or node == null:
			continue
		_think(data, node, progress, alarm)
	for id: Variant in _slot_owner.values().duplicate():
		var data: VillagerData = population_manager.villagers.get(int(id)) as VillagerData
		if data == null or data.slot < 0:
			for slot: Variant in _slot_owner.keys().duplicate():
				if int(_slot_owner[slot]) == int(id):
					_slot_owner.erase(slot)
	_last_progress = progress


func _think(data: VillagerData, node: Villager, progress: float, alarm: bool) -> void:
	# Soldiers stand their watch. Everyone else (workers, gatherers, children) goes home at night.
	if data.profession_id == "soldier" or data.activity == GameEnums.Activity.GARRISONED:
		_clear_if_stuck(data, node)
		# Soldiers eat and drink at their post (rations from the stores, water from the camp): they never
		# left their watch to do it, so their hunger and thirst used to sit at 100 for the whole game.
		_meet_needs_in_place(data)
		return
	# Home visits are off: nobody stays indoors, and a walk home left over from before is dropped.
	if not auto_home_visits:
		if data.inside_id >= 0:
			_exit_house(data, node)
			_set_state(data, "", "home visits are off: leaving the house")
			data.pose = ""
	# Sleep is off: anyone asleep or on the way to bed gets up and goes back to the job.
	if not sleep_enabled and (data.life_state == SLEEPING or data.life_state == TO_BED):
		if data.inside_id >= 0:
			_exit_house(data, node)
		data.pose = ""
		_resume(data, "sleep is off: back to the job")
		return
	# A player order (or another system's job) overrides any routine in progress.
	if data.life_state != "" and data.life_state != WAKING and data.activity != GameEnums.Activity.IDLE:
		var current: VillagerTask = data.current_task
		var own_walk: bool = current != null and current.type == GameEnums.TaskType.MOVE and current.target_id == MOVE_MARK
		if not own_walk:
			if data.inside_id >= 0:
				_exit_house(data, node)
			_release_slot(data)
			_set_state(data, "", "order: player or another system took over (%s)" % (current.label if current != null else "none"))
			data.held = ""
			data.resume = {}
			data.pose = ""
	# A routine walk the path finder gave up on: never count it as arrived. A blocked home is replaced.
	if data.life_state != "" and data.current_task != null and data.current_task.unreachable and data.current_task.target_id == MOVE_MARK:
		var was_bed_walk: bool = data.life_state == TO_BED
		if was_bed_walk and auto_home_visits:
			_rehome(data, node)
		_abort(data, "no path to the destination")
		if was_bed_walk and not auto_home_visits:
			_sleep_here(data, node, "night: no path to the rest spot, resting here")
		return
	var child: bool = data.life_stage == GameEnums.LifeStage.CHILD
	var on_routine: bool = data.life_state == SLEEPING or data.life_state == TO_BED or data.life_state == WAKING
	var order: VillagerTask = data.current_task
	# Someone walking where the player sent them is left to arrive; bedtime comes after.
	var ordered_walk: bool = order != null and order.type == GameEnums.TaskType.MOVE and order.target_id != MOVE_MARK and not order.completed and data.activity != GameEnums.Activity.IDLE
	var night_bed: bool = not alarm and not ordered_walk and _bedtime_reached(data, node, progress) and _wants_sleep(data, progress, _home_lead(data, node))
	if child and not on_routine and not night_bed:
		_clear_if_stuck(data, node)
		_child_play(data, node, alarm)
		return
	if data.workplace_id >= 0:
		# Workers keep their post by day and go home to bed at night.
		if not on_routine and not night_bed:
			_employed(data)
			return
	elif not child and not night_bed and not on_routine and _busy_with_orders(data):
		# Someone given a job (gathering, building, a march) keeps at it by day: needs are met on the
		# spot, and the rest of the routine waits until they are free again.
		if data.life_state == AT_FIRE or data.life_state == TO_FIRE:
			_release_slot(data)
			_set_state(data, "", "busy with orders")
		_idle_for.erase(data.id)
		_meet_needs_in_place(data)
		return
	if alarm and (data.life_state == SLEEPING or data.life_state == TO_BED):
		_wake(data, node, "alarm: raiders near")
		return
	match data.life_state:
		SLEEPING:
			_sleeping(data, node, progress)
			return
		TO_BED:
			if _arrived(data, node):
				_commute[data.id] = data.life_timer / _seconds_per_day()
				if _may_sleep(data, progress):
					if auto_home_visits:
						_enter_house(data, node)
					else:
						_sleep_here(data, node, "night: resting where the walk ended")
				else:
					# The walk home outlasted the evening decision: no reason left to go in.
					_resume(data, "arrived home but it is not time to sleep: back to the job")
			elif not _in_sleep_window(data.id, progress) and data.fatigue < 70.0:
				_resume(data, "morning came before arriving home: back to the job")
			elif _timed_out(data):
				_abort(data, "walk home timed out")
			return
		WAKING:
			_resume(data)  # back to the interrupted job, if there was one
			return
		EATING:
			_eating(data, node)
			return
		DRINKING:
			_drinking(data, node)
			return
		TO_EAT:
			if _arrived(data, node):
				_begin_meal(data, node)
			elif _timed_out(data):
				_abort(data)
			return
		TO_DRINK:
			if _arrived(data, node):
				_begin_drink(data, node)
			elif _timed_out(data):
				_abort(data)
			return
		TO_STORE_WATER:
			if _arrived(data, node):
				_store_water(data)
			elif _timed_out(data):
				_abort(data)
			return
		TO_FIRE:
			if _arrived(data, node):
				_set_state(data, AT_FIRE, "arrived at the fire")
				data.life_timer = 0.0
			elif not _is_idleish(data) or _timed_out(data):
				_release_slot(data)
				_set_state(data, "", "fire trip interrupted")
			else:
				data.life_timer += SLICE
			# fall through to the needs: a villager walking to the fire may still turn to a meal
		AT_FIRE:
			if not _is_idleish(data):
				_release_slot(data)
				_set_state(data, "", "no longer idle")
			else:
				_at_fire(data, node)
	if alarm:
		return
	var free_to_decide: bool = data.life_state == "" or data.life_state == AT_FIRE or data.life_state == TO_FIRE
	if not free_to_decide:
		return
	# Bedtime comes first, then thirst, then hunger, then the fire.
	if _bedtime_reached(data, node, progress) and _wants_sleep(data, progress, _home_lead(data, node)) and _budget > 0:
		_go_to_bed(data, node)
		return
	if data.workplace_id >= 0 or child:
		if not child:
			_meet_needs_in_place(data)
		return
	if data.thirst >= DRINK_AT and _budget > 0 and _go_to_drink(data, node):
		return
	if data.hunger >= EAT_AT and _budget > 0 and _go_to_eat(data, node):
		return
	if data.life_state == "" and _is_idleish(data):
		_idle_for[data.id] = float(_idle_for.get(data.id, 0.0)) + SLICE
		if float(_idle_for[data.id]) >= IDLE_BEFORE_FIRE * float(_fire_backoff.get(data.id, 1)) and has_fire_pit() and _budget > 0:
			_go_to_fire(data, node)
	else:
		_idle_for.erase(data.id)


# --- The schedule and the audit trail ---------------------------------------------------------------

## Every routine change goes through here: it keeps the previous state and the reason on the villager and
## in a bounded log, so "why did they go home?" always has an answer.
const LOG_LIMIT: int = 400
var transition_log: Array[Dictionary] = []


## Keeps count of fire trips that work cut short, so a villager who keeps being called back stops trying.
func _track_fire_trip(data: VillagerData, state: String) -> void:
	var at_fire_now: bool = state == TO_FIRE or state == AT_FIRE
	var was_at_fire: bool = data.previous_state == TO_FIRE or data.previous_state == AT_FIRE
	if state == TO_FIRE and not was_at_fire:
		_fire_since[data.id] = _slice_count
	elif was_at_fire and not at_fire_now and state == "":
		var stayed: int = _slice_count - int(_fire_since.get(data.id, _slice_count))
		if stayed < FIRE_MIN_STAY:
			_fire_backoff[data.id] = mini(FIRE_BACKOFF_MAX, int(_fire_backoff.get(data.id, 1)) * 2)
			fire_interruptions += 1
		else:
			_fire_backoff.erase(data.id)


func _set_state(data: VillagerData, state: String, reason: String) -> void:
	if data.life_state == state:
		return
	data.previous_state = data.life_state
	data.transition_reason = reason
	data.life_state = state
	_track_fire_trip(data, state)
	transition_log.append(
		{"day": calendar.clock.total_days if calendar != null else 0, "progress": day_progress(), "id": data.id, "from": data.previous_state, "to": state, "reason": reason}
	)
	if transition_log.size() > LOG_LIMIT:
		transition_log = transition_log.slice(transition_log.size() - LOG_LIMIT)


## The day's shape, from the game clock: wake and prepare, morning work, a midday meal break,
## afternoon work, evening (head home), night (sleep). Per-villager variation comes from bedtime_of/wake_of.
func phase_of(progress: float, villager_id: int = 0) -> String:
	if _is_asleep_hour(villager_id, progress):
		return "night" if progress >= NIGHT_START or progress < NIGHT_END else "evening"
	if progress < NIGHT_END + 0.08:
		return "morning"
	if progress < MEAL_START:
		return "work"
	if progress < MEAL_END:
		return "meal"
	return "afternoon"


const MEAL_START: float = 0.48
const MEAL_END: float = 0.56


func next_activity(data: VillagerData, progress: float) -> String:
	match phase_of(progress, data.id):
		"morning":
			return "work (%d%% of the day)" % int((NIGHT_END + 0.08) * 100.0)
		"work":
			return "meal break (%d%% of the day)" % int(MEAL_START * 100.0)
		"meal":
			return "afternoon work (%d%% of the day)" % int(MEAL_END * 100.0)
		"afternoon", "evening":
			return "bed (%d%% of the day)" % int(bedtime_of(data.id) * 100.0)
	return "wake (%d%% of the day)" % int(wake_of(data.id) * 100.0)


## Everything the development panel shows about one villager.
func debug_info(villager_id: int) -> Dictionary:
	var data: VillagerData = population_manager.villagers.get(villager_id) as VillagerData
	if data == null:
		return {}
	var progress: float = day_progress()
	var task: VillagerTask = data.current_task
	var owner_name: String = "idle"
	if task != null and task.type != GameEnums.TaskType.NONE and not task.completed:
		owner_name = "daily life" if (task.type == GameEnums.TaskType.MOVE and task.target_id == MOVE_MARK) else "orders/jobs"
	var destination: String = "-"
	if task != null and not task.completed and task.type == GameEnums.TaskType.MOVE:
		destination = "(%d, %d)" % [int(task.destination.x), int(task.destination.y)]
	return {
		"state": data.life_state if data.life_state != "" else "working/idle",
		"previous": data.previous_state if data.previous_state != "" else "-",
		"reason": data.transition_reason,
		"phase": phase_of(progress, data.id),
		"next": next_activity(data, progress),
		"profession": data.profession_id,
		"workplace": data.workplace_id,
		"home": data.home_id,
		"destination": destination,
		"task_owner": owner_name,
	}


## True when this villager should already be on the way to bed (bedtime reached and tired, no alarm).
func is_bed_bound(villager_id: int) -> bool:
	var data: VillagerData = population_manager.get_villager_data(villager_id)
	var node: Villager = population_manager.get_villager_node(villager_id)
	if data == null or node == null or data.profession_id == "soldier" or data.activity == GameEnums.Activity.GARRISONED:
		return false
	if data.life_stage == GameEnums.LifeStage.CHILD or emergency():
		return false
	var progress: float = day_progress()
	return _bedtime_reached(data, node, progress) and _wants_sleep(data, progress, _home_lead(data, node))


func _wants_sleep(data: VillagerData, progress: float, lead: float = 0.0) -> bool:
	if not sleep_enabled:
		return false
	# Only turn in when tired, or when the night is well under way: the day's chores come first.
	return data.fatigue >= 25.0 or progress >= NIGHT_START + 0.04 - lead or (progress < NIGHT_END - 0.04 and data.fatigue >= 10.0)


## The walk home may start at most this much of a day before bedtime. A longer lead meant people
## left in the afternoon and slept through most of the day (and the learned commute below fed back
## into it, so the lead kept growing); a longer commute simply means arriving a little after bedtime.
const MAX_LEAD: float = 0.2
const ESTIMATE_LEAD: float = 0.2
const DETOUR: float = 1.35  ## paths wind round trees, water and buildings
## What the last walk really took may exceed the straight-line estimate by this factor (detours),
## never more: a walk that was held up must not make tomorrow's departure earlier.
const COMMUTE_SLACK: float = 1.5
var _commute: Dictionary = {}  ## villager id -> days the last walk home took (learned, not saved)


## How much of a day the walk home takes: people set off early enough to be in bed at bedtime.
func _home_lead(data: VillagerData, node: Villager) -> float:
	if not auto_home_visits or not _home_valid(data.home_id):
		return 0.0
	var door: Vector2 = door_position(data.home_id)
	var speed: float = node.move_speed * clampf(world_manager.get_move_factor_at(node.global_position), 0.3, 1.5)
	var seconds: float = node.global_position.distance_to(door) * DETOUR / maxf(10.0, speed)
	var lead: float = clampf(seconds / _seconds_per_day(), 0.0, ESTIMATE_LEAD)
	# What the walk really took last time beats the straight-line guess (trees, water and detours).
	return clampf(minf(maxf(lead, float(_commute.get(data.id, 0.0)) * 1.15), lead * COMMUTE_SLACK + 0.01), 0.0, MAX_LEAD)


## Bedtime counts from the start of the walk home (`lead` before the villager's bedtime).
func _bedtime_reached(data: VillagerData, node: Villager, progress: float) -> bool:
	var lead: float = _home_lead(data, node)
	return progress >= bedtime_of(data.id) - lead or progress < wake_of(data.id)


## Whether turning in is right at this hour: the sleeping window (a little slack before bedtime), or
## real exhaustion. Checked again on arrival, because the walk takes a while.
func _may_sleep(data: VillagerData, progress: float) -> bool:
	return _in_sleep_window(data.id, progress) or data.fatigue >= 70.0


## The one definition of "the sleeping hours" shared by leaving for bed, going in and waking, so the
## three can never disagree (they used to, and villagers walked home only to walk straight out again).
func _in_sleep_window(villager_id: int, progress: float) -> bool:
	return progress >= bedtime_of(villager_id) - MAX_LEAD - 0.02 or progress < wake_of(villager_id)


func _is_idleish(data: VillagerData) -> bool:
	var task: VillagerTask = data.current_task
	var own_walk: bool = task != null and task.type == GameEnums.TaskType.MOVE and task.target_id == MOVE_MARK and not task.completed
	if data.activity != GameEnums.Activity.IDLE and not (own_walk and data.life_state != ""):
		return false
	return task == null or task.type == GameEnums.TaskType.NONE or task.completed or (task.type == GameEnums.TaskType.MOVE and task.target_id == MOVE_MARK)


func _arrived(data: VillagerData, node: Villager) -> bool:
	var task: VillagerTask = data.current_task
	if task == null:
		return false
	var cell: float = world_manager.grid.cell_size
	if data.activity != GameEnums.Activity.IDLE:
		# Close enough with nowhere left to walk: the trip is over, whatever the activity says.
		if not (task.target_id == MOVE_MARK and node.remaining_path().is_empty() and node.global_position.distance_to(task.destination) <= cell * 1.6):
			return false
		task.completed = true
		population_manager.set_activity(data.id, GameEnums.Activity.IDLE)
		return true
	if task.unreachable:
		return false
	return task.completed or node.global_position.distance_to(task.destination) <= cell * 1.6


func _timed_out(data: VillagerData) -> bool:
	data.life_timer += SLICE
	return data.life_timer > TRIP_TIMEOUT


## A trip that cannot finish (no path, task replaced): drop the routine and let the villager be.
func _abort(data: VillagerData, reason: String = "trip failed") -> void:
	_release_slot(data)
	_set_state(data, "", reason)
	data.life_timer = 0.0
	data.held = ""
	data.resume = {}
	population_manager.cancel_tasks([data.id])


const PLAY_RADIUS_CELLS: float = 3.0  ## how far from the play spot a child may wander
const PLAY_WITH_FRIENDS_CELLS: float = 7.0  ## another child this close makes a play spot
var _next_play: Dictionary = {}  ## child id -> clock time of the next outing


## Children play by day: they wander near their home or join other children close by, stay on safe ground
## and run home when raiders are near. They never take part in work.
func _child_play(data: VillagerData, node: Villager, alarm: bool) -> void:
	if data.activity == GameEnums.Activity.MOVING:
		return
	if _clock < float(_next_play.get(data.id, 0.0)):
		return
	_next_play[data.id] = _clock + randf_range(5.0, 14.0)
	var cell_size: float = world_manager.grid.cell_size
	var home_point: Vector2 = node.global_position
	var home: BuildingInstance = building_manager.get_instance(data.home_id) if data.home_id >= 0 else null
	if home != null:
		var definition: BuildingDefinition = building_manager.get_definition(home.definition_id)
		home_point = world_manager.grid.cell_to_world(home.origin) + Vector2(home.get_footprint(definition) if definition != null else Vector2i.ONE) * cell_size * 0.5 + Vector2(0, cell_size * 1.6)
	if alarm:
		population_manager.command_move([data.id], population_manager.navigation.get_nearest_walkable_world(home_point))
		return
	var spot: Vector2 = home_point
	if randf() < 0.5:
		# Look for another child nearby to play with.
		for other: Node in population_manager.get_all_nodes():
			var friend: Villager = other as Villager
			if friend == null or friend.data == null or friend.data.id == data.id or friend.data.life_stage != GameEnums.LifeStage.CHILD:
				continue
			if friend.global_position.distance_to(node.global_position) <= PLAY_WITH_FRIENDS_CELLS * cell_size:
				spot = friend.global_position
				break
	var angle: float = randf() * TAU
	var target: Vector2 = spot + Vector2(cos(angle), sin(angle)) * randf_range(0.8, PLAY_RADIUS_CELLS) * cell_size
	# Safe ground only: never near an unfinished building site, never far from the settlement.
	if home != null and target.distance_to(home_point) > 12.0 * cell_size:
		target = home_point
	target = population_manager.navigation.get_nearest_walkable_world(target)
	population_manager.command_move([data.id], target)


func _clear_if_stuck(data: VillagerData, node: Villager) -> void:
	if data.life_state == SLEEPING or data.inside_id >= 0:
		_exit_house(data, node)
	if data.life_state != "":
		_abort(data)


const TRIP_REASONS: Dictionary = {
	"to_fire": "idle with no job: join the fire",
	"to_eat": "hungry: go and eat",
	"to_drink": "thirsty: go and drink",
	"to_store_water": "fetch water for the household",
	"to_bed": "bedtime: walk home",
}


func _walk(data: VillagerData, destination: Vector2, state: String, reason: String = "") -> bool:
	if _budget <= 0:
		return false
	_budget -= 1
	var task: VillagerTask = VillagerTask.move(data.id, destination)
	task.target_id = MOVE_MARK
	task.label = state
	if not population_manager.start_walking_task(data.id, task):
		return false
	_set_state(data, state, reason if reason != "" else String(TRIP_REASONS.get(state, "walking")))
	data.life_timer = 0.0
	return true


func _save_resume(data: VillagerData) -> void:
	var task: VillagerTask = data.current_task
	if task != null and (task.type == GameEnums.TaskType.GATHER or task.type == GameEnums.TaskType.BUILD) and not task.completed:
		data.resume = task.serialize()
	else:
		data.resume = {}


## After a routine: pick the old job up again (felling the same tree, mining the same deposit).
func _resume(data: VillagerData, reason: String = "routine finished: back to the job") -> void:
	var saved: Dictionary = data.resume
	data.resume = {}
	data.held = ""
	_release_slot(data)
	_set_state(data, "", reason)
	data.life_timer = 0.0
	population_manager.cancel_tasks([data.id])
	if saved.is_empty():
		return
	if int(saved.get("type", -1)) == GameEnums.TaskType.BUILD:
		var site: BuildingInstance = building_manager.get_instance(int(saved.get("target_id", -1)))
		if site != null and not site.is_complete():
			var definition: BuildingDefinition = building_manager.get_definition(site.definition_id)
			population_manager._assign_build_task(data.id, site.id, site.origin, site.get_footprint(definition), data.id)
		return
	var raw: Array = saved.get("target_cell", [-1, -1]) as Array
	var cell := Vector2i(int(raw[0]), int(raw[1]))
	if int(saved.get("target_id", -1)) == VillagerTask.MINING:
		var node: ResourceNode = world_manager.get_stone_node(cell)
		if node != null and not node.is_depleted():
			var profession: String = {"stone": "stone_miner", "iron": "iron_miner", "gold": "gold_miner"}.get(node.resource_id, "stone_miner")
			population_manager.command_mine([data.id], cell, profession)
	elif world_manager.has_tree(cell) and world_manager.get_tree_remaining(cell) > 0:
		population_manager.command_gather([data.id], cell)


# --- The fire -----------------------------------------------------------------------------------


func _go_to_fire(data: VillagerData, _node: Villager) -> void:
	var slot: int = _claim_slot(data.id)
	if slot < 0:
		return  # the fire is full: wait where you are
	var spot: Vector2 = world_manager.navigation.get_nearest_walkable_world(slot_position(slot))
	data.slot = slot
	if not _walk(data, spot, TO_FIRE):
		_release_slot(data)


func _at_fire(data: VillagerData, node: Villager) -> void:
	data.life_timer += SLICE
	if data.slot < 0:
		data.slot = _claim_slot(data.id)
	if data.pose == "" or data.life_timer >= 10.0 + float(data.id % 7):
		data.life_timer = 0.0
		var options: Array[String] = (["sit", "sit", "talk"] as Array[String]) if data.slot >= STAND_SLOTS else (["stand", "talk", "warm"] as Array[String])
		data.pose = options[(data.id + _slice_count / 7) % options.size()]
	# Keep to the assigned place: someone nudged away drifts back.
	if data.slot >= 0 and node.global_position.distance_to(slot_position(data.slot)) > world_manager.grid.cell_size * 1.2 and _budget > 0:
		_budget -= 1
		node.set_path(world_manager.navigation.find_path(node.global_position, slot_position(data.slot)))


# --- Eating ---------------------------------------------------------------------------------------


func _go_to_eat(data: VillagerData, node: Villager) -> bool:
	var house: int = _visit_home(data)
	if not food_available(house):
		return false
	var at_home: bool = house >= 0 and (food_of(house) > 0 or not has_fire_pit())
	var spot: Vector2 = door_position(house) if at_home else (fire_pit_position + Vector2(0, world_manager.grid.cell_size * 1.5) if has_fire_pit() else node.global_position)
	spot = world_manager.navigation.get_nearest_walkable_world(spot)
	_save_resume(data)
	if _walk(data, spot, TO_EAT):
		_release_slot(data)
		data.pose = ""
		return true
	return false


func _begin_meal(data: VillagerData, node: Villager) -> void:
	_set_state(data, EATING, "meal at hand")
	data.life_timer = EAT_SECONDS
	data.held = "bread"
	node.set_path(PackedVector2Array())


func _eating(data: VillagerData, node: Villager) -> void:
	data.life_timer -= SLICE
	if data.life_timer > 0.0:
		return
	var house: int = _visit_home(data)
	var near_home: bool = house >= 0 and node.global_position.distance_to(door_position(house)) < world_manager.grid.cell_size * 3.0
	var paid: int = pay_meal(house if near_home else -1, meal_rations(_rations_per_villager()))
	if paid > 0:
		data.hunger = maxf(0.0, data.hunger - EAT_RELIEF)
		eaten_today += 1
		if near_home and food_of(house) < STOCK_TRIP:
			stock_household(house, STOCK_TRIP)  # bring the larder up while at the door
		EventBus.villager_state_changed.emit(data.id)
	_resume(data)


func _rations_per_villager() -> float:
	if subsistence == null or population_manager.get_population_count() <= 0:
		return 1.0
	return subsistence.daily_demand() / float(population_manager.get_population_count())


# --- Drinking -------------------------------------------------------------------------------------


func _go_to_drink(data: VillagerData, node: Villager) -> bool:
	var house: int = _visit_home(data)
	if house >= 0 and water_of(house) > 0 and node.global_position.distance_to(door_position(house)) < world_manager.grid.cell_size * 25.0:
		_save_resume(data)
		if _walk(data, door_position(house), TO_DRINK):
			data.held = "home"
			_release_slot(data)
			return true
		return false
	var source: Dictionary = nearest_water(node.global_position)
	if source.is_empty():
		return false
	_save_resume(data)
	if _walk(data, source["position"] as Vector2, TO_DRINK):
		data.held = "%s:%d" % [source["kind"], int(source["id"])]
		_release_slot(data)
		return true
	return false


func _begin_drink(data: VillagerData, node: Villager) -> void:
	_set_state(data, DRINKING, "water at hand")
	data.life_timer = DRINK_SECONDS
	node.set_path(PackedVector2Array())


func _drinking(data: VillagerData, node: Villager) -> void:
	data.life_timer -= SLICE
	if data.life_timer > 0.0:
		return
	var source: String = data.held
	data.thirst = 0.0
	drinks_total += 1
	var house: int = _visit_home(data)
	if source == "home":
		household_water[house] = maxi(0, water_of(house) - 1)
		_resume(data)
		return
	var kind_and_id: PackedStringArray = source.split(":")
	var well_id: int = int(kind_and_id[1]) if kind_and_id.size() > 1 else -1
	if kind_and_id[0] == "well" and wells.has(well_id):
		wells[well_id] = maxf(0.0, float(wells[well_id]) - 1.0)
	# Fill a container for the household when the larder is low, and carry it back.
	if house >= 0 and water_of(house) < HOUSE_WATER_CAPACITY - 1 and not is_night():
		var load_size: int = mini(WATER_TRIP, HOUSE_WATER_CAPACITY - water_of(house))
		if kind_and_id[0] == "well":
			load_size = mini(load_size, int(float(wells.get(well_id, 0.0))))
		if load_size > 0 and _budget > 0:
			if kind_and_id[0] == "well" and wells.has(well_id):
				wells[well_id] = maxf(0.0, float(wells[well_id]) - float(load_size))
			data.held = "water:%d" % load_size
			if _walk(data, door_position(house), TO_STORE_WATER):
				return
			data.held = ""
	_resume(data)


func _store_water(data: VillagerData) -> void:
	var house: int = _visit_home(data)
	var amount: int = int(data.held.split(":")[1]) if data.held.begins_with("water:") else 0
	if house >= 0:
		household_water[house] = mini(HOUSE_WATER_CAPACITY, water_of(house) + amount)
	_resume(data)


# --- Sleep ----------------------------------------------------------------------------------------


func _home_valid(home_id: int) -> bool:
	if home_id < 0:
		return false
	var instance: BuildingInstance = building_manager.get_instance(home_id)
	return instance != null and housing_capacity_of(instance) > 0


## Homes a villager could not find a path to (behind walls or water), per villager. Forgotten when
## the number of buildings changes, since a new gate or road may open the way.
var _blocked_homes: Dictionary = {}
var _blocked_stamp: int = -1


func _is_blocked_home(villager_id: int, house_id: int) -> bool:
	_refresh_blocked()
	return (_blocked_homes.get(villager_id, []) as Array).has(house_id)


func _refresh_blocked() -> void:
	var stamp: int = building_manager.get_count()
	if stamp != _blocked_stamp:
		_blocked_stamp = stamp
		_blocked_homes.clear()


## A path from the villager reaches the spot. A throttled path request counts as "probably", so
## nobody is rehomed just because the pathfinder was busy this second.
func _reachable(node: Villager, spot: Vector2) -> bool:
	var navigation: Variant = population_manager.navigation
	if navigation == null or not navigation.can_request_path():
		return true
	var path: PackedVector2Array = navigation.find_path(node.global_position, spot)
	if path.is_empty():
		return node.global_position.distance_to(spot) <= world_manager.grid.cell_size * 1.5
	return path[path.size() - 1].distance_to(spot) <= world_manager.grid.cell_size * 1.5


## The home door cannot be reached: move the villager into the nearest house with room that can be.
## Returns true when a reachable house was found (home_id is updated).
func _rehome(data: VillagerData, node: Villager) -> bool:
	_refresh_blocked()
	var blocked: Array = _blocked_homes.get(data.id, [])
	if _home_valid(data.home_id) and not blocked.has(data.home_id):
		blocked.append(data.home_id)
	_blocked_homes[data.id] = blocked
	var load: Dictionary = {}
	for id: Variant in population_manager.villagers.keys():
		var other: VillagerData = population_manager.villagers[id] as VillagerData
		if other != null and other.id != data.id:
			load[other.home_id] = int(load.get(other.home_id, 0)) + 1
	var options: Array[Dictionary] = []
	for instance: BuildingInstance in building_manager.get_all():
		var room: int = housing_capacity_of(instance)
		if room <= 0 or blocked.has(instance.id) or int(load.get(instance.id, 0)) >= room:
			continue
		options.append({"id": instance.id, "distance": node.global_position.distance_to(door_position(instance.id))})
	options.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["distance"]) < float(b["distance"]))
	for option: Dictionary in options.slice(0, 4):
		if _reachable(node, door_position(int(option["id"]))):
			data.home_id = int(option["id"])
			return true
		blocked.append(int(option["id"]))
	data.home_id = -1
	return false


## The house a villager takes meals and water from, or -1 when automatic home visits are off.
func _visit_home(data: VillagerData) -> int:
	return data.home_id if auto_home_visits and _home_valid(data.home_id) else -1


## Where a villager rests at night when not going home: the workplace door, else a place by the fire.
## Returns Vector2.INF when there is nowhere to go (they rest where they stand).
func _rest_spot(data: VillagerData) -> Vector2:
	if data.workplace_id >= 0 and building_manager.get_instance(data.workplace_id) != null:
		return door_position(data.workplace_id)
	if has_fire_pit():
		if data.slot < 0:
			data.slot = _claim_slot(data.id)
		if data.slot >= 0:
			return world_manager.navigation.get_nearest_walkable_world(slot_position(data.slot))
	return Vector2.INF


## Night rest without going indoors: walk to the workplace or the fire, then sleep there.
func _go_to_rest(data: VillagerData, node: Villager) -> void:
	_save_resume(data)
	# Someone in the middle of a job (building, felling, mining) beds down at the work site.
	if not data.resume.is_empty():
		_sleep_here(data, node, "night: resting at the work site")
		return
	var spot: Vector2 = _rest_spot(data)
	if spot == Vector2.INF or node.global_position.distance_to(spot) <= world_manager.grid.cell_size * 3.0 or not _reachable(node, spot):
		_sleep_here(data, node, "night: resting at the workplace" if data.workplace_id >= 0 else "night: resting by the fire")
		return
	if _walk(data, spot, TO_BED, "night: walk to the workplace" if data.workplace_id >= 0 else "night: walk to the fire"):
		return
	_release_slot(data)


func _sleep_here(data: VillagerData, node: Villager, reason: String) -> void:
	_set_state(data, SLEEPING, reason)
	data.pose = "sleep"
	data.inside_id = -1
	data.held = ""
	node.set_path(PackedVector2Array())
	population_manager.cancel_tasks([data.id])


func _go_to_bed(data: VillagerData, node: Villager) -> void:
	if not auto_home_visits:
		_go_to_rest(data, node)
		return
	if _home_valid(data.home_id) and not _reachable(node, door_position(data.home_id)):
		_rehome(data, node)
	if _home_valid(data.home_id):
		var instance: BuildingInstance = building_manager.get_instance(data.home_id)
		_save_resume(data)
		if _walk(data, door_position(instance.id), TO_BED):
			_release_slot(data)
		return
	# No house with room: sleep out by the fire.
	if has_fire_pit():
		var slot: int = data.slot if data.slot >= 0 else _claim_slot(data.id)
		if slot >= 0:
			_save_resume(data)
			data.slot = slot
			_set_state(data, SLEEPING, "night: sleeping by the fire")
			data.pose = "sleep"
			data.inside_id = -1
			node.set_path(PackedVector2Array())
			population_manager.cancel_tasks([data.id])


## Days and fraction of a day on the game clock, for timing how long someone has slept.
func _clock_stamp() -> float:
	return float(calendar.clock.total_days) + day_progress() if calendar != null else 0.0


## When each villager turned in, and the least they sleep once they have (a fraction of a day), so a late arrival
## is not up again at once when the night is short.
var _turned_in_at: Dictionary = {}
const MIN_SLEEP: float = 0.08


func _enter_house(data: VillagerData, node: Villager) -> void:
	if not _home_valid(data.home_id):
		_abort(data)
		return
	_set_state(data, SLEEPING, "arrived home at sleeping hour")
	_turned_in_at[data.id] = _clock_stamp()
	data.inside_id = data.home_id
	data.held = ""
	node.collision_layer = 0
	node.set_path(PackedVector2Array())
	population_manager.cancel_tasks([data.id])
	if food_of(data.home_id) < STOCK_TRIP:
		stock_household(data.home_id, STOCK_TRIP)
	door_used.emit(data.home_id, true)
	slept.emit(data.id, data.home_id)
	EventBus.villager_state_changed.emit(data.id)


func _sleeping(data: VillagerData, node: Villager, progress: float) -> void:
	if data.inside_id >= 0 and not _home_valid(data.inside_id):
		_exit_house(data, node)  # the house is gone
		_set_state(data, "", "home is gone")
		return
	# Up at the villager's waking hour; no early rising in the evening (the old "rested and not yet night"
	# test woke people straight after they turned in).
	var rested_for: float = _clock_stamp() - float(_turned_in_at.get(data.id, -100.0))
	if not _in_sleep_window(data.id, progress) and data.fatigue <= 2.0 and (rested_for >= MIN_SLEEP or rested_for < 0.0):
		_wake(data, node, "waking hour reached and rested")


func _wake(data: VillagerData, node: Villager, reason: String = "wake") -> void:
	_exit_house(data, node)
	_set_state(data, WAKING, reason)
	data.life_timer = 0.0
	data.pose = ""
	_release_slot(data)
	EventBus.villager_state_changed.emit(data.id)


func _exit_house(data: VillagerData, node: Villager) -> void:
	if data.inside_id >= 0:
		var door: Vector2 = door_position(data.inside_id)
		if door != Vector2.ZERO:
			node.global_position = door
		door_used.emit(data.inside_id, false)
	data.inside_id = -1
	node.collision_layer = 1


func _busy_with_orders(data: VillagerData) -> bool:
	if data.activity == GameEnums.Activity.IDLE or data.life_state in [SLEEPING, TO_BED, WAKING]:
		return false
	var task: VillagerTask = data.current_task
	var own_walk: bool = task != null and task.type == GameEnums.TaskType.MOVE and task.target_id == MOVE_MARK
	return not own_walk or data.life_state == ""


func _employed(data: VillagerData) -> void:
	# Workers keep their post. Hunger and thirst are met there, without the trip.
	if data.life_state != "":
		if data.inside_id >= 0:
			var node: Villager = population_manager.get_villager_node(data.id)
			if node != null:
				_exit_house(data, node)
		_abort(data)
	_meet_needs_in_place(data)


func _meet_needs_in_place(data: VillagerData) -> void:
	var house: int = _visit_home(data)
	if data.hunger >= EAT_AT and food_available(house):
		if pay_meal(house, meal_rations(_rations_per_villager())) > 0:
			data.hunger = maxf(0.0, data.hunger - EAT_RELIEF)
			eaten_today += 1
	if data.thirst >= DRINK_AT:
		data.thirst = 0.0
		drinks_total += 1


# --- Reporting ------------------------------------------------------------------------------------


## Counts for the keep's information card.
func workforce_summary() -> Dictionary:
	var idle: int = 0
	var employed: int = 0
	var returning: int = 0
	var gathering: int = 0
	var asleep: int = 0
	var total: int = 0
	for id: Variant in population_manager.villagers.keys():
		var data: VillagerData = population_manager.villagers[id] as VillagerData
		if data == null or data.life_stage != GameEnums.LifeStage.ADULT or data.profession_id == "soldier":
			continue
		total += 1
		if data.life_state == SLEEPING:
			asleep += 1
		elif data.workplace_id >= 0:
			employed += 1
		elif data.life_state == TO_FIRE or data.life_state == TO_BED or data.life_state == TO_EAT or data.life_state == TO_DRINK or data.life_state == TO_STORE_WATER:
			returning += 1
		elif data.current_task != null and data.current_task.type == GameEnums.TaskType.GATHER and not data.current_task.completed:
			gathering += 1
		elif data.activity == GameEnums.Activity.IDLE:
			idle += 1
	return {"idle": idle, "employed": employed, "returning": returning, "gathering": gathering, "asleep": asleep, "total": total, "available": idle + returning}


# --- Saving ---------------------------------------------------------------------------------------


func serialize() -> Dictionary:
	return {
		"pit": [fire_pit_cell.x, fire_pit_cell.y],
		"food": household_food.duplicate(true),
		"water": household_water.duplicate(),
		"wells": wells.duplicate(),
		"pool": ration_pool,
		"eaten_today": eaten_today,
		"meals": meals_total,
		"drinks": drinks_total,
	}


func restore(state: Dictionary) -> void:
	reset()
	var pit: Array = state.get("pit", [-1, -1]) as Array
	var cell := Vector2i(int(pit[0]), int(pit[1]))
	if cell.x >= 0 and world_manager.grid.is_inside(cell) and _pit_cells_unoccupied(cell):
		_occupy_pit(cell)
	for key: Variant in (state.get("food", {}) as Dictionary).keys():
		household_food[int(key)] = _int_dictionary((state["food"] as Dictionary)[key] as Dictionary)
	for key: Variant in (state.get("water", {}) as Dictionary).keys():
		household_water[int(key)] = int((state["water"] as Dictionary)[key])
	for key: Variant in (state.get("wells", {}) as Dictionary).keys():
		wells[int(key)] = float((state["wells"] as Dictionary)[key])
	ration_pool = maxf(0.0, float(state.get("pool", 0.0)))
	eaten_today = maxi(0, int(state.get("eaten_today", 0)))
	meals_total = maxi(0, int(state.get("meals", 0)))
	drinks_total = maxi(0, int(state.get("drinks", 0)))
	# Reclaim fire places, and make sure nobody comes back stuck in a routine that no longer fits.
	for id: Variant in population_manager.villagers.keys():
		var data: VillagerData = population_manager.villagers[id] as VillagerData
		if data == null:
			continue
		var node: Villager = population_manager.get_villager_node(int(id))
		if data.slot >= 0 and not _slot_owner.has(data.slot):
			_slot_owner[data.slot] = data.id
		elif data.slot >= 0:
			data.slot = -1
		if data.inside_id >= 0 and node != null:
			node.collision_layer = 0
	if not has_fire_pit():
		place_fire_pit()


func _int_dictionary(source: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for key: Variant in source.keys():
		result[String(key)] = int(source[key])
	return result


func _pit_cells_unoccupied(centre: Vector2i) -> bool:
	for y: int in range(-1, 2):
		for x: int in range(-1, 2):
			var cell: Vector2i = centre + Vector2i(x, y)
			if world_manager.grid.is_occupied(cell) and world_manager.grid.get_occupant(cell) != FIRE_PIT_ID:
				return false
	return true


func on_building_removed(building_id: int) -> void:
	# A demolished house hands its larder back to the settlement (what fits; nothing is created).
	var held: Dictionary = household_food.get(building_id, {})
	for resource_id: Variant in held.keys():
		var units: int = mini(int(held[resource_id]), resource_manager.get_space(String(resource_id)))
		if units > 0:
			resource_manager.credit(String(resource_id), units, "household_return:%d:%s" % [building_id, resource_id], "Household stores returned")
	household_food.erase(building_id)
	household_water.erase(building_id)
	wells.erase(building_id)
