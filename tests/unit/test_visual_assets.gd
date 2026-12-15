class_name TestVisualAssets
extends RefCounted

const AssetTextureLoader = preload("res://scripts/presentation/AssetTextures.gd")


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Optional settlement artwork")
	var building_view: BuildingsView = session.world_view.buildings_view
	var resource_view: ResourceNodeView = session.world_view.resource_node_view
	for id: String in [
		"keep",
		"house",
		"woodcutter",
		"storage",
		"bakery",
		"smithy",
		"quarry",
		"iron_mine",
		"market"
	]:
		var texture: Texture2D = building_view.get_building_texture(id)
		a.check(texture != null, "%s artwork loads" % id)
		if texture != null:
			a.equal(texture.get_width(), 384 if id == "market" else 256, "%s artwork width" % id)
			a.equal(texture.get_height(), 256, "%s artwork height" % id)
	a.check(
		building_view.get_building_texture("unknown") == null, "other buildings retain fallback"
	)
	for rotation: int in range(4):
		var footprint: Vector2 = Vector2(96, 64) if rotation % 2 == 0 else Vector2(64, 96)
		a.equal(
			BuildingsView.get_artwork_size(footprint, rotation),
			Vector2(96, 64),
			"rectangular artwork fits its rotated footprint at orientation %d" % rotation
		)
	a.check(resource_view.oak_texture != null, "oak artwork loads")
	if resource_view.oak_texture != null:
		a.equal(resource_view.oak_texture.get_width(), 256, "oak artwork width")
		a.equal(resource_view.oak_texture.get_height(), 256, "oak artwork height")
	a.check(
		AssetTextureLoader.load_optional("res://assets/does-not-exist.png") == null,
		"missing artwork has a safe fallback"
	)
	var original_season: Color = session.season_manager.get_tint()
	var test_tint := Color(0.8, 0.6, 0.4)
	session.world_view.set_season_tint(test_tint)
	a.check(
		resource_view.season_tint.is_equal_approx(test_tint.lerp(Color.WHITE, 0.72)),
		"tree art follows seasonal tint"
	)
	session.world_view.set_season_tint(original_season)
	for path: String in [
		"res://assets/buildings/keep.png",
		"res://assets/buildings/house.png",
		"res://assets/buildings/woodcutter.png",
		"res://assets/buildings/storage.png",
		"res://assets/buildings/bakery.png",
		"res://assets/buildings/smithy.png",
		"res://assets/buildings/quarry.png",
		"res://assets/buildings/iron_mine.png",
		"res://assets/buildings/market.png",
		"res://assets/terrain/oak.png"
	]:
		# The hand-packed PCK contains source PNGs. Editor exports may use
		# imported textures instead, in which case there is no source file.
		if FileAccess.file_exists(path):
			var image := Image.new()
			a.equal(image.load(path), OK, "%s decodes" % path)
			if not image.is_empty():
				a.approx(image.get_pixel(0, 0).a, 0.0, 0.001, "%s background is transparent" % path)

	# Drive textured and missing-art draw branches without changing game state.
	var view := BuildingsView.new()
	view.setup(session.grid, session.building_manager.definitions)
	session.add_child(view)
	var buildings: Array[BuildingInstance] = []
	for rotation: int in range(4):
		var house := BuildingInstance.new()
		house.definition_id = "house"
		house.origin = Vector2i(10 + rotation * 3, 10)
		house.rotation = rotation
		house.state = GameEnums.BuildingState.COMPLETE
		buildings.append(house)
	for id: String in [
		"woodcutter", "storage", "bakery", "smithy", "quarry", "iron_mine", "market"
	]:
		for rotation: int in range(4):
			var workplace := BuildingInstance.new()
			workplace.definition_id = id
			workplace.origin = Vector2i(10 + rotation * 3, 20 if id == "woodcutter" else 24)
			workplace.rotation = rotation
			workplace.state = GameEnums.BuildingState.COMPLETE
			buildings.append(workplace)
	var keep := BuildingInstance.new()
	keep.definition_id = "keep"
	keep.origin = Vector2i(10, 15)
	keep.state = GameEnums.BuildingState.COMPLETE
	buildings.append(keep)
	var before_render: Array = []
	for instance: BuildingInstance in buildings:
		before_render.append(instance.serialize())
	view.render(buildings)
	await session.get_tree().process_frame
	var after_render: Array = []
	for instance: BuildingInstance in buildings:
		after_render.append(instance.serialize())
	a.equal(after_render, before_render, "artwork rendering does not alter building state")
	view.keep_texture = null
	view.house_texture = null
	view.woodcutter_texture = null
	view.storage_texture = null
	view.workplace_textures.clear()
	for id: String in ["bakery", "smithy", "quarry", "iron_mine", "market"]:
		a.check(view.get_building_texture(id) == null, "%s has a procedural fallback" % id)
	a.check(view.get_building_texture("woodcutter") == null, "woodcutter has a procedural fallback")
	a.check(view.get_building_texture("storage") == null, "storehouse has a procedural fallback")
	view.queue_redraw()
	await session.get_tree().process_frame
	a.check(view.is_inside_tree(), "procedural building fallback remains available")
	view.queue_free()

	var original_tree: Texture2D = resource_view.oak_texture
	resource_view.oak_texture = null
	resource_view.queue_redraw()
	await session.get_tree().process_frame
	a.check(resource_view.is_inside_tree(), "procedural tree fallback remains available")
	resource_view.oak_texture = original_tree
	resource_view.queue_redraw()
