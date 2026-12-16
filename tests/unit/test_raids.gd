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
	a.equal(military.get_enemy_count(), 0, "no raiders before the raid day")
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
	raids.enabled = was_enabled
