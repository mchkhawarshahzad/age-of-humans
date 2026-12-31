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
## Brush work per layer: strokes, their length and width in pixels, mean direction and its spread.
const PAINT: Dictionary = {
	"grass": {"strokes": 700, "length": Vector2(14, 30), "width": Vector2(3, 7), "angle": 1.35, "spread": 0.45, "seed": 301},
	"rock": {"strokes": 800, "length": Vector2(6, 14), "width": Vector2(9, 18), "angle": 0.5, "spread": 1.3, "seed": 303},
	"dirt": {"strokes": 850, "length": Vector2(10, 20), "width": Vector2(7, 13), "angle": 0.1, "spread": 0.8, "seed": 307},
}
## Authored sets (tools/generate_pbr_ground.py) shipped as files: <layer>_albedo / _normal / _rough.
const PBR_DIR: String = "res://assets/terrain3d/pbr/"
static var _cache: Dictionary = {}
static var _rough_cache: Dictionary = {}


## The authored image for `layer`/`kind`, or null when the file is absent (the generated fallback is used then).
static func authored(layer: String, kind: String) -> Image:
	var path: String = "%s%s_%s.png" % [PBR_DIR, layer, kind]
	if not ResourceLoader.exists(path):
		return null
	var texture: Texture2D = load(path) as Texture2D
	if texture == null:
		return null
	var image: Image = texture.get_image()
	if image == null or image.is_empty():
		return null
	if image.is_compressed():
		image.decompress()
	return image


## Roughness map for a layer (R channel, 0..1); a flat mid-rough texture when there is no authored file.
static func roughness_map(layer: String) -> ImageTexture:
	if _rough_cache.has(layer):
		return _rough_cache[layer] as ImageTexture
	var image: Image = authored(layer, "rough")
	if image == null:
		image = Image.create_empty(4, 4, false, Image.FORMAT_L8)
		image.fill(Color(0.35, 0.35, 0.35))
	else:
		image.convert(Image.FORMAT_L8)
		image.generate_mipmaps()
	var texture: ImageTexture = ImageTexture.create_from_image(image)
	_rough_cache[layer] = texture
	return texture
static var _albedo_cache: Dictionary = {}


static func normal_map(layer: String) -> ImageTexture:
	if _cache.has(layer):
		return _cache[layer] as ImageTexture
	var shipped: Image = authored(layer, "normal")
	if shipped != null:
		shipped.convert(Image.FORMAT_RGBA8)
		shipped.generate_mipmaps()
		var shipped_texture: ImageTexture = ImageTexture.create_from_image(shipped)
		_cache[layer] = shipped_texture
		return shipped_texture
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


## Tileable colour map for a layer, painted with brush strokes (see PaintedTextures): RGB is the colour
## variation (mean near 0.5), alpha is ambient occlusion (darker where the paint is darker).
static func albedo_map(layer: String) -> ImageTexture:
	if _albedo_cache.has(layer):
		return _albedo_cache[layer] as ImageTexture
	var shipped: Image = authored(layer, "albedo")
	if shipped != null:
		shipped.convert(Image.FORMAT_RGBA8)
		shipped.generate_mipmaps()
		var shipped_texture: ImageTexture = ImageTexture.create_from_image(shipped)
		_albedo_cache[layer] = shipped_texture
		return shipped_texture
	var look: Dictionary = ALBEDO[layer] as Dictionary
	var paint: Dictionary = PAINT[layer] as Dictionary
	var dark: Color = look["dark"] as Color
	var light: Color = look["light"] as Color
	var mid: Color = dark.lerp(light, 0.5)
	var palette: Array[Color] = [dark.lerp(light, 0.1), dark.lerp(light, 0.3), mid, mid, dark.lerp(light, 0.7), dark.lerp(light, 0.9)]
	var canvas: PackedFloat32Array = PaintedTextures.paint(SIZE, mid, palette, int(paint["strokes"]), paint["length"] as Vector2, paint["width"] as Vector2, float(paint["angle"]), float(paint["spread"]), int(paint["seed"]))
	var image: Image = PaintedTextures.to_image(canvas, SIZE, 0.55)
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
