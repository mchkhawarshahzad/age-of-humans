class_name TestGraphics
extends RefCounted

## Graphics presets and the strategy camera (tilt, smooth easing, anchored zoom).


func run(a: TestAssertions, session: GameSession) -> void:
	_test_rider_seat(a)
	_test_wall_links(a)
	a.section("Building interiors")
	for building_id: String in BuildingInteriors.KINDS.keys():
		var definition: BuildingDefinition = session.building_manager.get_definition(building_id)
		a.check(definition != null, "%s exists as a building" % building_id)
		if definition == null:
			continue
		var interior: Node3D = BuildingInteriors.build(building_id, definition.footprint)
		var meshes: Array[Node] = interior.find_children("*", "MeshInstance3D", true, false)
		a.check(meshes.size() >= 1, "%s has a furnished interior" % building_id)
		if building_id == "mill":
			var spinning: int = 0
			for child: Node in interior.get_children():
				if child.has_meta("spin_speed"):
					spinning += 1
			a.check(spinning >= 2, "the mill shows a millstone and a gear that turn")
		interior.free()
	a.check(not BuildingInteriors.has_interior("wall"), "walls have no interior")
	a.section("Graphics quality and camera")
	session.start_new_game(1)
	session.activate_3d()
	var view: World3DView = session.view3d
	_check_trade_tools(a, view)
	_check_signatures(a)
	_check_animation_range(a)
	_check_trade_poses(a)
	_check_tech_icons(a, session)
	_check_models_and_materials(a, view)
	a.check(GraphicsQuality.NAMES.size() == 6, "six quality levels exist")
	a.check(GraphicsQuality.detect() >= GraphicsQuality.LOW and GraphicsQuality.detect() <= GraphicsQuality.ULTRA, "auto-detect picks a valid level")
	view.apply_quality(GraphicsQuality.LOW)
	a.check(not view.sun.shadow_enabled and not view.world_environment.environment.ssao_enabled, "Low turns shadows and SSAO off")
	var low_total: int = _decor_instances(view)
	view.apply_quality(GraphicsQuality.ULTRA)
	a.check(view.sun.shadow_enabled and view.world_environment.environment.ssao_enabled, "Ultra turns shadows and SSAO on")
	a.equal(view.sun.directional_shadow_mode, DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS, "Ultra uses four shadow splits")
	a.equal(view.get_viewport().msaa_3d, Viewport.MSAA_4X, "Ultra uses 4x anti-aliasing")
	var ultra_total: int = _decor_instances(view)
	a.check(low_total < ultra_total, "Low keeps fewer decorations than Ultra (%d < %d)" % [low_total, ultra_total])
	view.apply_quality(GraphicsQuality.CINEMATIC)
	var cinematic_total: int = _decor_instances(view)
	a.check(view.quality == GraphicsQuality.CINEMATIC and view.sun.directional_shadow_max_distance > 200.0, "Cinematic reaches further than Ultra")
	a.equal(view.get_viewport().scaling_3d_scale, 1.25, "Cinematic supersamples")
	a.check(cinematic_total >= ultra_total, "Cinematic keeps at least Ultra's decorations (%d >= %d)" % [cinematic_total, ultra_total])
	var custom: Dictionary = GraphicsQuality.custom_preset({"shadows": false, "ssao": false, "msaa": 0, "scale": 0.8, "bogus": 1, "glow": "yes"})
	a.check(not bool(custom["shadows"]) and not bool(custom["ssao"]) and int(custom["msaa"]) == 0, "Custom applies the player's choices")
	a.check(is_equal_approx(float(custom["scale"]), 0.8) and bool(custom["glow"]) and not custom.has("bogus"), "Custom ignores bad values and keeps High for the rest")
	a.check(GraphicsQuality.custom_preset({"scale": 9.0})["scale"] == GraphicsQuality.SCALES[GraphicsQuality.SCALES.size() - 1], "Custom render scale is clamped")
	a.equal(GraphicsQuality.custom_preset({})["shadow_distance"], GraphicsQuality.PRESETS[GraphicsQuality.HIGH]["shadow_distance"], "Custom with no choices equals High")
	view.apply_quality(GraphicsQuality.CUSTOM)
	a.equal(view.quality, GraphicsQuality.CUSTOM, "Custom can be applied")
	view.apply_quality(GraphicsQuality.HIGH)
	a.equal(view.get_viewport().scaling_3d_scale, 1.0, "High renders at full scale")

	# shingle roofs keep a softened normal map (the full-strength one made them black under any light)
	a.check(Models3D._aoh_shader(5, 4).code.contains("id == 5") and Models3D._aoh_shader(5, 4).code.contains("0.35"), "the building shader softens the shingle relief")

	# vignette and performance overlay
	a.check(GraphicsQuality.vignette_for(GraphicsQuality.LOW) == 0.0 and GraphicsQuality.vignette_for(GraphicsQuality.CINEMATIC) > GraphicsQuality.vignette_for(GraphicsQuality.HIGH), "vignette is off on Low and strongest on Cinematic")
	view.apply_quality(GraphicsQuality.CINEMATIC)
	a.check(view._vignette != null and view._vignette.visible and is_equal_approx(view._vignette.strength, GraphicsQuality.vignette_for(GraphicsQuality.CINEMATIC)), "Cinematic shows the vignette")
	view.apply_quality(GraphicsQuality.LOW)
	a.check(not view._vignette.visible, "Low hides the vignette")
	view.apply_quality(GraphicsQuality.HIGH)
	var perf: PerfOverlay = session.perf_overlay
	a.check(perf != null and not perf.visible, "the performance overlay starts hidden")
	var stats: Dictionary = PerfOverlay.summarize(PackedFloat32Array([16.0, 20.0, 0.0, 12.0]))
	a.check(is_equal_approx(float(stats["avg_ms"]), 16.0) and is_equal_approx(float(stats["worst_ms"]), 20.0) and is_equal_approx(float(stats["fps"]), 62.5), "overlay averages frame times and finds the worst")
	a.equal(float(PerfOverlay.summarize(PackedFloat32Array([0.0, 0.0]))["fps"]), 0.0, "no samples, no frame rate")
	if perf != null:
		perf.toggle()
		a.check(perf.visible, "F3 shows the overlay")
		a.check(perf.report_text().contains("FPS") and perf.report_text().contains("graphics: High"), "the read-out names the graphics level")
		a.equal(perf.csv_line().split(",").size(), PerfOverlay.LOG_HEADER.split(",").size(), "a log line has one value per column")
		a.check(perf.report_text().contains("render cpu") and perf.report_text().contains("build"), "the read-out splits render CPU, GPU and script time and names the build")
		perf.start_probe()
		for _i: int in range(200):
			perf._run_probe(0.5)
		a.check(perf.probe_results.size() == PerfOverlay.PROBE_NAMES.size() and perf.probe_text != "", "the cost probe runs through all its steps")
		a.check(view._building_root.visible and view._people_root.visible and view._resource_root.visible and view._decor_root.visible and view.sun.shadow_enabled == view._quality_shadows, "the cost probe puts everything back")
		perf.start_script_probe()
		var target_count: int = perf._sp_targets.size()
		a.check(target_count >= 5, "the script probe finds the game's parts (%d)" % target_count)
		var snapshot: Array[int] = []
		for target: Node in perf._sp_targets:
			snapshot.append(target.process_mode)
		for _i: int in range(400):
			perf._run_script_probe(0.5)
			if perf._sp_step < 0:
				break
		a.check(perf._sp_step < 0 and perf.sp_text.begins_with("everything running"), "the script probe runs through every part and writes its table")
		var restored: bool = true
		for index: int in range(target_count):
			if (perf._sp_targets[index] as Node).process_mode != snapshot[index]:
				restored = false
		a.check(restored, "the script probe puts every part of the game back as it was")
		perf.start_full_report()
		for _j: int in range(2000):
			perf._run_probe(0.5)
			perf._run_script_probe(0.5)
			if perf._probe_step < 0 and perf._sp_step < 0 and not perf._chain_all:
				break
		var full: String = perf.full_report_text()
		a.check(not perf._chain_all and full.contains("DRAWING (F4)") and full.contains("everything running") and full.contains("everything on"), "the one-key report runs both probes and joins their tables")
		perf.toggle()
	# the faster blur gives the same numbers as the plain 3x3 average
	var blur_renderer := TerrainRenderer.new()
	var blur_src := PackedFloat32Array()
	blur_src.resize(7 * 5)
	for i: int in range(blur_src.size()):
		blur_src[i] = float((i * 37) % 11) / 10.0
	var blurred: PackedFloat32Array = blur_renderer._blur(blur_src, 7, 5)
	var blur_ok: bool = true
	for y: int in range(5):
		for x: int in range(7):
			var sum: float = 0.0
			for dy: int in range(-1, 2):
				for dx: int in range(-1, 2):
					sum += blur_src[clampi(y + dy, 0, 4) * 7 + clampi(x + dx, 0, 6)]
			if absf(blurred[y * 7 + x] - sum / 9.0) > 0.0001:
				blur_ok = false
	a.check(blur_ok, "the two-pass blur equals the plain 3x3 average")
	blur_renderer.free()
	var census_lines: PackedStringArray = HUD.population_lines({"total": 12, "adults": 8, "children": 2, "elders": 2, "assigned": 5, "available": 3, "military": 1})
	a.check(census_lines.size() == 3 and census_lines[0].contains("12") and census_lines[1].contains("2") and census_lines[2].contains("5"), "the kingdom panel lists the population census")
	# slow-machine governor
	var calm: Dictionary = World3DView.governor_step(1.0 / 40.0, GraphicsQuality.HIGH, 1.0)
	a.check(int(calm["quality"]) == GraphicsQuality.HIGH and is_equal_approx(float(calm["scale"]), 1.0), "a smooth game is left alone")
	var slow: Dictionary = World3DView.governor_step(0.13, GraphicsQuality.MEDIUM, 1.0)
	a.check(int(slow["quality"]) == GraphicsQuality.LOW and float(slow["scale"]) <= 0.8, "a 7 FPS game drops to Low")
	var slower: Dictionary = World3DView.governor_step(0.13, GraphicsQuality.LOW, 0.8)
	a.check(is_equal_approx(float(slower["scale"]), 0.6) and int(slower["quality"]) == GraphicsQuality.LOW, "still slow on Low: render scale drops to 0.6")
	var floor_step: Dictionary = World3DView.governor_step(0.13, GraphicsQuality.LOW, 0.6)
	a.check(is_equal_approx(float(floor_step["scale"]), 0.6), "nothing is lowered past the floor")
	a.check(PerfOverlay.format_probe([100.0, 80.0]).contains("saves 20"), "the cost probe table shows what each switch saves")
	a.equal(PerfOverlay.PROBE_NAMES.size(), 11, "the cost probe has eleven steps")
	# rain wetness, lightning and weather grading
	a.check(World3DView.wetness_for("clear") == 0.0 and World3DView.wetness_for("rain") < World3DView.wetness_for("storm"), "storms are wetter than rain, clear is dry")
	view.set_climate("summer", "rain")
	a.equal(view._wet_target, World3DView.wetness_for("rain"), "rain sets the wetness target")
	view._wet = 0.0
	for _i: int in range(40):
		view._process(0.5)
	a.check(view._wet > 0.5, "the ground soaks over a few seconds (%.2f)" % view._wet)
	if view._renderer != null and view._renderer._ground_material != null:
		a.check(is_equal_approx(float(view._renderer._ground_material.get_shader_parameter("rain_wet")), view._wet), "the ground shader receives the wetness")
		a.check(view._renderer._ground_shader.code.contains("cliff") and view._renderer._ground_shader.code.contains("puddle") and view._renderer._ground_shader.code.contains("Ground material layers"), "ground shader has cliffs, puddles and micro relief")
	view.set_climate("summer", "clear")
	view._lightning_in = 0.0
	var strikes_before: int = view.lightning_count
	view._update_lightning(1.0)
	a.equal(view.lightning_count, strikes_before, "no lightning in clear weather")
	view.set_climate("summer", "storm")
	view._lightning_in = 0.0
	view._update_lightning(0.1)
	a.equal(view.lightning_count, strikes_before + 1, "a storm throws lightning")
	a.check(view._flash > 0.9, "a strike lights the sky")
	view._flash = 0.0
	var env: Environment = view.world_environment.environment
	env.adjustment_saturation = 1.0
	for _i: int in range(80):
		view._update_sun()
	a.check(env.adjustment_saturation < 0.95, "storm light is drained of colour (%.2f)" % env.adjustment_saturation)
	view.set_climate("summer", "clear")
	for _i: int in range(120):
		view._update_sun()
	a.check(env.adjustment_saturation > 0.97, "clear weather restores colour (%.2f)" % env.adjustment_saturation)
	view._wet = 0.0
	view._wet_target = 0.0
	# damaged buildings puff dust; healthy ones do not
	var house_id: int = -1
	for instance: BuildingInstance in session.building_manager.get_all():
		if instance.definition_id == "keep":
			house_id = instance.id
	view._rebuild_buildings()
	view._effects.burst_count = 0
	view._damage_timer = 10.0
	view._update_damage_effects(0.0)
	a.equal(view._effects.burst_count, 0, "healthy buildings show no damage effects")
	var keep_instance: BuildingInstance = session.building_manager.get_instance(house_id)
	keep_instance.health = session.building_manager.max_health_of("keep") * 0.2
	view._view_center = Vector2(keep_instance.origin) * float(session.grid.cell_size)
	var puffs: int = 0
	for _round: int in range(12):
		view._damage_timer = 10.0
		view._update_damage_effects(0.0)
		puffs = view._effects.burst_count
	a.check(puffs > 0, "a wrecked building shows damage effects (%d bursts)" % puffs)
	var keep_entry: Dictionary = view._building_nodes[keep_instance.id]
	a.check(float(keep_entry.get("worn", 0.0)) > 0.6, "a wrecked keep is marked worn (%.2f)" % float(keep_entry.get("worn", 0.0)))
	a.check(Models3D._aoh_shader(5, 4).code.contains("instance uniform float damage"), "the building shader has a damage look")
	keep_instance.health = session.building_manager.max_health_of("keep")
	view._damage_timer = 10.0
	view._update_damage_effects(0.0)
	a.equal(float(keep_entry.get("worn", 1.0)), 0.0, "repair clears the scorch")

	# a building that is training soldiers raises drill dust; an idle one does not
	keep_entry["definition_id"] = "barracks"
	view.training_probe = func(_id: int) -> bool: return false
	keep_entry["drill_next"] = 0.0
	view._effects.burst_count = 0
	view._animate_buildings()
	a.equal(view._effects.burst_count, 0, "an idle barracks raises no drill dust")
	view.training_probe = func(_id: int) -> bool: return true
	keep_entry["drill_next"] = 0.0
	view._animate_buildings()
	a.check(view._effects.burst_count > 0, "a barracks that is training soldiers raises drill dust")
	keep_entry["definition_id"] = "keep"
	view.training_probe = Callable()

	# a garrisoned building shows its crew inside when opened
	view.inspect_interior(keep_instance.id)
	view._update_interior()
	var crew: Array = session.population_manager.villagers.keys().slice(0, 3)
	session.garrison_system.garrisons[keep_instance.id] = crew.duplicate()
	view._update_interior()
	a.equal(view._garrison_figures.size(), crew.size(), "an opened garrisoned building draws one figure per resident")
	var spot_a: Dictionary = BuildingInteriors.garrison_spot(0, Vector2(6.0, 6.0))
	var spot_b: Dictionary = BuildingInteriors.garrison_spot(1, Vector2(6.0, 6.0))
	a.check((spot_a["position"] as Vector3).distance_to(spot_b["position"] as Vector3) > 0.5, "garrison figures stand apart")
	session.garrison_system.garrisons.erase(keep_instance.id)
	view._update_interior()
	a.equal(view._garrison_figures.size(), 0, "the figures leave when the garrison is released")
	view.inspect_interior(-1)
	view._update_interior()

	# Camera: tilt is clamped and changes the view.
	var cam: CameraController = session.camera_controller
	view.smooth_camera = false
	cam.tilt_camera(-200.0)
	a.approx(view.pitch_degrees, World3DView.PITCH_MIN, 0.001, "tilt stops at the lowest angle")
	cam.tilt_camera(500.0)
	a.approx(view.pitch_degrees, World3DView.PITCH_MAX, 0.001, "tilt stops at the highest angle")
	view.pitch_degrees = World3DView.PITCH_DEGREES
	cam.center_on(cam.position)
	var height_52: float = view.camera.global_position.y
	cam.tilt_camera(20.0)
	a.check(view.camera.global_position.y > height_52, "tilting up raises the camera")
	cam.tilt_camera(-20.0)

	# Zoom keeps the point under the cursor in place.
	var screen: Vector2 = session.get_viewport().get_visible_rect().size * Vector2(0.7, 0.4)
	cam.zoom = Vector2(1.0, 1.0)
	cam.center_on(cam.position)
	var before: Vector2 = cam.screen_to_world(screen)
	cam.apply_zoom(1, screen)
	var after: Vector2 = cam.screen_to_world(screen)
	a.check(before.distance_to(after) < 3.0, "zooming keeps the cursor point fixed (%.2f px)" % before.distance_to(after))

	# Smoothing eases towards the target rather than jumping.
	view.smooth_camera = true
	view.set_view(cam.position, 1.0, 0.0)
	view._ease_camera(5.0)
	var near_distance: float = view.camera.global_position.distance_to(Vector3(cam.position.x, 0.0, cam.position.y) * World3DView.S)
	view.set_view(cam.position, 3.0, 0.0)
	var before_ease: float = view._shown_zoom
	view._ease_camera(0.05)
	a.check(view._shown_zoom > before_ease and view._shown_zoom < 3.0, "the shown zoom glides towards its target")
	view._ease_camera(5.0)
	a.approx(view._shown_zoom, 3.0, 0.01, "and arrives")
	view.smooth_camera = false
	view.set_view(cam.position, 1.0, 0.0)
	a.check(near_distance > 0.0, "camera sits away from its target")
	# Day/night cycle, lamps, water wheel and construction materials.
	# The sun follows the game clock (progress 0.5 = noon, 0 = midnight), the same clock villagers use.
	var clock: GameClock = session.calendar_manager.clock
	clock.restore(clock.total_days, 0.5)
	view._update_sun()
	a.check(view.night_amount() < 0.05, "noon is fully bright")
	a.approx(view.day_phase(), 0.5, 0.001, "noon on the game clock is the sun's highest point")
	a.check(World3DView.solar_phase(0.3) > 0.3 and World3DView.solar_phase(0.3) < 0.5, "the bright part of the day is stretched over most of the clock")
	clock.restore(clock.total_days, 0.0)
	view._update_sun()
	a.check(view.night_amount() > 0.9, "midnight is dark (%.2f)" % view.night_amount())
	clock.restore(clock.total_days, 0.9)
	view._update_sun()
	a.check(session.daily_life.is_night() and view.night_amount() > 0.9, "when villagers' night begins the sun has set")
	clock.restore(clock.total_days, 0.0)
	view._rebuild_buildings()
	a.check(view.night_lights.lamp_count() > 0, "the starting keep carries lamps")
	view.apply_quality(GraphicsQuality.LOW)
	a.equal(view.night_lights.max_lights, 0, "Low quality uses no dynamic lamp lights")
	view.apply_quality(GraphicsQuality.HIGH)
	a.check(view.night_lights.max_lights > 0, "High quality allows dynamic lamp lights")
	a.check(Models3D.water_wheel().get_child_count() > 0, "water wheel model has parts")
	a.check(Models3D.site_materials(Vector2i(3, 3), 0.5).get_child_count() > 0, "building sites show stacked materials")
	view._time = 0.0

	# Effects and sounds added for water, research, trees and arrows.
	for kind: String in ["splash", "foam", "sparkle", "leaves", "trail"]:
		var before_bursts: int = view._effects.burst_count
		view._effects.burst(kind, Vector3.ZERO)
		a.check(view._effects.burst_count == before_bursts + 1 and view._effects.last_kind == kind, "effect '%s' fires" % kind)
	for sound: String in ["splash", "treefall", "chime", "creak", "hammer", "crackle", "clink"]:
		a.check(SfxBank.get_stream(sound).get_length() > 0.1, "sound '%s' is synthesised" % sound)
	var before_sparkles: int = view._effects.burst_count
	view.on_research_completed("x")
	a.check(view._effects.burst_count > before_sparkles, "finishing research bursts into sparkles")
	for siege_kind: String in ["ram", "catapult"]:
		var siege_rig: Dictionary = Models3D.build_siege(siege_kind)
		a.check(siege_rig["moving"] != null, "%s has a moving part" % siege_kind)
		view._attacks["e:999"] = {"left": World3DView.ATTACK_SECONDS * 0.5, "target": Vector2.ZERO}
		view._animate_siege(siege_rig, siege_kind, "e:999", false, 0.016)
		a.check(absf((siege_rig["moving"] as Node3D).position.z) > 0.01 or absf((siege_rig["moving"] as Node3D).rotation.x) > 0.01, "%s animates on attack" % siege_kind)
		view._attacks.erase("e:999")
		(siege_rig["root"] as Node3D).free()
	view._wind_smooth = 1.0
	view._wind_angle = 0.0
	a.check(absf(view.ship_heel(0.0, ShipSystem.TRADE_COG)) > 0.05, "a sailing ship heels in a side wind")
	a.check(absf(view.ship_heel(PI * 0.5, ShipSystem.TRADE_COG)) < 0.01, "and sits upright with the wind astern")
	a.check(absf(view.ship_heel(0.0, ShipSystem.FISHING_BOAT)) < absf(view.ship_heel(0.0, ShipSystem.TRADE_COG)), "a rowing boat leans less")
	view.show_destination(Vector2(500, 500), "move")
	a.equal(view._markers.size(), 1, "an order drops a destination marker")
	view._update_markers(2.0)
	a.equal(view._markers.size(), 0, "and it fades away")
	view._weather_id = "clear"
	a.check(view.mist_amount(0.29) > 0.8 and view.mist_amount(0.6) < 0.01, "mist gathers around dawn and clears by afternoon")
	view._weather_id = "storm"
	a.check(view.mist_amount(0.6) >= 1.0, "storms thicken the air")
	view._weather_id = "clear"
	var wind_bed: AudioStreamWAV = SfxBank.bed("wind")
	a.check(wind_bed.loop_mode == AudioStreamWAV.LOOP_FORWARD and wind_bed.get_length() > 4.0, "the wind bed loops")
	view._night = 0.0
	var market_spot: Vector2i = session.config.get_vector2i("world.keep_origin", Vector2i(62, 62)) + Vector2i(8, -10)
	var market: BuildingInstance = null
	for dy: int in range(-6, 7):
		for dx: int in range(-6, 7):
			if market == null and bool(session.building_manager.validate_placement("market", market_spot + Vector2i(dx, dy), 0).get("ok", false)):
				market = session.building_manager.add_building("market", market_spot + Vector2i(dx, dy), 0, GameEnums.BuildingState.COMPLETE, false, 1.0)
	if market != null:
		view._time = 0.0
		view._update_shoppers(0.1)
		a.equal((view._shoppers.get(market.id, []) as Array).size(), World3DView.SHOPPERS_PER_MARKET, "a market draws shoppers by day")
		view._night = 1.0
		view._update_shoppers(0.1)
		var any_shown: bool = false
		for shopper: Dictionary in view._shoppers.get(market.id, []):
			any_shown = any_shown or ((shopper["rig"] as Dictionary)["root"] as Node3D).visible
		a.check(not any_shown, "and sends them home at night")
		session.building_manager.remove_building(market.id)
		view._update_shoppers(0.1)
		a.check(not view._shoppers.has(market.id), "shoppers leave with the market")
	var shops: Dictionary = view.workshops_nearby()
	a.check(shops.has("forge") and shops.has("mill"), "workshop probe reports forges and mills")
	view._felled_ready = true
	view._start_fall(Vector2i(session.grid.size.x / 2, session.grid.size.y / 2))
	a.equal(view._falling.size(), 1, "a felled tree starts its fall animation")
	view._update_falling(2.0)
	a.equal(view._falling.size(), 0, "and finishes it")

	session.deactivate_3d()
	session.start_new_game(1)


