class_name MilitarySystem
extends Node

## Soldiers, raiders and simple melee combat.
## Soldiers are ordinary villagers with the "soldier" profession, trained at a
## Barracks. Raiders are lightweight hostile units owned by this system. All
## combat runs on the shared simulation tick, so pause and speed controls apply.

var _last_attack_alert: int = -100000
var _close_alerted: bool = false

## A group of enemies appeared: kind is "raiders" or "wolves"; first_position is where.
signal enemies_spotted(kind, first_position)
signal enemies_close()
signal soldier_trained(villager_id)
signal enemy_killed(enemy_id)
signal villager_killed(villager_id)
signal keep_pillaged(resource_id, amount)
signal building_breached(building_id)
## The keep itself was battered down: the settlement is lost.
signal keep_fallen()
## A rival caravan reached the place it was sent to (its `home`).
signal caravan_arrived(enemy_id)
signal attack_performed(attacker_kind, attacker_id, target_position)
## Archers were ordered at a target beyond their bow range ("Target out of range, sir!"); they
## still advance to firing distance and shoot from there, never into melee.
signal target_out_of_range(archer_count)
## A unit lost its nerve and runs.
signal unit_routed(position)

## Where the latest kill happened (read by sound code in the kill signal handlers).
var last_death_position: Vector2 = Vector2.INF
## True when the latest enemy to fall was a rival fortress or base building.
var last_death_structure: bool = false
var _resume_orders: Dictionary = {}

const SOLDIER_PROFESSION: String = "soldier"
const CIVILIAN_PROFESSION: String = "woodcutter"
const SOLDIERS_PER_BARRACKS: int = 5
const TRAIN_COST: Dictionary = {"wood": 10}

const ARCHER_COST: Dictionary = {"wood": 15}
const ARCHER_DAMAGE: float = 8.0
const ARCHER_RANGE: float = 190.0
const ARCHER_ENGAGE_RANGE: float = 230.0
const ARCHER_COOLDOWN: float = 1.4
## Villagers defend themselves with the tools of their trade.
const VILLAGER_RANGE: float = 26.0
const VILLAGER_COOLDOWN: float = 1.6
const VILLAGER_WEAPON_DAMAGE: Dictionary = {
	"woodcutter": 7.0, "builder": 6.0, "stone_miner": 7.0, "iron_miner": 7.0, "gold_miner": 7.0,
	"blacksmith": 8.0, "farmer": 5.0, "shepherd": 4.0, "orchardist": 3.0, "fisherman": 4.0,
}
const VILLAGER_DEFAULT_DAMAGE: float = 2.5
const SOLDIER_DAMAGE: float = 12.0
const SOLDIER_RANGE: float = 28.0
const SOLDIER_COOLDOWN: float = 1.0
const SOLDIER_ENGAGE_RANGE: float = 110.0
const CHASE_REPATH_DISTANCE: float = 24.0

const RAIDER_HEALTH: float = 60.0
const RAIDER_DAMAGE: float = 6.0
const RAIDER_RANGE: float = 24.0
const RAIDER_COOLDOWN: float = 1.5
const RAIDER_SPEED: float = 55.0
const MOAT_SLOW: float = 0.4
## Raiders that have slid along a wall this long give up circling and break it down.
const SLIDE_PATIENCE: float = 4.0
var _slide_time: Dictionary = {}
## Structure points raiders strip from the keep with each blow while they loot it.
const KEEP_SIEGE_DAMAGE: float = 2.0
var _keep_fallen: bool = false
const RAIDER_AGGRO_RANGE: float = 160.0
const WOLF_HEALTH: float = 35.0
const WOLF_DAMAGE: float = 5.0
const WOLF_RANGE: float = 20.0
const WOLF_COOLDOWN: float = 1.1
const WOLF_SPEED: float = 92.0
const WOLF_AGGRO_RANGE: float = 280.0
const RAIDER_ARCHER_HEALTH: float = 42.0
const RAIDER_ARCHER_DAMAGE: float = 4.0
const RAIDER_ARCHER_RANGE: float = 170.0
const RAIDER_ARCHER_COOLDOWN: float = 2.2
const RAIDER_ARCHER_BUILDING_DAMAGE: float = 5.0
## Raiders and wolves appear this far from the keep (about 47 cells) and walk in.
const RAID_DISTANCE: float = 1500.0
const FORT_HEALTH: float = 1500.0
const FORT_RANGE: float = 260.0
const FORT_REACH_BONUS: float = 40.0
const FORT_COOLDOWN: float = 1.6
const FORT_DAMAGE: float = 7.0
const TOWER_RANGE: float = 230.0
const TOWER_DAMAGE: float = 5.0
## An "enemies close" alert fires when the nearest enemy comes within this distance.
const CLOSE_ALERT_DISTANCE: float = 640.0
const LOOT_PER_HIT: int = 6
const SIEGE_DAMAGE: float = 14.0
const PEASANT_HEALTH: float = 30.0
const PEASANT_SPEED: float = 46.0
const PEASANT_WORK_SECONDS: float = 6.0
## Peasants run from soldiers that come this close, and stay scared a few seconds.
## Health a repairing peasant restores per second.
const PEASANT_REPAIR_RATE: float = 8.0
const PEASANT_FLEE_RANGE: float = 170.0
const PEASANT_FLEE_SECONDS: float = 5.0
## Morale: each death hits the comrades within MORALE_RADIUS; below ROUT_AT a unit runs for ROUT_SECONDS.
const MORALE_RADIUS: float = 170.0
const MORALE_DEATH_HIT: float = 0.08
const ROUT_AT: float = 0.3
const ROUT_SECONDS: float = 9.0
const RALLY_MORALE: float = 0.5
const MORALE_RECOVERY: float = 0.015
const OUTNUMBERED_HIT: float = 0.03
var routs: int = 0
## Your own soldiers: nerve 0..1 (missing = steady) and the clock time until which one is running.
const SOLDIER_DEATH_HIT: float = 0.14
const SOLDIER_OUTNUMBER_HIT: float = 0.06
const SOLDIER_WOUND_HIT: float = 0.04
const SOLDIER_RALLY: float = 0.55
const SOLDIER_ROUT_SECONDS: float = 8.0
## Soldiers this close to the keep fight for home and are much steadier.
const HOME_GROUND: float = 320.0
var soldier_morale: Dictionary = {}
var soldier_routed_until: Dictionary = {}
var soldier_routs: int = 0
var _morale_clock: float = 0.0
const PEASANT_RUN_FACTOR: float = 1.7
const DEFENDER_HEALTH: float = 90.0
const DEFENDER_DAMAGE: float = 7.0
const DEFENDER_COOLDOWN: float = 1.4
const DEFENDER_SPEED: float = 58.0
const DEFENDER_RANGE: float = 24.0
const DEFENDER_AGGRO: float = 150.0
## A defender never chases further than this from its post.
const DEFENDER_LEASH: float = 230.0
## While sallying out of the gate they hunt further.
const SALLY_AGGRO: float = 320.0
const SALLY_LEASH: float = 460.0
const WALL_ARCHER_HEALTH: float = 45.0
const WALL_ARCHER_DAMAGE: float = 4.0
const WALL_ARCHER_COOLDOWN: float = 2.0
const WALL_ARCHER_RANGE: float = 200.0
const RAM_HEALTH: float = 240.0
const RAM_DAMAGE: float = 45.0
const RAM_COOLDOWN: float = 2.5
const RAM_SPEED: float = 34.0
const RAM_RANGE: float = 30.0
const CATAPULT_HEALTH: float = 100.0
const CATAPULT_DAMAGE: float = 32.0
const CATAPULT_COOLDOWN: float = 4.0
const CATAPULT_SPEED: float = 28.0
const CATAPULT_RANGE: float = 270.0
## Towers and arrows do half damage to a battering ram.
const RAM_RANGED_FACTOR: float = 0.5
const LOOT_RESOURCES: Array[String] = ["food", "wood", "stone", "iron", "gold"]

var population_manager: PopulationManager = null
var building_manager: BuildingManager = null
var resource_manager: ResourceManager = null
var workplace_system: WorkplaceSystem = null
var id_generator: IdGenerator = null
var units_layer: Node2D = null
var grid: GridManager = null
## Set by the session: raiders walk around rivers, lakes and mountains with it.
var navigation: AStarNavigationService = null
## Fog of war: enemy units are drawn only where the player can see; buildings where explored.
var fog: FogOfWar = null
var _detours: Dictionary = {}
## Terrain id of a cell (set by the session); lets an arrow's line of flight be checked for mountains.
var terrain_at: Callable = Callable()

var projectiles: ProjectileSystem = null
var research: ResearchSystem = null
## Barracks recruit archers instead of spearmen while this is on.
var recruit_archers: bool = false
## Soldiers on a defence post stay there and shoot from it (see PostSystem).
var post_system: PostSystem = null
var archers: Dictionary = {}
## Melee kills per soldier id; veterans hit harder.
var soldier_kills: Dictionary = {}
const VETERAN_KILLS: int = 3
const ELITE_KILLS: int = 8
## Where new recruits and villagers gather, per building id (world position).
var rally_points: Dictionary = {}
var enemies: Dictionary = {}
## Seconds of simulated time (enemy groups wait at their staging points until a clock time).
## King of the Hill: raiders gather on this point instead of marching on the keep.
var hill: Vector2 = Vector2(INF, INF)
var clock: float = 0.0
var orders: Dictionary = {}
var _soldier_cooldowns: Dictionary = {}
var _villager_cooldowns: Dictionary = {}
var _enemy_cooldowns: Dictionary = {}
var _chase_destinations: Dictionary = {}
## Stances, posts, patrols and attack-moves of the player's soldiers.
var soldier_orders := SoldierOrders.new()
var _engaged: Dictionary = {}
var _internal_move: bool = false
var _route_clock: float = 0.0
var _return_clock: float = 0.0
## How far from its post a soldier chases, by stance.
const LEASH_DEFENSIVE: float = 260.0
const LEASH_AGGRESSIVE: float = 560.0
const ROUTE_ARRIVE: float = 64.0
const ROUTE_INTERVAL: float = 0.8
const POST_RETURN_DISTANCE: float = 48.0
var _camera_rotation: float = 0.0


func setup(
	population: PopulationManager,
	buildings: BuildingManager,
	resources: ResourceManager,
	workplaces: WorkplaceSystem,
	ids: IdGenerator,
	layer: Node2D,
	world_grid: GridManager
) -> void:
	population_manager = population
	building_manager = buildings
	resource_manager = resources
	workplace_system = workplaces
	id_generator = ids
	units_layer = layer
	grid = world_grid
	if not EventBus.destination_marked.is_connected(_on_destination_marked):
		EventBus.destination_marked.connect(_on_destination_marked)
	if not building_manager.building_removed.is_connected(clear_rally):
		building_manager.building_removed.connect(clear_rally)


# --- Soldiers --------------------------------------------------------------


func is_soldier(villager_id: int) -> bool:
	var data: VillagerData = population_manager.get_villager_data(villager_id)
	return data != null and data.profession_id == SOLDIER_PROFESSION


func get_soldier_ids() -> Array[int]:
	var result: Array[int] = []
	for id: Variant in population_manager.villagers.keys():
		var data: VillagerData = population_manager.villagers[id] as VillagerData
		if data != null and data.profession_id == SOLDIER_PROFESSION:
			result.append(int(id))
	return result


func get_barracks_count() -> int:
	var count: int = 0
	for instance: BuildingInstance in building_manager.get_all():
		if instance.definition_id == "barracks" and instance.is_complete():
			count += 1
	return count


## Which soldier each military building trains: barracks drill spearmen, archery ranges archers.
const TRAINERS: Dictionary = {"barracks": "spearman", "archery_range": "archer", "stable": "horseman", "siege_workshop": "ram"}
## Buildings that train a second unit besides the one in TRAINERS.
const ALSO_TRAINS: Dictionary = {"siege_workshop": ["catapult"], "barracks": ["swordsman"], "archery_range": ["crossbow"], "stable": ["scout"]}
## Trained grades of the basic troops: each fights like its base kind (spearman, archer, horseman) with its own cost,
## damage and speed, and needs a technology first ("" = none).
const VARIANTS: Dictionary = {
	"swordsman": {"base": "spearman", "costs": {"wood": 50, "iron": 8}, "damage": 1.3, "speed": 1.0, "tech": "steel_weapons", "seconds": 1.25},
	"crossbow": {"base": "archer", "costs": {"wood": 55, "iron": 8}, "damage": 1.4, "speed": 1.0, "tech": "archery", "seconds": 1.3},
	"scout": {"base": "horseman", "costs": {"wood": 35}, "damage": 0.8, "speed": 1.25, "tech": "", "seconds": 0.8},
}
## Soldier id -> variant kind, for the soldiers trained as one.
var grade: Dictionary = {}


