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
		var size: float = 9.0 + 3.0 * float(node.amount) / maxf(1.0, float(node.initial_amount))
		draw_circle(center + Vector2(2, 3), size * 0.55, Color(0.10, 0.16, 0.10, 0.45))
		var crown: PackedVector2Array = PackedVector2Array(
			[
				center + Vector2(0, -size),
				center + Vector2(size * 0.75, size * 0.45),
				center + Vector2(-size * 0.75, size * 0.45),
			]
		)
		draw_colored_polygon(crown, Color("#2f5a32"))
		var crown_light: PackedVector2Array = PackedVector2Array(
			[
				center + Vector2(-1, -size * 0.75),
				center + Vector2(size * 0.45, size * 0.25),
				center + Vector2(-size * 0.6, size * 0.25),
			]
		)
		draw_colored_polygon(crown_light, Color("#47733d"))
		draw_rect(Rect2(center + Vector2(-2, size * 0.35), Vector2(4, 5)), Color("#5c4128"))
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
