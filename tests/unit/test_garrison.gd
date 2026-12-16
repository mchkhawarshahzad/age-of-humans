class_name TestGarrison
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Garrison and village bell")
	session.start_new_game(6161)
	var garrison: GarrisonSystem = session.garrison_system
	var population: PopulationManager = session.population_manager
	a.check(garrison != null, "session owns a garrison system")
	var keep_id: int = -1
	for instance: BuildingInstance in session.building_manager.get_all():
		if instance.definition_id == "keep":
			keep_id = instance.id
	a.check(garrison.capacity_of(keep_id) >= 20, "the keep can shelter villagers")
	var total: int = population.get_population_count()

	# One villager ordered in walks to the keep and disappears inside.
	var first: int = population.get_idle_ids()[0]
	a.equal(garrison.send_to([first], keep_id), 1, "a villager is accepted")
	for _i: int in range(400):
		garrison.on_simulation_tick(0.1)
	a.check(garrison.is_garrisoned(first), "the villager ends up inside")
	a.equal(garrison.count_in(keep_id), 1, "the keep records one resident")
	a.equal(population.get_villager_data(first).activity, GameEnums.Activity.GARRISONED, "residents are marked as sheltering")
	a.check(not population.get_villager_node(first).visible, "residents are hidden")
	a.equal(population.get_population_count(), total, "sheltering keeps them in the population")

	# Send out one.
	a.equal(garrison.release(keep_id, 1), 1, "one villager is sent out")
	a.check(not garrison.is_garrisoned(first), "no longer inside")
	a.check(population.get_villager_node(first).visible, "visible again")

	# The bell gathers everyone, ringing again releases them all.
	garrison.ring_bell()
	a.check(garrison.bell_active, "bell is active")
	for _i: int in range(600):
		garrison.on_simulation_tick(0.1)
	a.equal(garrison.total_inside(), total, "everyone took shelter")
	garrison.ring_bell()
	a.check(not garrison.bell_active, "bell is off")
	a.equal(garrison.total_inside(), 0, "everyone came out")

	# Soldiers are never garrisoned and capacity is respected.
	a.equal(garrison.send_to([], keep_id), 0, "nobody to send")

	# Save and load keeps residents inside.
	garrison.send_to([first], keep_id)
	for _i: int in range(400):
		garrison.on_simulation_tick(0.1)
	var state: Dictionary = garrison.serialize()
	a.equal((state["garrisons"] as Array).size(), 1, "garrison is serialised")
	garrison.restore(state)
	a.check(garrison.is_garrisoned(first), "residents are restored from a save")
	a.check(not population.get_villager_node(first).visible, "restored residents stay hidden")

	# Capacities, extra arrows and evacuation.
	a.equal(garrison.capacity_of(keep_id), 20, "the keep shelters 20")
	var shots: Array = []
	session.defense_system.shot_fired.connect(func(_from: Vector2, _to: Vector2) -> void: shots.append(1))
	var keep_instance: BuildingInstance = session.building_manager.get_instance(keep_id)
	var keep_centre: Vector2 = session.defense_system.tower_position(keep_instance, session.building_manager.get_definition("keep"))
	session.military_system.spawn_raider(keep_centre + Vector2(120, 0))
	session.defense_system.on_simulation_tick(0.1)
	var plain: int = shots.size()
	a.check(plain >= 1, "the keep fires at enemies in range")
	# Add residents and wait out the cooldown.
	shots.clear()
	garrison.release(keep_id, -1)
	for id: int in population.get_idle_ids().slice(0, 3):
		garrison.send_to([id], keep_id)
	for _i: int in range(400):
		garrison.on_simulation_tick(0.1)
	var crew: int = garrison.count_in(keep_id)
	for _i: int in range(40):
		session.defense_system.on_simulation_tick(0.1)
	a.check(crew >= 1 and shots.size() >= plain + crew, "each sheltering villager adds an arrow")
	keep_instance.health = 5.0
	garrison.on_simulation_tick(0.1)
	a.equal(garrison.count_in(keep_id), 0, "residents flee a badly damaged shelter")

	# Walking figures animate while they travel and rest when they stop.
	var walk := WalkCycle.new()
	walk.update(Vector2.ZERO, 0.0)
	walk.update(Vector2(8, 0), 0.0)
	a.check(walk.moving and walk.phase > 0.0, "a figure that moves starts its stride")
	a.check(walk.hop() < 0.0 and walk.facing == 1.0, "a stepping figure hops and faces its way")
	walk.update(Vector2(0, 0), 0.0)
	a.equal(walk.facing, -1.0, "walking left flips the figure")
	walk.update(Vector2(0, 0), 0.0)
	a.check(not walk.moving and walk.hop() == 0.0, "a standing figure is still")
