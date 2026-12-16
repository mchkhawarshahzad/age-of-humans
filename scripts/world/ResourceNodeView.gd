class_name ResourceNodeView
extends Node2D

const AssetTextureLoader = preload("res://scripts/presentation/AssetTextures.gd")

## Batched tree and stone presentation. Trees use optional sprite artwork
## with a procedural fallback; stone deposits are drawn procedurally.

var grid: GridManager = null
var trees: Dictionary = {}
var stones: Dictionary = {}
var oak_texture: Texture2D = null
var rock_texture: Texture2D = null
var season_tint: Color = Color.WHITE


func setup(grid_manager: GridManager) -> void:
	grid = grid_manager
	oak_texture = AssetTextureLoader.load_optional("res://assets/terrain/oak.png")
	rock_texture = AssetTextureLoader.load_optional("res://assets/terrain/rock.png")
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func set_season_tint(tint: Color) -> void:
	season_tint = tint.lerp(Color.WHITE, 0.72)
	queue_redraw()


func render(tree_nodes: Dictionary, stone_nodes: Dictionary) -> void:
	trees = tree_nodes
	stones = stone_nodes
	queue_redraw()


func _draw() -> void:
	if grid == null:
		return
	for key: Variant in trees.keys():
		var node: ResourceNode = trees[key] as ResourceNode
		if node == null:
			continue
		var center: Vector2 = grid.cell_to_world(node.cell)
		if node.is_depleted():
			draw_circle(center, 4.0, Color("#5b4530"))
			continue
		if oak_texture != null:
			var extent: float = (
				12.0 + 3.0 * float(node.amount) / maxf(1.0, float(node.initial_amount))
			)
			var shade: float = 0.88 + float((node.cell.x * 13 + node.cell.y * 7) & 3) * 0.04
			var tint := Color(shade, shade, shade, 1.0) * season_tint
			draw_texture_rect(
				oak_texture,
				Rect2(center - Vector2.ONE * extent, Vector2.ONE * extent * 2.0),
				false,
				tint
			)
		else:
			var size: float = (
				10.0 + 3.0 * float(node.amount) / maxf(1.0, float(node.initial_amount))
			)
			var variant: int = (node.cell.x * 13 + node.cell.y * 7) & 1
			var foliage := Color("#315b35") if variant == 0 else Color("#426b3a")
			draw_circle(center + Vector2(2, 5), size * 0.72, Color(0.07, 0.12, 0.06, 0.35))
			draw_rect(Rect2(center + Vector2(-2, 1), Vector2(4, 9)), Color("#63452c"))
			draw_circle(center + Vector2(0, -2), size * 0.78, foliage.darkened(0.18))
			draw_circle(center + Vector2(-size * 0.4, -size * 0.16), size * 0.51, foliage)
			draw_circle(center + Vector2(size * 0.4, -size * 0.2), size * 0.50, foliage)
			draw_circle(
				center + Vector2(-size * 0.12, -size * 0.48), size * 0.53, foliage.lightened(0.14)
			)
			draw_circle(
				center + Vector2(-size * 0.33, -size * 0.55), size * 0.18, foliage.lightened(0.23)
			)
	for key: Variant in stones.keys():
		var node: ResourceNode = stones[key] as ResourceNode
		if node == null or node.is_depleted():
			continue
		var center: Vector2 = grid.cell_to_world(node.cell)
		if rock_texture != null:
			draw_texture_rect(
				rock_texture, Rect2(center - Vector2(16, 18), Vector2(32, 32)), false, season_tint * (Color(1.3, 0.8, 0.6) if node.resource_id == "iron" else (Color(1.5, 1.3, 0.5) if node.resource_id == "gold" else Color.WHITE))
			)
			continue
		var rock: PackedVector2Array = PackedVector2Array(
			[
				center + Vector2(-10, 5),
				center + Vector2(-5, -7),
				center + Vector2(6, -9),
				center + Vector2(11, 3),
				center + Vector2(5, 8),
			]
		)
		var rock_color := Color("#777b74")
		if node.resource_id == "iron":
			rock_color = Color("#9a5f3e")
		elif node.resource_id == "gold":
			rock_color = Color("#c9a227")
		draw_colored_polygon(rock, rock_color)
		draw_colored_polygon(
			PackedVector2Array(
				[
					center + Vector2(-5, -7),
					center + Vector2(6, -9),
					center + Vector2(2, 0),
				]
			),
			Color("#969a91")
		)