static func base_kind(kind: String) -> String:
	return String((VARIANTS[kind] as Dictionary)["base"]) if VARIANTS.has(kind) else kind


## Why `kind` cannot be trained yet ("" when it can): the technology it needs.
func requirement_reason(kind: String) -> String:
	if not VARIANTS.has(kind):
		return ""
	var tech: String = String((VARIANTS[kind] as Dictionary)["tech"])
	if tech == "" or research == null or research.is_done(tech):
		return ""
	var info: Dictionary = research.get_tech(tech)
	return Tx.t("Needs the %s technology first.") % String(info.get("name", tech))
## Horsemen: dearer, quicker on the road and harder-hitting in melee, trained at the stable.
const HORSEMAN_COST: Dictionary = {"wood": 40}
const HORSEMAN_SPEED: float = 1.6
const HORSEMAN_DAMAGE: float = 1.5

## Siege engines the workshop builds, crewed by one soldier: they smash structures and are weak against people.
const SIEGE_COSTS: Dictionary = {"ram": {"wood": 60, "stone": 10}, "catapult": {"wood": 80, "stone": 30, "iron": 10}}
const SIEGE_SPEED: Dictionary = {"ram": 0.75, "catapult": 0.6}
const SIEGE_STRUCTURE_FACTOR: Dictionary = {"ram": 4.0, "catapult": 2.5}
const SIEGE_UNIT_FACTOR: Dictionary = {"ram": 0.3, "catapult": 0.6}
const SIEGE_COOLDOWN: Dictionary = {"ram": 2.5, "catapult": 4.0}
const CATAPULT_ENGAGE_RANGE: float = 310.0

## Soldiers who ride (trained at a stable).
var cavalry: Dictionary = {}
## Siege engines: soldier id -> "ram" or "catapult".
var siege: Dictionary = {}


static func trains_siege(definition_id: String) -> bool:
	return definition_id == "siege_workshop"


## True when this building can train `kind`.
static func can_train(definition_id: String, kind: String) -> bool:
	return String(TRAINERS.get(definition_id, "")) == kind or (ALSO_TRAINS.get(definition_id, []) as Array).has(kind)


## What kind of soldier this is: "archer", "horseman", "ram", "catapult" or "spearman" ("" for a civilian).
func unit_type_of(villager_id: int) -> String:
	if not is_soldier(villager_id):
		return ""
	if siege.has(villager_id):
		return String(siege[villager_id])
	if grade.has(villager_id):
		return String(grade[villager_id])
	if cavalry.has(villager_id):
		return "horseman"
	if archers.has(villager_id):
		return "archer"
	return "spearman"


static func unit_type_label(type_id: String) -> String:
	match type_id:
		"archer":
			return Tx.t("Archers")
		"horseman":
			return Tx.t("Horsemen")
		"ram":
			return Tx.t("Battering rams")
		"catapult":
			return Tx.t("Catapults")
		"spearman":
			return Tx.t("Spearmen")
	return type_id.capitalize()


func is_siege(villager_id: int) -> bool:
	return siege.has(villager_id) and is_soldier(villager_id)


static func trains_horsemen(definition_id: String) -> bool:
	return String(TRAINERS.get(definition_id, "")) == "horseman"


func is_cavalry(villager_id: int) -> bool:
	return cavalry.has(villager_id) and is_soldier(villager_id)


static func trains_archers(definition_id: String) -> bool:
	return String(TRAINERS.get(definition_id, "")) == "archer"


## Quarters for soldiers: every barracks and archery range houses SOLDIERS_PER_BARRACKS of them.
func get_soldier_capacity() -> int:
	var count: int = 0
	for instance: BuildingInstance in building_manager.get_all():
		if TRAINERS.has(instance.definition_id) and instance.is_complete():
			count += 1
	return count * SOLDIERS_PER_BARRACKS


## Turns a free villager into a soldier. Returns {"ok": bool, "reason": String}.
func train(barracks_id: int, villager_id: int) -> Dictionary:
	var barracks: BuildingInstance = building_manager.get_instance(barracks_id)
	if barracks == null or barracks.definition_id != "barracks" or not barracks.is_complete():
		return {"ok": false, "reason": Tx.t("A finished barracks is needed to train soldiers.")}
	var data: VillagerData = population_manager.get_villager_data(villager_id)
	if data == null:
		return {"ok": false, "reason": Tx.t("Villager not found.")}
	if data.profession_id == SOLDIER_PROFESSION:
		return {"ok": false, "reason": Tx.t("Already a soldier.")}
	if workplace_system != null and workplace_system.get_assignment(villager_id) >= 0:
		return {"ok": false, "reason": Tx.t("Villager has a workplace. Unassign first.")}
	if get_soldier_ids().size() >= get_soldier_capacity():
		return {"ok": false, "reason": Tx.t("Barracks are full. Build another barracks.")}
	var cost: int = int((ARCHER_COST if recruit_archers else TRAIN_COST)["wood"])
	if not resource_manager.debit("wood", cost, "train:%d" % villager_id):
		return {"ok": false, "reason": Tx.t("Training costs %d wood.") % cost}
	population_manager.cancel_tasks([villager_id])
	population_manager.assign_workplace(villager_id, -1, SOLDIER_PROFESSION)
	grade.erase(villager_id)
	if recruit_archers:
		archers[villager_id] = true
	else:
		archers.erase(villager_id)
		cavalry.erase(villager_id)
		siege.erase(villager_id)
	_refresh_node(villager_id)
	soldier_trained.emit(villager_id)
	send_to_rally(barracks_id, villager_id)
	return {"ok": true, "reason": ""}


## Garrison buildings (towers, gates, keep...) and anything that trains soldiers can have a rally point.
func can_rally(building_id: int) -> bool:
	var instance: BuildingInstance = building_manager.get_instance(building_id) if building_manager != null else null
	if instance == null or not instance.is_complete():
		return false
	var definition: BuildingDefinition = building_manager.get_definition(instance.definition_id)
	return definition != null and (definition.garrison_capacity > 0 or instance.definition_id in ["barracks", "archery_range", "siege_workshop", "keep", "stable", "town_hall", "dock", "shipyard"])


## The point is moved onto walkable ground so units can always get there.
func set_rally(building_id: int, world_position: Vector2) -> void:
	if navigation != null:
		world_position = navigation.get_nearest_walkable_world(world_position)
	rally_points[building_id] = world_position
	EventBus.destination_marked.emit(world_position, "rally", {})


## Where units leaving this building should go: its rally point, or null when none is set.
func rally_destination(building_id: int) -> Variant:
	return rally_points.get(building_id, null)


func clear_rally(building_id: int) -> void:
	rally_points.erase(building_id)


func has_rally(building_id: int) -> bool:
	return rally_points.has(building_id)


## Sends a freshly created person to the building's rally point, if one is set.
func send_to_rally(building_id: int, villager_id: int) -> void:
	if rally_points.has(building_id):
		population_manager.command_move([villager_id], rally_points[building_id])


## Total price of one soldier in wood (the housing slot is the other limit).
static func unit_cost(archer: bool) -> int:
	return int((ARCHER_COST if archer else TRAIN_COST)["wood"])


## Everything one unit of `kind` costs.
static func costs_of(kind: String) -> Dictionary:
	if SIEGE_COSTS.has(kind):
		return (SIEGE_COSTS[kind] as Dictionary).duplicate()
	if VARIANTS.has(kind):
		return ((VARIANTS[kind] as Dictionary)["costs"] as Dictionary).duplicate()
	return {"wood": cost_of(kind)}


static func cost_of(kind: String) -> int:
	if SIEGE_COSTS.has(kind):
		return int((SIEGE_COSTS[kind] as Dictionary)["wood"])
	if VARIANTS.has(kind):
		return int(((VARIANTS[kind] as Dictionary)["costs"] as Dictionary)["wood"])
	match kind:
		"archer":
			return int(ARCHER_COST["wood"])
		"horseman":
			return int(HORSEMAN_COST["wood"])
		_:
			return int(TRAIN_COST["wood"])


## Riders move faster; the speed is stored on the unit, so it is set again after a load.
func _apply_mount(villager_id: int) -> void:
	var node: Villager = population_manager.get_villager_node(villager_id)
	if node != null:
		var factor: float = HORSEMAN_SPEED if cavalry.has(villager_id) else 1.0
		if siege.has(villager_id):
			factor = float(SIEGE_SPEED[siege[villager_id]])
		if grade.has(villager_id):
			factor *= float((VARIANTS[grade[villager_id]] as Dictionary)["speed"])
		node.move_speed = node.config_move_speed * factor


## Trains a brand-new soldier at the barracks: no spare villager needed, but it
## takes a free housing slot and the unit's wood.
func train_new(barracks_id: int, archer: bool) -> Dictionary:
	var home: BuildingInstance = building_manager.get_instance(barracks_id)
	var kind: String = "archer" if archer else "spearman"
	if home != null and trains_horsemen(home.definition_id):
		kind = "horseman"
	return train_unit(barracks_id, kind)


## Trains a brand-new soldier of `kind` ("spearman", "archer" or "horseman") at its own building.
func train_unit(barracks_id: int, kind: String) -> Dictionary:
	var trained_kind: String = kind
	kind = base_kind(kind)
	var archer: bool = kind == "archer"
	var barracks: BuildingInstance = building_manager.get_instance(barracks_id)
	if barracks == null or not TRAINERS.has(barracks.definition_id) or not barracks.is_complete():
		return {"ok": false, "reason": Tx.t("A finished barracks, archery range or stable is needed to train soldiers.")}
	if not can_train(barracks.definition_id, trained_kind):
		return {"ok": false, "reason": Tx.t("Archers are trained at the archery range, spearmen at the barracks, horsemen at the stable, siege engines at the workshop.")}
	var needs: String = requirement_reason(trained_kind)
	if needs != "":
		return {"ok": false, "reason": needs}
	if get_soldier_ids().size() >= get_soldier_capacity():
		return {"ok": false, "reason": Tx.t("Barracks are full. Build another barracks.")}
	if population_manager.get_population_count() >= building_manager.get_total_housing_capacity():
		return {"ok": false, "reason": Tx.t("No free housing. Build more houses.")}
	var cost: int = cost_of(trained_kind)
	var all_costs: Dictionary = costs_of(trained_kind)
	if not resource_manager.can_afford(all_costs):
		return {"ok": false, "reason": Tx.t("Training costs %d wood.") % cost if all_costs.size() == 1 else Tx.t("Not enough resources to train this unit.")}
	var paid: Array = []
	for resource_id: Variant in all_costs.keys():
		if resource_manager.debit(String(resource_id), int(all_costs[resource_id]), "train_new:%d" % Time.get_ticks_usec()):
			paid.append(resource_id)
		else:
			for refund: Variant in paid:
				resource_manager.credit(String(refund), int(all_costs[refund]), "train_new_refund")
			return {"ok": false, "reason": Tx.t("Not enough resources for a siege engine.")}
	var definition: BuildingDefinition = building_manager.get_definition(barracks.definition_id)
	var footprint: Vector2i = barracks.get_footprint(definition)
	var door_cell: Vector2i = barracks.front_cell(footprint, 1)
	var spawn: Vector2 = grid.cell_to_world(door_cell)
	var id: int = population_manager.create_villager(barracks.id, spawn)
	if id <= 0:
		for refund_id: Variant in all_costs.keys():
			resource_manager.credit(String(refund_id), int(all_costs[refund_id]), "train_new_refund")
		return {"ok": false, "reason": Tx.t("Could not place the soldier.")}
	population_manager.assign_workplace(id, -1, SOLDIER_PROFESSION)
	if archer:
		archers[id] = true
	else:
		archers.erase(id)
		cavalry.erase(id)
		siege.erase(id)
	if kind == "horseman":
		cavalry[id] = true
	else:
		cavalry.erase(id)
		siege.erase(id)
	if SIEGE_COSTS.has(kind):
		siege[id] = kind
	else:
		siege.erase(id)
	if VARIANTS.has(trained_kind):
		grade[id] = trained_kind
	else:
		grade.erase(id)
	_apply_mount(id)
	_refresh_node(id)
	soldier_trained.emit(id)
	send_to_rally(barracks_id, id)
	return {"ok": true, "reason": "", "id": id}


## One-click recruiting: the nearest free villager becomes a soldier.
func train_from_idle(barracks_id: int, archer: bool) -> Dictionary:
	var idle: Array[int] = population_manager.get_idle_ids()
	if idle.is_empty():
		return {"ok": false, "reason": Tx.t("No idle villager to train. Free one up first.")}
	var previous: bool = recruit_archers
	recruit_archers = archer
	var result: Dictionary = train(barracks_id, idle[0])
	recruit_archers = previous
	return result