func _check_models_and_materials(a: TestAssertions, view: World3DView) -> void:
	a.section("Stable, workshop, house variants, ground materials, reflections")
	for id: String in ["stable", "siege_workshop"]:
		var built: Dictionary = Models3D.build_building(id, Vector2i(3, 3))
		var node: Node3D = built["root"] as Node3D
		var meshes: int = 0
		var triangles: int = 0
		for child: Node in node.get_children():
			if child is MeshInstance3D and (child as MeshInstance3D).mesh != null:
				meshes += 1
				triangles += (child as MeshInstance3D).mesh.get_faces().size() / 3
		a.check(meshes > 0 and triangles > 250, "the %s is a detailed model (%d triangles)" % [id, triangles])
		node.free()
	var looks: Dictionary = {}
	var shapes: Dictionary = {}
	for variant: int in range(12):
		looks[str(Models3D.house_look("house", variant))] = true
		var built_house: Dictionary = Models3D.build_building("house", Vector2i(2, 2), 1, 0, false, variant)
		var holder: Node3D = built_house["root"] as Node3D
		shapes[holder.get_child_count()] = true
		holder.free()
	a.check(looks.size() >= 5, "houses come in several looks (%d)" % looks.size())
	a.equal(Models3D.house_look("house", -1), Models3D.KIT_STYLES["house"], "variant -1 is the standard house")
	a.equal(Models3D.house_look("tavern", 5), Models3D.KIT_STYLES["tavern"], "other buildings do not vary")
	var plain: Dictionary = Models3D.build_building("house", Vector2i(2, 2))
	var varied: Dictionary = Models3D.build_building("house", Vector2i(2, 2), 1, 0, false, 3)
	a.check((varied["root"] as Node3D).get_child_count() > (plain["root"] as Node3D).get_child_count(), "a varied house gets extra props")
	(plain["root"] as Node3D).free()
	(varied["root"] as Node3D).free()
	var tavern: Dictionary = Models3D.build_building("tavern", Vector2i(2, 2))
	var tavern_node: Node3D = tavern["root"] as Node3D
	var tavern_meshes: int = 0
	for child: Node in tavern_node.get_children():
		if child is MeshInstance3D:
			tavern_meshes += 1
	a.check(tavern_meshes >= 1 and tavern_node.get_child_count() >= 2, "the authored tavern now carries its sign and barrels")
	tavern_node.free()
	for layer: String in TerrainMaterials.LAYERS.keys():
		for kind: String in ["albedo", "normal", "rough"]:
			a.check(TerrainMaterials.authored(layer, kind) != null, "the authored %s %s map ships with the game" % [layer, kind])
		a.check(TerrainMaterials.roughness_map(layer).get_width() >= 256, "the %s roughness map is a real texture" % layer)
		var map: ImageTexture = TerrainMaterials.normal_map(layer)
		a.check(map != null and map.get_width() >= TerrainMaterials.SIZE, "the %s normal map exists" % layer)
		var bump: float = TerrainMaterials.bumpiness(layer)
		a.check(bump > 0.01 and bump < 0.9, "the %s normal map has a sensible bumpiness (%.2f)" % [layer, bump])
	a.check(TerrainMaterials.bumpiness("rock") > TerrainMaterials.bumpiness("grass"), "rock is bumpier than grass")
	for layer: String in TerrainMaterials.LAYERS.keys():
		var colour_map: ImageTexture = TerrainMaterials.albedo_map(layer)
		a.check(colour_map != null and colour_map.get_width() >= TerrainMaterials.SIZE, "the %s colour map exists" % layer)
		var mean: float = TerrainMaterials.mean_brightness(layer)
		a.check(mean > 0.35 and mean < 0.65, "the %s colour map is mid-brightness so it tints rather than recolours (%.2f)" % [layer, mean])
		var occlusion: Image = colour_map.get_image()
		var dark_pixel: float = 1.0
		for k: int in range(0, 4096, 37):
			dark_pixel = minf(dark_pixel, occlusion.get_pixel(k % 64 * 4, k / 64 * 4 % 256).a)
		a.check(dark_pixel < 0.95, "the %s map carries ambient occlusion" % layer)
	a.check(TerrainMaterials.mean_brightness("grass") != TerrainMaterials.mean_brightness("rock"), "the layers differ in colour")
	# painted colour maps: strokes are visible, the picture repeats seamlessly and a seed always paints the same
	var palette: Array[Color] = [Color(0.2, 0.4, 0.2), Color(0.5, 0.7, 0.3)]
	var canvas_a: PackedFloat32Array = PaintedTextures.paint(32, Color(0.35, 0.55, 0.25), palette, 40, Vector2(6, 10), Vector2(3, 5), 0.5, 0.3, 5)
	var canvas_b: PackedFloat32Array = PaintedTextures.paint(32, Color(0.35, 0.55, 0.25), palette, 40, Vector2(6, 10), Vector2(3, 5), 0.5, 0.3, 5)
	a.check(canvas_a == canvas_b, "the same seed paints the same picture")
	var painted_low: float = 1.0
	var painted_high: float = 0.0
	for i: int in range(32 * 32):
		painted_low = minf(painted_low, canvas_a[i * 3 + 1])
		painted_high = maxf(painted_high, canvas_a[i * 3 + 1])
	a.check(painted_high - painted_low > 0.05, "brush strokes vary the colour (%.2f)" % (painted_high - painted_low))
	var seam_jump: float = 0.0
	var inner_jump: float = 0.0
	for k: int in range(32):
		seam_jump += absf(canvas_a[(k * 32) * 3 + 1] - canvas_a[(k * 32 + 31) * 3 + 1])
		inner_jump += absf(canvas_a[(k * 32 + 15) * 3 + 1] - canvas_a[(k * 32 + 16) * 3 + 1])
	a.check(seam_jump < inner_jump * 3.0 + 0.5, "painting wraps around, so it tiles (seam %.2f, inside %.2f)" % [seam_jump, inner_jump])
	a.check(FileAccess.file_exists("res://tools/paint_atlas.py") and FileAccess.file_exists("res://tools/art_source/aoh_atlas_albedo_source.png"), "the building atlas painter and its unpainted source are kept in the repository")
	a.check(not World3DView.reflections_supported(), "headless test runs report no water reflections")
	# The mirror camera: a point on the water plane must land at the same screen x and the flipped screen y.
	var level: float = TerrainRenderer.water_level()
	var rig := Transform3D(Basis.looking_at(Vector3(0.3, -0.8, -0.5).normalized(), Vector3.UP), Vector3(12.0, 18.0, 30.0))
	var mirror_rig: Transform3D = World3DView.mirrored_transform(rig, level)
	a.check(is_equal_approx(mirror_rig.origin.y, 2.0 * level - 18.0) and is_equal_approx(mirror_rig.origin.x, 12.0), "the mirror camera sits as far below the water as the camera is above it")
	var tilt_ok: bool = true
	for point: Vector3 in [Vector3(8, level, 14), Vector3(20, level, 5), Vector3(-3, level, 22)]:
		var seen: Vector3 = rig.affine_inverse() * point
		var mirrored: Vector3 = mirror_rig.affine_inverse() * point
		var seen_x: float = seen.x / -seen.z
		var seen_y: float = seen.y / -seen.z
		var mirror_x: float = mirrored.x / -mirrored.z
		var mirror_y: float = mirrored.y / -mirrored.z
		# The image of a water point in the mirror camera is the camera's own image of the same point, upside
		# down: same screen x, opposite screen y (the water shader reads the mirror at (x, 1 - y)).
		tilt_ok = tilt_ok and absf(seen_x - mirror_x) < 0.0001 and absf(seen_y + mirror_y) < 0.0001 and mirrored.z < 0.0
	a.check(tilt_ok, "water points land at the same x and the flipped y in the mirror camera")
	for layer: String in TerrainMaterials.LAYERS.keys():
		a.check(TerrainMaterials.height_range(layer) > 0.5, "the %s height map has real relief (%.2f)" % [layer, TerrainMaterials.height_range(layer)])
	if view._renderer != null:
		view._renderer.set_height_detail(true)
		a.check(view._renderer.height_detail_enabled(), "height detail can be switched on")
		view._renderer.set_height_detail(false)
	if view._renderer != null:
		view._renderer.set_reflections(true)
		a.check(view._renderer.reflections_enabled(), "water reflections can be switched on")
		view._renderer.set_reflections(false)


