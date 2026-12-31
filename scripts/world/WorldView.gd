class_name WorldView
extends Node2D

## Composition root between the simulation and the 3D renderer. It owns the node
## layers the simulation needs (units, building obstacles) and forwards world
## data to World3DView. Nothing here draws: the game is rendered in 3D only.

var grid: GridManager = null
var placement_preview: PlacementPreview = null
var obstacles_layer: Node2D = null
var units_layer: Node2D = null
var view3d: World3DView = null
var fog: FogOfWar = null


func setup(grid_manager: GridManager) -> bool:
	grid = grid_manager
	obstacles_layer = Node2D.new()
	obstacles_layer.name = "BuildingObstacles"
	add_child(obstacles_layer)
	units_layer = Node2D.new()
	units_layer.name = "Villagers"
	add_child(units_layer)
	placement_preview = PlacementPreview.new()
	placement_preview.name = "PlacementPreview"
	add_child(placement_preview)
	placement_preview.setup(grid)
	return true


func set_season_tint(tint: Color) -> void:
	if view3d != null:
		view3d.set_tint(tint)


func render_terrain3d(terrain: PackedByteArray, seed_value: int, biomes: PackedByteArray = PackedByteArray()) -> void:
	if view3d != null:
		view3d.set_terrain(terrain, seed_value, biomes)


func render_resources(trees: Dictionary, stones: Dictionary) -> void:
	if view3d != null:
		view3d.set_resources(trees, stones)


func render_buildings(instances: Array[BuildingInstance]) -> void:
	if view3d != null:
		view3d.set_buildings(instances)


func set_selected_buildings(ids: Array[int]) -> void:
	if view3d != null:
		view3d.set_selected_buildings(ids)


func set_selected_building(building_id: int) -> void:
	if view3d != null:
		view3d.set_selected_building(building_id)