## Soldiers return to civilian life as woodcutters.
func is_archer(villager_id: int) -> bool:
	return archers.has(villager_id) and is_soldier(villager_id)


func release(villager_id: int) -> bool:
	if not is_soldier(villager_id):
		return false
	orders.erase(villager_id)
	archers.erase(villager_id)
	cavalry.erase(villager_id)
	siege.erase(villager_id)
	grade.erase(villager_id)
	var released: bool = population_manager.assign_workplace(villager_id, -1, CIVILIAN_PROFESSION)
	_refresh_node(villager_id)
	return released


func _refresh_node(villager_id: int) -> void:
	var node: Villager = population_manager.get_villager_node(villager_id)
	if node != null:
		node.queue_redraw()


func order_attack(villager_ids: Array, enemy_id: int) -> int:
	if not enemies.has(enemy_id):
		return 0
	var ordered: int = 0
	var too_far: int = 0
	var target: Raider = get_enemy(enemy_id)
	for value: Variant in villager_ids:
		var villager_id: int = int(value)
		if not is_soldier(villager_id):
			continue
		if is_archer(villager_id) and target != null:
			var archer_node: Villager = population_manager.get_villager_node(villager_id)
			if archer_node != null and archer_node.global_position.distance_to(target.position) > ARCHER_RANGE + (target.hit_radius() * 0.6 if target.is_structure() else 0.0):
				too_far += 1
		orders[villager_id] = enemy_id
		_chase_destinations.erase(villager_id)
		soldier_orders.leave_routes([villager_id])
		ordered += 1
	if ordered > 0:
		EventBus.destination_marked.emit(get_enemy(enemy_id).position, "attack", {"ids": villager_ids.duplicate(), "enemy": enemy_id})
	if too_far > 0:
		target_out_of_range.emit(too_far)
	return ordered


func clear_orders(villager_ids: Array) -> void:
	for value: Variant in villager_ids:
		orders.erase(int(value))
		_chase_destinations.erase(int(value))


# --- Enemies ---------------------------------------------------------------


## Attackers on the map; a rival fortress is not counted.
func get_enemy_count() -> int:
	var total: int = 0
	for raider: Variant in enemies.values():
		if raider != null and not (raider as Raider).is_structure() and not (raider as Raider).is_garrison():
			total += 1
	return total


## Removes an enemy without any kill signal (a fallen lord's base crumbles).
func discard_enemy(enemy_id: int) -> void:
	var raider: Raider = get_enemy(enemy_id)
	enemies.erase(enemy_id)
	_enemy_cooldowns.erase(enemy_id)
	_detours.erase(enemy_id)
	if raider != null and is_instance_valid(raider):
		raider.queue_free()


## A base building of a rival lord; kind is "r_<type>".
func spawn_structure(type: String, world_position: Vector2, forced_id: int = -1, health: float = -1.0) -> int:
	return spawn_raider(world_position, forced_id, health, "r_" + type)


func get_enemy(enemy_id: int) -> Raider:
	return enemies.get(enemy_id, null) as Raider


func get_enemy_at(world_position: Vector2, radius: float = 18.0) -> int:
	var best_id: int = -1
	var best_distance: float = radius
	for id: Variant in enemies.keys():
		var raider: Raider = enemies[id] as Raider
		if raider == null:
			continue
		var distance: float = raider.position.distance_to(world_position)
		if raider.hit_radius() > 0.0:
			distance = maxf(0.0, distance - raider.hit_radius())
		if distance <= best_distance:
			best_distance = distance
			best_id = int(id)
	return best_id


func spawn_raider(world_position: Vector2, forced_id: int = -1, health: float = -1.0, kind: String = "raider", role: String = "") -> int:
	if units_layer == null:
		return -1
	var raider := Raider.new()
	raider.id = forced_id if forced_id > 0 else id_generator.next_id()
	id_generator.observe(raider.id)
	raider.kind = kind
	if role != "" or kind == "raider" or kind == "raider_archer":
		raider.role = role if role != "" else UnitRoles.default_role(kind)
		raider.resolve = UnitRoles.resolve_of(raider.role)
	raider.home = world_position
	if kind == "peasant":
		raider.depot = world_position
	if kind == "defender":
		raider.self_modulate = Color("#9fb4d8")
	elif kind == "wall_archer":
		raider.self_modulate = Color("#b9d89f")
	var full: float = _full_health(kind)
	if raider.role != "":
		full = float(UnitRoles.stats(raider.role)["health"])
	raider.max_health = full
	raider.health = full if health <= 0.0 else minf(health, full)
	raider.name = "Raider_%d" % raider.id
	units_layer.add_child(raider)
	raider.position = _clamp_to_world(world_position)
	raider.set_camera_rotation(_camera_rotation)
	enemies[raider.id] = raider
	_apply_fog_to(raider)
	return raider.id


func _full_health(kind: String) -> float:
	if kind == "fort":
		return FORT_HEALTH
	if kind.begins_with("r_"):
		return Raider.structure_health(kind)
	match kind:
		"ram": return RAM_HEALTH
		"catapult": return CATAPULT_HEALTH
		"peasant": return PEASANT_HEALTH
		"caravan": return CARAVAN_HEALTH
		"defender": return DEFENDER_HEALTH
		"wall_archer": return WALL_ARCHER_HEALTH
		"wolf": return WOLF_HEALTH
		"raider_archer": return RAIDER_ARCHER_HEALTH
	return RAIDER_HEALTH


## A fighter of a given role (see UnitRoles) at `world_position`.
func spawn_role(world_position: Vector2, role: String) -> int:
	return spawn_raider(world_position, -1, -1.0, UnitRoles.kind_for(role), role)


## The rival lord's stationary fortress (an enemy with a lot of health).
func spawn_fort(world_position: Vector2) -> int:
	return spawn_raider(world_position, -1, -1.0, "fort")


## An attack force leaving `origin`, spread on a small ring. Returns the ids.
func spawn_raid_from(origin: Vector2, count: int, direction: float, archer_count: int = 0) -> Array[int]:
	var spawned: Array[int] = []
	for i: int in range(maxi(0, count)):
		var angle: float = direction + float(i) * 0.5
		var kind: String = "raider_archer" if i >= count - archer_count and count > 1 else "raider"
		var spawn_id: int = spawn_raider(origin + Vector2.from_angle(angle) * 90.0, -1, -1.0, kind)
		if spawn_id > 0:
			spawned.append(spawn_id)
	return spawned


## True when `point` is ground a unit can stand on (not water, mountain or trees).
func is_passable(point: Vector2) -> bool:
	return not _terrain_blocked(point)


func _apply_fog_to(raider: Raider) -> void:
	if fog == null or not fog.enabled:
		raider.visible = true
	elif raider.is_structure() or raider.kind == "fort":
		raider.visible = fog.is_explored_at(raider.position)
	else:
		raider.visible = fog.is_visible_at(raider.position)


func apply_fog() -> void:
	for value: Variant in enemies.values():
		var raider: Raider = value as Raider
		if raider != null:
			_apply_fog_to(raider)


## True when any trained soldier stands within `radius` of `point`.
func soldier_near(point: Vector2, radius: float) -> bool:
	for id: int in get_soldier_ids():
		var node: Villager = population_manager.get_villager_node(id)
		if node != null and node.global_position.distance_to(point) <= radius:
			return true
	return false


func get_keep_position() -> Vector2:
	return _get_keep_position()


## A pack of wolves arriving from one side of the map. Returns the ids created.
func spawn_wolves(count: int, direction: float) -> Array[int]:
	var spawned: Array[int] = []
	var centre: Vector2 = _get_keep_position()
	for i: int in range(maxi(0, count)):
		var angle: float = direction + float(i) * 0.25
		var spawn_id: int = spawn_raider(centre + Vector2.from_angle(angle) * RAID_DISTANCE, -1, -1.0, "wolf")
		if spawn_id > 0:
			spawned.append(spawn_id)
	if not spawned.is_empty() and get_enemy(spawned[0]) != null:
		enemies_spotted.emit("wolves", get_enemy(spawned[0]).position)
	return spawned


## Spawns a small band on a ring around the keep. Returns the ids created.
func spawn_raid(count: int, direction: float = NAN, archer_count: int = 0) -> Array[int]:
	var spawned: Array[int] = []
	var center: Vector2 = _get_keep_position()
	var base_angle: float = direction
	if is_nan(base_angle):
		base_angle = float(id_generator.get_next_id() % 8) * TAU / 8.0
	for i: int in range(maxi(0, count)):
		var angle: float = base_angle + float(i) * 0.35
		var kind: String = "raider_archer" if i >= count - archer_count and count > 1 else "raider"
		var spawn_id: int = spawn_raider(center + Vector2.from_angle(angle) * RAID_DISTANCE, -1, -1.0, kind)
		if spawn_id > 0:
			spawned.append(spawn_id)
	if not spawned.is_empty() and get_enemy(spawned[0]) != null:
		enemies_spotted.emit("raiders", get_enemy(spawned[0]).position)
	return spawned


func set_camera_rotation(radians: float) -> void:
	_camera_rotation = radians
	for id: Variant in enemies.keys():
		var raider: Raider = enemies[id] as Raider
		if raider != null:
			raider.set_camera_rotation(radians)


func clear() -> void:
	for id: Variant in enemies.keys():
		var raider: Raider = enemies[id] as Raider
		if raider != null and is_instance_valid(raider):
			raider.queue_free()
	enemies.clear()
	_keep_fallen = false
	_slide_time.clear()
	orders.clear()
	archers.clear()
	cavalry.clear()
	siege.clear()
	grade.clear()
	soldier_kills.clear()
	soldier_morale.clear()
	soldier_routed_until.clear()
	soldier_routs = 0
	rally_points.clear()
	_soldier_cooldowns.clear()
	_enemy_cooldowns.clear()
	_chase_destinations.clear()
	_resume_orders.clear()
	_detours.clear()
	soldier_orders.reset()
	_engaged.clear()


# --- Combat ----------------------------------------------------------------


func on_simulation_tick(step: float) -> void:
	if population_manager == null or step <= 0.0:
		return
	clock += step
	_tick_soldiers(step)
	_tick_routes(step)
	_tick_villager_defence(step)
	_tick_enemies(step)
	_check_close_alert()


func _check_close_alert() -> void:
	if enemies.is_empty():
		_close_alerted = false
		return
	if _close_alerted:
		return
	var keep: Vector2 = _get_keep_position()
	for id: Variant in enemies.keys():
		var raider: Raider = enemies[id] as Raider
		if raider != null and not raider.is_structure() and not raider.is_garrison() and raider.position.distance_to(keep) <= CLOSE_ALERT_DISTANCE:
			_close_alerted = true
			enemies_close.emit()
			return


func damage_enemy(enemy_id: int, amount: float, attacker_id: int = -1, attacker_class: String = "") -> void:
	var raider: Raider = get_enemy(enemy_id)
	if raider == null:
		return
	if raider.role != "":
		# The counter system: spears are good against horses, shields and armour blunt arrows.
		var hit_class: String = attacker_class
		if hit_class == "":
			hit_class = ("ranged" if is_archer(attacker_id) else "spear") if attacker_id >= 0 else "ranged"
		amount *= UnitRoles.taken_factor(raider.role, hit_class)
	# Towers (no attacker) and arrows glance off a battering ram's hide.
	raider.take_damage(amount * (RAM_RANGED_FACTOR if raider.kind == "ram" and attacker_id < 0 else 1.0))
	if raider.is_dead():
		if attacker_id >= 0:
			_credit_kill(attacker_id)
		kill_enemy(enemy_id)


## 0 = recruit, 1 = veteran, 2 = elite.
func rank_of(soldier_id: int) -> int:
	var kills: int = int(soldier_kills.get(soldier_id, 0))
	if kills >= ELITE_KILLS:
		return 2
	return 1 if kills >= VETERAN_KILLS else 0


func damage_multiplier_of(soldier_id: int) -> float:
	var grade_factor: float = float((VARIANTS[grade[soldier_id]] as Dictionary)["damage"]) if grade.has(soldier_id) else 1.0
	return [1.0, 1.25, 1.5][rank_of(soldier_id)] * weapon_bonus() * grade_factor


## Finished smithies forge better weapons: +10% damage each, up to two.
func weapon_bonus() -> float:
	return 1.0 + 0.1 * float(mini(building_manager.complete_count("smithy"), 2)) + 0.1 * float(mini(building_manager.complete_count("armory"), 2))


## Raiders wading through a finished moat move at 40% speed.
func moat_factor_at(world_position: Vector2) -> float:
	if building_manager == null or building_manager.complete_count("moat") == 0:
		return 1.0
	var cell: Vector2i = grid.world_to_cell(world_position)
	if not grid.is_inside(cell):
		return 1.0
	var occupant: BuildingInstance = building_manager.get_at_cell(cell)
	return MOAT_SLOW if occupant != null and occupant.definition_id == "moat" and occupant.is_complete() else 1.0


