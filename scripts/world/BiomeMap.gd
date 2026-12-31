class_name BiomeMap
extends RefCounted
## Climate zones laid over the terrain. Derived only from the seed and the generated terrain, so
## it is never saved: loading regenerates the same zones. The land around the keep is always
## temperate or lush, never harsh, so every opening is playable.
##
##   temperate: the default meadow and mixed woods.
##   steppe:    dry, straw-coloured grassland with scrub; thin soil, poor farms.
##   boreal:    cold ground under pine woods; short growing season, poor farms.
##   lush:      damp, green land along rivers and lakes; the best farmland.

const TEMPERATE: int = 0
const STEPPE: int = 1
const BOREAL: int = 2
const LUSH: int = 3
const DESERT: int = 4
const SNOW: int = 5
const VOLCANIC: int = 6

const IDS: Array[String] = ["temperate", "steppe", "boreal", "lush", "desert", "snow", "volcanic"]
const NAMES: Dictionary = {"temperate": "Temperate", "steppe": "Steppe", "boreal": "Boreal", "lush": "Lush", "desert": "Desert", "snow": "Snow", "volcanic": "Volcanic"}
## Farm yield multiplier per biome (applied on top of the ground type's own yield).
const FARM_YIELD: Array[float] = [1.0, 0.8, 0.7, 1.2, 0.75, 0.65, 0.7]
## Ground tint per biome, multiplied into the terrain colour.
const TINTS: Array[Color] = [Color(1, 1, 1), Color(1.06, 1.03, 0.88), Color(0.82, 0.95, 1.02), Color(0.88, 1.08, 0.86), Color.WHITE, Color.WHITE, Color.WHITE]
## Desert, snow and volcanic ground is repainted rather than tinted (a tint cannot turn grass white):
## the ground colour moves this far (second value) towards the first.
const GROUND_BLEND: Dictionary = {
	4: [Color(0.78, 0.68, 0.5), 0.7],
	5: [Color(1.0, 1.0, 1.0), 0.97],
	6: [Color(0.21, 0.18, 0.17), 0.78],
}
const SAFE_RADIUS: float = 20.0
const LUSH_REACH: int = 4


static func id_of(biome: int) -> String:
	return IDS[clampi(biome, 0, IDS.size() - 1)]


static func farm_yield(biome: int) -> float:
	return FARM_YIELD[clampi(biome, 0, FARM_YIELD.size() - 1)]


## The terrain colour a cell shows: the climate tint, or the repainted ground for desert/snow/volcanic.
static func ground(biome: int, base: Color) -> Color:
	if GROUND_BLEND.has(biome):
		var entry: Array = GROUND_BLEND[biome]
		var target: Color = entry[0]
		var blended: Color = base.lerp(target, float(entry[1]))
		# keep a trace of the base's own brightness so rock, hills and fields stay readable
		var lift: float = (base.r + base.g + base.b) / 3.0 / 0.45
		return Color(blended.r * clampf(lift, 0.7, 1.2), blended.g * clampf(lift, 0.7, 1.2), blended.b * clampf(lift, 0.7, 1.2), 1.0)
	var t: Color = TINTS[clampi(biome, 0, TINTS.size() - 1)]
	return Color(base.r * t.r, base.g * t.g, base.b * t.b, 1.0)


static func tint(biome: int) -> Color:
	return TINTS[clampi(biome, 0, TINTS.size() - 1)]


static func _noise(x: float, y: float, seed_value: int) -> float:
	var ix: int = int(floor(x))
	var iy: int = int(floor(y))
	var fx: float = x - float(ix)
	var fy: float = y - float(iy)
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	var a: float = _hash(ix, iy, seed_value)
	var b: float = _hash(ix + 1, iy, seed_value)
	var c: float = _hash(ix, iy + 1, seed_value)
	var d: float = _hash(ix + 1, iy + 1, seed_value)
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), fy)


static func _hash(x: int, y: int, seed_value: int) -> float:
	var v: int = (x * 73856093) ^ (y * 19349663) ^ (seed_value * 83492791)
	v = (v ^ (v >> 13)) * 1274126177
	v = v ^ (v >> 16)
	return float(v & 0xFFFF) / 65535.0


## One biome value per cell. `water_value` is the terrain enum for water.
## `climate` (a biome id, or -1) paints the whole map in one climate, as a map type asks for; green
## land beside water stays lush there unless the climate is snow or volcanic.
static func generate(size: Vector2i, seed_value: int, terrain: PackedByteArray, water_value: int, keep_origin: Vector2i, climate: int = -1) -> PackedByteArray:
	var biomes := PackedByteArray()
	biomes.resize(size.x * size.y)
	biomes.fill(TEMPERATE)
	if terrain.size() < size.x * size.y:
		return biomes
	# Distance (in cells, capped) to the nearest water, by a bounded sweep.
	var near_water := PackedByteArray()
	near_water.resize(size.x * size.y)
	for y: int in range(size.y):
		for x: int in range(size.x):
			if int(terrain[y * size.x + x]) != water_value:
				continue
			for dy: int in range(-LUSH_REACH, LUSH_REACH + 1):
				for dx: int in range(-LUSH_REACH, LUSH_REACH + 1):
					var nx: int = x + dx
					var ny: int = y + dy
					if nx >= 0 and ny >= 0 and nx < size.x and ny < size.y and dx * dx + dy * dy <= LUSH_REACH * LUSH_REACH:
						near_water[ny * size.x + nx] = 1
	for y: int in range(size.y):
		for x: int in range(size.x):
			var fx: float = float(x)
			var fy: float = float(y)
			# Two slow fields: temperature and dryness, each with a finer octave.
			var temperature: float = _noise(fx * 0.035, fy * 0.035, seed_value ^ 0x7E3) * 0.75 + _noise(fx * 0.09, fy * 0.09, seed_value ^ 0x9A1) * 0.25
			var dryness: float = _noise(fx * 0.03 + 40.0, fy * 0.03, seed_value ^ 0x5C7) * 0.75 + _noise(fx * 0.08, fy * 0.08 + 17.0, seed_value ^ 0x2B9) * 0.25
			# Pull both towards the middle around the keep so the start stays temperate.
			var away: float = Vector2(x - keep_origin.x, y - keep_origin.y).length()
			var calm: float = 1.0 - clampf((away - SAFE_RADIUS) / 12.0, 0.0, 1.0)
			temperature = lerpf(temperature, 0.5, calm)
			dryness = lerpf(dryness, 0.5, calm)
			var biome: int = TEMPERATE
			if temperature < 0.36:
				biome = BOREAL
			elif dryness > 0.62 and temperature > 0.45:
				biome = STEPPE
			if climate >= 0:
				biome = climate
			if near_water[y * size.x + x] == 1 and biome != BOREAL and biome != SNOW and biome != VOLCANIC:
				biome = LUSH
			biomes[y * size.x + x] = biome
	return biomes
