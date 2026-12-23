class_name FamilySystem
extends RefCounted

## Family life: villagers age with the calendar, adults marry, couples with a
## free bed and enough food have children, children grow up, and elders retire
## and eventually die of old age.

signal child_born(child_id: int, parent_a: int, parent_b: int)
signal couple_married(a_id: int, b_id: int)
signal villager_grew_up(villager_id: int)
signal elder_retired(villager_id: int)
signal elder_died(villager_id: int)

const CHILD_PROFESSION: String = "child"
const ELDER_PROFESSION: String = "elder"
const ADULT_DEFAULT_PROFESSION: String = "woodcutter"

var enabled: bool = true
var population: PopulationManager = null
var growth: GrowthSystem = null
var buildings: BuildingManager = null
var resources: ResourceManager = null
var workplaces: WorkplaceSystem = null
var military: MilitarySystem = null
var popularity: PopularitySystem = null
var rng := RandomNumberGenerator.new()

var days_per_year: int = 120
var child_years_per_year: int = 8
var marriage_interval_days: int = 6
var max_age_gap: int = 20
var max_marriage_age: int = 50
var birth_interval_days: int = 24
var max_children: int = 4
var max_birth_age: int = 45
var death_chance: float = 0.12
var death_step: float = 0.06
var rations_per_villager: int = 5
var min_popularity: float = 40.0

var _year_days: int = 0
var _marriage_days: int = 0
var _adult_age: int = 16
var _old_age: int = 60


func setup(
	game_config: ConfigRepository, pop: PopulationManager, growth_system: GrowthSystem,
	building_manager: BuildingManager, resource_manager: ResourceManager
) -> void:
	population = pop
	growth = growth_system
	buildings = building_manager
	resources = resource_manager
	enabled = game_config.get_bool("family.enabled", true)
	days_per_year = maxi(1, game_config.get_int("calendar.days_per_season", 30) * game_config.get_int("calendar.seasons_per_year", 4))
	child_years_per_year = maxi(1, game_config.get_int("family.child_years_per_year", 8))
	marriage_interval_days = maxi(1, game_config.get_int("family.marriage_interval_days", 6))
	max_age_gap = maxi(0, game_config.get_int("family.max_marriage_age_gap", 20))
	max_marriage_age = maxi(18, game_config.get_int("family.max_marriage_age", 50))
	birth_interval_days = maxi(1, game_config.get_int("family.birth_interval_days", 24))
	max_children = maxi(0, game_config.get_int("family.max_children_per_couple", 4))
	max_birth_age = maxi(18, game_config.get_int("family.max_birth_age", 45))
	death_chance = clampf(game_config.get_float("family.elder_death_chance_per_year", 0.12), 0.0, 1.0)
	death_step = clampf(game_config.get_float("family.elder_death_chance_step", 0.06), 0.0, 1.0)
	rations_per_villager = maxi(0, game_config.get_int("growth.immigration_rations_per_villager", 5))
	min_popularity = game_config.get_float("growth.min_popularity", 40.0)
	_adult_age = maxi(1, game_config.get_int("population.adult_age", 16))
	_old_age = maxi(_adult_age + 1, game_config.get_int("population.old_age", 60))
	rng.seed = 7919


func reset() -> void:
	_year_days = 0
	_marriage_days = 0
	rng.seed = 7919


func on_day_passed(_day: int, _season_id: String, _year: int) -> void:
	if not enabled or population == null:
		return
	_year_days += 1
	_marriage_days += 1
	_tidy_links()
	for data: VillagerData in _all():
		if data.birth_cooldown > 0:
			data.birth_cooldown -= 1
	if _year_days >= days_per_year:
		_year_days = 0
		_age_everyone()
	if _marriage_days >= marriage_interval_days:
		_marriage_days = 0
		_try_marry()
	_try_births()