## Archery ranges train better shots: +12% arrow damage each, up to two.
func archery_bonus() -> float:
	return 1.0 + 0.12 * float(mini(building_manager.complete_count("archery_range"), 2))


func _credit_kill(soldier_id: int) -> void:
	var before: int = rank_of(soldier_id)
	soldier_kills[soldier_id] = int(soldier_kills.get(soldier_id, 0)) + 1
	var after: int = rank_of(soldier_id)
	if after > before:
		var data: VillagerData = population_manager.get_villager_data(soldier_id)
		var who: String = data.villager_name if data != null else "A soldier"
		EventBus.notify(Tx.t("%s is promoted to %s!") % [who, Tx.t("elite") if after == 2 else Tx.t("veteran")], GameEnums.NotificationKind.SUCCESS)


## Removes an enemy without a death (it walked home): no corpse, no kill event.
func dismiss_enemy(enemy_id: int) -> void:
	var raider: Raider = get_enemy(enemy_id)
	if raider == null:
		return
	enemies.erase(enemy_id)
	_enemy_cooldowns.erase(enemy_id)
	_detours.erase(enemy_id)
	if is_instance_valid(raider):
		raider.queue_free()


func kill_enemy(enemy_id: int) -> void:
	var raider: Raider = get_enemy(enemy_id)
	if raider == null:
		return
	last_death_position = raider.position
	last_death_structure = raider.is_structure()
	if not last_death_structure and (raider.kind == "raider" or raider.kind == "raider_archer"):
		_shake_morale(raider.position)
	if not last_death_structure:
		_leave_corpse(raider.position, Color("#7a2f2a"))
	enemies.erase(enemy_id)
	_enemy_cooldowns.erase(enemy_id)
	_detours.erase(enemy_id)
	for villager_id: Variant in orders.keys():
		if int(orders[villager_id]) == enemy_id:
			orders.erase(villager_id)
			var resume: int = int(_resume_orders.get(villager_id, -1))
			if resume >= 0 and enemies.has(resume):
				orders[villager_id] = resume
			_resume_orders.erase(villager_id)
	if is_instance_valid(raider):
		raider.queue_free()
	enemy_killed.emit(enemy_id)


## A comrade fell: everyone near him is shaken, less so if they are steady troops.
func _shake_morale(at: Vector2, amount: float = MORALE_DEATH_HIT) -> void:
	for key: Variant in enemies.keys():
		var other: Raider = enemies[key] as Raider
		if other == null or not (other.kind == "raider" or other.kind == "raider_archer"):
			continue
		if other.position.distance_to(at) <= MORALE_RADIUS:
			other.morale = maxf(0.0, other.morale - amount / maxf(0.3, other.resolve))


## Once a second: nerve returns slowly, but a unit surrounded by soldiers loses it; those under the
## line run for the edge of the map.
func _update_morale(step: float) -> void:
	_morale_clock += step
	if _morale_clock < 1.0:
		return
	var span: float = _morale_clock
	_morale_clock = 0.0
	_update_soldier_morale(span)
	var soldier_points: Array[Vector2] = []
	for id: int in get_soldier_ids():
		var node: Node2D = population_manager.get_villager_node(id)
		if node != null:
			soldier_points.append(node.global_position)
	for key: Variant in enemies.keys().duplicate():
		var unit: Raider = enemies[key] as Raider
		if unit == null or not (unit.kind == "raider" or unit.kind == "raider_archer"):
			continue
		if clock < unit.routed_until:
			continue
		if unit.routed_until > 0.0:
			# The scare is over: the unit rallies and comes back.
			unit.routed_until = 0.0
			unit.rout_goal = Vector2(INF, INF)
			unit.morale = RALLY_MORALE
		var foes: int = 0
		for point: Vector2 in soldier_points:
			if point.distance_to(unit.position) <= 220.0:
				foes += 1
		var friends: int = 0
		if foes > 0:
			for other_key: Variant in enemies.keys():
				var other: Raider = enemies[other_key] as Raider
				if other != null and (other.kind == "raider" or other.kind == "raider_archer") and other.position.distance_to(unit.position) <= 220.0:
					friends += 1
		if foes > 2 * friends + 1:
			unit.morale = maxf(0.0, unit.morale - OUTNUMBERED_HIT * span / maxf(0.3, unit.resolve))
		else:
			unit.morale = minf(1.0, unit.morale + MORALE_RECOVERY * span)
		if unit.morale <= ROUT_AT:
			_rout(unit)


func soldier_morale_of(villager_id: int) -> float:
	return float(soldier_morale.get(villager_id, 1.0))


func is_soldier_routed(villager_id: int) -> bool:
	return clock < float(soldier_routed_until.get(villager_id, 0.0))


## A soldier fell: friends nearby are shaken (less so at home).
func _shake_soldiers(at: Vector2) -> void:
	var keep: Vector2 = _get_keep_position()
	for id: int in get_soldier_ids():
		var node: Villager = population_manager.get_villager_node(id)
		if node == null or node.global_position.distance_to(at) > MORALE_RADIUS:
			continue
		var steady: float = 2.0 if node.global_position.distance_to(keep) <= HOME_GROUND else 1.0
		soldier_morale[id] = maxf(0.0, soldier_morale_of(id) - SOLDIER_DEATH_HIT / steady)


## Once a second: soldiers outnumbered by raiders, or badly hurt, lose heart; those under the line
## run for the keep, then rally. Soldiers standing guard on a post never break.
func _update_soldier_morale(span: float) -> void:
	var keep: Vector2 = _get_keep_position()
	var foes: Array[Vector2] = []
	for key: Variant in enemies.keys():
		var enemy: Raider = enemies[key] as Raider
		if enemy != null and (enemy.kind == "raider" or enemy.kind == "raider_archer" or enemy.kind == "wolf" or enemy.is_siege()):
			foes.append(enemy.position)
	var friends: Dictionary = {}
	for id: int in get_soldier_ids():
		var node: Villager = population_manager.get_villager_node(id)
		if node != null:
			friends[id] = node.global_position
	var routed_now: int = 0
	for id: int in friends.keys():
		if post_system != null and post_system.is_posted(id):
			continue
		if is_soldier_routed(id):
			continue
		var at: Vector2 = friends[id]
		var data: VillagerData = population_manager.get_villager_data(id)
		if float(soldier_routed_until.get(id, 0.0)) > 0.0:
			soldier_routed_until.erase(id)
			soldier_morale[id] = SOLDIER_RALLY
		var home: float = 2.0 if at.distance_to(keep) <= HOME_GROUND else 1.0
		var near_foes: int = 0
		for point: Vector2 in foes:
			if point.distance_to(at) <= 220.0:
				near_foes += 1
		var near_friends: int = 0
		for other: Vector2 in friends.values():
			if other.distance_to(at) <= 220.0:
				near_friends += 1
		var morale: float = soldier_morale_of(id)
		var drain: float = 0.0
		if near_foes > 2 * near_friends:
			drain += SOLDIER_OUTNUMBER_HIT
		if data != null and data.health < 30.0 and near_foes > 0:
			drain += SOLDIER_WOUND_HIT
		if drain > 0.0:
			morale = maxf(0.0, morale - drain * span / home)
		else:
			morale = minf(1.0, morale + MORALE_RECOVERY * 2.0 * span)
		soldier_morale[id] = morale
		if morale <= ROUT_AT:
			_rout_soldier(id, keep)
			routed_now += 1
	if routed_now > 0:
		EventBus.notify(Tx.t("Your soldiers are breaking and fleeing!"), GameEnums.NotificationKind.WARNING)


func _rout_soldier(id: int, keep: Vector2) -> void:
	soldier_routed_until[id] = clock + SOLDIER_ROUT_SECONDS
	orders.erase(id)
	_chase_destinations.erase(id)
	_resume_orders.erase(id)
	soldier_orders.leave_routes([id])
	_issue_move([id], keep + Vector2(0, 90))
	soldier_routs += 1
	var node: Villager = population_manager.get_villager_node(id)
	if node != null:
		unit_routed.emit(node.global_position)


func _rout(unit: Raider) -> void:
	var away: Vector2 = (unit.position - _get_keep_position())
	if away.length() < 1.0:
		away = Vector2.RIGHT
	unit.rout_goal = _clamp_to_world(unit.position + away.normalized() * 900.0)
	unit.routed_until = clock + ROUT_SECONDS
	unit.approach = Vector2(INF, INF)
	routs += 1
	unit_routed.emit(unit.position)


func damage_villager(villager_id: int, amount: float) -> void:
	var data: VillagerData = population_manager.get_villager_data(villager_id)
	if data == null:
		return
	if research != null and data.profession_id == SOLDIER_PROFESSION:
		amount *= 1.0 - clampf(research.bonus("soldier_armor"), 0.0, 0.7)
	data.health = clampf(data.health - maxf(0.0, amount), 0.0, 100.0)
	EventBus.villager_state_changed.emit(villager_id)
	if data.health <= 0.0:
		kill_villager(villager_id)


## A villager who dies of old age: same clean-up as a fallen one, no corpse and no loss tally.
func die_naturally(villager_id: int) -> void:
	if not population_manager.has_villager(villager_id):
		return
	soldier_orders.forget(villager_id)
	orders.erase(villager_id)
	archers.erase(villager_id)
	cavalry.erase(villager_id)
	siege.erase(villager_id)
	_soldier_cooldowns.erase(villager_id)
	_chase_destinations.erase(villager_id)
	if workplace_system != null:
		workplace_system.unassign(villager_id)
	population_manager.remove_villager(villager_id)


## True while `villager_killed` is being emitted for a unit the player removed on purpose.
var last_kill_by_order: bool = false


## The player removes one of their own units: the same clean-up and death as a fallen one, without
## counting it as a loss in battle.
func remove_by_order(villager_id: int) -> bool:
	if not population_manager.has_villager(villager_id):
		return false
	last_kill_by_order = true
	kill_villager(villager_id)
	last_kill_by_order = false
	return true


func kill_villager(villager_id: int) -> void:
	if not population_manager.has_villager(villager_id):
		return
	if is_soldier(villager_id):
		var down: Villager = population_manager.get_villager_node(villager_id)
		if down != null:
			_shake_soldiers(down.global_position)
	soldier_morale.erase(villager_id)
	soldier_routed_until.erase(villager_id)
	soldier_orders.forget(villager_id)
	orders.erase(villager_id)
	archers.erase(villager_id)
	cavalry.erase(villager_id)
	siege.erase(villager_id)
	_soldier_cooldowns.erase(villager_id)
	_chase_destinations.erase(villager_id)
	var fallen: Villager = population_manager.get_villager_node(villager_id)
	if fallen != null:
		last_death_position = fallen.global_position
		_leave_corpse(fallen.global_position, Color("#3f5f8a"))
	if workplace_system != null:
		workplace_system.unassign(villager_id)
	population_manager.remove_villager(villager_id)
	villager_killed.emit(villager_id)


