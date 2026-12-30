class_name PerfOverlay
extends CanvasLayer
## F3 toggles a small performance read-out: frame rate, frame time (average and worst of the last
## ~2 seconds), draw calls, objects in the frame, the graphics level and the map size. While it is
## open it appends a line every 2 seconds to user://perf_log.csv, so numbers from a real GPU can be
## shared and compared between graphics levels and map sizes.

const HISTORY: int = 120
const LOG_PATH: String = "user://perf_log.csv"
const LOG_EVERY: float = 2.0
const LOG_HEADER: String = "time_s,fps,avg_ms,worst_ms,draw_calls,objects,primitives,graphics,map_cells,villagers,buildings,render_cpu_ms,render_gpu_ms,engine_frame_ms,debug_build,renderer,resolution"

var session: Node = null
var _label: Label = null
var _times: PackedFloat32Array = PackedFloat32Array()
var _next: int = 0
var _text_clock: float = 0.0
var _log_clock: float = 0.0
var _elapsed: float = 0.0
var last_text: String = ""
var last_log_line: String = ""
## F4 cost probe: switches one thing off at a time and records the GPU time, so the table says what the
## frame is spent on. `_probe_step` is -1 when idle.
const PROBE_NAMES: Array[String] = ["everything on", "no shadows", "no glow / ambient occlusion", "no ground", "no water", "no buildings", "no trees and rocks", "no grass and flowers", "no people", "half resolution", "no 3D at all"]
const PROBE_SETTLE: float = 3.0
const PROBE_SAMPLE: float = 4.0
var _probe_step: int = -1
var _last_usec: int = 0
## F5 script probe: stops one part of the game at a time (its _process and _physics_process) and records the
## frame time, so the table names which part of the game's own code the frame goes to.
var _sp_targets: Array[Node] = []
var _sp_modes: Array[int] = []
var _sp_step: int = -1
var _chain_all: bool = false
var _sp_clock: float = 0.0
var _sp_ms: float = 0.0
var _sp_n: int = 0
var sp_results: Array[float] = []
var sp_text: String = ""
var _probe_clock: float = 0.0
var _probe_gpu: float = 0.0
var _probe_n: int = 0
var probe_results: Array[float] = []
var probe_gpu_results: Array[float] = []
var _probe_ms: float = 0.0
var _probe_saved: Dictionary = {}
var probe_text: String = ""


func _ready() -> void:
	layer = 120
	name = "PerfOverlay"
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.position = Vector2(10, 74)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.03, 0.05, 0.72)
	style.set_content_margin_all(6)
	panel.add_theme_stylebox_override("panel", style)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 13)
	_label.add_theme_color_override("font_color", Color(0.85, 0.95, 0.8))
	panel.add_child(_label)
	add_child(panel)
	visible = false
	_times.resize(HISTORY)
	set_process(false)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_F3:
		toggle()
		get_viewport().set_input_as_handled()
	elif key != null and key.pressed and not key.echo and key.keycode == KEY_F4 and visible and _probe_step < 0 and _sp_step < 0:
		start_probe()
		get_viewport().set_input_as_handled()
	elif key != null and key.pressed and not key.echo and key.keycode == KEY_F6 and visible and _probe_step < 0 and _sp_step < 0:
		start_full_report()
		get_viewport().set_input_as_handled()
	elif key != null and key.pressed and not key.echo and key.keycode == KEY_F5 and visible and _probe_step < 0 and _sp_step < 0:
		start_script_probe()
		get_viewport().set_input_as_handled()


func toggle() -> void:
	visible = not visible
	set_process(visible)
	_last_usec = 0
	if not visible:
		_chain_all = false
	if not visible and _probe_step >= 0:
		_probe_restore()
		_probe_step = -1
	if not visible and _sp_step >= 0:
		var stopped: int = _sp_step - 1
		if not _sp_modes.is_empty() and stopped >= 0 and stopped < _sp_targets.size() and is_instance_valid(_sp_targets[stopped]):
			_sp_targets[stopped].process_mode = _sp_modes[0] as Node.ProcessMode
		_sp_modes.clear()
		_sp_step = -1
	# Ask the renderer to time itself (CPU side and GPU side), so the read-out can tell which one is slow.
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), visible)
	if visible:
		_log_clock = LOG_EVERY


