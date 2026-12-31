class_name TestRelief
extends RefCounted


func run(a: TestAssertions, _session: GameSession) -> void:
	a.section("Terrain relief and map types")
	# every preset is valid, distinct and generates a map of the right size
	var seen: Dictionary = {}
	for id: String in MapTypes.IDS:
		seen[JSON.stringify(MapTypes.OVERRIDES[id])] = true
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
	a.check(hill > 0.2 and hill < 2.2, "hills are a rolling swell (%.2f)" % hill)
	a.check(peak > 4.0, "mountains rise well above the plain (%.2f)" % peak)
	a.check(peak > hill * 3.0, "mountains stand much higher than hills")
	var slope_a: float = renderer.height_at(21.0, 25.0)
	var slope_b: float = renderer.height_at(19.0, 25.0)
	a.check(slope_a > slope_b, "ground climbs smoothly towards the mountain")
	a.check(renderer.height_at(-5.0, -5.0) >= 0.0 and renderer.height_at(999.0, 999.0) >= 0.0, "lookups outside the map are safe")
	var ridge := PackedFloat32Array([0.0, 0.0, 1.0, 0.0, 0.0])
	var worn: PackedFloat32Array = TerrainRenderer._erode(ridge, 5, 1, 4, 0.1)
	a.check(worn[2] < 1.0 and worn[1] > 0.0 and absf(worn[0] + worn[1] + worn[2] + worn[3] + worn[4] - 1.0) < 0.001, "erosion wears a crest down and keeps the material")
	var hill_ground := PackedByteArray([7, 7, 7, 7, 7, 7, 7, 7])
	var slope := PackedFloat32Array([1.0, 0.8, 0.6, 0.4, 0.2, 0.1, 0.05, 0.0])
	var carved: PackedFloat32Array = TerrainRenderer._rain_erode(slope, 8, 1, 5, hill_ground, 7, 3)
	var total_before: float = 0.0
	var total_after: float = 0.0
	for k: int in range(8):
		total_before += slope[k]
		total_after += carved[k]
	a.check(carved != slope and total_after <= total_before + 0.0001, "rain carves the slope and never makes new material")
	a.check(TerrainRenderer._rain_erode(slope, 8, 1, 5, hill_ground, 7, 3) == carved, "rain erosion is the same for the same seed")
	var looks: Dictionary = {}
	for map_seed: int in range(1, 13):
		looks[str(TerrainRenderer.rock_look(map_seed)["tint"]) + str(snappedf(float(TerrainRenderer.rock_look(map_seed)["snow_line"]), 0.01))] = true
	a.check(looks.size() >= 4, "different maps get different rock colour and snow line (%d looks in 12 seeds)" % looks.size())
	a.check(TerrainRenderer.rock_look(77) == TerrainRenderer.rock_look(77), "a map's rock look is repeatable")
	a.equal(ColorGrade.PRESETS.size(), ColorGrade.NAMES.size(), "every colour grade has a name")
	a.check(float(ColorGrade.preset(3)["sat"]) > float(ColorGrade.preset(0)["sat"]) and float(ColorGrade.preset(4)["sat"]) < 1.0, "Vivid saturates and Muted desaturates")
	a.equal(ColorGrade.preset(99), ColorGrade.preset(ColorGrade.PRESETS.size() - 1), "an out-of-range grade is clamped")
	a.equal(MotionBlur.blur_vector(Vector2.ZERO, 0.0, 0.016, 60.0), Vector2.ZERO, "a still camera does not blur")
	var panning: Vector2 = MotionBlur.blur_vector(Vector2(2.0, 0.0), 0.0, 0.016, 30.0)
	a.check(panning.x > 0.0 and absf(panning.y) < 0.0001, "panning right blurs sideways")
	a.check(MotionBlur.blur_vector(Vector2(900.0, 900.0), 3.0, 0.016, 5.0).length() <= MotionBlur.MAX_BLUR + 0.00001, "the blur is capped")
	# Same seed, same land; another seed, another land.
	var heights_a: Array[float] = []
	var heights_b: Array[float] = []
	var heights_c: Array[float] = []
	for probe: float in [8.0, 12.0, 24.0, 26.0, 28.0]:
		heights_a.append(renderer.height_at(probe, probe))
	renderer.update_relief(terrain, GameEnums.Terrain.HILLS, GameEnums.Terrain.MOUNTAIN, -1, 0)
	for probe: float in [8.0, 12.0, 24.0, 26.0, 28.0]:
		heights_b.append(renderer.height_at(probe, probe))
	renderer.update_relief(terrain, GameEnums.Terrain.HILLS, GameEnums.Terrain.MOUNTAIN, -1, 1234)
	for probe: float in [8.0, 12.0, 24.0, 26.0, 28.0]:
		heights_c.append(renderer.height_at(probe, probe))
	a.check(heights_a == heights_b, "the same seed gives identical land")
	a.check(heights_a != heights_c, "a different seed gives different hills and ridges")
	renderer.free()
	_check_bumps(a)


## Mesh displacement: mounds on open land that stop at the shore, and the CPU lookup follows them.
func _check_bumps(a: TestAssertions) -> void:
	var size := Vector2i(40, 40)
	var terrain := PackedByteArray()
	terrain.resize(size.x * size.y)
	terrain.fill(GameEnums.Terrain.GRASS)
	for y: int in range(0, 40):
		for x: int in range(0, 10):
			terrain[y * size.x + x] = GameEnums.Terrain.WATER
	var renderer := TerrainRenderer.new()
	var colors: Array[Color] = []
	colors.resize((size.x + 1) * (size.y + 1))
	colors.fill(Color(0.3, 0.5, 0.25))
	renderer.build(size, 2.0, colors)
	renderer.update_relief(terrain, GameEnums.Terrain.HILLS, GameEnums.Terrain.MOUNTAIN, GameEnums.Terrain.WATER)
	var high: float = 0.0
	var low: float = 1.0
	var lake_high: float = 0.0
	for gz: int in range(0, 80, 2):
		for gx: int in range(40, 80, 2):
			var y: float = renderer.height_at(float(gx) + 0.3, float(gz) + 0.7)
			high = maxf(high, y)
			low = minf(low, y)
	for gz: int in range(0, 80, 2):
		for gx: int in range(0, 14, 2):
			lake_high = maxf(lake_high, renderer.height_at(float(gx), float(gz)))
	a.check(high > 0.05 and high <= TerrainRenderer.BUMP_HEIGHT + 0.03, "open land has mounds up to the set height (%.3f)" % high)
	a.check(low >= -0.001, "mounds only rise from the flat level (%.3f)" % low)
	a.check(lake_high < 0.01, "the lake bed and shore stay flat (%.3f)" % lake_high)
	# The lookup is continuous: neighbouring points never jump.
	var smooth: bool = true
	for gx: int in range(40, 78):
		if absf(renderer.height_at(float(gx), 30.0) - renderer.height_at(float(gx) + 0.25, 30.0)) > 0.05:
			smooth = false
	a.check(smooth, "ground height changes smoothly along the land")
	renderer.free()