func _tick_soldiers(step: float) -> void:
	_engaged.clear()
	_return_clock += step
	var may_return: bool = _return_clock >= 1.0
	if may_return:
		_return_clock = 0.0
	for villager_id: int in get_soldier_ids():
		var data: VillagerData = population_manager.get_villager_data(villager_id)
		var node: Villager = population_manager.get_villager_node(villager_id)
		if data == null or node == null:
			continue
		if post_system != null and post_system.is_posted(villager_id):
			continue
		if is_soldier_routed(villager_id):
			continue
		var archer: bool = is_archer(villager_id)
		var engine: String = String(siege.get(villager_id, ""))
		var reach: float = ARCHER_RANGE if archer else SOLDIER_RANGE
		var engage: float = ARCHER_ENGAGE_RANGE if archer else SOLDIER_ENGAGE_RANGE
		if engine == "catapult":
			reach = CATAPULT_RANGE
			engage = CATAPULT_ENGAGE_RANGE
		var cooldown: float = maxf(0.0, float(_soldier_cooldowns.get(villager_id, 0.0)) - step)
		_soldier_cooldowns[villager_id] = cooldown
		var stance: int = soldier_orders.stance_of(villager_id)
		var on_route: bool = soldier_orders.on_route(villager_id)
		if not soldier_orders.anchors.has(villager_id) and data.activity == GameEnums.Activity.IDLE:
			soldier_orders.anchors[villager_id] = node.global_position
		var post: Vector2 = soldier_orders.anchors.get(villager_id, node.global_position) as Vector2
		var target_id: int = int(orders.get(villager_id, -1))
		if target_id >= 0 and not enemies.has(target_id):
			orders.erase(villager_id)
			target_id = -1
		var chosen_by_player: bool = target_id >= 0
		if target_id < 0:
			# Anything in reach is fought according to the stance; a unit on a patrol or an
			# attack-move also reacts while it is walking.
			var walking_route: bool = on_route and data.activity == GameEnums.Activity.MOVING
			if data.activity != GameEnums.Activity.IDLE and not walking_route:
				continue
			if stance == SoldierOrders.PASSIVE:
				continue
			var sight: float = engage
			if stance == SoldierOrders.AGGRESSIVE:
				sight = engage * 1.6
			elif stance == SoldierOrders.STAND_GROUND or stance == SoldierOrders.HOLD:
				sight = reach
			target_id = _nearest_enemy(node.global_position, sight)
			if target_id < 0:
				if may_return and not on_route and data.activity == GameEnums.Activity.IDLE \
						and (stance == SoldierOrders.AGGRESSIVE or stance == SoldierOrders.DEFENSIVE) \
						and node.global_position.distance_to(post) > POST_RETURN_DISTANCE:
					_issue_move([villager_id], post)
				continue
			if not on_route and (stance == SoldierOrders.DEFENSIVE or stance == SoldierOrders.AGGRESSIVE):
				var leash: float = LEASH_AGGRESSIVE if stance == SoldierOrders.AGGRESSIVE else LEASH_DEFENSIVE
				var first: Raider = get_enemy(target_id)
				if first != null and first.position.distance_to(post) > leash:
					if may_return and data.activity == GameEnums.Activity.IDLE and node.global_position.distance_to(post) > POST_RETURN_DISTANCE:
						_issue_move([villager_id], post)
					continue
		var raider: Raider = get_enemy(target_id)
		if raider == null:
			continue
		_engaged[villager_id] = true
		var distance: float = node.global_position.distance_to(raider.position)
		if raider.kind == "fort":
			reach += FORT_REACH_BONUS  # the fortress is big: fight at its walls
		elif raider.is_structure():
			reach += raider.hit_radius() * 0.6
		if distance > reach and not raider.is_wall() and raider.is_structure():
			# A rival wall in the way: break through it, then go back to the target.
			var wall_id: int = _wall_in_the_way(node.global_position, distance)
			if wall_id >= 0:
				_resume_orders[villager_id] = target_id
				orders[villager_id] = wall_id
				_chase_destinations.erase(villager_id)
				continue
		var no_clear_shot: bool = archer and distance <= reach and shot_blocked(node.global_position, raider.position)
		if distance > reach or no_clear_shot:
			if not chosen_by_player and (stance == SoldierOrders.STAND_GROUND or stance == SoldierOrders.HOLD):
				continue  # holds the line: only what comes within reach is hit
			var last: Vector2 = _chase_destinations.get(villager_id, Vector2(INF, INF))
			if (
				data.activity != GameEnums.Activity.MOVING
				or not is_finite(last.x)
				or last.distance_to(raider.position) > CHASE_REPATH_DISTANCE
			):
				_chase_destinations[villager_id] = raider.position
				_issue_move([villager_id], raider.position)
			continue
		if data.activity == GameEnums.Activity.MOVING:
			population_manager.cancel_tasks([villager_id])
		_chase_destinations.erase(villager_id)
		if cooldown <= 0.0:
			attack_performed.emit("soldier", villager_id, raider.position)
			if engine != "":
				_soldier_cooldowns[villager_id] = float(SIEGE_COOLDOWN[engine])
				var hit: float = SOLDIER_DAMAGE * 1.5 * _research_bonus("melee_damage") * damage_multiplier_of(villager_id) * float(SIEGE_STRUCTURE_FACTOR[engine] if raider.is_structure() else SIEGE_UNIT_FACTOR[engine])
				if engine == "catapult" and projectiles != null:
					projectiles.fire(node.global_position, "enemy", target_id, hit, villager_id)
				else:
					damage_enemy(target_id, hit, villager_id)
			elif archer:
				_soldier_cooldowns[villager_id] = ARCHER_COOLDOWN
				if projectiles != null:
					projectiles.fire(node.global_position, "enemy", target_id, ARCHER_DAMAGE * _research_bonus("ranged_damage") * damage_multiplier_of(villager_id) * archery_bonus(), villager_id)
				else:
					damage_enemy(target_id, ARCHER_DAMAGE * _research_bonus("ranged_damage") * damage_multiplier_of(villager_id) * archery_bonus(), villager_id)
			else:
				_soldier_cooldowns[villager_id] = SOLDIER_COOLDOWN
				damage_enemy(target_id, SOLDIER_DAMAGE * _research_bonus("melee_damage") * damage_multiplier_of(villager_id) * (HORSEMAN_DAMAGE if cavalry.has(villager_id) else 1.0), villager_id)


## True when a mountain stands in the line of flight between two world positions. Only mountains block
## a shot (walls, trees and houses do not, so wall archers and towers fire as before), and the two cells
## at either end never block, so an archer on a slope can still hit what is right next to it.
func shot_blocked(from: Vector2, to: Vector2) -> bool:
	if not terrain_at.is_valid() or grid == null:
		return false
	var span: float = from.distance_to(to)
	var cell: float = float(grid.cell_size)
	if span <= cell * 3.0:
		return false
	var steps: int = int(span / (cell * 0.5))
	for i: int in range(1, steps):
		var here: Vector2 = from.lerp(to, float(i) / float(steps))
		if here.distance_to(from) < cell * 1.5 or here.distance_to(to) < cell * 1.5:
			continue
		if int(terrain_at.call(grid.world_to_cell(here))) == GameEnums.Terrain.MOUNTAIN:
			return true
	return false


## A move the soldiers decided on themselves (chasing, returning to post, following a route):
## it must not be mistaken for a player order that moves their post.
func _issue_move(ids: Array, destination: Vector2) -> void:
	_internal_move = true
	population_manager.command_move(ids, destination)
	_internal_move = false


## The player moved soldiers: the destination becomes their post and their routes end.
func _on_destination_marked(world_position: Vector2, kind: String, info: Dictionary) -> void:
	if _internal_move or kind != "move":
		return
	var ids: Array = info.get("ids", []) as Array
	var soldiers: Array = []
	for value: Variant in ids:
		if is_soldier(int(value)):
			soldiers.append(int(value))
	if soldiers.is_empty():
		return
	soldier_orders.leave_routes(soldiers)
	for id: Variant in soldiers:
		orders.erase(int(id))
		soldier_orders.anchors[int(id)] = world_position


# --- stances, patrols, attack-moves -------------------------------------------------


func set_stance(ids: Array, stance: int) -> void:
	var soldiers: Array = _soldiers_in(ids)
	soldier_orders.set_stance(soldiers, stance)
	if stance == SoldierOrders.HOLD:
		# Hold position: plant the feet where they stand and give up any route.
		soldier_orders.leave_routes(soldiers)
		population_manager.cancel_tasks(soldiers)
		for id: Variant in soldiers:
			var node: Villager = population_manager.get_villager_node(int(id))
			if node != null:
				soldier_orders.anchors[int(id)] = node.global_position
			orders.erase(int(id))


## Patrol between waypoints; the first point is where the patrol starts (units walk there first).
func order_patrol(ids: Array, points: Array[Vector2]) -> int:
	var soldiers: Array = _soldiers_in(ids)
	if soldiers.is_empty() or points.is_empty():
		return 0
	var route: Array[Vector2] = points.duplicate()
	if route.size() == 1:
		route.push_front(_centre_of(soldiers))
	for id: Variant in soldiers:
		orders.erase(int(id))
	var group: int = soldier_orders.start_route(SoldierOrders.PATROL, soldiers, route)
	_issue_move(soldiers, route[0])
	EventBus.destination_marked.emit(route[0], "patrol", {"ids": soldiers})
	return group


## Walk to a point, fighting whatever is met on the way, and stop there.
func order_attack_move(ids: Array, destination: Vector2) -> int:
	var soldiers: Array = _soldiers_in(ids)
	if soldiers.is_empty():
		return 0
	for id: Variant in soldiers:
		orders.erase(int(id))
	var group: int = soldier_orders.start_route(SoldierOrders.ATTACK_MOVE, soldiers, [destination] as Array[Vector2])
	_issue_move(soldiers, destination)
	EventBus.destination_marked.emit(destination, "attack_move", {"ids": soldiers})
	return group


func centre_of_ids(ids: Array) -> Vector2:
	return _centre_of(ids)


func stance_of(villager_id: int) -> int:
	return soldier_orders.stance_of(villager_id)


func cancel_routes(ids: Array) -> void:
	soldier_orders.leave_routes(_soldiers_in(ids))


func _soldiers_in(ids: Array) -> Array:
	var soldiers: Array = []
	for value: Variant in ids:
		if is_soldier(int(value)):
			soldiers.append(int(value))
	return soldiers


func _centre_of(ids: Array) -> Vector2:
	var total := Vector2.ZERO
	var count: int = 0
	for value: Variant in ids:
		var node: Villager = population_manager.get_villager_node(int(value))
		if node != null:
			total += node.global_position
			count += 1
	return total / float(maxi(1, count))


## Drives patrols and attack-moves: a group advances when most of it has arrived, units that
## finished a fight walk on, and nobody is dragged away from a fight.
func _tick_routes(step: float) -> void:
	_route_clock += step
	if _route_clock < ROUTE_INTERVAL:
		return
	_route_clock = 0.0
	for group: Variant in soldier_orders.routes.keys():
		var route: Dictionary = soldier_orders.routes[group]
		var alive: Array = []
		for value: Variant in route["ids"] as Array:
			if is_soldier(int(value)) and population_manager.get_villager_node(int(value)) != null:
				alive.append(int(value))
		if alive.is_empty():
			soldier_orders.leave_routes(route["ids"] as Array)
			continue
		route["ids"] = alive
		var points: Array = route["points"] as Array
		var target: Vector2 = points[int(route["index"])] as Vector2
		var arrived: int = 0
		for id: Variant in alive:
			if population_manager.get_villager_node(int(id)).global_position.distance_to(target) <= ROUTE_ARRIVE * maxf(1.0, sqrt(float(alive.size())) * 0.6):
				arrived += 1
		if arrived * 10 >= alive.size() * 6:
			if String(route["kind"]) == SoldierOrders.ATTACK_MOVE:
				for id: Variant in alive:
					soldier_orders.anchors[int(id)] = target
				soldier_orders.leave_routes(alive)
				continue
			route["index"] = (int(route["index"]) + 1) % points.size()
			target = points[int(route["index"])] as Vector2
			_issue_move(_free_of_combat(alive), target)
		else:
			var idle: Array = []
			for id: Variant in alive:
				var data: VillagerData = population_manager.get_villager_data(int(id))
				if data != null and data.activity == GameEnums.Activity.IDLE and not _engaged.has(int(id)) and not orders.has(int(id)):
					idle.append(int(id))
			if not idle.is_empty():
				_issue_move(idle, target)


func _free_of_combat(ids: Array) -> Array:
	var free: Array = []
	for id: Variant in ids:
		if not _engaged.has(int(id)):
			free.append(int(id))
	return free


## Damage multiplier from technologies (1.0 without research).
func _research_bonus(kind: String) -> float:
	return 1.0 + (research.bonus(kind) if research != null else 0.0)


func _tick_villager_defence(step: float) -> void:
	if enemies.is_empty():
		return
	for node: Villager in population_manager.get_all_nodes():
		var id: int = node.data.id
		if is_soldier(id):
			continue
		var cooldown: float = maxf(0.0, float(_villager_cooldowns.get(id, 0.0)) - step)
		_villager_cooldowns[id] = cooldown
		if cooldown > 0.0:
			continue
		var target_id: int = _nearest_enemy(node.global_position, VILLAGER_RANGE)
		if target_id < 0:
			continue
		var raider: Raider = get_enemy(target_id)
		if raider == null:
			continue
		_villager_cooldowns[id] = VILLAGER_COOLDOWN
		attack_performed.emit("villager", id, raider.position)
		damage_enemy(target_id, float(VILLAGER_WEAPON_DAMAGE.get(node.data.profession_id, VILLAGER_DEFAULT_DAMAGE)) * _research_bonus("melee_damage"), -1, "infantry")


