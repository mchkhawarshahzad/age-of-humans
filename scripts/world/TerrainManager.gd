class_name TerrainManager
extends Node2D

## Terrain presentation using Godot 4 TileMapLayer. The TileSet texture is
## generated at runtime so the prototype needs no imported image assets.

var grid: GridManager = null
var tile_map: TileMapLayer = null
var tile_set: TileSet = null
var definitions: Array[TerrainDefinition] = []
const VARIANTS_PER_TERRAIN: int = 4


func setup(grid_manager: GridManager, terrain_definitions: Array[TerrainDefinition]) -> bool:
	grid = grid_manager
	definitions = terrain_definitions
	tile_map = TileMapLayer.new()
	tile_map.name = "TerrainTileMapLayer"
	add_child(tile_map)
	tile_set = _create_tile_set()
	tile_map.tile_set = tile_set
	return tile_set != null


func render(terrain: PackedByteArray, seed_value: int) -> void:
	if grid == null or tile_map == null:
		return
	tile_map.clear()
	for y: int in range(grid.size.y):
		for x: int in range(grid.size.x):
			var cell := Vector2i(x, y)
			var value: int = int(terrain[grid.index(cell)])
			render_cell(cell, value, seed_value)
	tile_map.queue_redraw()


func render_cell(cell: Vector2i, value: int, seed_value: int) -> void:
	if grid == null or tile_map == null or not grid.is_inside(cell):
		return
	var terrain_index: int = clampi(value, 0, definitions.size() - 1)
	var variant: int = _variant_for_cell(cell, seed_value)
	tile_map.set_cell(cell, 0, Vector2i(terrain_index * VARIANTS_PER_TERRAIN + variant, 0))


func set_season_tint(tint: Color) -> void:
	if tile_map != null:
		tile_map.modulate = tint.lerp(Color.WHITE, 0.72)


func _variant_for_cell(cell: Vector2i, seed_value: int) -> int:
	# Stable visual variation only: never consumes the simulation RNG.
	var value: int = cell.x * 73856093 ^ cell.y * 19349663 ^ seed_value
	value = (value ^ (value >> 13)) * 1274126177
	return int((value ^ (value >> 16)) & (VARIANTS_PER_TERRAIN - 1))


func _create_tile_set() -> TileSet:
	if grid == null or definitions.is_empty():
		return null
	var tile_size: int = maxi(4, int(grid.cell_size))
	var count: int = definitions.size() * VARIANTS_PER_TERRAIN
	var image: Image = Image.create_empty(tile_size * count, tile_size, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 991
	for i: int in range(definitions.size()):
		var definition: TerrainDefinition = definitions[i]
		var ground: Color = _ground_color(definition)
		for variant: int in range(VARIANTS_PER_TERRAIN):
			var origin := Vector2i((i * VARIANTS_PER_TERRAIN + variant) * tile_size, 0)
			image.fill_rect(Rect2i(origin, Vector2i(tile_size, tile_size)), ground)
			for dot: int in range(32):
				var px: int = rng.randi_range(0, tile_size - 1)
				var py: int = rng.randi_range(0, tile_size - 1)
				var tone: Color = ground.lightened(0.10) if dot % 3 == 0 else ground.darkened(0.08)
				image.set_pixel(origin.x + px, py, tone)
				if py + 1 < tile_size and dot % 3 == 0:
					image.set_pixel(origin.x + px, py + 1, tone)
	var texture: ImageTexture = ImageTexture.create_from_image(image)
	var atlas := TileSetAtlasSource.new()
	atlas.texture = texture
	atlas.texture_region_size = Vector2i(tile_size, tile_size)
	for i: int in range(count):
		atlas.create_tile(Vector2i(i, 0))
	var result := TileSet.new()
	result.tile_size = Vector2i(tile_size, tile_size)
	result.add_source(atlas, 0)
	return result


func _ground_color(definition: TerrainDefinition) -> Color:
	# Forests and deposits are visible as objects on natural ground. Keeping
	# their logical terrain IDs intact avoids changing navigation or saves.
	if definition.id in ["forest", "stone"]:
		for terrain: TerrainDefinition in definitions:
			if terrain.id == "grass":
				return terrain.color
	return definition.color