func _process(delta: float) -> void:
	# The engine clamps `delta` to 8 physics steps (133 ms), which hid how slow frames really were: time
	# the frames with the wall clock instead.
	var now: int = Time.get_ticks_usec()
	var real_ms: float = float(now - _last_usec) / 1000.0 if _last_usec > 0 else delta * 1000.0
	_last_usec = now
	# The probe runs on real time: the engine's `delta` is capped at 133 ms, which stretched an 80 second
	# probe into ten minutes on a machine running at one frame a second.
	_run_probe(minf(real_ms, 5000.0) / 1000.0)
	_run_script_probe(minf(real_ms, 5000.0) / 1000.0)
	_times[_next] = minf(real_ms, 5000.0)
	_next = (_next + 1) % HISTORY
	_elapsed += delta
	_text_clock += delta
	_log_clock += delta
	if _text_clock >= 0.25:
		_text_clock = 0.0
		last_text = report_text()
		if _label != null:
			_label.text = last_text
	if _log_clock >= LOG_EVERY:
		_log_clock = 0.0
		_append_log()


func start_probe() -> void:
	probe_results.clear()
	probe_gpu_results.clear()
	_probe_ms = 0.0
	probe_text = ""
	_probe_step = 0
	_probe_clock = 0.0
	_probe_gpu = 0.0
	_probe_n = 0
	_probe_apply(0)


func _probe_view() -> Variant:
	return session.get("view3d") if session != null else null


## Switches the thing named by step `i` off (and the previous one back on).
func _probe_apply(i: int) -> void:
	var view: Variant = _probe_view()
	if view == null:
		return
	_probe_restore()
	match i:
		1:
			if view.sun != null:
				_probe_saved["shadow"] = view.sun.shadow_enabled
				view.sun.shadow_enabled = false
		2:
			var env: Environment = view.world_environment.environment
			_probe_saved["glow"] = env.glow_enabled
			_probe_saved["ssao"] = env.ssao_enabled
			env.glow_enabled = false
			env.ssao_enabled = false
		3:
			_probe_hide(view._renderer._ground if view._renderer != null else null)
		4:
			_probe_hide(view._renderer._water if view._renderer != null else null)
		5:
			_probe_hide(view._building_root)
		6:
			_probe_hide(view._resource_root)
		7:
			_probe_hide(view._decor_root)
		8:
			_probe_hide(view._people_root)
		9:
			_probe_saved["scale"] = get_viewport().scaling_3d_scale
			get_viewport().scaling_3d_scale = 0.5
		10:
			_probe_saved["disable_3d"] = get_viewport().disable_3d
			get_viewport().disable_3d = true


func _probe_hide(node: Node3D) -> void:
	if node != null:
		_probe_saved["node"] = node
		node.visible = false


func _probe_restore() -> void:
	var view: Variant = _probe_view()
	if view == null:
		_probe_saved.clear()
		return
	if _probe_saved.has("shadow"):
		view.sun.shadow_enabled = bool(_probe_saved["shadow"])
	if _probe_saved.has("glow"):
		var env: Environment = view.world_environment.environment
		env.glow_enabled = bool(_probe_saved["glow"])
		env.ssao_enabled = bool(_probe_saved["ssao"])
	if _probe_saved.has("node") and is_instance_valid(_probe_saved["node"]):
		(_probe_saved["node"] as Node3D).visible = true
	if _probe_saved.has("scale"):
		get_viewport().scaling_3d_scale = float(_probe_saved["scale"])
	if _probe_saved.has("disable_3d"):
		get_viewport().disable_3d = bool(_probe_saved["disable_3d"])
	_probe_saved.clear()


