class_name TerrainMaterials
extends RefCounted
## Tileable normal maps for the ground's material layers (grass, rock, dirt), generated from seamless
## noise at start-up so they are original and need no files. Each set is a normal map whose bumpiness the
## ground shader also reads as roughness. They are tiled at two scales in the shader to hide repetition.

const SIZE: int = 256
const LAYERS: Dictionary = {
	# seed, noise type, frequency, octaves, bump strength
	"grass": {"seed": 11, "type": FastNoiseLite.TYPE_SIMPLEX_SMOOTH, "frequency": 0.055, "octaves": 4, "bump": 3.0},
	"rock": {"seed": 23, "type": FastNoiseLite.TYPE_CELLULAR, "frequency": 0.045, "octaves": 5, "bump": 12.0},
	"dirt": {"seed": 37, "type": FastNoiseLite.TYPE_PERLIN, "frequency": 0.03, "octaves": 5, "bump": 6.0},
}
## Colour variation per layer, around mid-grey so the ground shader can multiply it into the tint it already
## computes: {dark, light} ends of the ramp and how much the fine noise breaks it up.
const ALBEDO: Dictionary = {
	"grass": {"dark": Color(0.40, 0.50, 0.30), "light": Color(0.58, 0.64, 0.38), "fine": 0.45, "fine_freq": 0.22, "seed": 101},
	"rock": {"dark": Color(0.36, 0.34, 0.33), "light": Color(0.62, 0.59, 0.55), "fine": 0.3, "fine_freq": 0.12, "seed": 103},
	"dirt": {"dark": Color(0.40, 0.33, 0.27), "light": Color(0.60, 0.50, 0.40), "fine": 0.5, "fine_freq": 0.3, "seed": 107},
}
static var _cache: Dictionary = {}
static var _albedo_cache: Dictionary = {}


static func normal_map(layer: String) -> ImageTexture:
	if _cache.has(layer):
		return _cache[layer] as ImageTexture
	var spec: Dictionary = LAYERS[layer] as Dictionary
	var noise := FastNoiseLite.new()
	noise.seed = int(spec["seed"])
	noise.noise_type = int(spec["type"]) as FastNoiseLite.NoiseType
	noise.frequency = float(spec["frequency"])
	noise.fractal_octaves = int(spec["octaves"])
	var image: Image = noise.get_seamless_image(SIZE, SIZE, false, false, 0.2)
	var height: PackedByteArray = image.get_data()
	image.bump_map_to_normal_map(float(spec["bump"]))
	image.convert(Image.FORMAT_RGB8)
	# Height goes into the alpha channel (for parallax); normals stay in RGB.
	var rgb: PackedByteArray = image.get_data()
	var packed := PackedByteArray()
	packed.resize(SIZE * SIZE * 4)
	for i: int in range(SIZE * SIZE):
		packed[i * 4] = rgb[i * 3]
		packed[i * 4 + 1] = rgb[i * 3 + 1]
		packed[i * 4 + 2] = rgb[i * 3 + 2]
		packed[i * 4 + 3] = height[i]
	image = Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGBA8, packed)
	image.generate_mipmaps()
	var texture: ImageTexture = ImageTexture.create_from_image(image)
	_cache[layer] = texture
	return texture


## How rough a layer's normal map makes the surface: the average slope of its normals, 0..1.
static func bumpiness(layer: String) -> float:
	var image: Image = normal_map(layer).get_image()
	var total: float = 0.0
	var samples: int = 0
	for y: int in range(0, image.get_height(), 4):
		for x: int in range(0, image.get_width(), 4):
			var c: Color = image.get_pixel(x, y)
			total += Vector2(c.r * 2.0 - 1.0, c.g * 2.0 - 1.0).length()
			samples += 1
	return total / float(maxi(1, samples))


## Tileable colour map for a layer: RGB is the colour variation (mean near 0.5), alpha is ambient occlusion
## (crevices and the gaps between blades are darker). Built from the same seamless noise as the normal map.
static func albedo_map(layer: String) -> ImageTexture:
	if _albedo_cache.has(layer):
		return _albedo_cache[layer] as ImageTexture
	var look: Dictionary = ALBEDO[layer] as Dictionary
	var spec: Dictionary = LAYERS[layer] as Dictionary
	var broad := FastNoiseLite.new()
	broad.seed = int(spec["seed"])
	broad.noise_type = int(spec["type"]) as FastNoiseLite.NoiseType
	broad.frequency = float(spec["frequency"])
	broad.fractal_octaves = int(spec["octaves"])
	var fine := FastNoiseLite.new()
	fine.seed = int(look["seed"])
	fine.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fine.frequency = float(look["fine_freq"])
	fine.fractal_octaves = 3
	var a: PackedByteArray = broad.get_seamless_image(SIZE, SIZE, false, false, 0.2).get_data()
	var b: PackedByteArray = fine.get_seamless_image(SIZE, SIZE, false, false, 0.2).get_data()
	var dark: Color = look["dark"] as Color
	var light: Color = look["light"] as Color
	var fine_k: float = float(look["fine"])
	var out := PackedByteArray()
	out.resize(SIZE * SIZE * 4)
	for i: int in range(SIZE * SIZE):
		var h: float = float(a[i]) / 255.0
		var f: float = float(b[i]) / 255.0
		var t: float = clampf(h * (1.0 - fine_k) + f * fine_k, 0.0, 1.0)
		var c: Color = dark.lerp(light, t)
		var o: int = i * 4
		out[o] = int(c.r * 255.0)
		out[o + 1] = int(c.g * 255.0)
		out[o + 2] = int(c.b * 255.0)
		out[o + 3] = int(lerpf(0.55, 1.0, smoothstep(0.1, 0.7, t)) * 255.0)
	var image: Image = Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGBA8, out)
	image.generate_mipmaps()
	var texture: ImageTexture = ImageTexture.create_from_image(image)
	_albedo_cache[layer] = texture
	return texture


## Average brightness of a layer's colour map (0..1); the shader multiplies by twice this around 1.
static func mean_brightness(layer: String) -> float:
	var image: Image = albedo_map(layer).get_image()
	var total: float = 0.0
	var samples: int = 0
	for y: int in range(0, image.get_height(), 4):
		for x: int in range(0, image.get_width(), 4):
			var c: Color = image.get_pixel(x, y)
			total += (c.r + c.g + c.b) / 3.0
			samples += 1
	return total / float(maxi(1, samples))


## Spread of a layer's height map (max minus min, 0..1): parallax only shows with real relief.
static func height_range(layer: String) -> float:
	var image: Image = normal_map(layer).get_image()
	var low: float = 1.0
	var high: float = 0.0
	for y: int in range(0, image.get_height(), 4):
		for x: int in range(0, image.get_width(), 4):
			var h: float = image.get_pixel(x, y).a
			low = minf(low, h)
			high = maxf(high, h)
	return high - low
