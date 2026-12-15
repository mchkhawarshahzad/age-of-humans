extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Villager movement follows simulation controls")
	var saved_simulation: Dictionary = SimulationManager.serialize()
	var saved_time_scale: float = Engine.time_scale
	var saved_processing: bool = SimulationManager.is_processing()
	SimulationManager.set_process(false)
	Engine.time_scale = 1.0
	SimulationManager.set_paused(true)
	var data := VillagerData.new()
	data.id = 99999999
	data.position = Vector2(200.0, 200.0)
	var node := Villager.new()
	session.add_child(node)
	node.setup(data, session.config, Rect2(0, 0, 4096, 4096))
	node.collision_layer = 0
	node.collision_mask = 0
	var destination: Vector2 = data.position + Vector2(2000, 0)
	node.set_path(PackedVector2Array([destination]))
	var start: Vector2 = node.global_position
	for _i: int in range(8):
		await session.get_tree().physics_frame
	a.check(
		node.global_position.is_equal_approx(start), "pause freezes position across physics frames"
	)
	a.check(not node.path.is_empty(), "pause preserves queued path")
	a.check(node.velocity.is_zero_approx(), "paused villager velocity is zero")
	var distances: Array[float] = []
	for speed: float in [1.0, 2.0, 4.0]:
		SimulationManager.set_speed(speed)
		# One frame settles the speed change before measuring an equal interval.
		await session.get_tree().physics_frame
		var before: Vector2 = node.global_position
		for _i: int in range(12):
			await session.get_tree().physics_frame
		distances.append(node.global_position.distance_to(before))
	a.check(distances[0] > 0.0, "unpausing resumes a queued path")
	a.approx(distances[1], distances[0] * 2.0, 0.2, "2x simulation produces twice the movement")
	a.approx(
		distances[2], distances[0] * 4.0, 0.2, "4x simulation produces four times the movement"
	)
	SimulationManager.set_speed(0.0)
	var paused_position: Vector2 = node.global_position
	var paused_index: int = node._path_index
	for _i: int in range(5):
		await session.get_tree().physics_frame
	a.check(
		node.global_position.is_equal_approx(paused_position),
		"zero speed pauses in-flight movement"
	)
	a.equal(node._path_index, paused_index, "pausing preserves waypoint progress")
	SimulationManager.restore({"speed": 4.0, "paused": true})
	for _i: int in range(4):
		await session.get_tree().physics_frame
	a.check(
		node.global_position.is_equal_approx(paused_position),
		"restored paused state keeps movement frozen"
	)
	SimulationManager.restore({"speed": 2.0, "paused": false})
	node._physics_process(0.0)
	a.check(not node.path.is_empty(), "zero delta does not complete the current path")
	a.check(
		node.global_position.is_equal_approx(paused_position),
		"zero delta does not move the villager"
	)
	for _i: int in range(4):
		await session.get_tree().physics_frame
	a.check(node.global_position.x > paused_position.x, "restored unpaused state resumes movement")
	SimulationManager.set_speed(100.0)
	var short_target: Vector2 = node.global_position + Vector2(32, 0)
	node.set_path(PackedVector2Array([short_target]))
	for _i: int in range(4):
		await session.get_tree().physics_frame
	a.check(node.path.is_empty(), "high speed reaches a nearby waypoint without oscillation")
	a.check(
		node.global_position.distance_to(short_target) <= node.arrival_distance,
		"high speed does not overshoot waypoint"
	)
	node.queue_free()
	SimulationManager.restore(saved_simulation)
	SimulationManager.set_process(saved_processing)
	Engine.time_scale = saved_time_scale