func _run_probe(delta: float) -> void:
	if _probe_step < 0:
		return
	_probe_clock += delta
	if _probe_clock < PROBE_SETTLE:
		return
	_probe_gpu += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	_probe_ms += _times[(_next + HISTORY - 1) % HISTORY]
	_probe_n += 1
	if _probe_clock < PROBE_SETTLE + PROBE_SAMPLE:
		return
	probe_results.append(_probe_ms / float(maxi(1, _probe_n)))
	probe_gpu_results.append(_probe_gpu / float(maxi(1, _probe_n)))
	_probe_ms = 0.0
	_probe_step += 1
	_probe_clock = 0.0
	_probe_gpu = 0.0
	_probe_n = 0
	if _probe_step >= PROBE_NAMES.size():
		_probe_restore()
		_probe_step = -1
		probe_text = format_probe(probe_results, probe_gpu_results)
		probe_text += "\nsaved to " + ProjectSettings.globalize_path("user://perf_probe.txt")
		print("COST PROBE\n", probe_text)
		var file: FileAccess = FileAccess.open("user://perf_probe.txt", FileAccess.WRITE)
		if file != null:
			file.store_string(probe_text + "\n")
			file.close()
		if _chain_all:
			start_script_probe()
		return
	_probe_apply(_probe_step)


## F6: the drawing probe, then the game-code probe, then one file with everything (about two minutes).
func start_full_report() -> void:
	_chain_all = true
	start_probe()


func full_report_text() -> String:
	var counts: Dictionary = _counts()
	var lines: PackedStringArray = PackedStringArray(["AGE OF HUMANS performance report", timing_text().replace("\n", " | ")])
	lines.append("map %s x %s · villagers %s · buildings %s" % [counts.get("cells", "?"), counts.get("cells", "?"), counts.get("villagers", "?"), counts.get("buildings", "?")])
	lines.append("")
	lines.append("DRAWING (F4):")
	lines.append(probe_text)
	lines.append("")
	lines.append("GAME CODE (F5):")
	lines.append(sp_text)
	return "\n".join(lines)


func start_script_probe() -> void:
	_sp_targets.clear()
	sp_results.clear()
	sp_text = ""
	var main: Node = session.get_parent() if session != null else null
	var tree_root: Node = get_tree().root
	for holder: Node in [session, main, tree_root]:
		if holder == null:
			continue
		for child: Node in holder.get_children():
			if child == self or child.is_ancestor_of(self) or _sp_targets.has(child) or child == main or child == session:
				continue
			if child is Window or child is Viewport:
				continue
			_sp_targets.append(child)
	_sp_step = 0
	_sp_clock = 0.0
	_sp_ms = 0.0
	_sp_n = 0
	_sp_apply(-1)


## Step `i`: everything runs (-1 = baseline is recorded first as target index -1 via step 0).
func _sp_apply(index: int) -> void:
	_sp_restore()
	if index >= 0 and index < _sp_targets.size():
		var node: Node = _sp_targets[index]
		if is_instance_valid(node):
			_sp_modes.clear()
			_sp_modes.append(node.process_mode)
			node.process_mode = Node.PROCESS_MODE_DISABLED


func _sp_restore() -> void:
	if _sp_modes.is_empty():
		return
	var index: int = _sp_step - 2  # step 0 = baseline, step k stopped target k-1; the previous one is k-2
	if index >= 0 and index < _sp_targets.size() and is_instance_valid(_sp_targets[index]):
		_sp_targets[index].process_mode = _sp_modes[0] as Node.ProcessMode
	_sp_modes.clear()


