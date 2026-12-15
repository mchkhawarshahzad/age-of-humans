class_name TerrainManager
extends Node2D

## Terrain presentation using Godot 4 TileMapLayer. The TileSet texture is
## generated at runtime so the prototype needs no imported image assets.

var grid: GridManager = null
var tile_map: TileMapLayer = null
var tile_set: TileSet = null
var definitions: Array[TerrainDefinition] = []
var _seed_value: int = 0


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
	_seed_value = seed_value
	tile_map.clear()
	for y: int in range(grid.size.y):
		for x: int in range(grid.size.x):
			var cell := Vector2i(x, y)
			var value: int = int(terrain[grid.index(cell)])
			tile_map.set_cell(cell, 0, Vector2i(clampi(value, 0, definitions.size() - 1), 0))
	tile_map.queue_redraw()


func set_season_tint(tint: Color) -> void:
	if tile_map != null:
		tile_map.modulate = tint.lerp(Color.WHITE, 0.72)


func _create_tile_set() -> TileSet:
	if grid == null or definitions.is_empty():
		return null
	var tile_size: int = maxi(4, int(grid.cell_size))
	var image: Image = Image.create_empty(
		tile_size * definitions.size(), tile_size, false, Image.FORMAT_RGBA8
	)
	image.fill(Color("#263b29"))
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed_value + 991
	for i: int in range(definitions.size()):
		var definition: TerrainDefinition = definitions[i]
		var origin := Vector2i(i * tile_size, 0)
		image.fill_rect(Rect2i(origin, Vector2i(tile_size, tile_size)), definition.color)
		for _dot: int in range(18):
			var px: int = rng.randi_range(origin.x + 1, origin.x + tile_size - 2)
			var py: int = rng.randi_range(1, tile_size - 2)
			image.set_pixel(px, py, definition.color.lightened(rng.randf_range(0.04, 0.14)))
		image.fill_rect(Rect2i(origin, Vector2i(tile_size, 1)), definition.color.darkened(0.18))
		image.fill_rect(
			Rect2i(origin + Vector2i(0, tile_size - 1), Vector2i(tile_size, 1)),
			definition.color.darkened(0.18)
		)
	var texture: ImageTexture = ImageTexture.create_from_image(image)
	var atlas := TileSetAtlasSource.new()
	atlas.texture = texture
	atlas.texture_region_size = Vector2i(tile_size, tile_size)
	for i: int in range(definitions.size()):
		atlas.create_tile(Vector2i(i, 0))
	var result := TileSet.new()
	result.tile_size = Vector2i(tile_size, tile_size)
	result.add_source(atlas, 0)
	return result