func _check_tech_icons(a: TestAssertions, session: GameSession) -> void:
	a.section("Technology, diplomacy and market icons")
	var seen: Dictionary = {}
	var missing: Array[String] = []
	a.check(session.research_system.technologies.size() >= 30, "found the technologies (%d)" % session.research_system.technologies.size())
	for entry: Dictionary in session.research_system.technologies:
		if not TechIcons.has_icon(String(entry.get("id", ""))):
			missing.append(String(entry.get("id", "")))
	a.check(missing.is_empty(), "every technology has its own icon (missing: %s)" % ", ".join(missing))
	var ids: Array[String] = []
	ids.append_array(TechIcons.TECHS)
	ids.append_array(TechIcons.ACTIONS)
	var blank: Array[String] = []
	var twins: Array[String] = []
	for id: String in ids:
		var image: Image = TechIcons.image_for(id)
		var opaque: int = 0
		for y: int in range(0, 64, 2):
			for x: int in range(0, 64, 2):
				if image.get_pixel(x, y).a > 0.5:
					opaque += 1
		if opaque < 60:
			blank.append(id)
		var key: int = hash(image.get_data())
		if seen.has(key):
			twins.append("%s=%s" % [id, seen[key]])
		seen[key] = id
	a.check(blank.is_empty(), "no icon is blank (%s)" % ", ".join(blank))
	a.check(twins.is_empty(), "no two icons are identical (%s)" % ", ".join(twins))
	for kind: String in [DiplomacySystem.CEASEFIRE, DiplomacySystem.PEACE, DiplomacySystem.ALLIANCE]:
		a.check(TechIcons.has_icon(kind), "diplomacy action '%s' has an icon" % kind)
	a.check(TechIcons.make("buy") != null and TechIcons.make("sell") != null, "the market has buy and sell icons")


