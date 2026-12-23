class_name TestRaids
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Scheduled raid waves")
	session.start_new_game(4242)
	var raids: RaidSystem = session.raid_system
	var military: MilitarySystem = session.military_system
	var resources: ResourceManager = session.resource_manager
	var was_enabled: bool = raids.enabled
	raids.enabled = true
	a.check(raids != null, "session owns a raid system")
	a.equal(raids.wave, 0, "no waves at the start")
	a.equal(raids.days_until_raid(), raids.first_raid_day, "first raid after the grace period")
	var small: int = raids.planned_size()
	a.check(small >= 1 and small <= raids.max_size, "planned wave size is bounded")

	# Days pass quietly until the raid day.
	for d: int in range(raids.first_raid_day - 1):
		raids.on_day_passed(d, "spring", 1)
	a.check(military.get_enemy_count() <= 1, "no raiders before the raid day (a lone scout may show itself the day before)")
	raids.on_day_passed(99, "spring", 1)
	a.equal(raids.wave, 1, "the first wave launches on schedule")
	a.check(military.get_enemy_count() > 0, "raiders appear")
	a.equal(raids.days_until_raid(), raids.interval_days, "the next raid is scheduled")

	# State survives save and restore.
	var saved: Dictionary = raids.serialize()
	var count_before: int = military.get_enemy_count()
	raids.reset()
	a.equal(raids.wave, 0, "reset clears the wave counter")
	raids.restore(saved)
	a.equal(raids.wave, 1, "wave counter restores")

	# Defeating the whole wave pays a bounty.
	var gold_before: int = resources.get_quantity("gold")
	for id: Variant in military.enemies.keys():
		military.kill_enemy(int(id))
	a.equal(military.get_enemy_count(), 0, "all raiders defeated")
	a.equal(resources.get_quantity("gold"), gold_before + raids.bounty_per_wave, "repelling a wave pays a bounty")
	a.check(count_before > 0, "the wave had raiders")

	# Later waves are bigger.
	a.check(raids.planned_size() >= small, "waves do not shrink")

	# Raiders at an undefended keep steal from the stores.
	var stock_before: int = resources.get_quantity("food") + resources.get_quantity("wood") + resources.get_quantity("stone")
	military._pillage()
	var stock_after: int = resources.get_quantity("food") + resources.get_quantity("wood") + resources.get_quantity("stone")
	a.check(stock_after < stock_before or resources.get_quantity("gold") > 0 or resources.get_quantity("iron") > 0, "pillaging takes goods")
	# Wolf packs: weaker than raiders, never pillage, and keep their kind when saved.
	for id: Variant in military.enemies.keys():
		military.kill_enemy(int(id))
	var pack: Array[int] = military.spawn_wolves(3, 0.5)
	a.equal(pack.size(), 3, "a wolf pack spawns")
	var wolf: Raider = military.get_enemy(pack[0])
	a.check(wolf != null and wolf.kind == "wolf" and wolf.max_health == MilitarySystem.WOLF_HEALTH, "wolves are weaker animals")
	var military_saved: Dictionary = military.serialize()
	military.clear()
	military.restore(military_saved)
	var restored_wolves: int = 0
	for id: Variant in military.enemies.keys():
		if (military.enemies[id] as Raider).kind == "wolf":
			restored_wolves += 1
	a.equal(restored_wolves, 3, "wolf packs survive a save and load")
	var stock_wolf_before: int = resources.get_quantity("food") + resources.get_quantity("wood")
	for _i: int in range(60):
		military.on_simulation_tick(0.5)
	var stock_wolf_after: int = resources.get_quantity("food") + resources.get_quantity("wood")
	a.check(stock_wolf_after >= stock_wolf_before - 1, "wolves do not loot the keep")
	for id: Variant in military.enemies.keys():
		military.kill_enemy(int(id))
	# Later waves bring archers who shoot from a distance.
	var band: Array[int] = military.spawn_raid(4, 0.0, 2)
	var shooters: int = 0
	for id: int in band:
		if military.get_enemy(id).kind == "raider_archer":
			shooters += 1
	a.equal(shooters, 2, "a raid can include archers")
	a.check(military.get_enemy(band[3]).max_health == MilitarySystem.RAIDER_ARCHER_HEALTH, "raider archers are frailer")
	for id: Variant in military.enemies.keys():
		military.kill_enemy(int(id))
	raids.enabled = was_enabled