func _tick_enemies(step: float) -> void:
	if enemies.is_empty():
		return
	var keep_position: Vector2 = _get_keep_position()
	_outlying_age += step
	_economy_age += step
	_update_morale(step)
	for enemy_id: int in enemies.keys():
		var raider: Raider = get_enemy(enemy_id)
		if raider == null:
			continue
		if raider.kind == "fort":
			_tick_fort(enemy_id, raider, step, FORT_RANGE, FORT_DAMAGE)
			continue
		if raider.kind == "r_tower":
			if raider.build_progress >= 1.0:
				_tick_fort(enemy_id, raider, step, TOWER_RANGE * raider.power, TOWER_DAMAGE * raider.power)
			continue
		if raider.is_siege():
			_tick_siege(enemy_id, raider, step)
			continue
		if raider.kind == "peasant":
			_tick_peasant(raider, step)
			continue
		if raider.kind == "caravan":
			_tick_caravan(enemy_id, raider, step)
			continue
		if raider.is_garrison():
			_tick_garrison(enemy_id, raider, step)
			continue
		if not raider.strike_ids.is_empty():
			_tick_strike(enemy_id, raider, step)
			continue
		if is_finite(raider.scout_goal.x):
			_walk_toward(raider, raider.scout_goal, RAIDER_SPEED * SCOUT_SPEED_FACTOR, step)
			continue
		if raider.is_structure():
			continue
		if clock < raider.routed_until:
			# Running for the edge of the map; one that gets there deserts.
			_walk_toward(raider, raider.rout_goal, RAIDER_SPEED * 1.3, step)
			if raider.position.distance_to(raider.rout_goal) < 40.0:
				dismiss_enemy(enemy_id)
			continue
		var wolf: bool = raider.kind == "wolf"
		var role: String = raider.role if raider.role != "" else UnitRoles.default_role(raider.kind)
		var role_stats: Dictionary = UnitRoles.stats(role)
		var shooter: bool = raider.kind == "raider_archer"
		var attack_range: float = WOLF_RANGE if wolf else float(role_stats["range"])
		var attack_cooldown: float = WOLF_COOLDOWN if wolf else float(role_stats["cooldown"])
		var attack_damage: float = WOLF_DAMAGE if wolf else float(role_stats["damage"])
		var speed: float = (WOLF_SPEED if wolf else float(role_stats["speed"])) * moat_factor_at(raider.position)
		var cooldown: float = maxf(0.0, float(_enemy_cooldowns.get(enemy_id, 0.0)) - step)
		_enemy_cooldowns[enemy_id] = cooldown
		var aggro: float = WOLF_AGGRO_RANGE if wolf else RAIDER_AGGRO_RANGE * (2.2 if raider.focus == "workers" else 1.0)
		var victim_id: int = _nearest_villager(raider.position, aggro)
		if is_finite(raider.approach.x) and not wolf:
			# Marching to a staging or flanking point: a unit that meets someone fights; the rest
			# walk to the point and wait there until the group moves out together.
			if victim_id >= 0 and raider.position.distance_to(population_manager.get_villager_node(victim_id).global_position) <= RAIDER_AGGRO_RANGE:
				raider.approach = Vector2(INF, INF)
			else:
				if raider.position.distance_to(raider.approach) > 70.0:
					_walk_toward(raider, raider.approach, speed, step)
				elif clock >= raider.hold_until:
					raider.approach = Vector2(INF, INF)
				continue
		var holding: bool = is_finite(hill.x) and not wolf and (raider.kind == "raider" or raider.kind == "raider_archer")
		var goal: Vector2 = hill if holding else keep_position
		if victim_id >= 0:
			goal = population_manager.get_villager_node(victim_id).global_position
		# With nobody to fight, raiders burn the outlying farms and woodcutters they pass; raiders sent
		# after the economy go for the nearest farm, store or workshop wherever it is.
		var target_farm: BuildingInstance = null
		if victim_id < 0 and not wolf:
			target_farm = _economy_target(raider.position) if raider.focus == "economy" else _outlying_target(raider.position)
			if target_farm != null:
				goal = _building_centre(target_farm)
				if raider.position.distance_to(goal) <= OUTLYING_REACH:
					if cooldown <= 0.0:
						_enemy_cooldowns[enemy_id] = RAIDER_COOLDOWN
						attack_performed.emit("raider", enemy_id, goal)
						damage_building(target_farm.id, SIEGE_DAMAGE * maxf(1.0, attack_damage / RAIDER_DAMAGE * 0.6))
					continue
		if shooter and victim_id < 0 and projectiles != null:
			# Archers never walk up to the walls: they stop at bow range and shoot whatever
			# stands in reach (towers and walls first, then anything else, then the keep).
			var mark: BuildingInstance = _shooter_mark(raider.position, attack_range)
			if mark != null:
				var mark_centre: Vector2 = _building_centre(mark)
				var mark_distance: float = raider.position.distance_to(mark_centre)
				if mark_distance <= attack_range:
					if cooldown <= 0.0:
						_enemy_cooldowns[enemy_id] = attack_cooldown
						attack_performed.emit("raider", enemy_id, mark_centre)
						projectiles.fire(raider.position, "building", mark.id, RAIDER_ARCHER_BUILDING_DAMAGE * attack_damage / RAIDER_ARCHER_DAMAGE)
					continue
		var to_goal: Vector2 = goal - raider.position
		if victim_id >= 0 and to_goal.length() <= attack_range:
			if cooldown <= 0.0:
				_enemy_cooldowns[enemy_id] = attack_cooldown
				attack_performed.emit("raider", enemy_id, goal)
				var hit: float = attack_damage * UnitRoles.attack_factor(role, _victim_class(victim_id))
				if shooter and projectiles != null:
					projectiles.fire(raider.position, "villager", victim_id, hit)
				else:
					damage_villager(victim_id, hit)
			continue
		if holding and victim_id < 0 and target_farm == null and to_goal.length() <= 100.0:
			continue  # holding the hill
		if to_goal.length() > attack_range:
			var advance: Vector2 = to_goal.normalized() * speed * step
			var blocker: BuildingInstance = _blocker_on_route(raider.position, advance)
			if blocker == null:
				_slide_time.erase(enemy_id)
				_walk_toward(raider, goal, speed, step)
			else:
				# Walls, towers and gates stop raiders until they are broken down.
				var slide: Vector2 = _slide_around(raider.position, advance)
				var sliding: float = float(_slide_time.get(enemy_id, 0.0)) + step
				_slide_time[enemy_id] = sliding
				if slide != Vector2.ZERO and (sliding < SLIDE_PATIENCE or wolf):
					raider.position = _clamp_to_world(raider.position + slide)
				elif cooldown <= 0.0 and not wolf:
					_enemy_cooldowns[enemy_id] = RAIDER_COOLDOWN
					attack_performed.emit("raider", enemy_id, grid.cell_to_world(blocker.origin))
					damage_building(blocker.id, SIEGE_DAMAGE)
		elif victim_id < 0 and target_farm == null and cooldown <= 0.0 and not wolf:
			# Nobody stopped them: they loot the stores at the keep.
			_enemy_cooldowns[enemy_id] = RAIDER_COOLDOWN * 2.0
			_pillage()
			_assault_keep()


const STRIKE_DAMAGE: float = 12.0
const STRIKE_REACH: float = 40.0
const SCOUT_SPEED_FACTOR: float = 1.4
const CARAVAN_HEALTH: float = 50.0
const CARAVAN_SPEED: float = 42.0
## Defenders turn out against border raiders this far away, and chase them this far from their post.
const INTRUDER_AGGRO: float = 380.0
const INTRUDER_LEASH: float = 560.0
## Garrison units this close to a raider's home fort are its comrades.
const BORDER_FRIEND_RADIUS: float = 900.0


## A border raider of one lord burning another lord's outlying farms and woodcutters.
## It goes home (vanishes) once the targets are gone.
func _tick_strike(enemy_id: int, raider: Raider, step: float) -> void:
	var alive: Array[int] = []
	var best: Raider = null
	var best_distance: float = INF
	for id: int in raider.strike_ids:
		var target: Raider = get_enemy(id)
		if target == null:
			continue
		alive.append(id)
		var distance: float = target.position.distance_to(raider.position)
		if distance < best_distance:
			best_distance = distance
			best = target
	raider.strike_ids = alive
	if best == null:
		discard_enemy(enemy_id)
		return
	var cooldown: float = maxf(0.0, float(_enemy_cooldowns.get(enemy_id, 0.0)) - step)
	_enemy_cooldowns[enemy_id] = cooldown
	if best_distance > STRIKE_REACH:
		_walk_toward(raider, best.position, RAIDER_SPEED, step)
		return
	if cooldown <= 0.0:
		_enemy_cooldowns[enemy_id] = RAIDER_COOLDOWN
		attack_performed.emit("raider", enemy_id, best.position)
		damage_enemy(best.id, STRIKE_DAMAGE)


const OUTLYING_BUILDINGS: Array[String] = ["farm", "woodcutter"]
## A farm or woodcutter this far from the keep counts as outside the settlement.
const OUTLYING_FROM_KEEP: float = 280.0
const OUTLYING_AGGRO: float = 380.0
const OUTLYING_REACH: float = 46.0
var _outlying_cache: Array[BuildingInstance] = []
var _outlying_age: float = 99.0  ## sim seconds since the list was built


func _building_centre(instance: BuildingInstance) -> Vector2:
	var definition: BuildingDefinition = building_manager.get_definition(instance.definition_id)
	var footprint: Vector2i = instance.get_footprint(definition) if definition != null else Vector2i.ONE
	return grid.cell_to_world(instance.origin) + Vector2(footprint) * float(grid.cell_size) * 0.5


## Finished farms and woodcutters outside the settlement, refreshed about once a second.
func outlying_buildings() -> Array[BuildingInstance]:
	if _outlying_age < 1.0:
		return _outlying_cache
	_outlying_age = 0.0
	_outlying_cache = []
	var keep: Vector2 = _get_keep_position()
	for instance: BuildingInstance in building_manager.get_all():
		if OUTLYING_BUILDINGS.has(instance.definition_id) and instance.is_complete() and _building_centre(instance).distance_to(keep) > OUTLYING_FROM_KEEP:
			_outlying_cache.append(instance)
	return _outlying_cache


## The nearest outlying farm or woodcutter within reach of `origin`, or null.
func _outlying_target(origin: Vector2) -> BuildingInstance:
	var best: BuildingInstance = null
	var best_distance: float = OUTLYING_AGGRO
	for instance: BuildingInstance in outlying_buildings():
		if building_manager.get_instance(instance.id) == null:
			continue
		var distance: float = _building_centre(instance).distance_to(origin)
		if distance < best_distance:
			best_distance = distance
			best = instance
	return best


## What a villager counts as in the counter system: archer, spear (any other soldier) or civilian.
func _victim_class(villager_id: int) -> String:
	if not is_soldier(villager_id):
		return "civilian"
	return "ranged" if is_archer(villager_id) else "spear"


var _economy_cache: Array[BuildingInstance] = []
var _economy_age: float = 99.0


## Finished farms, stores and workshops anywhere (refreshed about once a second).
func economy_buildings() -> Array[BuildingInstance]:
	if _economy_age < 1.0:
		return _economy_cache
	_economy_age = 0.0
	_economy_cache = []
	for instance: BuildingInstance in building_manager.get_all():
		if instance.is_complete() and DefenceMap.ECONOMY.has(instance.definition_id):
			_economy_cache.append(instance)
	return _economy_cache


## The nearest economic building to `origin` (the whole map), or null.
func _economy_target(origin: Vector2) -> BuildingInstance:
	var best: BuildingInstance = null
	var best_distance: float = INF
	for instance: BuildingInstance in economy_buildings():
		if building_manager.get_instance(instance.id) == null:
			continue
		var distance: float = _building_centre(instance).distance_to(origin)
		if distance < best_distance:
			best_distance = distance
			best = instance
	return best


## Position of the nearest player soldier within `radius`, or Vector2.INF.
func _nearest_soldier_position(origin: Vector2, radius: float) -> Vector2:
	var best := Vector2(INF, INF)
	var best_distance: float = radius
	for id: int in get_soldier_ids():
		var node: Villager = population_manager.get_villager_node(id)
		if node == null:
			continue
		var distance: float = node.global_position.distance_to(origin)
		if distance <= best_distance:
			best_distance = distance
			best = node.global_position
	return best


## A trade caravan walks to its destination (`home`), then reports and leaves the map.
func _tick_caravan(enemy_id: int, unit: Raider, step: float) -> void:
	unit.carrying = true
	if unit.position.distance_to(unit.home) > 36.0:
		_walk_toward(unit, unit.home, CARAVAN_SPEED, step)
		return
	caravan_arrived.emit(enemy_id)
	discard_enemy(enemy_id)