func _check_trade_poses(a: TestAssertions) -> void:
	a.section("Trade tool motions")
	for tool: String in World3DView.TRADE_POSES:
		var lo: float = INF
		var hi: float = -INF
		for step: int in range(200):
			var pose: Dictionary = World3DView.trade_pose(tool, float(step) * 0.05)
			lo = minf(lo, float(pose["arm_r"]))
			hi = maxf(hi, float(pose["arm_r"]))
			if step % 50 == 0:
				a.check(is_finite(float(pose["arm_l"])) and is_finite(float(pose["lean"])) and is_finite(float(pose["arm_r_z"])), "%s pose is finite at step %d" % [tool, step])
		a.check(hi - lo > 0.5, "the %s motion actually moves the arm (range %.2f)" % [tool, hi - lo])
	a.check(float(World3DView.trade_pose("rod", 7.0 * 0.25)["arm_r"]) > float(World3DView.trade_pose("rod", 7.0 * 0.19)["arm_r"]), "the rod is cast forward after winding back")
	a.check(float(World3DView.trade_pose("basket", 4.0 * 0.3)["arm_r"]) < -2.0, "the orchardist reaches up to the branch")
	a.check(not World3DView.trade_pose("axe", 1.0).is_empty(), "unknown tools get a neutral pose")


