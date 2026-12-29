extends SceneTree
## Behaviour soak: grows a developed colony by running the real simulation for several in-game years with the
## player's economy on auto-staff, then writes it to the "bench" save slot. Used to benchmark
## loading and to feed behaviour soaks. Usage:
##   godot4 --headless --rendering-method dummy --path . --script tools/build_colony.gd -- years=4 seed=7 [save=1]
## Prints the behaviour recorder's report, periodic population and a death/notification log.
var n := 0
var session
var years := 4
var lords := 0
var map_type := "classic"
var start_season := ""
var stride := 5
var trace_id := -1
var drain := false
var limit_value := 0
var areas_on := false
var home_visits := false
var sleep_on := false
var watch_id := -1
var watch_from := 0
var scale := 1
var army := 0
var research_on := false
var probe_id := -1
var mode := ""
var level := 1
var map_seed := 7
var _sim: Node
var _built := false
var save_at_end := false
var days_limit := -1
var speed := 8.0
var dump := false
var log_id := -1
var log_lines: Array = []
var deaths := 0

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("mode="): mode = a.substr(5)
		if a.begins_with("probe="): probe_id = int(a.substr(6))
		if a.begins_with("army="): army = int(a.substr(5))
		if a.begins_with("research=1"): research_on = true
		if a.begins_with("scale="): scale = int(a.substr(6))
		if a.begins_with("limit="): limit_value = int(a.substr(6))
		if a.begins_with("areas=1"): areas_on = true
		if a.begins_with("home=1"): home_visits = true
		if a.begins_with("sleep=1"): sleep_on = true
		if a.begins_with("watch="): watch_id = int(a.substr(6))
		if a.begins_with("from="): watch_from = int(a.substr(5))
		if a.begins_with("drain=1"): drain = true
		if a.begins_with("trace="): trace_id = int(a.substr(6))
		if a.begins_with("stride="): stride = int(a.substr(7))
		if a.begins_with("lords="): lords = int(a.substr(6))
		if a.begins_with("map="): map_type = a.substr(4)
		if a.begins_with("size="): load("res://scripts/world/MapSizes.gd").forced_index = int(a.substr(5))
		if a.begins_with("season="): start_season = a.substr(7)
		if a.begins_with("level="): level = int(a.substr(6))
		if a.begins_with("years="): years = int(a.substr(6))
		if a.begins_with("seed="): map_seed = int(a.substr(5))
		if a == "save=1": save_at_end = true
		if a.begins_with("days="): days_limit = int(a.substr(5))
		if a == "dump=1": dump = true
		if a.begins_with("log="): log_id = int(a.substr(4))
		if a.begins_with("speed="): speed = float(a.substr(6))

func _free_cell(id: String, around: Vector2i, from_radius: int = 3) -> Vector2i:
	for radius in range(from_radius, 30):
		for y in range(around.y - radius, around.y + radius + 1):
			for x in range(around.x - radius, around.x + radius + 1):
				var cell := Vector2i(x, y)
				if (x - around.x) % stride != 0 or (y - around.y) % stride != 0: continue
				if bool(session.building_manager.validate_placement(id, cell, 0).get("ok", false)) and not session.world_manager.has_tree(cell):
					return cell
	return Vector2i(-1, -1)