## Everyone gets a year older; children grow several times faster.
func _age_everyone() -> void:
	for data: VillagerData in _all():
		var was: int = data.life_stage
		if was == GameEnums.LifeStage.CHILD:
			data.age += child_years_per_year
		else:
			data.age += 1
		apply_life_stage(data)
		if was != data.life_stage:
			if data.life_stage == GameEnums.LifeStage.ADULT:
				EventBus.notify(Tx.t("%s has grown up and can now work.") % data.villager_name, GameEnums.NotificationKind.SUCCESS)
			elif data.life_stage == GameEnums.LifeStage.ELDER:
				EventBus.notify(Tx.t("%s has grown old and retired.") % data.villager_name, GameEnums.NotificationKind.INFO)
	for data: VillagerData in _all():
		if data.life_stage == GameEnums.LifeStage.ELDER:
			var chance: float = death_chance + death_step * float(maxi(0, data.age - _old_age))
			if rng.randf() < chance:
				_die_of_age(data)


## Applies the stage implied by `age`: children get the child profession,
## new adults the default job, elders leave work.
func apply_life_stage(data: VillagerData) -> void:
	var stage: int = data.get_life_stage(_adult_age, _old_age)
	var previous: int = data.life_stage
	data.life_stage = stage
	match stage:
		GameEnums.LifeStage.CHILD:
			data.profession_id = CHILD_PROFESSION
		GameEnums.LifeStage.ADULT:
			if data.profession_id == CHILD_PROFESSION or data.profession_id == ELDER_PROFESSION:
				data.profession_id = ADULT_DEFAULT_PROFESSION
			if previous == GameEnums.LifeStage.CHILD:
				villager_grew_up.emit(data.id)
		GameEnums.LifeStage.ELDER:
			if data.profession_id != ELDER_PROFESSION:
				_retire(data)
	EventBus.villager_state_changed.emit(data.id)


func _retire(data: VillagerData) -> void:
	if workplaces != null:
		workplaces.unassign(data.id)
	data.workplace_id = -1
	data.profession_id = ELDER_PROFESSION
	population.cancel_tasks([data.id])
	elder_retired.emit(data.id)


func _die_of_age(data: VillagerData) -> void:
	var id: int = data.id
	var spouse: VillagerData = population.get_villager_data(data.spouse_id)
	if spouse != null:
		spouse.spouse_id = -1
	EventBus.notify(Tx.t("%s died peacefully of old age.") % data.villager_name, GameEnums.NotificationKind.INFO)
	if military != null:
		military.die_naturally(id)
	else:
		population.remove_villager(id)
	elder_died.emit(id)


func _try_marry() -> void:
	var singles: Array[VillagerData] = []
	for data: VillagerData in _all():
		if (
			data.spouse_id < 0
			and data.life_stage == GameEnums.LifeStage.ADULT
			and data.age <= max_marriage_age
			and data.profession_id != "soldier"
		):
			singles.append(data)
	if singles.size() < 2:
		return
	var best_a: VillagerData = null
	var best_b: VillagerData = null
	var best_gap: int = 1 << 30
	for i: int in range(singles.size()):
		for j: int in range(i + 1, singles.size()):
			var a: VillagerData = singles[i]
			var b: VillagerData = singles[j]
			if _related(a, b):
				continue
			var gap: int = absi(a.age - b.age)
			if gap > max_age_gap:
				continue
			if gap < best_gap:
				best_gap = gap
				best_a = a
				best_b = b
	if best_a == null:
		return
	marry(best_a, best_b)


func _related(a: VillagerData, b: VillagerData) -> bool:
	if a.id == b.parent_a or a.id == b.parent_b or b.id == a.parent_a or b.id == a.parent_b:
		return true
	return a.parent_a >= 0 and (a.parent_a == b.parent_a or a.parent_a == b.parent_b or a.parent_b == b.parent_a or (a.parent_b >= 0 and a.parent_b == b.parent_b))