func _check_animation_range(a: TestAssertions) -> void:
	a.section("View animation range")
	a.check(World3DView.in_animation_range(300.0, 1.0), "things near the view are animated")
	a.check(not World3DView.in_animation_range(5000.0, 1.0), "things far outside it are not")
	a.check(World3DView.in_animation_range(2000.0, 0.5) and not World3DView.in_animation_range(2000.0, 1.5), "zooming out widens the range")
	a.check(World3DView.in_animation_range(1500.0, 1.0, 1.6) and not World3DView.in_animation_range(1500.0, 1.0), "the margin widens it")


func _check_signatures(a: TestAssertions) -> void:
	a.section("Distinct building outsides")
	for id: String in ["tavern", "barracks", "chapel"]:
		var st: SurfaceTool = LowPoly.begin()
		a.check(Models3D._signature(st, id, 4.0, 4.0), "%s has its own outside details" % id)
	a.check(not Models3D._signature(LowPoly.begin(), "house", 4.0, 4.0), "a plain house has none")
	var tavern: Dictionary = Models3D.build_building("tavern", Vector2i(2, 2))
	var house: Dictionary = Models3D.build_building("house", Vector2i(2, 2))
	a.check(tavern.has("root") and (tavern["root"] as Node3D).get_child_count() > 0, "the tavern builds with its signboard and barrels")
	(tavern["root"] as Node3D).free()
	(house["root"] as Node3D).free()