## Rival peasants walk to their job site, work for a few seconds and carry the
## goods home to the fortress: builders stay at their site.
func _tick_peasant(unit: Raider, step: float) -> void:
	var soldier: Vector2 = _nearest_soldier_position(unit.position, PEASANT_FLEE_RANGE)
	# Another lord's border raiders scare peasants just like the player's soldiers do.
	var intruder: Raider = _nearest_intruder(unit, PEASANT_FLEE_RANGE)
	if intruder != null and (not is_finite(soldier.x) or intruder.position.distance_to(unit.position) < soldier.distance_to(unit.position)):
		soldier = intruder.position
	if is_finite(soldier.x):
		unit.fear = PEASANT_FLEE_SECONDS
	if unit.fear > 0.0:
		unit.fear = maxf(0.0, unit.fear - step)
		unit.working = false
		# Run for the fortress; when the soldier stands in the way, run directly away.
		var refuge: Vector2 = unit.depot
		if is_finite(soldier.x) and soldier.distance_to(refuge) < unit.position.distance_to(refuge):
			refuge = unit.position + (unit.position - soldier).normalized() * 160.0
		if unit.position.distance_to(refuge) > 20.0:
			_walk_toward(unit, refuge, PEASANT_SPEED * PEASANT_RUN_FACTOR, step)
		return
	var target: Vector2 = unit.depot if unit.carrying else unit.home
	var close: float = 26.0
	if unit.position.distance_to(target) > close:
		unit.working = false
		if _cross_palisade(unit, target, step):
			return
		_walk_toward(unit, target, PEASANT_SPEED, step)
		return
	if unit.job == "idle":
		unit.working = false
		return
	if unit.job == "repair":
		var damaged: Raider = get_enemy(unit.repair_target)
		if damaged == null or damaged.health >= damaged.max_health:
			unit.job = "idle"
			unit.working = false
			return
		unit.working = true
		damaged.health = minf(damaged.max_health, damaged.health + PEASANT_REPAIR_RATE * step)
		damaged.queue_redraw()
		return
	unit.working = not unit.carrying
	unit.work_timer += step
	if unit.work_timer < PEASANT_WORK_SECONDS and not unit.carrying:
		return
	unit.work_timer = 0.0
	if unit.job == "build" or unit.job == "rebuild":
		return
	unit.carrying = not unit.carrying
	unit.queue_redraw()


const PALISADE_HALF: float = 320.0


## Peasants on one side of the palisade bound for the other go through the gate:
## walk to the near side, then step straight across. True while handled here.
func _cross_palisade(unit: Raider, goal: Vector2, step: float, speed: float = PEASANT_SPEED) -> bool:
	if not is_finite(unit.gate_inner.x) or not is_finite(unit.wall_centre.x):
		return false
	var here_out: bool = _outside_palisade(unit.position, unit.wall_centre)
	if here_out == _outside_palisade(goal, unit.wall_centre):
		return false
	var near: Vector2 = unit.gate_outer if here_out else unit.gate_inner
	var far: Vector2 = unit.gate_inner if here_out else unit.gate_outer
	# On the gate line already: keep going. Otherwise walk up to the near side first.
	var on_line: Vector2 = Geometry2D.get_closest_point_to_segment(unit.position, near, far)
	if unit.position.distance_to(on_line) > 10.0:
		_walk_toward(unit, near, speed, step)
		return true
	unit.position = unit.position.move_toward(far, speed * step)
	return true


func _outside_palisade(point: Vector2, centre: Vector2) -> bool:
	var offset: Vector2 = point - centre
	return maxf(absf(offset.x), absf(offset.y)) > PALISADE_HALF


## True when the cell under `point` is terrain nobody can walk on (water, mountain,
## trees...), not a building (buildings are handled by the siege logic).
func _terrain_blocked(point: Vector2) -> bool:
	if navigation == null or grid == null:
		return false
	var cell: Vector2i = grid.world_to_cell(point)
	if not grid.is_inside(cell):
		return false
	return not grid.is_occupied(cell) and navigation.astar.is_point_solid(cell)


## One step toward `goal`. Walks straight, but when water or other terrain is in
## the way follows an A* path around it (and through fords) instead of wading in.
func _walk_toward(unit: Raider, goal: Vector2, speed: float, step: float) -> void:
	var direction: Vector2 = goal - unit.position
	if direction.length() < 0.5:
		return
	var move: Vector2 = direction.normalized() * minf(speed * step, direction.length())
	var detour: Dictionary = _detours.get(unit.id, {})
	if detour.is_empty():
		if not _terrain_blocked(unit.position + move.normalized() * 14.0 + move):
			unit.position = _clamp_to_world(unit.position + move)
			return
		detour = {"path": PackedVector2Array(), "index": 1, "age": 99.0, "goal": goal}
	var age: float = float(detour["age"]) + step
	var path: PackedVector2Array = detour["path"]
	if path.is_empty() and age < 2.0:
		detour["age"] = age
		_detours[unit.id] = detour
		return
	if path.is_empty() or age > 4.0 or (detour["goal"] as Vector2).distance_to(goal) > 100.0:
		if not navigation.can_request_path():
			_detours[unit.id] = detour
			return
		path = navigation.find_path(unit.position, goal)
		age = 0.0
		detour = {"path": path, "index": 1, "age": 0.0, "goal": goal}
		if path.is_empty():
			# No way round (an island, a walled-in site): wait and look again soon.
			_detours[unit.id] = detour
			return
	detour["age"] = age
	var index: int = int(detour["index"])
	while index < path.size() and unit.position.distance_to(path[index]) < 6.0:
		index += 1
	if index >= path.size():
		_detours.erase(unit.id)
		return
	detour["index"] = index
	_detours[unit.id] = detour
	var way: Vector2 = path[index] - unit.position
	unit.position = _clamp_to_world(unit.position + way.normalized() * minf(speed * step, way.length()))


## Rival defenders guard their post and fight whoever comes near; wall
## archers stay on the wall and shoot anyone in bow range.
func _tick_garrison(enemy_id: int, unit: Raider, step: float) -> void:
	var cooldown: float = maxf(0.0, float(_enemy_cooldowns.get(enemy_id, 0.0)) - step)
	_enemy_cooldowns[enemy_id] = cooldown
	var archer: bool = unit.kind == "wall_archer"
	var sallying: bool = unit.sally > 0.0
	unit.sally = maxf(0.0, unit.sally - step)
	var aggro: float = WALL_ARCHER_RANGE if archer else (SALLY_AGGRO if sallying else DEFENDER_AGGRO)
	var victim_id: int = _nearest_villager(unit.position, aggro)
	var victim: Villager = population_manager.get_villager_node(victim_id) if victim_id >= 0 else null
	if victim != null and not archer and victim.global_position.distance_to(unit.home) > (SALLY_LEASH if sallying else DEFENDER_LEASH):
		victim = null
	# Border raiders of another lord come first when they are nearer than the player's men.
	var intruder: Raider = _nearest_intruder(unit, maxf(aggro, INTRUDER_AGGRO))
	if intruder != null and not archer and intruder.position.distance_to(unit.home) > INTRUDER_LEASH:
		intruder = null
	if intruder != null and (victim == null or intruder.position.distance_to(unit.position) < victim.global_position.distance_to(unit.position)):
		var to_intruder: Vector2 = intruder.position - unit.position
		if archer or to_intruder.length() <= DEFENDER_RANGE:
			if cooldown <= 0.0:
				_enemy_cooldowns[enemy_id] = WALL_ARCHER_COOLDOWN if archer else DEFENDER_COOLDOWN
				attack_performed.emit("raider", enemy_id, intruder.position)
				damage_enemy(intruder.id, WALL_ARCHER_DAMAGE if archer else DEFENDER_DAMAGE)
		elif not _cross_palisade(unit, intruder.position, step, DEFENDER_SPEED):
			_walk_toward(unit, intruder.position, DEFENDER_SPEED, step)
		return
	if victim == null:
		if not archer and unit.position.distance_to(unit.home) > 6.0 and not _cross_palisade(unit, unit.home, step, DEFENDER_SPEED):
			_walk_toward(unit, unit.home, DEFENDER_SPEED, step)
		return
	var to_victim: Vector2 = victim.global_position - unit.position
	if archer or to_victim.length() <= DEFENDER_RANGE:
		if cooldown <= 0.0:
			_enemy_cooldowns[enemy_id] = WALL_ARCHER_COOLDOWN if archer else DEFENDER_COOLDOWN
			attack_performed.emit("raider", enemy_id, victim.global_position)
			if archer and projectiles != null:
				projectiles.fire(unit.position, "villager", victim_id, WALL_ARCHER_DAMAGE)
			else:
				damage_villager(victim_id, WALL_ARCHER_DAMAGE if archer else DEFENDER_DAMAGE)
		return
	_walk_toward(unit, victim.global_position, DEFENDER_SPEED, step)


## The nearest border raider within `radius` that was sent by a different lord than
## the garrison unit serves (its home is far from where the raider set out).
func _nearest_intruder(unit: Raider, radius: float) -> Raider:
	var best: Raider = null
	var best_distance: float = radius
	for other: Variant in enemies.values():
		var raider: Raider = other as Raider
		if raider == null or raider.strike_ids.is_empty():
			continue
		if unit.home.distance_to(raider.strike_from) < BORDER_FRIEND_RADIUS:
			continue
		var distance: float = raider.position.distance_to(unit.position)
		if distance < best_distance:
			best_distance = distance
			best = raider
	return best


## Rams and catapults roll on the nearest building and batter it. A ram has to
## touch its target; a catapult stops at long range and lobs stones.
func _tick_siege(enemy_id: int, unit: Raider, step: float) -> void:
	var cooldown: float = maxf(0.0, float(_enemy_cooldowns.get(enemy_id, 0.0)) - step)
	_enemy_cooldowns[enemy_id] = cooldown
	var target: BuildingInstance = _nearest_building(unit.position)
	var goal: Vector2 = grid.cell_to_world(target.origin) if target != null else _get_keep_position()
	var catapult: bool = unit.kind == "catapult"
	var reach: float = CATAPULT_RANGE if catapult else RAM_RANGE
	var to_goal: Vector2 = goal - unit.position
	var half_size: float = 0.0
	if target != null:
		var definition: BuildingDefinition = building_manager.get_definition(target.definition_id)
		if definition != null:
			var footprint: Vector2i = target.get_footprint(definition)
			half_size = float(maxi(footprint.x, footprint.y)) * grid.cell_size * 0.5
	if target != null and to_goal.length() <= reach + half_size:
		if cooldown <= 0.0:
			_enemy_cooldowns[enemy_id] = CATAPULT_COOLDOWN if catapult else RAM_COOLDOWN
			attack_performed.emit(unit.kind, enemy_id, goal)
			damage_building(target.id, CATAPULT_DAMAGE if catapult else RAM_DAMAGE)
		return
	var advance: Vector2 = to_goal.normalized() * (CATAPULT_SPEED if catapult else RAM_SPEED) * step
	var blocker: BuildingInstance = _blocker_on_route(unit.position, advance)
	if blocker == null:
		_walk_toward(unit, goal, CATAPULT_SPEED if catapult else RAM_SPEED, step)
	elif cooldown <= 0.0:
		_enemy_cooldowns[enemy_id] = RAM_COOLDOWN
		attack_performed.emit(unit.kind, enemy_id, grid.cell_to_world(blocker.origin))
		damage_building(blocker.id, RAM_DAMAGE)


func _nearest_building(from: Vector2) -> BuildingInstance:
	var best: BuildingInstance = null
	var best_distance: float = INF
	for instance: BuildingInstance in building_manager.get_all():
		var distance: float = grid.cell_to_world(instance.origin).distance_to(from)
		if distance < best_distance:
			best_distance = distance
			best = instance
	return best


## The defensive building in the way of a raider's next step, or null.
func _blocker_on_route(from: Vector2, advance: Vector2) -> BuildingInstance:
	return building_manager.is_blocking_at(grid.world_to_cell(from + advance.normalized() * 10.0 + advance))


## A sideways step along the wall when only one axis is blocked.
func _slide_around(from: Vector2, advance: Vector2) -> Vector2:
	for candidate: Vector2 in [Vector2(advance.x, 0.0), Vector2(0.0, advance.y)]:
		if candidate.length() < 0.01:
			continue
		if building_manager.is_blocking_at(grid.world_to_cell(from + candidate.normalized() * 10.0 + candidate)) == null:
			return candidate
	return Vector2.ZERO


func damage_building(building_id: int, amount: float) -> void:
	var instance: BuildingInstance = building_manager.get_instance(building_id)
	if instance == null:
		return
	instance.health = maxf(0.0, instance.health - maxf(0.0, amount))
	if instance.health > 0.0:
		var now: int = Time.get_ticks_msec()
		if amount > 0.0 and now - _last_attack_alert > 20000:
			_last_attack_alert = now
			var hit: BuildingDefinition = building_manager.get_definition(instance.definition_id)
			EventBus.notify(Tx.t("%s is under attack!") % (Tx.building(hit.id, hit.display_name) if hit != null else instance.definition_id), GameEnums.NotificationKind.WARNING)
		return
	var definition: BuildingDefinition = building_manager.get_definition(instance.definition_id)
	var label: String = Tx.building(definition.id, definition.display_name) if definition != null else instance.definition_id
	building_manager.remove_building(building_id)
	building_breached.emit(building_id)
	EventBus.notify(Tx.t("%s destroyed by raiders!") % label, GameEnums.NotificationKind.ERROR)


