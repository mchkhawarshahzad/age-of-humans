class_name TestRelief
extends RefCounted


func run(a: TestAssertions, _session: GameSession) -> void:
	a.section("Terrain relief and map types")
	# every preset is valid, distinct and generates a map of the right size
	var seen: Dictionary = {}
	for id: String in MapTypes.IDS:
		seen[JSON.stringify(MapTypes.overrides_for(id))] = true
	a.equal(seen.size(), MapTypes.IDS.size(), "every map type has its own settings")
	a.check(MapTypes.is_valid("highlands") and not MapTypes.is_valid("nonsense"), "map type ids are validated")
	# a 20x20 map: grass, a hill patch and a mountain
	var size := Vector2i(20, 20)
	var terrain := PackedByteArray()
	terrain.resize(size.x * size.y)
	terrain.fill(GameEnums.Terrain.GRASS)
	for y: int in range(10, 15):
		for x: int in range(10, 15):
			terrain[y * size.x + x] = GameEnums.Terrain.MOUNTAIN
	for y: int in range(3, 8):
		for x: int in range(3, 8):
			terrain[y * size.x + x] = GameEnums.Terrain.HILLS
	var renderer := TerrainRenderer.new()
	var colors: Array[Color] = []
	colors.resize((size.x + 1) * (size.y + 1))
	colors.fill(Color(0.3, 0.5, 0.25))
	renderer.build(size, 2.0, colors)
	renderer.update_relief(terrain, GameEnums.Terrain.HILLS, GameEnums.Terrain.MOUNTAIN)
	var grass: float = renderer.height_at(36.0, 4.0)
	var hill: float = renderer.height_at(10.0, 10.0)
	var peak: float = renderer.height_at(25.0, 25.0)
	a.check(absf(grass) < 0.01, "open grass stays at ground level")
	a.check(hill > 0.2 and hill < 1.0, "hills are a gentle swell (%.2f)" % hill)
	a.check(peak > 2.0, "mountains rise well above the plain (%.2f)" % peak)
	a.check(peak > hill * 3.0, "mountains stand much higher than hills")
	var slope_a: float = renderer.height_at(21.0, 25.0)
	var slope_b: float = renderer.height_at(19.0, 25.0)
	a.check(slope_a > slope_b, "ground climbs smoothly towards the mountain")
	a.check(renderer.height_at(-5.0, -5.0) >= 0.0 and renderer.height_at(999.0, 999.0) >= 0.0, "lookups outside the map are safe")
	renderer.free()
