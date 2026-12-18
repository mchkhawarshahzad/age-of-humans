class_name WorldView
extends Node2D

## Presentation-only composition root for the world. Simulation state lives in
## WorldManager, BuildingManager and PopulationManager.

var grid: GridManager = null
var terrain_manager: TerrainManager = null
var boundary_view: WorldBoundaryView = null
var resource_node_view: ResourceNodeView = null
var buildings_view: BuildingsView = null
var placement_preview: PlacementPreview = null
var obstacles_layer: Node2D = null
var units_layer: Node2D = null
var view3d: World3DView = null
var effects2d: Effects2D = null
var fog_view: FogView2D = null
var fog: FogOfWar = null:
	set(value):
		fog = value
		if fog_view != null:
			fog_view.fog = value


func setup(
	grid_manager: GridManager,
	terrain_definitions: Array[TerrainDefinition],
	building_definitions: Dictionary
) -> bool:
	grid = grid_manager

	terrain_manager = TerrainManager.new()
	terrain_manager.name = "TerrainManager"
	add_child(terrain_manager)
	if not terrain_manager.setup(grid, terrain_definitions):
		return false

	boundary_view = WorldBoundaryView.new()
	boundary_view.name = "WorldBoundaryView"
	add_child(boundary_view)
	boundary_view.setup(grid)

	resource_node_view = ResourceNodeView.new()
	resource_node_view.name = "ResourceNodeView"
	add_child(resource_node_view)
	resource_node_view.setup(grid)

	buildings_view = BuildingsView.new()
	buildings_view.name = "BuildingsView"
	add_child(buildings_view)
	buildings_view.setup(grid, building_definitions)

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

	fog_view = FogView2D.new()
	fog_view.name = "FogView"
	fog_view.world_size = grid.world_bounds().size
	fog_view.fog = fog
	add_child(fog_view)
	return true


func set_season_tint(tint: Color) -> void:
	if view3d != null:
		view3d.set_tint(tint)
	if terrain_manager != null:
		terrain_manager.set_season_tint(tint)
	if resource_node_view != null:
		resource_node_view.set_season_tint(tint)


func render_terrain3d(terrain: PackedByteArray, seed_value: int, biomes: PackedByteArray = PackedByteArray()) -> void:
	if view3d != null:
		view3d.set_terrain(terrain, seed_value, biomes)


func render_resources(trees: Dictionary, stones: Dictionary) -> void:
	if view3d != null:
		view3d.set_resources(trees, stones)
	if resource_node_view != null:
		resource_node_view.render(trees, stones)


func render_buildings(instances: Array[BuildingInstance]) -> void:
	if view3d != null:
		view3d.set_buildings(instances)
	if buildings_view != null:
		buildings_view.render(instances)


func set_selected_building(building_id: int) -> void:
	if view3d != null:
		view3d.set_selected_building(building_id)
	if buildings_view != null:
		buildings_view.set_selected(building_id)