func _process(_d) -> bool:
	n += 1
	if n == 1: root.add_child(load("res://scenes/main/Main.tscn").instantiate())
	if n == 3:
		for c in root.get_children():
			if c.get("session") != null: session = c.get("session")
		session.main_menu.close(); session.hud.tutorial_dialog.close_modal()
		session.next_map_type = map_type
		session.next_start_season = start_season
		if mode != "": session.start_mode(mode, map_seed, level, maxi(lords, 2), -1, "", 0)
		elif lords > 0: session.start_rival_game(map_seed, level, lords)
		else: session.start_new_game(map_seed)
		_sim = root.get_node("SimulationManager")
		session.behavior_recorder.enabled = true
		session.daily_life.auto_home_visits = home_visits
		session.daily_life.sleep_enabled = sleep_on
		Signal(root.get_node("EventBus"), "notification").connect(func(text, kind): if String(text).findn("die") >= 0 or String(text).findn("starv") >= 0 or String(text).findn("fell") >= 0 or String(text).findn("lost") >= 0 or String(text).findn("raid") >= 0 or String(text).findn("attack") >= 0 or String(text).findn("left the") >= 0 or String(text).findn("age.") >= 0 or String(text).findn("born") >= 0 or String(text).findn("starv") >= 0: log_lines.append("day %d: %s" % [session.calendar_manager.clock.total_days, text]))
		session.autosave_suspended = true
		_sim.set_speed(speed)
	if n == 5 and not _built:
		_built = true
		var centre: Vector2i = session.config.get_vector2i("world.spawn_origin", Vector2i(59, 65))
		session.peaceful = false
		for r in ["wood", "stone", "iron", "gold", "food", "bread", "wheat", "flour", "tools"]:
			session.resource_manager.credit(r, 4000, "bench:" + r)
		var plan := {"house": 8, "farm": 3, "woodcutter": 2, "storage": 1, "granary": 1, "quarry": 1, "market": 1, "tavern": 1, "chapel": 1, "well": 2, "bakery": 1, "mill": 1, "barracks": 1, "tower": 3, "tech_center": 1}
		for id in plan.keys():
			for i in range(int(plan[id]) * scale):
				var cell := _free_cell(id, centre)
				if cell.x < 0: continue
				var placed = session.building_manager.add_building(id, cell, 0, GameEnums.BuildingState.UNDER_CONSTRUCTION, true, 0.0)
				if placed != null: session.building_manager.complete_building(placed.id)
		if mode == "naval":
			var docked := false
			for rot in range(4):
				for y in range(0, 128):
					if docked: break
					for x in range(0, 128):
						var c := Vector2i(x, y)
						if bool(session.building_manager.validate_placement("dock", c, rot).get("ok", false)):
							var d = session.building_manager.add_building("dock", c, rot, GameEnums.BuildingState.UNDER_CONSTRUCTION, true, 0.0)
							if d != null:
								session.building_manager.complete_building(d.id); docked = true; print("DOCK placed at ", c, " order=", session.ship_system.order(d.id, "fishing_boat"))
							break
			if not docked: print("DOCK none valid")
		if limit_value > 0:
			for rid in session.resource_manager.definitions.keys():
				session.workplace_system.limits.set_mode(String(rid), 1)
				session.workplace_system.limits.set_target(String(rid), limit_value)
		if areas_on:
			var wa = session.work_area_system
			for k in wa.KINDS.keys():
				var cc: Vector2 = session.world_manager.grid.cell_to_world(centre + Vector2i(randi_range(-12, 12), randi_range(-12, 12)))
				print("AREA ", k, " id=", wa.add_area(String(k), cc))
		session.workplace_system.auto_staff()
	if n > 5:
		_sim.advance_real_seconds(1.0 / 60.0)  # movement runs per physics frame, so the clock must keep pace
		if trace_id >= 0 and n % 12 == 0:
			var tn = session.population_manager.get_villager_node(trace_id)
			if tn != null and tn.data.life_state != "":
				var tt = tn.data.current_task
				print("TRACE p=%.2f %s pos=(%d,%d) dest=%s act=%d path=%d" % [session.daily_life.day_progress(), tn.data.life_state, tn.global_position.x, tn.global_position.y, (tt.destination if tt != null else "-"), tn.data.activity, tn.remaining_path().size()])
		if watch_id >= 0 and n % 30 == 0 and session.calendar_manager.clock.total_days >= watch_from and session.calendar_manager.clock.total_days < watch_from + 1:
			var wn = session.population_manager.get_villager_node(watch_id)
			if wn != null:
				var wt = wn.data.current_task
				print("WATCH d=%d p=%.3f act=%d task=%s tgt=%s pos=(%d,%d) path=%d vis=%s wp=%d" % [session.calendar_manager.clock.total_days, session.daily_life.day_progress(), wn.data.activity, (wt.label if wt != null else "-"), (wt.target_cell if wt != null else "-"), wn.global_position.x, wn.global_position.y, wn.remaining_path().size(), wn.visible, wn.data.workplace_id])
		if drain and n % 300 == 0:
			for rid in ["wood", "stone", "iron", "food", "meat", "fish", "apples"]:
				session.resource_manager.debit(rid, mini(session.resource_manager.get_quantity(rid), 6), "drain:%d" % n)
		if n % 1800 == 0:
			session.workplace_system.auto_staff()
			if areas_on:
				var ids: Array = []
				for node in session.population_manager.get_all_nodes():
					if node.data.life_stage == GameEnums.LifeStage.ADULT and node.data.profession_id != "soldier": ids.append(node.data.id)
				var wa2 = session.work_area_system
				for i in range(mini(6, ids.size())):
					session.workplace_system.unassign(int(ids[i]))
					wa2.assign_villagers(1 if i % 2 == 0 else 2, [int(ids[i])])
			_grow_army_and_research()
			var cal = session.calendar_manager
			var rv := []
			for lord in session.rival_council.lords:
				if lord.active: rv.append("%s: structures=%d soldiers=%d trained=%d built=%d rebuilt=%d" % [lord.get("lord_name") if lord.get("lord_name") != null else "lord", lord.base.structures.size(), lord.base.soldiers, lord.base.trained_total, lord.base.built_total, lord.base.rebuilt_total])
			print("RIVALS day=", cal.clock.total_days, " ", rv)
			_audit_economy()
			if probe_id >= 0: _probe(probe_id)
			print("MEM day=", cal.clock.total_days, " mb=", snappedf(OS.get_static_memory_usage() / 1048576.0, 0.1), " nodes=", int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
			print("BUILD day=", cal.clock.total_days, " pop=", session.population_manager.get_population_count(), " buildings=", session.building_manager.get_count())
		var target_days: int = days_limit if days_limit > 0 else years * 4 * session.calendar_manager.days_per_season
		if session.calendar_manager.clock.total_days >= target_days:
			if dump: _dump()
			if log_id != -1:
				for e in session.daily_life.transition_log:
					if int(e["id"]) == log_id or (log_id == -2 and (String(e["to"]).find("fire") >= 0 or String(e["from"]).find("fire") >= 0)): print("TL id=%d" % int(e["id"]), " day=%d p=%.3f %s -> %s : %s" % [e["day"], e["progress"], e["from"], e["to"], e["reason"]])
			print("RECORDER ", session.behavior_recorder.report(25))
			print("TIME_BY_STATE ", session.behavior_recorder.time_by_state().slice(0, 8))
			print("LOG ", "\n".join(log_lines.filter(func(l): return not String(l).contains("defeated")).slice(0, 60)))
			if save_at_end:
				var sm = root.get_node("SaveManager"); sm.current_slot = "bench"
				var res: Dictionary = sm.save_state(session.serialize(), "bench")
				print("SAVED ", res.get("ok"))
			var nv = session.ship_system.naval
			print("NAVAL launched=", nv.launched, " sunk=", nv.sunk, " marines=", nv.landed_marines, " active=", nv.active_count())
			for lord in session.rival_council.lords:
				if lord.active: print("LORD fleets_sent=", lord.fleets_sent, " yard=", lord.shipyard, " strength=", snappedf(lord.strength, 0.1), " peace=", lord.at_peace(), " next=", lord.fleet_next_day, " days=", lord.days)
			print("DOCKS ", nv._docks(), " ships=", nv.ships.ships.keys(), " routes=", nv.ships.ships.keys().map(func(k): return nv.ships.route_for(int(k))))
			print("SOLDIERS ", session.military_system.get_soldier_ids().size(), " RESEARCH_DONE ", session.research_system.technologies.filter(func(t): return session.research_system.is_done(String(t["id"]))).size(), "/", session.research_system.technologies.size())
			var hunger_max := 0.0; var thirst_max := 0.0; var fatigue_max := 0.0; var indoors := 0
			for vid in session.population_manager.villagers.keys():
				var vd = session.population_manager.villagers[vid]
				hunger_max = maxf(hunger_max, vd.hunger); thirst_max = maxf(thirst_max, vd.thirst); fatigue_max = maxf(fatigue_max, vd.fatigue)
				if vd.inside_id >= 0: indoors += 1
			print("NEEDS_MAX hunger=", int(hunger_max), " thirst=", int(thirst_max), " fatigue=", int(fatigue_max), " indoors_now=", indoors, " home_visits=", session.daily_life.auto_home_visits)
			var stock := {}
			for rid in ["wood", "stone", "iron", "food", "bread", "wheat", "flour", "tools", "meat", "fish"]:
				stock[rid] = session.resource_manager.get_quantity(rid)
			print("STOCK_END ", stock, " eaten=", session.daily_life.meals_total, " drinks=", session.daily_life.drinks_total)
			print("PERF wall_s=", snappedf((Time.get_ticks_msec() - _t_start) / 1000.0, 0.1), " static_mem_mb=", snappedf(OS.get_static_memory_usage() / 1048576.0, 0.1), " nodes=", int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), " objects=", int(Performance.get_monitor(Performance.OBJECT_COUNT)), " orphans=", int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)))
			print("LOST_TO_RAIDS ", session.villagers_lost)
			print("END pop=", session.population_manager.get_population_count(), " buildings=", session.building_manager.get_count(), " day=", session.calendar_manager.clock.total_days)
			quit(); return true
	return false


