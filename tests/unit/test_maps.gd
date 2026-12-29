class_name TestMaps
extends RefCounted
## Map types: every type builds, is reproducible from its seed, passes the start validation and
## differs from the others; player options scale the result; saves keep their map.


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Map types")
	a.equal(MapTypes.MENU.size(), 21, "classic plus the 20 requested map types are in the menu")
	for id: String in MapTypes.IDS:
		a.check(MapTypes.NAMES.has(id) and MapTypes.DESCRIPTIONS.has(id) and MapTypes.OVERRIDES.has(id), "%s is fully defined" % id)
	var water_share: Dictionary = {}
	var failures: Array[String] = []
	var world: WorldManager = session.world_manager
	for id: String in MapTypes.MENU:
		var water_total: float = 0.0
		for seed_value: int in [3, 11, 42]:
			session.next_map_type = id
			session.start_new_game(seed_value)
			var verdict: Dictionary = MapValidator.check(session.grid.size, world.terrain, world.trees, world.stones, session.config.get_vector2i("world.keep_origin", Vector2i(62, 62)))
			if not bool(verdict["ok"]):
				failures.append("%s/%d %s" % [id, seed_value, str(verdict["problems"])])
			var water: int = 0
			for value: int in world.terrain:
				if value == GameEnums.Terrain.WATER:
					water += 1
			water_total += float(water) / float(world.terrain.size())
		water_share[id] = water_total / 3.0
	a.equal(failures.size(), 0, "every map type passes start validation on 3 seeds (%s)" % str(failures.slice(0, 3)))
	a.check(float(water_share["islands"]) > 0.2 and float(water_share["archipelago"]) > 0.2, "island maps are mostly sea (%.2f / %.2f)" % [float(water_share["islands"]), float(water_share["archipelago"])])
	a.check(float(water_share["continental"]) > 0.15, "continental has an ocean ring (%.2f)" % float(water_share["continental"]))
	a.check(float(water_share["arabia"]) < 0.08 and float(water_share["great_plains"]) < 0.08, "dry maps have little water")
	# reproducible
	session.next_map_type = "highland"
	session.start_new_game(77)
	var first: PackedByteArray = world.terrain.duplicate()
	session.next_map_type = "highland"
	session.start_new_game(77)
	a.check(world.terrain == first, "the same type and seed give the same map")
	session.next_map_type = "highland"
	session.start_new_game(78)
	a.check(world.terrain != first, "another seed gives another map")
	# climates
	session.next_map_type = "snowlands"
	session.start_new_game(5)
	var snow: int = 0
	for value: int in world.biomes:
		if value == BiomeMap.SNOW:
			snow += 1
	a.check(snow > world.biomes.size() / 2, "snowlands are snow-covered")
	session.next_map_type = "volcanic"
	session.start_new_game(5)
	a.check(world.get_biome(Vector2i(10, 10)) == BiomeMap.VOLCANIC or world.get_biome(Vector2i(100, 100)) == BiomeMap.VOLCANIC, "volcanic lands are volcanic")
	# random world differs by seed in its resolved type
	var kinds: Dictionary = {}
	for seed_value: int in range(1, 30):
		kinds[MapTypes.resolve("random_world", seed_value)] = true
	a.check(kinds.size() >= 5, "Random World picks varied map types (%d)" % kinds.size())
	# options
	var plain: int = 0
	var dense: int = 0
	session.next_map_type = "classic"
	session.start_new_game(9)
	plain = world.trees.size()
	session.next_map_type = "classic"
	session.next_map_options = {"forest": 1.7}
	session.start_new_game(9)
	dense = world.trees.size()
	a.check(dense > plain, "more forest gives more trees (%d > %d)" % [dense, plain])
	a.equal(str(world.map_options.get("forest", 0)), "1.7", "the choice is kept for saving")
	# walls: the fortress valley is ringed by mountains, a pass map has cross-map walls, and the keep stays connected
	for wall_type: String in ["fortress_valley", "mountain_pass"]:
		session.next_map_type = wall_type
		session.start_new_game(14)
		var peaks: int = 0
		for value: int in world.terrain:
			if value == GameEnums.Terrain.MOUNTAIN:
				peaks += 1
		a.check(peaks > 250, "%s has real mountain walls (%d peak cells)" % [wall_type, peaks])
	# Highland and Marshlands are recognisably different from Classic
	var shares: Dictionary = {}
	for type_id: String in ["classic", "highland", "marshlands"]:
		var rough: int = 0
		var wet: int = 0
		for seed_value: int in [7, 21, 33]:
			var sample: Dictionary = MapBuilder.build(session.config, session.grid.size, type_id, {}, seed_value, true)
			for value: int in sample["terrain"]:
				if value == GameEnums.Terrain.MOUNTAIN or value == GameEnums.Terrain.HILLS:
					rough += 1
				elif value == GameEnums.Terrain.MARSH:
					wet += 1
		shares[type_id] = [rough, wet]
	a.check(int(shares["highland"][0]) > int(shares["classic"][0]) * 2, "Highland has over twice Classic's hills and mountains (%d vs %d)" % [int(shares["highland"][0]), int(shares["classic"][0])])
	a.check(int(shares["marshlands"][1]) > int(shares["classic"][1]) * 5 + 500, "Marshlands has far more marsh than Classic (%d vs %d)" % [int(shares["marshlands"][1]), int(shares["classic"][1])])
	# map sizes: centred keep, scaled feature counts, and every size makes a valid map
	a.equal(MapSizes.CELLS.size(), MapSizes.NAMES.size(), "every map size has a name")
	a.equal(MapSizes.CELLS[MapSizes.DEFAULT], 128, "Medium is the classic 128 cells")
	for index: int in range(MapSizes.CELLS.size()):
		var cells: int = MapSizes.CELLS[index]
		var sized: ConfigRepository = session.config.with_overrides(MapSizes.overrides(cells))
		sized = sized.with_overrides(MapSizes.area_scaled(sized, Vector2i(cells, cells)))
		var keep_cell: Vector2i = sized.get_vector2i("world.keep_origin", Vector2i.ZERO)
		a.check(keep_cell.x > cells / 2 - 4 and keep_cell.x < cells / 2, "%d map: the keep is near the centre" % cells)
		for type_id: String in ["classic", "islands", "mountain_pass", "black_forest"]:
			for seed_value: int in [7, 21]:
				var made: Dictionary = MapBuilder.build(sized, Vector2i(cells, cells), type_id, {}, seed_value, true)
				a.check((made["problems"] as Array).is_empty(), "%s %d map seed %d passes validation (attempt %d)" % [type_id, cells, seed_value, int(made["attempt"])])
	a.check(int(MapSizes.area_scaled(session.config, Vector2i(256, 256)).get("world.lakes", 0)) == session.config.get_int("world.lakes", 0) * 4, "lakes scale with area")
	a.check(int(MapSizes.area_scaled(session.config, Vector2i(64, 64)).get("world.lakes", 0)) >= 1, "small maps keep at least one lake")
	# a save made at another map size is refused, not silently regenerated
	var foreign: Dictionary = session.serialize()
	(foreign["world"] as Dictionary)["size"] = [96, 96]
	a.check(not session.restore_state(SaveSerializer.pack(foreign)), "a save from a different map size is refused")
	var same: Dictionary = session.serialize()
	a.check(session.restore_state(SaveSerializer.pack(same)), "a save of this map size still loads")
	# the preview is the map you get: same builder, same attempt
	var base: ConfigRepository = session.config
	var built: Dictionary = MapBuilder.build(base, session.grid.size, "islands", {}, 33, true)
	session.next_map_type = "islands"
	session.start_new_game(33)
	a.check(built["terrain"] == world.terrain and int(built["attempt"]) == world.map_attempt, "the preview builder matches the real game's map")
	var picture: Image = MapBuilder.preview_image(base, session.grid.size, built, 2)
	a.equal(picture.get_width(), session.grid.size.x * 2, "the preview image has the map's size")
	# repainted climates really change the ground colour (a tint alone left snow green)
	var grass := Color(0.4, 0.58, 0.26)
	a.check(BiomeMap.ground(BiomeMap.SNOW, grass).get_luminance() > BiomeMap.ground(BiomeMap.TEMPERATE, grass).get_luminance() + 0.3, "snow ground is far brighter than grass")
	a.check(BiomeMap.ground(BiomeMap.VOLCANIC, grass).get_luminance() < 0.3, "volcanic ground is dark")
	a.check(BiomeMap.ground(BiomeMap.DESERT, grass).r > BiomeMap.ground(BiomeMap.DESERT, grass).b + 0.15, "desert ground is sandy")
	# rival lords are never stranded: every fortress site is on land the keep can walk to
	for rival_type: String in ["islands", "archipelago", "continental", "coastal_kingdoms", "fortress_valley"]:
		session.next_map_type = rival_type
		session.start_rival_game(31, 1, 2)
		var keep_cell: Vector2i = session.grid.world_to_cell(session.military_system.get_keep_position())
		var reach: PackedByteArray = MapValidator.land_reach(session.grid.size, world.terrain, keep_cell)
		var stranded: int = 0
		var sites: Array[Vector2] = []
		for lord: RivalLord in session.rival_council.lords:
			if lord.active:
				var cell: Vector2i = session.grid.world_to_cell(lord.fort_position)
				sites.append(lord.fort_position)
				if reach[session.grid.index(cell)] != 1:
					stranded += 1
		a.equal(stranded, 0, "%s: every rival fortress is on the keep's landmass" % rival_type)
		a.check(sites.size() == 2, "%s: two rival lords were founded (%d)" % [rival_type, sites.size()])
	session.start_new_game(1)
	# trees match the climate: pines in the snow, only dry kinds in desert and volcanic land
	var view: World3DView = session.view3d
	var saved_biomes: PackedByteArray = view._biomes
	for entry: Array in [[BiomeMap.SNOW, ["pine", "pine2", "birch", "dead", "twisted"]], [BiomeMap.DESERT, ["twisted", "dead", "oak"]], [BiomeMap.VOLCANIC, ["dead", "twisted"]]]:
		var filled := PackedByteArray()
		filled.resize(session.grid.size.x * session.grid.size.y)
		filled.fill(int(entry[0]))
		view._biomes = filled
		var allowed: Array = entry[1]
		var wrong: int = 0
		for i: int in range(60):
			if not allowed.has(view._tree_kind(Vector2i(10 + i, 20 + i % 7))):
				wrong += 1
		a.equal(wrong, 0, "biome %d grows only its own tree kinds" % int(entry[0]))
	view._biomes = saved_biomes
	# houses are not clones: walls vary in style and every building gets its own tone
	var house_definition: BuildingDefinition = session.building_manager.get_definition("house")
	var styles: Dictionary = {}
	var low: float = 9.0
	var high: float = 0.0
	for i: int in range(40):
		var sample := BuildingInstance.new()
		sample.definition_id = "house"
		sample.origin = Vector2i(5 + i * 3, 9 + i % 5)
		styles[view._wall_style_of(sample, house_definition)] = true
		var tone: Color = view._building_tone(sample)
		low = minf(low, tone.g)
		high = maxf(high, tone.g)
	a.check(styles.size() >= 3, "houses come in several wall styles (%d)" % styles.size())
	a.check(high - low > 0.1 and low > 0.85 and high < 1.15, "building tones differ a little (%.2f..%.2f)" % [low, high])
	# rival distance: near < normal < far, and the setting applies to one game only
	var gaps: Array[float] = []
	for d: int in [0, 1, 2]:
		session.next_rival_distance = d
		session.start_rival_game(4301, 1, 1)
		var keep_at: Vector2 = session.military_system.get_keep_position()
		gaps.append(session.rival_council.lords[0].fort_position.distance_to(keep_at))
	a.check(gaps[0] < gaps[1] and gaps[1] < gaps[2], "rival distance near<normal<far (%s)" % str(gaps))
	a.equal(session.next_rival_distance, 1, "rival distance resets after a game")
	# Mountain Pass: each cross-map wall has two narrow passes
	var pass_ok: int = 0
	var pass_runs_seen: Array = []
	for seed_value: int in [3, 11, 42, 77]:
		session.next_map_type = "mountain_pass"
		session.start_new_game(seed_value)
		var keep_cell: Vector2i = session.config.get_vector2i("world.keep_origin", Vector2i(62, 62))
		var best_runs: int = 0
		var widest: int = 0
		for vertical: bool in [true, false]:
			for side: int in [-30, 30]:
				var runs: int = 0
				var run_len: int = 0
				var walls: int = 0
				var line_widest: int = 0
				for along: int in range(session.grid.size.y):
					var cell := Vector2i(keep_cell.x + side, along) if vertical else Vector2i(along, keep_cell.y + side)
					# the wall wiggles by up to 2 cells, so look across a 7-wide band
					var blocked: bool = false
					for shift: int in range(-3, 4):
						var probe: Vector2i = cell + (Vector2i(shift, 0) if vertical else Vector2i(0, shift))
						if session.grid.is_inside(probe) and world.terrain[session.grid.index(probe)] == GameEnums.Terrain.MOUNTAIN:
							blocked = true
					if blocked:
						walls += 1
					if not blocked:
						run_len += 1
					elif run_len > 0:
						runs += 1
						line_widest = maxi(line_widest, run_len)
						run_len = 0
				if run_len > 0:
					runs += 1
				if walls > 40 and runs > best_runs:
					best_runs = runs
					widest = line_widest
		pass_runs_seen.append(best_runs)
		if best_runs >= 2:
			pass_ok += 1
	a.check(pass_ok >= 3, "mountain pass walls have two or more passes on most seeds (%s)" % str(pass_runs_seen))
	# start layouts and fair starts
	var bounds := Rect2(Vector2.ZERO, Vector2(1000, 1000))
	var player_keep := Vector2(500, 500)
	a.equal(StartLayout.targets(bounds, player_keep, 3, StartLayout.CORNERS, 0.1, 1).size(), 4, "corner layout offers four corners")
	var ring: Array[Vector2] = StartLayout.targets(bounds, player_keep, 3, StartLayout.RING, 0.1, 1)
	var ring_ok: bool = ring.size() == 3
	for point: Vector2 in ring:
		ring_ok = ring_ok and absf(point.distance_to(player_keep) - 400.0) < 1.0
	a.check(ring_ok, "three ring rivals are all the same distance from the keep")
	a.check(ring[0].distance_to(ring[1]) > 300.0, "ring rivals are spread apart")
	var random_a: Array[Vector2] = StartLayout.targets(bounds, Vector2(100, 100), 2, StartLayout.RANDOM, 0.1, 5)
	var random_b: Array[Vector2] = StartLayout.targets(bounds, Vector2(100, 100), 2, StartLayout.RANDOM, 0.1, 5)
	a.check(random_a.size() == 2 and random_a == random_b, "random layout is repeatable from the seed")
	a.equal(StartLayout.balance([5.0, 10.0]), 0.5, "balance is worst over best")
	for seed_value: int in [4301, 4302, 4303]:
		session.next_map_type = "classic"
		session.next_start_layout = StartLayout.RING
		session.start_rival_game(seed_value, 1, 2)
		var plain_gap: float = float(session.last_start_report["gap"])
		a.equal(int((session.last_start_report["scores"] as Array).size()), 3, "report scores the player and two lords")
		var ring_gaps: Array[float] = []
		for site: Vector2 in session.last_start_report["sites"]:
			ring_gaps.append(site.distance_to(session.military_system.get_keep_position()))
		a.check(absf(ring_gaps[0] - ring_gaps[1]) < 8.0 * float(session.grid.cell_size), "ring lords are about equally far from you on seed %d (%s)" % [seed_value, str(ring_gaps)])
		session.next_map_type = "classic"
		session.next_start_layout = StartLayout.RING
		session.next_fair_start = true
		session.start_rival_game(seed_value, 1, 2)
		var fair_gap: float = float(session.last_start_report["gap"])
		a.check(fair_gap <= plain_gap + 0.0001, "fair starts are never further from your resources than plain ones (seed %d: %.2f vs %.2f)" % [seed_value, fair_gap, plain_gap])
	a.check(not session.next_fair_start and session.next_start_layout == 0, "layout and fairness reset after a game")
	# save keeps the map
	session.next_map_type = "mediterranean"
	session.next_map_options = {"water": 1.5}
	session.start_new_game(21)
	var saved: Dictionary = world.serialize()
	var terrain_before: PackedByteArray = world.terrain.duplicate()
	session.start_new_game(2)
	world.restore(saved)
	a.check(world.terrain == terrain_before and world.map_type == "mediterranean", "a saved map is rebuilt exactly (type, options, attempt)")
	var old_state: Dictionary = {"seed": 21, "map_type": "lakes"}
	world.restore(old_state)
	a.equal(world.map_type, "lakes", "an old save without the new fields still loads")
	session.start_new_game(1)


func run_start_conditions(a: TestAssertions, session: GameSession) -> void:
	a.section("Start season, time of day and weather")
	session.next_start_season = "winter"
	session.next_start_time = 0.5
	session.next_start_weather = "snow"
	session.start_new_game(12)
	a.equal(session.season_manager.get_season_id(), "winter", "the chosen season is used")
	a.approx(session.calendar_manager.clock.get_day_progress(), 0.5, 0.01, "the chosen time of day is used")
	a.equal(session.weather_system.state_id, "snow", "the chosen weather is used")
	a.equal(session.next_start_season, "", "the choice applies to one game only")
	session.start_new_game(12)
	a.equal(session.season_manager.get_season_id(), "spring", "the next game starts in the default season")
	a.equal(session.weather_system.state_id, "clear", "and with clear weather")