func marry(a: VillagerData, b: VillagerData) -> void:
	a.spouse_id = b.id
	b.spouse_id = a.id
	b.home_id = a.home_id
	a.birth_cooldown = maxi(a.birth_cooldown, 6)
	b.birth_cooldown = a.birth_cooldown
	EventBus.notify(Tx.t("%s and %s were married.") % [a.villager_name, b.villager_name], GameEnums.NotificationKind.SUCCESS)
	EventBus.villager_state_changed.emit(a.id)
	EventBus.villager_state_changed.emit(b.id)
	couple_married.emit(a.id, b.id)


func _try_births() -> void:
	if max_children <= 0 or not _conditions_allow_birth():
		return
	for data: VillagerData in _all():
		if data.spouse_id < 0 or data.id > data.spouse_id:
			continue  # visit each couple once, from the lower id
		var spouse: VillagerData = population.get_villager_data(data.spouse_id)
		if spouse == null or data.birth_cooldown > 0 or spouse.birth_cooldown > 0:
			continue
		if data.age > max_birth_age and spouse.age > max_birth_age:
			continue
		if data.life_stage != GameEnums.LifeStage.ADULT or spouse.life_stage != GameEnums.LifeStage.ADULT:
			continue
		if children_of(data.id).size() >= max_children:
			continue
		if growth.get_free_housing() <= 0:
			return
		if _give_birth(data, spouse) > 0:
			return  # at most one birth a day


func _conditions_allow_birth() -> bool:
	if growth == null or resources == null:
		return false
	if popularity != null and popularity.popularity < min_popularity:
		return false
	var pop_count: int = population.get_population_count()
	return resources.get_ration_total() >= (pop_count + 1) * rations_per_villager


func _give_birth(a: VillagerData, b: VillagerData) -> int:
	var node: Villager = population.get_villager_node(a.id)
	if node == null:
		return -1
	var id: int = population.create_villager(a.home_id, node.global_position)
	if id < 0:
		return -1
	var child: VillagerData = population.get_villager_data(id)
	child.age = 0
	child.parent_a = a.id
	child.parent_b = b.id
	child.home_id = a.home_id
	apply_life_stage(child)
	a.birth_cooldown = birth_interval_days
	b.birth_cooldown = birth_interval_days
	EventBus.notify(Tx.t("%s and %s had a child, %s.") % [a.villager_name, b.villager_name, child.villager_name], GameEnums.NotificationKind.SUCCESS)
	child_born.emit(id, a.id, b.id)
	return id


func children_of(parent_id: int) -> Array[int]:
	var result: Array[int] = []
	for data: VillagerData in _all():
		if data.parent_a == parent_id or data.parent_b == parent_id:
			result.append(data.id)
	return result


## Clears links to villagers who are gone.
func _tidy_links() -> void:
	for data: VillagerData in _all():
		if data.spouse_id >= 0 and not population.has_villager(data.spouse_id):
			data.spouse_id = -1


func _all() -> Array[VillagerData]:
	var result: Array[VillagerData] = []
	for id: Variant in population.villagers.keys():
		var data: VillagerData = population.villagers[id] as VillagerData
		if data != null:
			result.append(data)
	return result


func describe(villager_id: int) -> Dictionary:
	var data: VillagerData = population.get_villager_data(villager_id)
	if data == null:
		return {}
	var spouse: VillagerData = population.get_villager_data(data.spouse_id)
	return {
		"age": data.age,
		"stage": data.life_stage,
		"spouse": spouse.villager_name if spouse != null else "",
		"children": children_of(villager_id).size(),
	}


func serialize() -> Dictionary:
	return {"year_days": _year_days, "marriage_days": _marriage_days}


func restore(state: Dictionary) -> void:
	_year_days = maxi(0, int(state.get("year_days", 0)))
	_marriage_days = maxi(0, int(state.get("marriage_days", 0)))
