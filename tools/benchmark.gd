extends SceneTree
## Rendering and simulation benchmark.
##
##   xvfb-run -a godot4 --path . --rendering-method gl_compatibility --script tools/benchmark.gd -- [--out=path.json] [--frames=240] [--only=3d] [--quality=0..3]
##
## It starts the real game, runs fixed camera scenarios in the 3D view
## view and records engine monitors (frame time, draw calls, objects, texture
## and buffer memory, node count) plus separately timed simulation parts
## (simulation tick, villager movement/animation tick, path queries).
##
## Under a software renderer (llvmpipe) absolute FPS says little about a real
## GPU. Draw calls, objects, primitives, memory and node counts are
## renderer-independent and are the numbers to compare between builds.

var _session: Node = null
var _frames_per_phase: int = 240
var _out_path: String = ""
var _phase: int = -1
var _phase_frame: int = 0
var _warmup: int = 30
var _samples: Dictionary = {}
var _results: Dictionary = {}
var _started: bool = false
var _phases: Array[Dictionary] = []
var _only: String = ""
var _quality: int = -1

const PHASES: Array[Dictionary] = [
	{"name": "3d_overview", "view3d": true, "zoom": 0.6},
	{"name": "3d_close", "view3d": true, "zoom": 1.4},
]


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out_path = arg.substr(6)
		elif arg.begins_with("--quality="):
			_quality = clampi(int(arg.substr(10)), 0, 3)
		elif arg.begins_with("--only="):
			_only = arg.substr(7)
		elif arg.begins_with("--frames="):
			_frames_per_phase = maxi(30, int(arg.substr(9)))
	for cfg: Dictionary in PHASES:
		if _only.is_empty() or String(cfg["name"]).begins_with(_only):
			_phases.append(cfg)
	root.size = Vector2i(1280, 720)
	_session = load("res://scenes/main/Main.tscn").instantiate()
	root.add_child(_session)


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		print("start")
		_session.main_menu.close()
		_populate()
		root.get_node("SimulationManager").set_paused(false)
		_results["static"] = _static_report()
		_results["simulation"] = _simulation_costs()
		_next_phase()
		return false
	_phase_frame += 1
	if _phase_frame > _warmup:
		_sample()
	if _phase_frame >= _warmup + _frames_per_phase:
		_finish_phase()
		_next_phase()
	return _phase >= _phases.size()


func _populate() -> void:
	# A busy settlement: more villagers and an attacking band.
	var keep: Vector2 = _session.military_system.get_keep_position()
	while _session.population_manager.get_population_count() < 60:
		_session.population_manager.create_villager(-1, keep + Vector2(randf_range(-120, 120), randf_range(60, 200)))
	_session.military_system.spawn_raid(10, 0.5, 2)
	# A built-up village: finished buildings of many kinds around the keep.
	var kinds: Array[String] = ["house", "house", "barracks", "granary", "tower", "house", "chapel", "market", "smithy", "house", "workshop", "bakery"]
	var origin: Vector2i = _session.grid.world_to_cell(keep)
	var placed: int = 0
	for ring: int in range(5, 18, 3):
		for dy: int in range(-ring, ring + 1, 4):
			for dx: int in range(-ring, ring + 1, 4):
				if placed >= 40 or maxi(absi(dx), absi(dy)) != ring:
					continue
				var kind: String = kinds[placed % kinds.size()]
				var cell: Vector2i = origin + Vector2i(dx, dy)
				if _session.building_manager.get_definition(kind) != null and bool(_session.building_manager.validate_placement(kind, cell, 0).get("ok", false)):
					_session.building_manager.add_building(kind, cell, 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
					placed += 1
	print("benchmark buildings placed: ", placed)


func _next_phase() -> void:
	print("phase ", _phase + 1, " t=", Time.get_ticks_msec())
	_phase += 1
	_phase_frame = 0
	_samples = {"frame_ms": [], "draw_calls": [], "objects": [], "primitives": [], "process_ms": [], "fps": []}
	if _phase >= _phases.size():
		_write_report()
		quit()
		return
	var cfg: Dictionary = _phases[_phase]
	_session.activate_3d()
	if _quality >= 0:
		_session.view3d.apply_quality(_quality)
	_session.camera_controller.zoom = Vector2(float(cfg["zoom"]), float(cfg["zoom"]))
	_session.camera_controller.center_on(_session.military_system.get_keep_position())


func _sample() -> void:
	_samples["fps"].append(Performance.get_monitor(Performance.TIME_FPS))
	_samples["process_ms"].append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
	_samples["draw_calls"].append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	_samples["objects"].append(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	_samples["primitives"].append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))