func _leave_corpse(world_position: Vector2, tint: Color) -> void:
	if units_layer == null:
		return
	var corpse := CorpseMarker.new()
	corpse.tint = tint
	units_layer.add_child(corpse)
	corpse.position = world_position


## Raiders that reach the keep batter it as they loot. At zero structure points it falls.
## The building a raider archer shoots at from where it stands: defences first, then any other
## finished building in bow range, nearest first. Null when nothing is in range.
func _shooter_mark(origin: Vector2, reach: float) -> BuildingInstance:
	var best: BuildingInstance = null
	var best_score: float = INF
	for instance: BuildingInstance in building_manager.get_all():
		if instance.definition_id == "moat" or instance.health <= 0.0:
			continue
		var distance: float = origin.distance_to(_building_centre(instance))
		if distance > reach:
			continue
		var defence: bool = ["tower", "wall", "gate", "guard_post", "platform"].has(instance.definition_id)
		var score: float = distance - (60.0 if defence else 0.0)
		if score < best_score:
			best_score = score
			best = instance
	return best


## An arrow from a raider archer lands on a building (the keep takes it as siege damage).
func arrow_hits_building(building_id: int, amount: float) -> void:
	var instance: BuildingInstance = building_manager.get_instance(building_id)
	if instance == null:
		return
	if instance.definition_id == "keep":
		_assault_keep()
	else:
		damage_building(building_id, amount)


func building_centre(instance: BuildingInstance) -> Vector2:
	return _building_centre(instance)


func _assault_keep() -> void:
	for instance: BuildingInstance in building_manager.get_all():
		if instance.definition_id != "keep":
			continue
		instance.health = maxf(0.0, instance.health - KEEP_SIEGE_DAMAGE)
		var now: int = Time.get_ticks_msec()
		if now - _last_attack_alert > 20000:
			_last_attack_alert = now
			EventBus.notify(Tx.t("The keep is under attack!"), GameEnums.NotificationKind.WARNING)
		if instance.health <= 0.0 and not _keep_fallen:
			_keep_fallen = true
			keep_fallen.emit()
		return


func _pillage() -> void:
	if resource_manager == null:
		return
	var best: String = ""
	var best_amount: int = 0
	for resource_id: String in LOOT_RESOURCES:
		var amount: int = resource_manager.get_quantity(resource_id)
		if amount > best_amount:
			best_amount = amount
			best = resource_id
	if best.is_empty():
		return
	var taken: int = mini(LOOT_PER_HIT, best_amount)
	if resource_manager.debit(best, taken, "pillage:%d" % Time.get_ticks_usec()):
		keep_pillaged.emit(best, taken)


## Nearest rival wall or gate within reach of a soldier that stands closer to
## it than to the target `target_distance` away; -1 when none.
func _wall_in_the_way(origin: Vector2, target_distance: float) -> int:
	var best: int = -1
	var best_distance: float = 80.0
	for id: Variant in enemies.keys():
		var piece: Raider = enemies[id] as Raider
		if piece == null or not piece.is_wall():
			continue
		var gap: float = piece.position.distance_to(origin)
		if gap < best_distance and gap + 60.0 < target_distance:
			best_distance = gap
			best = int(id)
	return best


func _nearest_enemy(origin: Vector2, radius: float) -> int:
	return get_enemy_at(origin, radius)


## The fortress shoots at any villager or soldier that comes within bow range.
func _tick_fort(enemy_id: int, fort: Raider, step: float, shoot_range: float = FORT_RANGE, shoot_damage: float = FORT_DAMAGE) -> void:
	var cooldown: float = maxf(0.0, float(_enemy_cooldowns.get(enemy_id, 0.0)) - step)
	_enemy_cooldowns[enemy_id] = cooldown
	if cooldown > 0.0:
		return
	var target_id: int = _nearest_villager(fort.position, shoot_range)
	if target_id < 0:
		return
	_enemy_cooldowns[enemy_id] = FORT_COOLDOWN
	var target: Villager = population_manager.get_villager_node(target_id)
	attack_performed.emit("raider", enemy_id, target.global_position)
	if projectiles != null:
		projectiles.fire(fort.position, "villager", target_id, shoot_damage)
	else:
		damage_villager(target_id, FORT_DAMAGE)


func _nearest_villager(origin: Vector2, radius: float) -> int:
	var best_id: int = -1
	var best_distance: float = radius
	for id: Variant in population_manager.nodes.keys():
		var node: Villager = population_manager.nodes[id] as Villager
		if node == null:
			continue
		var distance: float = node.global_position.distance_to(origin)
		if distance < best_distance:
			best_distance = distance
			best_id = int(id)
	return best_id


func _get_keep_position() -> Vector2:
	for instance: BuildingInstance in building_manager.get_all():
		if instance.definition_id == "keep":
			return grid.cell_to_world(instance.origin)
	return grid.world_bounds().get_center()


func _clamp_to_world(point: Vector2) -> Vector2:
	var bounds: Rect2 = grid.world_bounds()
	return Vector2(
		clampf(point.x, bounds.position.x, bounds.end.x),
		clampf(point.y, bounds.position.y, bounds.end.y)
	)


# --- Persistence -----------------------------------------------------------


func _pack_ids(source: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for key: Variant in source.keys():
		out[str(key)] = float(source[key])
	return out


func _pack_rout() -> Dictionary:
	var out: Dictionary = {}
	for key: Variant in soldier_routed_until.keys():
		var left: float = float(soldier_routed_until[key]) - clock
		if left > 0.0:
			out[str(key)] = left
	return out


func serialize() -> Dictionary:
	var saved: Array = []
	for id: Variant in enemies.keys():
		var raider: Raider = enemies[id] as Raider
		if raider != null:
			saved.append(
				{
					"id": raider.id,
					"x": raider.position.x,
					"y": raider.position.y,
					"health": raider.health,
					"kind": raider.kind,
					"hx": raider.home.x, "hy": raider.home.y, "wall": raider.on_wall, "ph": raider.perch, "sk": raider.strike_ids, "scx": raider.scout_goal.x if is_finite(raider.scout_goal.x) else -1.0, "scy": raider.scout_goal.y if is_finite(raider.scout_goal.y) else -1.0, "sfx": raider.strike_from.x, "sfy": raider.strike_from.y, "role": raider.role, "apx": raider.approach.x if is_finite(raider.approach.x) else -1.0, "apy": raider.approach.y if is_finite(raider.approach.x) else -1.0, "hold": maxf(0.0, raider.hold_until - clock), "focus": raider.focus, "mor": raider.morale, "res": raider.resolve, "rout": maxf(0.0, raider.routed_until - clock), "rgx": raider.rout_goal.x if is_finite(raider.rout_goal.x) else -1.0, "rgy": raider.rout_goal.y if is_finite(raider.rout_goal.x) else -1.0,
				}
			)
	var archer_ids: Array = []
	for archer_id: Variant in archers.keys():
		archer_ids.append(int(archer_id))
	var rally: Dictionary = {}
	for building_id: Variant in rally_points.keys():
		var point: Vector2 = rally_points[building_id]
		rally[str(building_id)] = [point.x, point.y]
	var kills: Dictionary = {}
	for soldier_id: Variant in soldier_kills.keys():
		kills[str(soldier_id)] = int(soldier_kills[soldier_id])
	return {"enemies": saved, "archers": archer_ids, "cavalry": cavalry.keys(), "siege": siege.duplicate(), "grade": grade.duplicate(), "rally": rally, "kills": kills, "soldier_orders": soldier_orders.serialize(), "formation": population_manager.formation, "smor": _pack_ids(soldier_morale), "srout": _pack_rout(), "sroutn": soldier_routs}


func restore(state: Dictionary) -> bool:
	clear()
	var saved_morale: Variant = state.get("smor", {})
	if typeof(saved_morale) == TYPE_DICTIONARY:
		for key: Variant in (saved_morale as Dictionary).keys():
			soldier_morale[int(key)] = clampf(float((saved_morale as Dictionary)[key]), 0.0, 1.0)
	var saved_rout: Variant = state.get("srout", {})
	if typeof(saved_rout) == TYPE_DICTIONARY:
		for key: Variant in (saved_rout as Dictionary).keys():
			soldier_routed_until[int(key)] = clock + float((saved_rout as Dictionary)[key])
	soldier_routs = int(state.get("sroutn", 0))
	var saved_rally: Variant = state.get("rally", {})
	if typeof(saved_rally) == TYPE_DICTIONARY:
		for key: Variant in (saved_rally as Dictionary).keys():
			var pair: Variant = (saved_rally as Dictionary)[key]
			if typeof(pair) == TYPE_ARRAY and (pair as Array).size() == 2:
				rally_points[int(key)] = Vector2(float(pair[0]), float(pair[1]))
	population_manager.formation = clampi(int(state.get("formation", population_manager.formation)), 0, Formation.NAMES.size() - 1)
	if typeof(state.get("soldier_orders", null)) == TYPE_DICTIONARY:
		soldier_orders.restore(state["soldier_orders"] as Dictionary)
	var saved_kills: Variant = state.get("kills", {})
	if typeof(saved_kills) == TYPE_DICTIONARY:
		for key: Variant in (saved_kills as Dictionary).keys():
			soldier_kills[int(key)] = int((saved_kills as Dictionary)[key])
	var saved_archers: Variant = state.get("archers", [])
	if typeof(saved_archers) == TYPE_ARRAY:
		for archer_id: Variant in saved_archers:
			archers[int(archer_id)] = true
	siege.clear()
	var saved_siege: Variant = state.get("siege", {})
	if typeof(saved_siege) == TYPE_DICTIONARY:
		for engine_id: Variant in (saved_siege as Dictionary).keys():
			if SIEGE_COSTS.has(String((saved_siege as Dictionary)[engine_id])):
				siege[int(engine_id)] = String((saved_siege as Dictionary)[engine_id])
				_apply_mount(int(engine_id))
	grade.clear()
	var saved_grade: Variant = state.get("grade", {})
	if typeof(saved_grade) == TYPE_DICTIONARY:
		for soldier_key: Variant in (saved_grade as Dictionary).keys():
			if VARIANTS.has(String((saved_grade as Dictionary)[soldier_key])):
				grade[int(soldier_key)] = String((saved_grade as Dictionary)[soldier_key])
	cavalry.clear()
	for rider_id: Variant in state.get("cavalry", []) as Array:
		cavalry[int(rider_id)] = true
		_apply_mount(int(rider_id))
	var raw: Variant = state.get("enemies", [])
	if typeof(raw) != TYPE_ARRAY:
		return true
	var entries: Array = raw
	for entry_value: Variant in entries:
		if typeof(entry_value) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = entry_value
		var position := Vector2(float(entry.get("x", 0.0)), float(entry.get("y", 0.0)))
		if not is_finite(position.x) or not is_finite(position.y):
			continue
		var restored_id: int = spawn_raider(position, int(entry.get("id", -1)), float(entry.get("health", RAIDER_HEALTH)), String(entry.get("kind", "raider")), String(entry.get("role", "")))
		var restored: Raider = get_enemy(restored_id)
		if restored != null:
			restored.focus = String(entry.get("focus", "keep"))
			restored.morale = clampf(float(entry.get("mor", 1.0)), 0.0, 1.0)
			restored.resolve = float(entry.get("res", restored.resolve))
			if float(entry.get("rout", 0.0)) > 0.0:
				restored.routed_until = clock + float(entry["rout"])
				restored.rout_goal = Vector2(float(entry.get("rgx", 0.0)), float(entry.get("rgy", 0.0)))
			restored.hold_until = clock + float(entry.get("hold", 0.0))
			if float(entry.get("apx", -1.0)) >= 0.0:
				restored.approach = Vector2(float(entry["apx"]), float(entry.get("apy", 0.0)))
		if restored != null and entry.has("hx"):
			restored.home = Vector2(float(entry["hx"]), float(entry["hy"]))
			restored.on_wall = bool(entry.get("wall", false))
			restored.perch = float(entry.get("ph", 3.3))
			if float(entry.get("scx", -1.0)) >= 0.0:
				restored.scout_goal = Vector2(float(entry.get("scx", 0.0)), float(entry.get("scy", 0.0)))
			restored.strike_from = Vector2(float(entry.get("sfx", 0.0)), float(entry.get("sfy", 0.0)))
			var saved_strike: Variant = entry.get("sk", [])
			if typeof(saved_strike) == TYPE_ARRAY:
				for strike_value: Variant in saved_strike:
					restored.strike_ids.append(int(strike_value))
	return true
