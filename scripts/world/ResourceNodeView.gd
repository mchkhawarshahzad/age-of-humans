class_name ResourceNodeView
extends Node2D

## Batched placeholder art for trees and stone deposits.
## No copyrighted artwork is used; all shapes are drawn procedurally.

var grid: GridManager = null
var trees: Dictionary = {}
var stones: Dictionary = {}


func setup(grid_manager: GridManager) -> void:
	grid = grid_manager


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
		var size: float = 10.0 + 3.0 * float(node.amount) / maxf(1.0, float(node.initial_amount))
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
		var rock: PackedVector2Array = PackedVector2Array(
			[
				center + Vector2(-10, 5),
				center + Vector2(-5, -7),
				center + Vector2(6, -9),
				center + Vector2(11, 3),
				center + Vector2(5, 8),
			]
		)
		draw_colored_polygon(rock, Color("#777b74"))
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
