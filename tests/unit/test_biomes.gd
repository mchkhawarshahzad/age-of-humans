class_name TestBiomes
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Biomes")
	var world: WorldManager = session.world_manager
	var found: Dictionary = {}
	for seed_value: int in [1, 7, 21, 99]:
		session.start_new_game(seed_value)
		var first: PackedByteArray = world.biomes.duplicate()
		a.equal(first.size(), session.grid.size.x * session.grid.size.y, "seed %d: one biome per cell" % seed_value)
		for value: int in first:
			found[value] = true
		var keep: Vector2i = session.config.get_vector2i("world.keep_origin", Vector2i(62, 62))
		var harsh: int = 0
		for y: int in range(keep.y - 12, keep.y + 13):
			for x: int in range(keep.x - 12, keep.x + 13):
				var biome: int = world.get_biome(Vector2i(x, y))
				if biome == BiomeMap.STEPPE or biome == BiomeMap.BOREAL:
					harsh += 1
		a.equal(harsh, 0, "seed %d: the land around the keep is never steppe or boreal" % seed_value)
		var lush_far_from_water: int = 0
		for y: int in range(0, session.grid.size.y, 3):
			for x: int in range(0, session.grid.size.x, 3):
				if world.get_biome(Vector2i(x, y)) != BiomeMap.LUSH:
					continue
				var near: bool = false
				for dy: int in range(-BiomeMap.LUSH_REACH, BiomeMap.LUSH_REACH + 1):
					for dx: int in range(-BiomeMap.LUSH_REACH, BiomeMap.LUSH_REACH + 1):
						var cell := Vector2i(x + dx, y + dy)
						if session.grid.is_inside(cell) and world.get_terrain_id(cell) == "water":
							near = true
				if not near:
					lush_far_from_water += 1
		a.equal(lush_far_from_water, 0, "seed %d: lush land lies beside water" % seed_value)
		session.start_new_game(seed_value)
		a.check(world.biomes == first, "seed %d: the same seed gives the same biomes (so loading needs no extra save data)" % seed_value)
	a.check(found.size() >= 3, "several biomes appear across seeds (%d)" % found.size())
	a.check(BiomeMap.farm_yield(BiomeMap.LUSH) > 1.0 and BiomeMap.farm_yield(BiomeMap.STEPPE) < 1.0 and BiomeMap.farm_yield(BiomeMap.BOREAL) < 1.0, "lush farms yield more, harsh ones less")
	# farm yield follows the biome under the footprint
	var spot: Vector2i = Vector2i(-1, -1)
	for y: int in range(session.grid.size.y):
		for x: int in range(session.grid.size.x):
			if spot.x < 0 and world.get_terrain_id(Vector2i(x, y)) == "grass" and world.get_biome(Vector2i(x, y)) == BiomeMap.LUSH:
				spot = Vector2i(x, y)
	if spot.x >= 0:
		var expect: float = BiomeMap.farm_yield(BiomeMap.LUSH)
		a.check(absf(world.get_footprint_yield(spot, Vector2i(1, 1), "farm") - expect) < 0.001, "a farm on lush grass gets the lush bonus")
	a.equal(world.get_biome(Vector2i(-5, -5)), BiomeMap.TEMPERATE, "lookups outside the map are temperate")
	session.start_new_game(1)