var _last_produced := {}
var _told := {}
var _t_start := Time.get_ticks_msec()

## Negative stock and workplaces that stay staffed, supplied and on-season but produce nothing.
func _audit_economy() -> void:
	var rm = session.resource_manager
	for id in rm.definitions.keys():
		if rm.get_quantity(String(id)) < 0: print("AUDIT negative stock ", id, " ", rm.get_quantity(String(id)))
	var ws = session.workplace_system
	for w in ws.get_workplaces():
		var bid: int = int(w.get("building_id", w.get("id", -1)))
		var info: Dictionary = ws.get_workplace_info(bid)
		if info.is_empty(): continue
		var made: int = int(info["produced"]); var prev: int = int(_last_produced.get(bid, -1))
		_last_produced[bid] = made
		var why: Dictionary = ws.get_stop_reason(bid)
		if made == prev and why["kind"] == "" and not ["woodcutter_camp", "quarry_stone"].has(String(info["definition_id"])) and not (info["workers"] as Array).is_empty():
			print("AUDIT stalled? day=%d %s #%d produced=%d (staffed, supplied, no output in 15 days)" % [session.calendar_manager.clock.total_days, info["definition_id"], bid, made])
		elif why["kind"] != "" and why["kind"] != "no_worker":
			print("AUDIT blocked day=%d %s #%d: %s %s" % [session.calendar_manager.clock.total_days, info["definition_id"], bid, why["kind"], why["items"]])