func _run_script_probe(delta: float) -> void:
	if _sp_step < 0:
		return
	_sp_clock += delta
	if _sp_clock < PROBE_SETTLE:
		return
	_sp_ms += _times[(_next + HISTORY - 1) % HISTORY]
	_sp_n += 1
	if _sp_clock < PROBE_SETTLE + 2.5:
		return
	sp_results.append(_sp_ms / float(maxi(1, _sp_n)))
	_sp_step += 1
	_sp_clock = 0.0
	_sp_ms = 0.0
	_sp_n = 0
	if _sp_step > _sp_targets.size():
		_sp_restore_all()
		_sp_step = -1
		sp_text = format_script_probe(sp_results, _sp_targets)
		print("SCRIPT PROBE\n", sp_text)
		var file: FileAccess = FileAccess.open("user://perf_script_probe.txt", FileAccess.WRITE)
		if file != null:
			file.store_string(sp_text + "\n")
			file.close()
		if _chain_all:
			_chain_all = false
			var report: FileAccess = FileAccess.open("user://perf_report.txt", FileAccess.WRITE)
			if report != null:
				report.store_string(full_report_text() + "\n")
				report.close()
			sp_text += "\nsaved to " + ProjectSettings.globalize_path("user://perf_report.txt")
		return
	_sp_apply(_sp_step - 1)


func _sp_restore_all() -> void:
	# a stopped node is always put back: the one stopped by the step that just ended
	var index: int = _sp_step - 2
	if not _sp_modes.is_empty() and index >= 0 and index < _sp_targets.size() and is_instance_valid(_sp_targets[index]):
		_sp_targets[index].process_mode = _sp_modes[0] as Node.ProcessMode
	_sp_modes.clear()


## The script probe table, biggest saving first.
static func format_script_probe(results: Array[float], targets: Array[Node]) -> String:
	if results.is_empty():
		return ""
	var base: float = results[0]
	var rows: Array = []
	for i: int in range(1, mini(results.size(), targets.size() + 1)):
		var name_text: String = String(targets[i - 1].name) if is_instance_valid(targets[i - 1]) else "?"
		rows.append([base - results[i], name_text, results[i]])
	rows.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) > float(y[0]))
	var lines: PackedStringArray = PackedStringArray(["everything running: frame %.0f ms" % base])
	for row: Array in rows:
		lines.append("%-30s stopped: frame %5.0f ms (saves %.0f)" % [row[1], row[2], row[0]])
	return "\n".join(lines)


## One line per probe step: GPU time and how much less than "everything on" it is.
static func format_probe(results: Array[float], gpu: Array[float] = []) -> String:
	var lines: PackedStringArray = PackedStringArray()
	if results.is_empty():
		return ""
	var base: float = results[0]
	for i: int in range(mini(results.size(), PROBE_NAMES.size())):
		var gpu_text: String = "  gpu %.0f" % gpu[i] if i < gpu.size() else ""
		if i == 0:
			lines.append("%-28s frame %5.0f ms%s" % [PROBE_NAMES[0], base, gpu_text])
		else:
			lines.append("%-28s frame %5.0f ms (saves %.0f)%s" % [PROBE_NAMES[i], results[i], base - results[i], gpu_text])
	return "\n".join(lines)


## Average and worst frame time (ms) and the frame rate that average gives. Zero entries are unused.
static func summarize(times: PackedFloat32Array) -> Dictionary:
	var total: float = 0.0
	var worst: float = 0.0
	var count: int = 0
	for value: float in times:
		if value <= 0.0:
			continue
		total += value
		worst = maxf(worst, value)
		count += 1
	if count == 0:
		return {"avg_ms": 0.0, "worst_ms": 0.0, "fps": 0.0}
	var average: float = total / float(count)
	return {"avg_ms": average, "worst_ms": worst, "fps": 1000.0 / average}


func _graphics_name() -> String:
	var view: Variant = session.get("view3d") if session != null else null
	if view == null:
		return "?"
	return GraphicsQuality.NAMES[clampi(int(view.quality), 0, GraphicsQuality.NAMES.size() - 1)]


