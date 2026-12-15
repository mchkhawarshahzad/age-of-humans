class_name BuildingsView
extends Node2D

const AssetTextureLoader = preload("res://scripts/presentation/AssetTextures.gd")

## Batched presentation of building instances. Does not own gameplay state.

var grid: GridManager = null
var definitions: Dictionary = {}
var buildings: Array[BuildingInstance] = []
var selected_building_id: int = -1
var keep_texture: Texture2D = null
var house_texture: Texture2D = null
var woodcutter_texture: Texture2D = null
var storage_texture: Texture2D = null
var workplace_textures: Dictionary = {}

# Cardinal bits are in world coordinates; camera rotation does not affect them.
const WALL_NORTH: int = 1
const WALL_EAST: int = 2
const WALL_SOUTH: int = 4
const WALL_WEST: int = 8
const WALL_ID: String = "wall"

# A presentation-only index, rebuilt from completed instances on each render.
var _completed_walls: Dictionary = {}


func setup(grid_manager: GridManager, building_definitions: Dictionary) -> void:
	grid = grid_manager
	definitions = building_definitions
	keep_texture = AssetTextureLoader.load_optional("res://assets/buildings/keep.png")
	house_texture = AssetTextureLoader.load_optional("res://assets/buildings/house.png")
	woodcutter_texture = AssetTextureLoader.load_optional("res://assets/buildings/woodcutter.png")
	storage_texture = AssetTextureLoader.load_optional("res://assets/buildings/storage.png")
	for id: String in ["bakery", "smithy", "quarry", "iron_mine", "market"]:
		workplace_textures[id] = AssetTextureLoader.load_optional(
			"res://assets/buildings/%s.png" % id
		)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func render(instances: Array[BuildingInstance]) -> void:
	buildings = instances
	_completed_walls.clear()
	for instance: BuildingInstance in buildings:
		if instance != null and instance.definition_id == WALL_ID and instance.is_complete():
			_completed_walls[instance.origin] = true
	queue_redraw()


func get_wall_connections(cell: Vector2i) -> int:
	if not _completed_walls.has(cell):
		return 0
	var mask: int = 0
	if _completed_walls.has(cell + Vector2i.UP):
		mask |= WALL_NORTH
	if _completed_walls.has(cell + Vector2i.RIGHT):
		mask |= WALL_EAST
	if _completed_walls.has(cell + Vector2i.DOWN):
		mask |= WALL_SOUTH
	if _completed_walls.has(cell + Vector2i.LEFT):
		mask |= WALL_WEST
	return mask


func set_selected(building_id: int) -> void:
	selected_building_id = building_id
	queue_redraw()


func _draw() -> void:
	if grid == null:
		return
	for instance: BuildingInstance in buildings:
		var definition: BuildingDefinition = (
			definitions.get(instance.definition_id, null) as BuildingDefinition
		)
		if definition == null:
			continue
		var footprint: Vector2i = instance.get_footprint(definition)
		var top_left: Vector2 = grid.cell_to_world_top_left(instance.origin)
		var rect := Rect2(top_left, Vector2(footprint) * grid.cell_size)
		var base_color: Color = _base_color(definition.category)
		if instance.state == GameEnums.BuildingState.UNDER_CONSTRUCTION:
			base_color = base_color.lerp(Color("#6b5940"), 0.45)
			draw_rect(rect, Color("#2d251b"), false, 2.0)
			draw_rect(rect.grow(-3.0), base_color)
			draw_rect(
				Rect2(
					rect.position + Vector2(4, rect.size.y - 8),
					Vector2((rect.size.x - 8) * instance.progress, 4)
				),
				Color("#d7b45a")
			)
			for i: int in range(3):
				var post := rect.position + Vector2(6 + i * (rect.size.x - 12) / 2.0, 6)
				draw_line(post, post + Vector2(0, rect.size.y - 12), Color("#4a3827"), 2.0)
		elif definition.id == WALL_ID and instance.is_complete():
			_draw_wall(rect, get_wall_connections(instance.origin))
		else:
			var artwork: Texture2D = get_building_texture(definition.id)
			if artwork != null:
				# Rotate sprite with the building, then restore transform before selection.
				draw_set_transform(rect.get_center(), float(instance.rotation) * PI * 0.5)
				var artwork_size: Vector2 = get_artwork_size(rect.size, instance.rotation)
				draw_texture_rect(artwork, Rect2(-artwork_size * 0.5, artwork_size), false)
				draw_set_transform(Vector2.ZERO)
			elif definition.id == "keep":
				_draw_keep(rect)
			elif definition.id == "farm":
				_draw_farm(rect)
			elif definition.id == "mill":
				_draw_mill(rect)
			elif definition.id == "barracks":
				_draw_barracks(rect)
			else:
				_draw_building(rect, base_color)
		if instance.id == selected_building_id:
			draw_rect(rect.grow(3.0), Color("#f0d98a"), false, 2.0)