func _check_trade_tools(a: TestAssertions, view: World3DView) -> void:
	a.section("Trade tools")
	for kind: String in Models3D.TOOL_KINDS:
		var mesh: ArrayMesh = Models3D._tool_mesh(kind)
		a.check(mesh != null and mesh.get_surface_count() > 0, "the %s has a model" % kind)
	for trade: String in Models3D.TRADE_TOOLS.keys():
		a.check(Models3D.TOOL_KINDS.has(String(Models3D.TRADE_TOOLS[trade])), "the %s holds a tool that exists" % trade)
	a.equal(view._tool_for("shepherd", GameEnums.Activity.GATHERING), "crook", "shepherds carry a crook")
	a.equal(view._tool_for("fisherman", GameEnums.Activity.GATHERING), "rod", "fishermen carry a rod")
	a.equal(view._tool_for("orchardist", GameEnums.Activity.GATHERING), "basket", "orchardists carry a basket")
	a.equal(view._tool_for("woodcutter", GameEnums.Activity.IDLE), "axe", "woodcutters carry an axe")
	a.equal(view._tool_for("baker", GameEnums.Activity.IDLE), "", "bakers hold nothing in the street")
	a.equal(view._tool_for("baker", GameEnums.Activity.BUILDING), "hammer", "anyone building holds a hammer")