func _counts() -> Dictionary:
	var out: Dictionary = {"cells": 0, "villagers": 0, "buildings": 0}
	if session == null:
		return out
	var grid: Variant = session.get("grid")
	if grid != null:
		out["cells"] = int(grid.size.x)
	var population: Variant = session.get("population_manager")
	if population != null:
		out["villagers"] = int((population.villagers as Dictionary).size())
	var buildings: Variant = session.get("building_manager")
	if buildings != null:
		out["buildings"] = int((buildings.instances as Dictionary).size())
	return out


## "render cpu 4.1 ms · gpu 118.0 ms · scripts 3.2 ms": whichever is near the frame time is the bottleneck.
func timing_text() -> String:
	var rid: RID = get_viewport().get_viewport_rid()
	var build: String = "DEBUG build" if OS.is_debug_build() else "release build"
	return "render cpu %.1f ms   gpu %.1f ms   frame %.1f ms\n%s\n%s · %s · %dx%d" % [
		RenderingServer.viewport_get_measured_render_time_cpu(rid), RenderingServer.viewport_get_measured_render_time_gpu(rid),
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, RenderingServer.get_video_adapter_name() + " (" + RenderingServer.get_video_adapter_vendor() + ")", build,
		RenderingServer.get_current_rendering_method(), get_viewport().get_visible_rect().size.x, get_viewport().get_visible_rect().size.y]


func report_text() -> String:
	var stats: Dictionary = summarize(_times)
	var counts: Dictionary = _counts()
	var probe_line: String = ""
	if _probe_step >= 0:
		probe_line = "\nCOST PROBE running: %s (%d/%d)..." % [PROBE_NAMES[_probe_step], _probe_step + 1, PROBE_NAMES.size()]
	elif _sp_step >= 0:
		probe_line = "\nSCRIPT PROBE running (%d/%d)..." % [_sp_step, _sp_targets.size() + 1]
	elif sp_text != "":
		probe_line = "\n" + sp_text
	elif probe_text != "":
		probe_line = "\n" + probe_text
	else:
		probe_line = "\nF4: what the drawing costs (80 s)   F5: what the game code costs   F6: both, one file"
	var view: Variant = _probe_view()
	if view != null and String(view.auto_lowered) != "":
		probe_line = "\n" + String(view.auto_lowered) + probe_line
	return "%d FPS   %.1f ms (worst %.1f)\ndraw calls %d   objects %d   triangles %dk\ngraphics: %s   map: %d x %d\nvillagers %d   buildings %d\n%s%s\nF3 hides · log: %s" % [
		roundi(float(stats["fps"])), float(stats["avg_ms"]), float(stats["worst_ms"]),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)) / 1000,
		_graphics_name(), int(counts["cells"]), int(counts["cells"]),
		int(counts["villagers"]), int(counts["buildings"]), timing_text(), probe_line, "perf_log.csv"]


func csv_line() -> String:
	var stats: Dictionary = summarize(_times)
	var counts: Dictionary = _counts()
	var rid: RID = get_viewport().get_viewport_rid()
	return "%.1f,%.1f,%.2f,%.2f,%d,%d,%d,%s,%d,%d,%d,%.2f,%.2f,%.2f,%s,%s,%dx%d" % [
		_elapsed, float(stats["fps"]), float(stats["avg_ms"]), float(stats["worst_ms"]),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		_graphics_name(), int(counts["cells"]), int(counts["villagers"]), int(counts["buildings"]),
		RenderingServer.viewport_get_measured_render_time_cpu(rid), RenderingServer.viewport_get_measured_render_time_gpu(rid),
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, str(OS.is_debug_build()), RenderingServer.get_current_rendering_method(),
		get_viewport().get_visible_rect().size.x, get_viewport().get_visible_rect().size.y]


func _append_log() -> void:
	var fresh: bool = not FileAccess.file_exists(LOG_PATH)
	var file: FileAccess = FileAccess.open(LOG_PATH, FileAccess.READ_WRITE if not fresh else FileAccess.WRITE)
	if file == null:
		return
	if fresh:
		file.store_line(LOG_HEADER)
	else:
		file.seek_end()
	last_log_line = csv_line()
	file.store_line(last_log_line)
	file.close()