static func get_artwork_size(rotated_size: Vector2, rotation: int) -> Vector2:
	if rotation % 2 != 0:
		return Vector2(rotated_size.y, rotated_size.x)
	return rotated_size


func get_building_texture(definition_id: String) -> Texture2D:
	match definition_id:
		"keep":
			return keep_texture
		"house":
			return house_texture
		"woodcutter":
			return woodcutter_texture
		"storage":
			return storage_texture
		_:
			return workplace_textures.get(definition_id, null) as Texture2D


func _draw_keep(rect: Rect2) -> void:
	# A simple original top-down keep with corner towers and a courtyard.
	var body: Rect2 = rect.grow(-5.0)
	var unit: float = minf(rect.size.x, rect.size.y)
	var tower: float = unit * 0.14
	draw_rect(body, Color("#4b473c"))
	draw_rect(body.grow(-4.0), Color("#a69e88"))
	draw_rect(body.grow(-10.0), Color("#6d6d59"))
	draw_rect(body.grow(-15.0), Color("#b0a78d"))
	var center: Vector2 = body.get_center()
	var hall := Rect2(center - Vector2(unit * 0.19, unit * 0.21), Vector2(unit * 0.38, unit * 0.42))
	draw_rect(hall, Color("#57473a"))
	draw_rect(hall.grow(-3.0), Color("#865842"))
	draw_line(
		Vector2(center.x, hall.position.y + 3.0),
		Vector2(center.x, hall.end.y - 3.0),
		Color("#c38b65"),
		1.5
	)
	for corner: Vector2 in [
		rect.position + Vector2(tower, tower),
		Vector2(rect.end.x - tower, rect.position.y + tower),
		rect.end - Vector2(tower, tower),
		Vector2(rect.position.x + tower, rect.end.y - tower)
	]:
		draw_circle(corner, tower, Color("#514d41"))
		draw_circle(corner, tower - 3.0, Color("#b3aa91"))
		draw_circle(corner, tower - 6.0, Color("#827c6b"))
	draw_rect(
		Rect2(Vector2(center.x - unit * 0.09, body.end.y - 8.0), Vector2(unit * 0.18, 10.0)),
		Color("#584334")
	)


func _draw_farm(rect: Rect2) -> void:
	# Fenced plot with ploughed wheat rows; no imported artwork required.
	var field: Rect2 = rect.grow(-3.0)
	draw_rect(field, Color("#5b4630"))
	var inner: Rect2 = field.grow(-3.0)
	draw_rect(inner, Color("#8a7a3c"))
	var rows: int = maxi(3, int(inner.size.y / 9.0))
	for i: int in range(rows):
		var y: float = inner.position.y + (float(i) + 0.5) * inner.size.y / float(rows)
		draw_line(
			Vector2(inner.position.x + 2.0, y),
			Vector2(inner.end.x - 2.0, y),
			Color("#d9b84e") if i % 2 == 0 else Color("#b89a3a"),
			3.0
		)
	for i: int in range(5):
		var x: float = field.position.x + float(i) * field.size.x / 4.0
		draw_line(Vector2(x, field.position.y), Vector2(x, field.position.y + 5.0), Color("#7a5a38"), 2.0)
		draw_line(Vector2(x, field.end.y - 5.0), Vector2(x, field.end.y), Color("#7a5a38"), 2.0)


func _draw_mill(rect: Rect2) -> void:
	# Stone tower with four sails.
	var unit: float = minf(rect.size.x, rect.size.y)
	var center: Vector2 = rect.get_center()
	var base: Rect2 = Rect2(center - Vector2(unit * 0.2, unit * 0.12), Vector2(unit * 0.4, unit * 0.48))
	draw_rect(base, Color("#4b473c"))
	draw_rect(base.grow(-2.0), Color("#b3aa91"))
	draw_rect(Rect2(base.position + Vector2(-2, -4), Vector2(base.size.x + 4, 7)), Color("#8d5e45"))
	var hub: Vector2 = center + Vector2(0, -unit * 0.12)
	for i: int in range(4):
		var angle: float = float(i) * PI * 0.5 + PI * 0.25
		var tip: Vector2 = hub + Vector2.from_angle(angle) * unit * 0.4
		draw_line(hub, tip, Color("#6b4a2e"), 3.0)
		draw_line(
			hub + Vector2.from_angle(angle) * unit * 0.15,
			tip,
			Color("#e3d7b3"),
			5.0
		)
	draw_circle(hub, 3.0, Color("#3a2c20"))


