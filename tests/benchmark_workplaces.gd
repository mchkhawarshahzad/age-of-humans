extends Node

## Synthetic 600-villager assignment and movement-command burst. This measures
## CPU work and the navigation request cap, not frame rate or production output.

const VILLAGERS: int = 600
const WORKPLACE_ID_BASE: int = 1000000


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	await get_tree().process_frame
	var packed: PackedScene = load("res://scenes/main/Main.tscn")
	var session: GameSession = packed.instantiate() as GameSession
	get_tree().root.add_child(session)
	await get_tree().process_frame
	SimulationManager.set_paused(true)
	var population: PopulationManager = session.population_manager
	var workplaces: WorkplaceSystem = session.workplace_system
	var definition: WorkplaceDefinition = workplaces.get_definition("bake_bread")
	if definition == null:
		printerr("Missing bakery workplace definition")
		get_tree().quit(1)
		return
	var spawned: bool = population.spawn_starting_population(
		VILLAGERS, Vector2i(20, 20), 424242, -1
	)
	var ids: Array = population.villagers.keys()
	var workplace_count: int = ceili(float(VILLAGERS) / float(definition.max_workers))
	# Synthetic completed buildings exercise registration/assignment without timing
	# placement, economy, construction, production, or realistic spatial layout.
	for i: int in range(workplace_count):
		var building := BuildingInstance.new()
		building.id = WORKPLACE_ID_BASE + i
		building.definition_id = "bakery"
		building.state = GameEnums.BuildingState.COMPLETE
		workplaces._register_building(building)
	var start: int = Time.get_ticks_usec()
	var assigned: int = 0
	for i: int in range(ids.size()):
		var result: Dictionary = workplaces.assign(
			WORKPLACE_ID_BASE + int(i / definition.max_workers), int(ids[i])
		)
		if bool(result.get("ok", false)):
			assigned += 1
	var assign_ms: float = float(Time.get_ticks_usec() - start) / 1000.0
	var consistent: bool = true
	for i: int in range(ids.size()):
		var expected: int = WORKPLACE_ID_BASE + int(i / definition.max_workers)
		var data: VillagerData = population.get_villager_data(int(ids[i]))
		if (
			data == null
			or data.workplace_id != expected
			or workplaces.get_assignment(int(ids[i])) != expected
		):
			consistent = false
	for i: int in range(workplace_count):
		var workers: Array = workplaces.get_workplace(WORKPLACE_ID_BASE + i).get("workers", [])
		if workers.size() > definition.max_workers:
			consistent = false
	# Fresh service window, actual AStarGrid and command_move call (no mock).
	var navigation: AStarNavigationService = population.navigation as AStarNavigationService
	if navigation == null:
		printerr("Expected AStar navigation")
		get_tree().quit(1)
		return
	navigation._window_start_msec = Time.get_ticks_msec()
	navigation._requests_in_window = 0
	# Include a selected 600-unit group so the command burst also exercises HUD
	# signal handling. Flush once after the burst, as the deferred update would.
	start = Time.get_ticks_usec()
	population.set_selection(ids)
	session.hud._on_selection_changed(ids, -1)
	var selection_ms: float = float(Time.get_ticks_usec() - start) / 1000.0
	start = Time.get_ticks_usec()
	var commanded: int = population.command_move(ids, session.grid.cell_to_world(Vector2i(60, 60)))
	var command_ms: float = float(Time.get_ticks_usec() - start) / 1000.0
	var refresh_pending: bool = session.hud._selection_refresh_pending
	start = Time.get_ticks_usec()
	session.hud._flush_selection_refresh()
	var selection_refresh_ms: float = float(Time.get_ticks_usec() - start) / 1000.0
	var expected_activity: String = (
		session
		. hud
		. localization
		. translate("hud.selection.activity", "{idle} idle / {active} active")
		. replace("{idle}", "0")
		. replace("{active}", str(VILLAGERS))
	)
	var selection_current: bool = (
		not session.hud._selection_refresh_pending
		and session.hud.left_labels["profession"].text == expected_activity
	)
	var paths: int = 0
	for id: Variant in ids:
		if not population.get_villager_node(int(id)).path.is_empty():
			paths += 1
	# Simulate five replenished request windows without moving the villagers.
	# This checks retry scheduling progress, not real-time travel or reachability.
	start = Time.get_ticks_usec()
	for _window: int in range(5):
		navigation._window_start_msec = Time.get_ticks_msec()
		navigation._requests_in_window = 0
		population.on_simulation_tick(0.1)
	var retry_ms: float = float(Time.get_ticks_usec() - start) / 1000.0
	var after_retries: int = 0
	for id: Variant in ids:
		if not population.get_villager_node(int(id)).path.is_empty():
			after_retries += 1
	var passed: bool = spawned and ids.size() == VILLAGERS and assigned == VILLAGERS and consistent
	passed = passed and commanded == VILLAGERS and paths > 0 and after_retries > paths
	passed = passed and refresh_pending and selection_current
	print("=== 600-VILLAGER WORKPLACE / PATH REQUEST BURST ===")
	print("workplaces: ", workplace_count, " capacity_each: ", definition.max_workers)
	print(
		"selected: ",
		ids.size(),
		" selection_ms: ",
		snappedf(selection_ms, 0.001),
		" coalesced_refresh_ms: ",
		snappedf(selection_refresh_ms, 0.001)
	)
	print(
		"assigned: ",
		assigned,
		" consistent: ",
		consistent,
		" assignment_ms: ",
		snappedf(assign_ms, 0.001)
	)
	print(
		"commands: ", commanded, " nonempty_paths: ", paths, " no_initial_path: ", commanded - paths
	)
	print(
		"request_cap_per_second: ",
		AStarNavigationService.MAX_REQUESTS_PER_SECOND,
		" command_ms: ",
		snappedf(command_ms, 0.001)
	)
	print(
		"simulated_retry_windows: 5 paths_after_retries: ",
		after_retries,
		" retry_ms: ",
		snappedf(retry_ms, 0.001)
	)
	print("Empty paths include rate-limited and unreachable requests; movement is not measured.")
	print("result: ", "PASS" if passed else "FAIL")
	get_tree().quit(0 if passed else 1)
