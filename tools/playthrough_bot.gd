# Scripted play-through bot for balance checks:
#   godot4 --headless --rendering-method dummy --audio-driver Dummy --path . res://tools/PlaythroughBot.tscn -- 60
extends Node
# Scripted play-through bot. Args after "--": days [shots]
var session: GameSession
var sim: Node
var log_lines: Array = []
var notes: Array = []
var started := false
var day_seen := 0
var want_shots := false
var max_days := 80
var plan := ["woodcutter","house","farm","house","mill","bakery","quarry","house","woodcutter","farm","house","storage","granary","market","house","sheep_pen","house","barracks","tower","house","house","fishing_hut","hunting_lodge","iron_mine","smithy","house","farm","house","pasture","orchard"]
var plan_i := 0
var shot_days := [22]
var raid_called := false
var frames := 0

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: max_days = int(args[0])
	want_shots = args.size() > 1

func _process(_d: float) -> void:
	if not started:
		started = true
		session = load("res://scenes/main/Main.tscn").instantiate() as GameSession
		add_child(session)
		return
	if sim == null:
		sim = get_node("/root/SimulationManager")
		var bus: Node = get_node("/root/EventBus")
		Signal(bus, "notification").connect(func(t, k): notes.append("d%d: %s" % [day_seen, t]))
		session.hud.set_process(true)
		sim.set_speed(4.0)
		return
	frames += 1
	if frames % 30 == 0: _decide()
	var day: int = int(session.calendar_manager.serialize().get("day", 1)) + 30 * _season_index() + 120 * (int(session.calendar_manager.serialize().get("year", 1)) - 1)
	if day != day_seen:
		day_seen = day
		_report(day)
		if day == 22:
			session.garrison_system.ring_bell()
		if day == 23:
			print("BELL inside=", session.garrison_system.total_inside(), " heading=", session.garrison_system.heading.size(), " pop=", session.population_manager.get_population_count())
			for v: Villager in session.population_manager.get_all_nodes():
				var gid: int = session.garrison_system.building_of(v.data.id)
				print("  V", v.data.id, " prof=", v.data.profession_id, " act=", v.data.activity, " inside=", gid, " heading=", session.garrison_system.heading.get(v.data.id, "-"), " pos=", v.global_position.round(), " path=", v.path.size())
		if want_shots and day in shot_days: _shot(day)
		if day == 40 and not raid_called and session.raid_system.enabled:
			pass
	if day_seen >= max_days or session.ending_system.dismissed or _ended:
		_finish()
	return

var _ended := false
func _season_index() -> int:
	var s: String = String(session.calendar_manager.serialize().get("season","spring"))
	return ["spring","summer","autumn","winter"].find(s)

func _shot(day: int) -> void:
	session.set_view_3d(true)
	get_tree().root.get_texture().get_image().save_png("/tmp/play/day%d_3d.png" % day)
	session.set_view_3d(false)
	get_tree().root.get_texture().get_image().save_png("/tmp/play/day%d_2d.png" % day)

func _count(id: String, done_only := true) -> int:
	var n := 0
	for b: BuildingInstance in session.building_manager.get_all():
		if b.definition_id == id and (b.is_complete() or not done_only): n += 1
	return n

func _decide() -> void:
	var inv: Dictionary = session.resource_manager.get_snapshot()
	# keep building: next planned
	var pending := 0
	for b: BuildingInstance in session.building_manager.get_all():
		if not b.is_complete(): pending += 1
	if pending < 2 and plan_i < plan.size():
		var id: String = plan[plan_i]
		var def: BuildingDefinition = session.building_manager.get_definition(id)
		if def != null and int(inv.get("wood",0)) >= int(def.costs.get("wood",0)) + 10 and int(inv.get("stone",0)) >= int(def.costs.get("stone",0)):
			var site := _site(id)
			if site.x >= 0:
				var r: Dictionary = session.construction_manager.place_building(id, site, 0, [])
				if bool(r.get("ok", false)): plan_i += 1
				else: notes.append("PLACE FAIL %s %s" % [id, r.get("reason","")])
			else:
				notes.append("NO SITE for %s" % id); plan_i += 1
	# staff finished buildings
	var idle: Array[int] = session.population_manager.get_idle_ids()
	# if buildings need staff, free up gatherers (keep 2 choppers)
	var gatherers: Array[int] = []
	for v: Villager in session.population_manager.get_all_nodes():
		if v.data.profession_id == "woodcutter" and v.data.workplace_id < 0 and session.workplace_system.get_assignment(v.data.id) < 0: gatherers.append(v.data.id)
	var spare: Array[int] = idle.duplicate()
	for i in range(maxi(0, gatherers.size() - 2)): spare.append(gatherers[i])
	idle = spare
	for b: BuildingInstance in session.building_manager.get_all():
		if idle.is_empty(): break
		if not b.is_complete(): continue
		if b.definition_id in ["house","keep","wall","gate","storage","granary","tower","market"] and b.definition_id != "market": continue
		var wp: Dictionary = session.workplace_system.get_workplace(b.id)
		var cap := 0
		var have := 0
		if b.definition_id in ["woodcutter", "barracks"]:
			continue
		elif not wp.is_empty():
			var wd: WorkplaceDefinition = session.workplace_system.get_definition(String(wp.get("definition_id","")))
			cap = wd.max_workers; have = (wp.get("workers", []) as Array).size()
		if have < cap:
			var take: Array[int] = [idle.pop_front()]
			session._assign_workers_to(b.id, take)
	# leftover idle villagers chop wood
	idle = session.population_manager.get_idle_ids()
	if not idle.is_empty():
		var origin := session.config.get_vector2i("world.spawn_origin", Vector2i(59, 65))
		var tcell: Vector2i = session.woodcutting_system.find_nearest_tree(origin, 24)
		if tcell.x >= 0:
			session.population_manager.command_gather(idle, tcell)
	# grow population
	if int(inv.get("food",0)) > 80 and session.growth_system.can_train().get("ok", false):
		session._on_train_villager()

