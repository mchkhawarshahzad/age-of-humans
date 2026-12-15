extends Node

## Standalone 500-villager scheduled-update benchmark.
## Run: godot4 --headless --rendering-method dummy --audio-driver Dummy \
##        --fixed-fps 60 --path . res://tests/Benchmark.tscn

const VILLAGER_COUNT: int = 500
const SIMULATION_TICKS: int = 100
const DAY_EVENTS: int = 10
const MAX_ELAPSED_MSEC: float = 5000.0


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	await get_tree().process_frame
	var packed_scene: PackedScene = load("res://scenes/main/Main.tscn")
	var session: GameSession = packed_scene.instantiate() as GameSession
	get_tree().root.add_child(session)
	await get_tree().process_frame

	var simulation: Node = get_tree().root.get_node("SimulationManager")
	simulation.call("set_paused", true)
	var population: PopulationManager = session.population_manager
	var spawn_cell: Vector2i = session.config.get_vector2i("world.spawn_origin", Vector2i(59, 65))
	var spawned: bool = population.spawn_starting_population(VILLAGER_COUNT, spawn_cell, 424242, -1)
	var population_count: int = population.get_population_count()

	var start_usec: int = Time.get_ticks_usec()
	for _i: int in range(SIMULATION_TICKS):
		population.on_simulation_tick(0.1)
	for day: int in range(DAY_EVENTS):
		population.on_day_passed(day + 1, "spring", 1)
	var elapsed_usec: int = Time.get_ticks_usec() - start_usec
	var elapsed_msec: float = float(elapsed_usec) / 1000.0
	var msec_per_tick: float = elapsed_msec / float(SIMULATION_TICKS)

	print("=== 500-VILLAGER BENCHMARK ===")
	print("spawned: ", population_count)
	print("scheduled ticks: ", SIMULATION_TICKS)
	print("day events: ", DAY_EVENTS)
	print("elapsed_ms: ", snappedf(elapsed_msec, 0.001))
	print("ms_per_tick: ", snappedf(msec_per_tick, 0.0001))
	print(
		"result: ",
		(
			"PASS"
			if spawned and population_count == VILLAGER_COUNT and elapsed_msec <= MAX_ELAPSED_MSEC
			else "FAIL"
		)
	)
	get_tree().quit(
		(
			0
			if spawned and population_count == VILLAGER_COUNT and elapsed_msec <= MAX_ELAPSED_MSEC
			else 1
		)
	)