func _decor_instances(view: World3DView) -> int:
	for child: Node in view._decor_root.get_children():
		child.queue_free()
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	for i: int in range(2000):
		transforms.append(Transform3D(Basis.IDENTITY, Vector3(float(i % 60), 0.0, float(i / 60))))
		colors.append(Color.WHITE)
	var before: int = view._decor_root.get_child_count()
	view._add_multimesh(view._decor_root, Models3D.grass_tuft_mesh(), transforms, colors, 70.0, false)
	var total: int = 0
	for child: Node in view._decor_root.get_children():
		var instance: MultiMeshInstance3D = child as MultiMeshInstance3D
		if instance != null and not instance.is_queued_for_deletion():
			total += instance.multimesh.instance_count
	return total + 0 * before


func _test_wall_links(a: TestAssertions) -> void:
	a.section("Walls join into continuous runs")
	Models3D.set_wall_links(0)
	a.equal(Models3D._wall_arms().size(), 2, "a lone wall cell keeps an east-west stub")
	Models3D.set_wall_links(1 | 2)
	a.equal(Models3D._wall_arms().size(), 2, "a corner has two arms")
	Models3D.set_wall_links(1 | 2 | 4 | 8)
	a.equal(Models3D._wall_arms().size(), 4, "a cross junction has four arms")
	Models3D.set_wall_links(1 | 2 | 8)
	a.equal(Models3D._wall_arms().size(), 3, "a T junction has three arms")
	Models3D.set_wall_links(16)
	var diagonal: Array[Vector2] = Models3D._wall_arms()
	a.check(diagonal.size() == 1 and absf(diagonal[0].x) > 0.7 and absf(diagonal[0].y) > 0.7, "a diagonal neighbour gets a diagonal arm")
	Models3D.set_wall_links(1 | 2 | 16)
	a.equal(Models3D._wall_arms().size(), 2, "a diagonal already covered by two arms adds nothing")
	for level: int in [1, 2, 3]:
		var st: SurfaceTool = LowPoly.begin()
		Models3D.set_wall_links(1 | 4 | 16)
		Models3D._wall_piece(st, 2.0, 2.0, level)
		a.check(LowPoly.finish(st).get_surface_count() > 0, "wall level %d builds a mesh with arms" % level)
	Models3D.set_wall_links(0)


func _test_rider_seat(a: TestAssertions) -> void:
	a.section("Riders sit on their horses")
	var rig: Dictionary = Models3D.build_person("knight", 3)
	Models3D.mount_horse(rig, Color("#8a5a36"))
	a.check(bool(rig.get("mounted", false)), "a mounted rig is marked as mounted")
	var skeleton: Skeleton3D = rig.get("skeleton", null) as Skeleton3D
	if skeleton != null:
		var seat: Node = skeleton.get_node_or_null("RiderPose")
		a.check(seat != null and (seat as RiderPose).active, "a skinned rider gets the seated pose")
		a.check(not rig.has("foot_ik"), "foot planting is switched off for riders")
		a.check(RiderPose.attach(skeleton) == seat, "the seated pose is attached only once")
	a.check((rig["root"] as Node3D).get_node_or_null("Horse") != null, "the horse is part of the rig")
	a.check(rig.get("horse_player", null) is AnimationPlayer, "the horse is the rigged authored model")
	(rig["root"] as Node3D).free()