func _site(id: String) -> Vector2i:
	var def: BuildingDefinition = session.building_manager.get_definition(id)
	var keep := session.config.get_vector2i("world.spawn_origin", Vector2i(59, 65))
	var best := Vector2i(-1,-1)
	for radius in range(4, 30):
		for y in range(keep.y - radius, keep.y + radius + 1):
			for x in range(keep.x - radius, keep.x + radius + 1):
				if maxi(absi(x-keep.x), absi(y-keep.y)) != radius: continue
				var c := Vector2i(x, y)
				if (x + y) % 2 != 0 and id != "farm": pass
				if bool(session.building_manager.validate_placement(id, c, 0).get("ok", false)) and not session.world_manager.has_tree(c):
					return c
	return best

func _dump(day: int) -> void:
	var origin: Vector2 = session.grid.cell_to_world(session.config.get_vector2i("world.spawn_origin", Vector2i(59, 65)))
	for v: Villager in session.population_manager.get_all_nodes():
		var t = v.data.current_task
		print("  V%d act=%d prof=%s pos=%s dist_keep=%.0f task=%s" % [v.data.id, v.data.activity, v.data.profession_id, v.global_position.round(), v.global_position.distance_to(origin), str(t.serialize()) if t else "none"])
	print("  nearest tree cell: ", session.woodcutting_system.find_nearest_tree(session.config.get_vector2i("world.spawn_origin", Vector2i(59, 65)), 24))

func _report(day: int) -> void:
	if day in [12, 24, 36]:
		for b: BuildingInstance in session.building_manager.get_all():
			var wp: Dictionary = session.workplace_system.get_workplace(b.id)
			if not wp.is_empty():
				print("  WP %s workers=%s progress=%.2f" % [b.definition_id, str(wp.get("workers", [])), session.workplace_system.get_progress(b.id)])
		var counts := {}
		for v: Villager in session.population_manager.get_all_nodes():
			var k := "%s/act%d" % [v.data.profession_id, v.data.activity]
			counts[k] = int(counts.get(k, 0)) + 1
		print("  villagers: ", counts)
		for b2: BuildingInstance in session.building_manager.get_all():
			if not b2.is_complete():
				print("  INCOMPLETE ", b2.definition_id, " ", b2.origin, " state=", b2.state)
	var inv: Dictionary = session.resource_manager.get_snapshot()
	var pop := session.population_manager.get_population_count()
	var pr := session.popularity_system.popularity if session.popularity_system else -1.0
	if day % 12 == 0: print("  SPACE wood=", session.resource_manager.get_space("wood"), " stone=", session.resource_manager.get_space("stone"))
	var line := "day %3d pop %2d idle %2d wood %3d stone %3d food %3d bread %3d meat %3d gold %3d pop%% %.0f bld %d raiders %d wave %d" % [day, pop, session.population_manager.get_idle_ids().size(), inv.get("wood",0), inv.get("stone",0), inv.get("food",0), inv.get("bread",0), inv.get("meat",0), inv.get("gold",0), pr, session.building_manager.get_all().size(), session.military_system.enemies.size(), session.raid_system.wave]
	print(line)

func _finish() -> void:
	print("--- NOTES (first 60 / unique) ---")
	var seen := {}
	for n in notes:
		var k: String = String(n).substr(String(n).find(":")+2)
		if seen.has(k): seen[k] += 1
		else: seen[k] = 1
	for k in seen: print(seen[k], "x ", k)
	var counts := {}
	for b: BuildingInstance in session.building_manager.get_all():
		counts[b.definition_id] = int(counts.get(b.definition_id,0)) + 1
	print("buildings: ", counts)
	get_tree().quit()
