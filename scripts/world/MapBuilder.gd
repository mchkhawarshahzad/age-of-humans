class_name MapBuilder
extends RefCounted
## Builds a map from a type, options and seed. One place for the generate-validate-retry loop, shared
## by the game (WorldManager) and the new-game preview, so the preview shows the map you will get.

const MAX_ATTEMPTS: int = 12


## Returns {"terrain", "trees", "stones", "attempt", "problems", "biomes"}. With `validate` the map is
## rebuilt from derived seeds until MapValidator passes; otherwise `attempt` is used as given.
static func build(base: ConfigRepository, size: Vector2i, map_type: String, options: Dictionary, seed_value: int, validate: bool, attempt: int = 0) -> Dictionary:
	var keep: Vector2i = base.get_vector2i("world.keep_origin", Vector2i(62, 62))
	var resolved: String = MapTypes.resolve(map_type, seed_value)
	var preset: ConfigRepository = base.with_overrides(MapTypes.overrides_for(resolved))
	var tuned: ConfigRepository = preset.with_overrides(MapTypes.scaled(preset, options))
	tuned = tuned.with_overrides(MapSizes.area_scaled(tuned, size))
	var problems: Array[String] = []
	var current: int = attempt
	var result: Dictionary = {}
	while true:
		var generator := MapGenerator.new()
		generator.setup(size, tuned)
		result = generator.generate(seed_value if current == 0 else seed_value ^ (current * 0x9E3779B1))
		if not validate:
			break
		var verdict: Dictionary = MapValidator.check(size, result["terrain"], result["trees"], result["stones"], keep)
		if bool(verdict["ok"]):
			problems = []
			break
		problems = verdict["problems"]
		if current >= MAX_ATTEMPTS - 1:
			break
		current += 1
	result["attempt"] = current
	result["problems"] = problems
	result["biomes"] = BiomeMap.generate(size, seed_value, result["terrain"], GameEnums.Terrain.WATER, keep, MapTypes.climate_for(map_type, seed_value))
	return result


## A small picture of a built map: ground colours by terrain and climate, the keep marked.
static func preview_image(base: ConfigRepository, size: Vector2i, built: Dictionary, scale: int = 2) -> Image:
	var terrain: PackedByteArray = built["terrain"]
	var biomes: PackedByteArray = built["biomes"]
	var image := Image.create(size.x * scale, size.y * scale, false, Image.FORMAT_RGB8)
	for y: int in range(size.y):
		for x: int in range(size.x):
			var colour: Color = _colour(int(terrain[y * size.x + x]), int(biomes[y * size.x + x]))
			for dy: int in range(scale):
				for dx: int in range(scale):
					image.set_pixel(x * scale + dx, y * scale + dy, colour)
	var keep: Vector2i = base.get_vector2i("world.keep_origin", Vector2i(62, 62))
	for dy: int in range(-3 * scale, 3 * scale + 1):
		for dx: int in range(-3 * scale, 3 * scale + 1):
			var px: int = keep.x * scale + dx
			var py: int = keep.y * scale + dy
			if px >= 0 and py >= 0 and px < image.get_width() and py < image.get_height() and (absi(dx) >= 2 * scale or absi(dy) >= 2 * scale):
				image.set_pixel(px, py, Color(0.95, 0.15, 0.1))
	return image


static func _colour(terrain: int, biome: int) -> Color:
	match terrain:
		GameEnums.Terrain.WATER:
			return Color(0.16, 0.34, 0.6)
		GameEnums.Terrain.MOUNTAIN:
			return Color(0.45, 0.43, 0.42) if biome != BiomeMap.SNOW else Color(0.9, 0.93, 0.96)
		GameEnums.Terrain.STONE:
			return Color(0.55, 0.55, 0.52)
		GameEnums.Terrain.HILLS:
			return BiomeMap.tint(biome) * Color(0.55, 0.52, 0.34)
		GameEnums.Terrain.MARSH:
			return Color(0.46, 0.45, 0.2)
		GameEnums.Terrain.FOREST:
			return Color(0.1, 0.3, 0.12) if biome != BiomeMap.SNOW else Color(0.55, 0.68, 0.62)
		GameEnums.Terrain.FERTILE:
			return Color(0.45, 0.7, 0.25)
	var ground: Color = Color(0.4, 0.58, 0.26) * BiomeMap.tint(biome)
	if biome == BiomeMap.SNOW:
		ground = Color(0.88, 0.92, 0.96)
	return Color(minf(ground.r, 1.0), minf(ground.g, 1.0), minf(ground.b, 1.0))