func _grow_army_and_research() -> void:
	var ms = session.military_system
	for _i in range(4):
		if army > 0 and ms.get_soldier_ids().size() < army:
			for b in session.building_manager.get_all():
				if b.definition_id == "barracks" and b.is_complete():
					var r: Dictionary = ms.train_new(b.id, ms.get_soldier_ids().size() % 3 == 0)
					if not bool(r.get("ok", false)): print("TRAIN refused: ", r.get("reason"))
					break
	if research_on:
		var rs = session.research_system
		for t in rs.technologies:
			if rs.is_done(String(t["id"])): continue
			var cs: Dictionary = rs.can_start(String(t["id"]))
			if not bool(cs.get("ok", false)):
				if not _told.has(t["id"]): _told[t["id"]] = true; print("RESEARCH blocked ", t["id"], ": ", cs.get("reason"))
				continue
			if bool(cs.get("ok", false)):
				var r2: Dictionary = rs.start(String(t["id"]))
				if bool(r2.get("ok", false)): print("RESEARCH started ", t["id"])
				break


func _probe(id: int) -> void:
	var n = session.population_manager.get_villager_node(id)
	if n == null: print("PROBE none"); return
	var d = n.data.current_task.destination if n.data.current_task != null else Vector2.ZERO
	var nav = session.navigation
	print("PROBE #%d pos=%s dest=%s path=%d walk_dest=%s nearest=%s" % [id, n.global_position, d, nav.find_path(n.global_position, d).size(), nav.is_walkable_world(d) if nav.has_method("is_walkable_world") else "?", nav.get_nearest_walkable_world(d)])


func _dump() -> void:
	for node in session.population_manager.get_all_nodes():
		var d = node.data
		var t = d.current_task
		print("V#%d %s age=%d state=%s task=%s(%d) dest=(%d,%d) pos=(%d,%d) work=%d home=%d inside=%d hunger=%.0f thirst=%.0f fat=%.0f hp=%.0f" % [d.id, d.profession_id, d.age, session.behavior_recorder.state_of(d), t.label if t else "-", t.type if t else -1, t.destination.x if t else 0, t.destination.y if t else 0, d.position.x, d.position.y, d.workplace_id, d.home_id, d.inside_id, d.hunger, d.thirst, d.fatigue, d.health])
	for b in session.building_manager.get_all():
		print("B#%d %s state=%d workers=%s" % [b.id, b.definition_id, b.state, str(b.assigned_workers) if "assigned_workers" in b else "?"])
	print("RES ", session.resource_manager.get_snapshot())
