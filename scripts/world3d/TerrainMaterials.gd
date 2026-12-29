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
static var _cache: Dictionary = {}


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
	image.bump_map_to_normal_map(float(spec["bump"]))
	image.convert(Image.FORMAT_RGB8)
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