func _finish_phase() -> void:
	var entry: Dictionary = {}
	for key: String in _samples.keys():
		entry[key] = _summarize(_samples[key])
	entry["census"] = _census()
	entry["texture_mem_mb"] = Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0
	entry["buffer_mem_mb"] = Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0
	entry["video_mem_mb"] = Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0
	entry["nodes"] = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	entry["objects_total"] = Performance.get_monitor(Performance.OBJECT_COUNT)
	entry["static_mem_mb"] = Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0
	_results[String(_phases[_phase]["name"])] = entry


func _summarize(values: Array) -> Dictionary:
	if values.is_empty():
		return {}
	var sorted_values: Array = values.duplicate()
	sorted_values.sort()
	var total: float = 0.0
	for value: Variant in values:
		total += float(value)
	return {
		"avg": total / float(values.size()),
		"p50": float(sorted_values[sorted_values.size() / 2]),
		"p95": float(sorted_values[int(float(sorted_values.size()) * 0.95)]),
		"max": float(sorted_values[sorted_values.size() - 1]),
	}


func _static_report() -> Dictionary:
	var counts: Dictionary = {}
	var stack: Array[Node] = [_session]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		counts[node.get_class()] = int(counts.get(node.get_class(), 0)) + 1
		for child: Node in node.get_children():
			stack.append(child)
	var top: Array = []
	for key: String in counts.keys():
		top.append([key, counts[key]])
	top.sort_custom(func(a: Array, b: Array) -> bool: return int(a[1]) > int(b[1]))
	var textures: int = 0
	var texture_bytes: int = 0
	return {
		"scene_nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"top_node_classes": top.slice(0, 12),
		"trees": _session.world_manager.trees.size(),
		"buildings": _session.building_manager.get_count(),
		"villagers": _session.population_manager.get_population_count(),
		"enemies": _session.military_system.get_enemy_count(),
	}


func _simulation_costs() -> Dictionary:
	var result: Dictionary = {}
	result["simulation_tick_ms"] = _time_ms(func() -> void: _session._on_simulation_tick(0.1), 60)
	result["population_tick_ms"] = _time_ms(func() -> void: _session.population_manager.on_simulation_tick(0.1), 60)
	result["military_tick_ms"] = _time_ms(func() -> void: _session.military_system.on_simulation_tick(0.1), 60)
	var keep: Vector2 = _session.military_system.get_keep_position()
	result["path_query_ms"] = _time_ms(func() -> void:
		_session.navigation.find_path(keep, keep + Vector2(randf_range(-1500, 1500), randf_range(-1500, 1500))), 100)
	return result


func _time_ms(action: Callable, repeats: int) -> float:
	var start: int = Time.get_ticks_usec()
	for i: int in range(repeats):
		action.call()
	return float(Time.get_ticks_usec() - start) / 1000.0 / float(repeats)


func _write_report() -> void:
	_results["renderer"] = RenderingServer.get_video_adapter_name() + " / " + RenderingServer.get_video_adapter_api_version()
	_results["frames_per_phase"] = _frames_per_phase
	var text: String = JSON.stringify(_results, "\t")
	print("BENCHMARK_RESULT_BEGIN")
	print(text)
	print("BENCHMARK_RESULT_END")
	if not _out_path.is_empty():
		var file: FileAccess = FileAccess.open(_out_path, FileAccess.WRITE)
		if file != null:
			file.store_string(text)


## Visible mesh instances under each top-level child of the 3D view (where the draw calls go).
func _census() -> Dictionary:
	var out: Dictionary = {}
	var view: Node = _session.view3d
	if view == null:
		return out
	for child: Node in view.get_children():
		var meshes: int = 0
		var multi: int = 0
		var stack: Array[Node] = [child]
		while not stack.is_empty():
			var node: Node = stack.pop_back()
			if node is MultiMeshInstance3D and (node as MultiMeshInstance3D).is_visible_in_tree():
				multi += 1
			elif node is MeshInstance3D and (node as MeshInstance3D).is_visible_in_tree():
				meshes += 1
			stack.append_array(node.get_children())
		if meshes + multi > 0:
			out[child.name] = {"meshes": meshes, "multimeshes": multi}
	return out
