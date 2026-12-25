class_name TestFamily
extends RefCounted

## Aging, marriage, births, children who cannot work, and elders retiring.


func run(t: TestAssertions, session: GameSession) -> void:
	t.section("Family life")
	session.start_new_game(21)
	var family: FamilySystem = session.family_system
	var pop: PopulationManager = session.population_manager
	t.check(family != null, "family system exists")
	var ids: Array = pop.villagers.keys()
	t.check(ids.size() >= 2, "starting population has at least two villagers")
	var a: VillagerData = pop.get_villager_data(int(ids[0]))
	var b: VillagerData = pop.get_villager_data(int(ids[1]))
	a.age = 25
	b.age = 27
	family.marry(a, b)
	t.check(a.spouse_id == b.id and b.spouse_id == a.id, "marriage links both spouses")
	t.check(a.home_id == b.home_id, "spouses share a home")
	# Birth
	a.birth_cooldown = 0
	b.birth_cooldown = 0
	session.resource_manager.credit("bread", 2000, "test")
	var before: int = pop.get_population_count()
	var child_id: int = family._give_birth(a, b)
	t.check(child_id > 0 and pop.get_population_count() == before + 1, "a child is born")
	var child: VillagerData = pop.get_villager_data(child_id)
	t.check(child.life_stage == GameEnums.LifeStage.CHILD and child.age == 0, "newborn is a child")
	t.check(child.profession_id == "child" and child.parent_a == a.id, "child has parents and no job")
	t.check(not pop.get_idle_ids().has(child_id), "children are never idle workers")
	t.check(family.children_of(a.id).has(child_id), "parents list the child")
	t.check(a.birth_cooldown > 0, "parents wait before another child")
	var info: Dictionary = pop.get_villager_info(child_id)
	t.check(String(info.get("profession", "")) == "Child", "child card says Child")
	# Children cannot be assigned to work
	var work_id: int = -1
	for w: Dictionary in session.workplace_system._workplaces:
		work_id = int(w.get("building_id", -1))
		break
	if work_id >= 0:
		t.check(not bool(session.workplace_system.assign(work_id, child_id)["ok"]), "children cannot be assigned")
	# Growing up
	child.age = 15
	family._year_days = family.days_per_year - 1
	family.on_day_passed(1, "spring", 1)
	t.check(child.life_stage == GameEnums.LifeStage.ADULT, "child grows up")
	t.check(child.profession_id != "child", "grown child gets a trade")
	# Retirement and death
	a.age = 59
	family._year_days = family.days_per_year - 1
	family.death_chance = 0.0
	family.death_step = 0.0
	family.on_day_passed(2, "spring", 1)
	t.check(a.life_stage == GameEnums.LifeStage.ELDER and a.profession_id == "elder", "elder retires")
	t.check(not pop.get_idle_ids().has(a.id), "retired elders are not idle workers")
	family.death_chance = 1.0
	family._year_days = family.days_per_year - 1
	family.on_day_passed(3, "spring", 1)
	t.check(not pop.has_villager(a.id), "elder dies of old age")
	t.check(b.spouse_id < 0, "widow is free again")
	# Persistence
	var data: VillagerData = VillagerData.from_dictionary(child.serialize())
	t.check(data.parent_a == a.id and data.spouse_id == child.spouse_id, "family links survive saving")
	family.death_chance = 0.12
	session.start_new_game(1)