func _draw_barracks(rect: Rect2) -> void:
	# Stone hall with a red-roofed ridge and crossed training spears.
	var base: Rect2 = rect.grow(-4.0)
	draw_rect(base, Color("#2f2a26"))
	draw_rect(base.grow(-2.0), Color("#8f8a7c"))
	var roof := Rect2(base.position + Vector2(5, 5), base.size - Vector2(10, base.size.y * 0.35))
	draw_rect(roof, Color("#5b2a26"))
	draw_rect(roof.grow(-2.0), Color("#9c4a42"))
	draw_line(roof.position + Vector2(4, roof.size.y * 0.5), roof.end - Vector2(4, roof.size.y * 0.5), Color("#c97a6e"), 2.0)
	var door := Rect2(rect.get_center() + Vector2(-6, base.size.y * 0.1), Vector2(12, base.size.y * 0.3))
	draw_rect(door, Color("#3a2c20"))
	var rack: Vector2 = Vector2(base.end.x - 12.0, base.end.y - 6.0)
	draw_line(rack, rack + Vector2(-8, -16), Color("#6b4a2e"), 2.0)
	draw_line(rack + Vector2(-8, 0), rack + Vector2(0, -16), Color("#6b4a2e"), 2.0)


func _draw_building(rect: Rect2, base_color: Color) -> void:
	var unit: float = minf(rect.size.x, rect.size.y)
	var base: Rect2 = rect.grow(-4.0)
	draw_rect(base, Color("#352d24"))
	draw_rect(base.grow(-2.0), base_color)
	var roof := Rect2(base.position + Vector2(4, 4), base.size - Vector2(8, unit * 0.23))
	draw_rect(roof, Color("#5a392d"))
	draw_rect(roof.grow(-2.0), Color("#8d5e45"))
	draw_line(
		Vector2(roof.position.x + 3.0, roof.get_center().y),
		Vector2(roof.end.x - 3.0, roof.get_center().y),
		Color("#c28b64"),
		2.0
	)
	var door := Rect2(
		Vector2(base.get_center().x - 4.0, base.end.y - unit * 0.23),
		Vector2(8.0, unit * 0.23 - 2.0)
	)
	draw_rect(door, Color("#543b29"))


func _draw_wall(rect: Rect2, connections: int) -> void:
	# Draw a central stone pier and arms that meet at the tile boundary.
	# Only completed cardinal neighbors connect; unfinished sites remain distinct.
	var unit: float = minf(rect.size.x, rect.size.y)
	var half_width: float = unit * 0.28
	var center: Vector2 = rect.get_center()
	var stone := Color("#a69b83")
	var shade := Color("#554d41")
	var pier := Rect2(center - Vector2.ONE * half_width, Vector2.ONE * half_width * 2.0)
	var arms: Array[Rect2] = []
	if connections & WALL_NORTH:
		arms.append(
			Rect2(
				Vector2(center.x - half_width, rect.position.y),
				Vector2(half_width * 2.0, unit * 0.5)
			)
		)
	if connections & WALL_EAST:
		arms.append(
			Rect2(Vector2(center.x, center.y - half_width), Vector2(unit * 0.5, half_width * 2.0))
		)
	if connections & WALL_SOUTH:
		arms.append(
			Rect2(Vector2(center.x - half_width, center.y), Vector2(half_width * 2.0, unit * 0.5))
		)
	if connections & WALL_WEST:
		arms.append(
			Rect2(
				Vector2(rect.position.x, center.y - half_width),
				Vector2(unit * 0.5, half_width * 2.0)
			)
		)
	for arm: Rect2 in arms:
		draw_rect(arm, shade)
		draw_rect(arm.grow(-unit * 0.05), stone)
	# Extend the stone fill to the seam so adjacent segments do not leave gaps.
	var inner: float = half_width - unit * 0.05
	if connections & WALL_NORTH:
		draw_rect(
			Rect2(Vector2(center.x - inner, rect.position.y), Vector2(inner * 2.0, unit * 0.5)),
			stone
		)
	if connections & WALL_EAST:
		draw_rect(
			Rect2(Vector2(center.x, center.y - inner), Vector2(unit * 0.5, inner * 2.0)), stone
		)
	if connections & WALL_SOUTH:
		draw_rect(
			Rect2(Vector2(center.x - inner, center.y), Vector2(inner * 2.0, unit * 0.5)), stone
		)
	if connections & WALL_WEST:
		draw_rect(
			Rect2(Vector2(rect.position.x, center.y - inner), Vector2(unit * 0.5, inner * 2.0)),
			stone
		)
	draw_rect(pier, shade)
	draw_rect(pier.grow(-unit * 0.06), stone)
	draw_rect(pier.grow(-unit * 0.1), stone.lightened(0.16), false, 1.0)


func _base_color(category: String) -> Color:
	match category:
		"housing":
			return Color("#b99a6b")
		"production":
			return Color("#8c7a55")
		"storage":
			return Color("#9a8b67")
		"civic":
			return Color("#a8a08b")
		"agriculture":
			return Color("#8b9b55")
		_:
			return Color("#a08d6c")
