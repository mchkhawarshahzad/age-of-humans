class_name World3DView
extends Node3D

## 3D presentation of the same simulation. Logical positions stay 2D
## (x, y) and map to (x, 0, z) here at 1/16 scale, so a 32 px cell becomes a
## 2 unit square. Nothing in this node changes game state.

const S: float = 1.0 / 16.0
const PITCH_DEGREES: float = 52.0
const BASE_DISTANCE: float = 38.0
const PERSON_SCALE: float = 1.45
const BUILDING_HEIGHTS: Dictionary = {
	"keep": 4.2, "house": 3.2, "woodcutter": 2.2, "storage": 3.2, "granary": 3.2,
	"farm": 0.8, "mill": 4.3, "bakery": 3.2, "smithy": 3.4, "market": 2.4,
	"quarry": 1.0, "iron_mine": 1.6, "gold_mine": 1.6, "barracks": 3.4,
	"sheep_pen": 0.8, "orchard": 2.4, "fishing_hut": 1.9, "hunting_lodge": 2.4, "pasture": 0.9, "wall": 3.2, "tavern": 3.2, "chapel": 3.6,
}

var camera: Camera3D = null
var sun: DirectionalLight3D = null
var world_environment: WorldEnvironment = null
var grid: GridManager = null
var definitions: Dictionary = {}
var terrain_definitions: Array[TerrainDefinition] = []
var population_manager: PopulationManager = null
var military_system: MilitarySystem = null
var placement_manager: PlacementManager = null
var hauling_system: HaulingSystem = null
var workplace_system: WorkplaceSystem = null
var building_manager: BuildingManager = null

var _terrain: PackedByteArray = PackedByteArray()
var _terrain_seed: int = 0
var _trees: Dictionary = {}
var _stones: Dictionary = {}
var _buildings: Array[BuildingInstance] = []
var _selected_building_id: int = -1
var _rally_flag: Node3D = null
var _deposit_label: Label3D = null
var _deposit_cell: Vector2i = Vector2i(-1, -1)
var world_manager: WorldManager = null
var _dirty_terrain: bool = false
var _water: MeshInstance3D = null
var _dirty_resources: bool = false
var _dirty_buildings: bool = false
var _resource_cooldown: float = 0.0
var _ground: MeshInstance3D = null
var _rim_nodes: Array[Node] = []
var _decor_root: Node3D = null
var _ambient: AmbientLife = null
var _resource_root: Node3D = null
var _building_root: Node3D = null
var _people_root: Node3D = null
var _building_nodes: Dictionary = {}
var _dirt_cells: Dictionary = {}
var _dirt_signature: int = 0
var _people: Dictionary = {}
var _enemy_people: Dictionary = {}
var _ghost: MeshInstance3D = null
var _ghost_material: StandardMaterial3D = null
var _highlight: MeshInstance3D = null
var _time: float = 0.0
var _view_center: Vector2 = Vector2.ZERO


func setup(grid_manager: GridManager, building_definitions: Dictionary, terrains: Array[TerrainDefinition]) -> void:
	grid = grid_manager
	definitions = building_definitions
	terrain_definitions = terrains
	name = "World3D"
	_build_environment()
	camera = Camera3D.new()
	camera.name = "Camera3D"
	camera.fov = 50.0
	camera.near = 0.5
	camera.far = 700.0
	add_child(camera)
	_decor_root = Node3D.new()
	_decor_root.name = "Decor"
	add_child(_decor_root)
	_ambient = AmbientLife.new()
	_ambient.name = "AmbientLife"
	add_child(_ambient)
	_resource_root = Node3D.new()
	_resource_root.name = "Resources"
	add_child(_resource_root)
	_building_root = Node3D.new()
	_building_root.name = "Buildings"
	add_child(_building_root)
	_people_root = Node3D.new()
	_people_root.name = "People"
	add_child(_people_root)
	_build_overlays()
	visible = false


var projectile_system: ProjectileSystem = null
var _attacks: Dictionary = {}
var _dying: Dictionary = {}
var _corpses: Array[Dictionary] = []
var _arrow_nodes: Dictionary = {}
var _hover_key: String = ""


func bind(
	buildings: BuildingManager,
	population: PopulationManager,
	military: MilitarySystem,
	placement: PlacementManager,
	hauling: HaulingSystem,
	workplaces: WorkplaceSystem
) -> void:
	building_manager = buildings
	population_manager = population
	military_system = military
	placement_manager = placement
	hauling_system = hauling
	workplace_system = workplaces
	if workplaces != null and not workplaces.cycle_completed.is_connected(_on_cycle_completed):
		workplaces.cycle_completed.connect(_on_cycle_completed)
	if not military_system.attack_performed.is_connected(_on_attack):
		military_system.attack_performed.connect(_on_attack)
		military_system.enemy_killed.connect(func(enemy_id: int) -> void: _dying["e:%d" % enemy_id] = true)
		military_system.villager_killed.connect(func(villager_id: int) -> void: _dying["p:%d" % villager_id] = true)


func activate(on: bool) -> void:
	visible = on
	if camera != null:
		camera.current = on
	if on:
		_dirty_terrain = not _terrain.is_empty()
		_dirty_resources = true
		_dirty_buildings = true
		_resource_cooldown = 0.0


func is_active() -> bool:
	return visible


# --- data feeds (called by WorldView even while hidden) ----------------------

func set_terrain(terrain: PackedByteArray, seed_value: int) -> void:
	if terrain == _terrain and seed_value == _terrain_seed:
		return
	_terrain = terrain
	_terrain_seed = seed_value
	_dirty_terrain = true


func set_resources(trees: Dictionary, stones: Dictionary) -> void:
	_trees = trees
	_stones = stones
	_dirty_resources = true


func set_buildings(instances: Array[BuildingInstance]) -> void:
	_buildings = instances
	_dirty_buildings = true


func set_selected_building(building_id: int) -> void:
	_selected_building_id = building_id


func set_tint(tint: Color) -> void:
	LowPoly.shared_material().albedo_color = tint.lerp(Color.WHITE, 0.7)
	if sun != null:
		sun.light_color = Color(1.0, 0.95, 0.84).lerp(tint, 0.3)


# --- camera -----------------------------------------------------------------

## Mirrors the 2D camera state. `rotation_radians` follows the 2D camera.
func set_view(center: Vector2, zoom_value: float, rotation_radians: float) -> void:
	if camera == null or not camera.is_inside_tree():
		return
	_view_center = center
	var target := Vector3(center.x * S, 0.0, center.y * S)
	var distance: float = BASE_DISTANCE / maxf(0.1, zoom_value)
	var pitch: float = deg_to_rad(PITCH_DEGREES)
	var forward := Vector3(sin(rotation_radians), 0.0, -cos(rotation_radians))
	var position_3d: Vector3 = target - forward * distance * cos(pitch) + Vector3.UP * distance * sin(pitch)
	camera.look_at_from_position(position_3d, target, Vector3.UP)


## Where a screen point lands on flat ground, in 2D world coordinates.
func ground_point(screen_position: Vector2) -> Vector2:
	if camera == null or not camera.is_inside_tree():
		return screen_position
	var origin: Vector3 = camera.project_ray_origin(screen_position)
	var direction: Vector3 = camera.project_ray_normal(screen_position)
	if direction.y > -0.0001:
		return _view_center
	var t: float = -origin.y / direction.y
	var hit: Vector3 = origin + direction * t
	return Vector2(hit.x, hit.z) / S


func to_screen(world_position: Vector2) -> Vector2:
	if camera == null or not camera.is_inside_tree():
		return world_position
	return camera.unproject_position(Vector3(world_position.x * S, 0.0, world_position.y * S))


## Like ground_point, but a click on a roof or a standing person resolves to
## that building or person instead of the ground behind it.
func pick_point(screen_position: Vector2) -> Vector2:
	if camera == null or not camera.is_inside_tree():
		return screen_position
	var origin: Vector3 = camera.project_ray_origin(screen_position)
	var direction: Vector3 = camera.project_ray_normal(screen_position)
	var best_t: float = INF
	var best := Vector2.ZERO
	var found: bool = false
	# People: distance from the ray to points along the body.
	for rig: Dictionary in _people.values():
		var root: Node3D = rig["root"] as Node3D
		if root == null or not root.visible:
			continue
		for height: float in [0.5, 1.4, 2.2]:
			var point: Vector3 = root.position + Vector3(0, height, 0)
			var along: float = (point - origin).dot(direction)
			if along < 0.0:
				continue
			if (origin + direction * along).distance_to(point) < 0.6 and along < best_t:
				best_t = along
				best = Vector2(root.position.x, root.position.z) / S
				found = true
	for rig: Dictionary in _enemy_people.values():
		var root: Node3D = rig["root"] as Node3D
		if root == null:
			continue
		for height: float in [0.5, 1.4, 2.2]:
			var point: Vector3 = root.position + Vector3(0, height, 0)
			var along: float = (point - origin).dot(direction)
			if along < 0.0:
				continue
			if (origin + direction * along).distance_to(point) < 0.6 and along < best_t:
				best_t = along
				best = Vector2(root.position.x, root.position.z) / S
				found = true
	# Buildings: march along the ray until it is inside a footprint under its roof.
	if direction.y < -0.0001 and building_manager != null:
		var ground_t: float = -origin.y / direction.y
		var step: float = 0.4
		var t: float = 0.0
		while t < minf(ground_t, best_t):
			var point: Vector3 = origin + direction * t
			var cell: Vector2i = grid.world_to_cell(Vector2(point.x, point.z) / S)
			var instance: BuildingInstance = building_manager.get_at_cell(cell)
			if instance != null:
				var height: float = float(BUILDING_HEIGHTS.get(instance.definition_id, 2.5))
				if point.y <= height:
					return Vector2(point.x, point.z) / S
			t += step
	if found:
		return best
	return ground_point(screen_position)


# --- construction of the static world ---------------------------------------

func _build_environment() -> void:
	world_environment = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#a9c3d6")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#d6cdb2")
	env.ambient_light_energy = 0.55
	# Filmic grading: soft highlights, slightly muted colours, gentle bloom.
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.tonemap_white = 5.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.0
	env.adjustment_contrast = 1.08
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_hdr_threshold = 1.1
	# Screen-space ambient occlusion (Forward+ / Mobile renderers; ignored on Compatibility).
	env.ssao_enabled = true
	env.ssao_radius = 1.6
	env.ssao_intensity = 2.2
	env.ssao_power = 1.6
	env.ssao_detail = 0.6
	env.ssil_enabled = false
	env.fog_enabled = true
	env.fog_light_color = Color("#d4d2bc")
	env.fog_density = 0.0016
	world_environment.environment = env
	add_child(world_environment)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, -38.0, 0.0)
	sun.light_energy = 1.1
	sun.light_color = Color(1.0, 0.92, 0.78)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	add_child(sun)


func _build_overlays() -> void:
	_ghost = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	_ghost.mesh = box
	_ghost_material = StandardMaterial3D.new()
	_ghost_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_material.albedo_color = Color(0.3, 0.9, 0.35, 0.45)
	_ghost.material_override = _ghost_material
	_ghost.visible = false
	add_child(_ghost)
	_highlight = MeshInstance3D.new()
	_highlight.mesh = box
	var line_material := StandardMaterial3D.new()
	line_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	line_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line_material.albedo_color = Color(1.0, 0.9, 0.5, 0.28)
	_highlight.material_override = line_material
	_highlight.visible = false
	add_child(_highlight)


func _ground_color_for(value: int) -> Color:
	var index: int = clampi(value, 0, terrain_definitions.size() - 1)
	var definition: TerrainDefinition = terrain_definitions[index]
	if definition.id == "forest" or definition.id == "stone":
		for other: TerrainDefinition in terrain_definitions:
			if other.id == "grass":
				return _naturalise(other.color)
	return _naturalise(definition.color)


## Real ground is duller and darker than the palette swatches.
func _naturalise(color: Color) -> Color:
	var grey: float = color.get_luminance()
	return Color(
		lerpf(grey, color.r, 0.72) * 0.9, lerpf(grey, color.g, 0.72) * 0.9, lerpf(grey, color.b, 0.72) * 0.88, 1.0
	)


const GROUND_SHADER: String = """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float strength = 1.0;
uniform float near_size = 3.0;
uniform float far_size = 19.0;
varying vec3 world_pos;
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 uv = world_pos.xz;
	vec3 far_tex = texture(detail, uv / far_size).rgb;
	vec3 near_tex = texture(detail, uv / near_size + vec2(0.37, 0.11)).rgb;
	vec3 grain = clamp(mix(far_tex, near_tex, 0.5) * 2.0, 0.45, 1.55);
	ALBEDO = COLOR.rgb * tint.rgb * mix(vec3(1.0), grain, strength);
	ROUGHNESS = 0.95;
	SPECULAR = 0.05;
}
"""
const WATER_SHADER: String = """
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform vec4 shallow : source_color = vec4(0.22, 0.74, 0.78, 1.0);
uniform vec4 deep : source_color = vec4(0.04, 0.36, 0.66, 1.0);
varying vec3 world_pos;
// Sum of travelling waves; returns height and writes the slope.
float waves(vec2 p, float t, out vec2 slope) {
	vec2 d1 = vec2(1.0, 0.3);
	vec2 d2 = vec2(-0.4, 1.0);
	vec2 d3 = vec2(0.8, -0.9);
	float a1 = p.x * d1.x + p.y * d1.y;
	float a2 = p.x * d2.x + p.y * d2.y;
	float a3 = p.x * d3.x + p.y * d3.y;
	float h = 0.5 * sin(a1 * 1.3 + t * 1.2) + 0.3 * sin(a2 * 2.1 + t * 1.7) + 0.2 * sin(a3 * 3.4 + t * 2.3);
	slope = 0.5 * 1.3 * cos(a1 * 1.3 + t * 1.2) * d1 + 0.3 * 2.1 * cos(a2 * 2.1 + t * 1.7) * d2 + 0.2 * 3.4 * cos(a3 * 3.4 + t * 2.3) * d3;
	return h;
}
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 sl;
	VERTEX.y += waves(world_pos.xz, TIME, sl) * 0.06 * (1.0 - COLOR.r);
}
void fragment() {
	vec2 p = world_pos.xz;
	vec2 slope;
	float h = waves(p, TIME, slope);
	vec3 n = normalize(vec3(-slope.x * 0.18, 1.0, -slope.y * 0.18));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float body = clamp(0.5 + 0.35 * h, 0.0, 1.0);
	vec3 col = mix(deep.rgb, shallow.rgb, body);
	// Shore: COLOR.r is 1 at the bank and 0 in open water. A wobbling threshold
	// turns the square cell edge into a soft, irregular waterline.
	float n1 = sin(p.x * 2.3 + p.y * 1.7) * sin(p.y * 2.9 - p.x * 1.1);
	float n2 = sin(p.x * 5.1 - p.y * 4.3 + TIME * 0.4);
	float s = clamp(COLOR.r + 0.22 * n1 + 0.08 * n2, 0.0, 1.0);
	float lap = 0.5 + 0.5 * sin(TIME * 1.4 + p.x * 0.6 + p.y * 0.45);
	col = mix(col, shallow.rgb * 1.2, smoothstep(0.1, 0.8, s) * 0.7);
	float foam = exp(-pow((s - (0.66 + 0.06 * lap)) / 0.07, 2.0));
	col = mix(col, vec3(0.95, 0.98, 1.0), foam * 0.55);
	ALBEDO = col;
	ALPHA = (1.0 - smoothstep(0.62, 0.9, s)) * 0.92;
	ROUGHNESS = 0.06;
	METALLIC = 0.1;
	SPECULAR = 0.95;
}
"""
static var _water_shader: Shader = null


static func water_material() -> ShaderMaterial:
	if _water_shader == null:
		_water_shader = Shader.new()
		_water_shader.code = WATER_SHADER
	var material := ShaderMaterial.new()
	material.shader = _water_shader
	return material


const GROUND_TEXTURE: String = "res://assets/terrain3d/ground_detail.png"
static var _ground_shader: Shader = null


## Ground material: vertex colours multiplied by a tiling detail texture sampled
## at two scales. Replace assets/terrain3d/ground_detail.png to restyle it.
static func ground_material(tint: Color) -> ShaderMaterial:
	if _ground_shader == null:
		_ground_shader = Shader.new()
		_ground_shader.code = GROUND_SHADER
	var material := ShaderMaterial.new()
	material.shader = _ground_shader
	material.set_shader_parameter("tint", tint)
	var texture: Texture2D = null
	if ResourceLoader.exists(GROUND_TEXTURE):
		texture = load(GROUND_TEXTURE) as Texture2D
	if texture != null:
		material.set_shader_parameter("detail", texture)
	else:
		material.set_shader_parameter("strength", 0.0)
	return material


## Shoreline strength of a lake-bed corner: bank 1, half-wet edge 0.5, deep water 0.
func _shore_level(depth: float) -> float:
	if depth > -0.1:
		return 1.0
	if depth > -0.4:
		return 0.5
	return 0.0


func _rebuild_terrain() -> void:
	_dirty_terrain = false
	if grid == null or _terrain.is_empty() or terrain_definitions.is_empty():
		return
	if _ground != null:
		_ground.queue_free()
	var st: SurfaceTool = LowPoly.begin()
	var cs: float = grid.cell_size * S
	# One colour per grid corner: the average of the four cells around it, with
	# soft large-scale noise. Neighbouring quads blend, so no tile grid shows.
	var width: int = grid.size.x
	var height: int = grid.size.y
	var corner_colors: Array[Color] = []
	corner_colors.resize((width + 1) * (height + 1))
	for vy: int in range(height + 1):
		for vx: int in range(width + 1):
			var sum := Color(0, 0, 0, 1)
			var count: int = 0
			for oy: int in range(-1, 1):
				for ox: int in range(-1, 1):
					var cx: int = vx + ox
					var cy: int = vy + oy
					if cx < 0 or cy < 0 or cx >= width or cy >= height:
						continue
					var base: Color = _ground_color_for(int(_terrain[grid.index(Vector2i(cx, cy))]))
					sum.r += base.r
					sum.g += base.g
					sum.b += base.b
					count += 1
			var n: float = float(maxi(1, count))
			var broad: float = 0.5 + 0.5 * sin(float(vx) * 0.21 + sin(float(vy) * 0.17) * 1.7) * cos(float(vy) * 0.19)
			var shade: float = 0.9 + 0.14 * broad + 0.04 * _hash01(vx, vy, 3)
			# Meadow patches: broad dry-straw and lush-green drifts break up the plain lawn.
			var patch: float = sin(float(vx) * 0.09 + 1.3) * sin(float(vy) * 0.11 + sin(float(vx) * 0.05) * 2.0)
			var patch_tint := Color(1.0, 1.0, 1.0)
			if patch > 0.35:
				patch_tint = Color(1.12, 1.04, 0.78).lerp(Color.WHITE, 1.0 - (patch - 0.35) * 1.4)
			elif patch < -0.4:
				patch_tint = Color(0.86, 1.0, 0.86).lerp(Color.WHITE, 1.0 - (-patch - 0.4) * 1.5)
			sum.r *= patch_tint.r
			sum.g *= patch_tint.g
			sum.b *= patch_tint.b
			var dirt: int = 0
			for oy2: int in range(-1, 1):
				for ox2: int in range(-1, 1):
					if _dirt_cells.has(Vector2i(vx + ox2, vy + oy2)):
						dirt += 1
			if dirt > 0 and count > 0 and int(_terrain[grid.index(Vector2i(clampi(vx, 0, width - 1), clampi(vy, 0, height - 1)))]) != GameEnums.Terrain.WATER:
				var mix: float = float(dirt) / 4.0 * 0.75
				var earth := Color("#8a6f4a").lerp(Color("#7a6040"), _hash01(vx, vy, 9))
				var blended := Color(sum.r / n, sum.g / n, sum.b / n, 1.0).lerp(earth, mix)
				corner_colors[vy * (width + 1) + vx] = Color(blended.r * shade, blended.g * shade, blended.b * shade, 1.0)
				continue
			corner_colors[vy * (width + 1) + vx] = Color(sum.r / n * shade, sum.g / n * shade, sum.b / n * shade, 1.0)
	# Corner depth: the lake bed sinks below the water surface, shores slope down.
	var depths: Array[float] = []
	depths.resize((width + 1) * (height + 1))
	for vy: int in range(height + 1):
		for vx: int in range(width + 1):
			var wet: int = 0
			var total: int = 0
			for oy: int in range(-1, 1):
				for ox: int in range(-1, 1):
					var cx: int = vx + ox
					var cy: int = vy + oy
					if cx < 0 or cy < 0 or cx >= width or cy >= height:
						continue
					total += 1
					if int(_terrain[grid.index(Vector2i(cx, cy))]) == GameEnums.Terrain.WATER:
						wet += 1
			depths[vy * (width + 1) + vx] = 0.0 if wet == 0 else (-0.55 if wet == total else -0.2)
	# Sandy beaches ring every shore, as in the reference art: wet-edge corners turn
	# to sand and the land just behind them is lightly dusted.
	var beach := Color("#d2bd88")
	for vy2: int in range(height + 1):
		for vx2: int in range(width + 1):
			var idx: int = vy2 * (width + 1) + vx2
			var dust: float = 0.0
			if is_equal_approx(depths[idx], -0.2):
				dust = 0.92
			elif is_equal_approx(depths[idx], 0.0):
				for nb: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
					var nx: int = vx2 + nb.x
					var ny: int = vy2 + nb.y
					if nx >= 0 and ny >= 0 and nx <= width and ny <= height and is_equal_approx(depths[ny * (width + 1) + nx], -0.2):
						dust = 0.55
						break
			if dust > 0.0:
				var grain: float = 0.94 + 0.1 * _hash01(vx2, vy2, 77)
				corner_colors[idx] = corner_colors[idx].lerp(beach * grain, dust)
	var water_st: SurfaceTool = LowPoly.begin()
	for y: int in range(height):
		for x: int in range(width):
			var x0: float = float(x) * cs
			var z0: float = float(y) * cs
			var a := Vector3(x0, depths[y * (width + 1) + x], z0)
			var b := Vector3(x0 + cs, depths[y * (width + 1) + x + 1], z0)
			var c := Vector3(x0 + cs, depths[(y + 1) * (width + 1) + x + 1], z0 + cs)
			var d := Vector3(x0, depths[(y + 1) * (width + 1) + x], z0 + cs)
			if int(_terrain[grid.index(Vector2i(x, y))]) == GameEnums.Terrain.WATER:
				var wa := Vector3(x0, 0.0, z0)
				var wb := Vector3(x0 + cs, 0.0, z0)
				var wc := Vector3(x0 + cs, 0.0, z0 + cs)
				var wd := Vector3(x0, 0.0, z0 + cs)
				var fa := Color(_shore_level(depths[y * (width + 1) + x]), 0, 0, 1)
				var fb := Color(_shore_level(depths[y * (width + 1) + x + 1]), 0, 0, 1)
				var fc := Color(_shore_level(depths[(y + 1) * (width + 1) + x + 1]), 0, 0, 1)
				var fd := Color(_shore_level(depths[(y + 1) * (width + 1) + x]), 0, 0, 1)
				LowPoly.tri_colors(water_st, wa, wb, wc, fa, fb, fc)
				LowPoly.tri_colors(water_st, wa, wc, wd, fa, fc, fd)
			var ca: Color = corner_colors[y * (width + 1) + x]
			var cb: Color = corner_colors[y * (width + 1) + x + 1]
			var cc: Color = corner_colors[(y + 1) * (width + 1) + x + 1]
			var cd: Color = corner_colors[(y + 1) * (width + 1) + x]
			var gc: Color = _ground_color_for(int(_terrain[grid.index(Vector2i(x, y))]))
			if int(_terrain[grid.index(Vector2i(x, y))]) == GameEnums.Terrain.WATER:
				ca = gc.darkened(0.15)
				cb = ca
				cc = ca
				cd = ca
			LowPoly.tri_colors(st, a, b, c, ca, cb, cc)
			LowPoly.tri_colors(st, a, c, d, ca, cc, cd)
	if _water != null:
		_water.queue_free()
	_water = MeshInstance3D.new()
	_water.name = "Water"
	_water.mesh = LowPoly.finish(water_st)
	_water.material_override = water_material()
	_water.position.y = -0.14
	add_child(_water)
	_ground = MeshInstance3D.new()
	_ground.name = "Ground"
	_ground.mesh = LowPoly.finish(st)
	_ground.material_override = ground_material(Color.WHITE)
	add_child(_ground)
	# Surrounding ground so the map edge does not float in the void.
	var map_w: float = float(grid.size.x) * cs
	var map_h: float = float(grid.size.y) * cs
	var reach: float = 800.0
	var strips: Array[Rect2] = [
		Rect2(-reach, -reach, map_w + reach * 2.0, reach), Rect2(-reach, map_h, map_w + reach * 2.0, reach),
		Rect2(-reach, 0.0, reach, map_h), Rect2(map_w, 0.0, reach, map_h),
	]
	for old_rim: Node in _rim_nodes:
		old_rim.queue_free()
	_rim_nodes.clear()
	for strip: Rect2 in strips:
		var rim := MeshInstance3D.new()
		rim.name = "Rim"
		var plane := PlaneMesh.new()
		plane.size = strip.size
		rim.mesh = plane
		rim.material_override = ground_material(Color("#46633b"))
		rim.position = Vector3(strip.position.x + strip.size.x * 0.5, -0.06, strip.position.y + strip.size.y * 0.5)
		add_child(rim)
		_rim_nodes.append(rim)
	_rebuild_decor()


func _rebuild_decor() -> void:
	if _ambient != null:
		_ambient.populate(_terrain, grid, _terrain_seed)
	for child: Node in _decor_root.get_children():
		child.queue_free()
	var tufts: Array[Transform3D] = []
	var tuft_colors: Array[Color] = []
	var rocks: Array[Transform3D] = []
	var peaks: Array[Transform3D] = []
	var peak_variants: Array[int] = []
	var scenery: Dictionary = {}
	var cs: float = grid.cell_size * S
	for y: int in range(grid.size.y):
		for x: int in range(grid.size.x):
			var kind: int = int(_terrain[grid.index(Vector2i(x, y))])
			var roll: float = _hash01(x, y, 11)
			var center := Vector3((float(x) + 0.5) * cs, 0.0, (float(y) + 0.5) * cs)
			var jitter := Vector3((_hash01(x, y, 5) - 0.5) * cs * 0.8, 0.0, (_hash01(x, y, 7) - 0.5) * cs * 0.8)
			var yaw := Basis(Vector3.UP, _hash01(x, y, 13) * TAU)
			match kind:
				GameEnums.Terrain.GRASS, GameEnums.Terrain.FERTILE:
					if roll < 0.22:
						tufts.append(Transform3D(yaw.scaled(Vector3.ONE * (0.8 + roll * 2.0)), center + jitter))
						tuft_colors.append(Color(1.1, 1.1, 0.9) if kind == GameEnums.Terrain.FERTILE else Color.WHITE)
					elif roll < 0.35:
						var pick: float = _hash01(x, y, 53)
						var scenery_kind: String = "flowers" if pick < 0.3 else ("flowers2" if pick < 0.45 else ("bush" if pick < 0.6 else ("bush_flowers" if pick < 0.64 else ("fern" if pick < 0.88 else ("mushroom" if pick < 0.94 else "pebbles")))))
						if not scenery.has(scenery_kind):
							scenery[scenery_kind] = [] as Array[Transform3D]
						var size_factor: float = 0.8 + _hash01(x, y, 59) * 0.5
						(scenery[scenery_kind] as Array[Transform3D]).append(Transform3D(yaw.scaled(Vector3.ONE * size_factor), center + jitter))
				GameEnums.Terrain.MARSH:
					if roll < 0.5:
						tufts.append(Transform3D(yaw.scaled(Vector3.ONE * (1.2 + roll)), center + jitter))
						tuft_colors.append(Color(0.75, 0.85, 1.0))
				GameEnums.Terrain.MOUNTAIN:
					# Craggy rock massif: overlapping boulders of three shapes, stretched
					# tall, tilted and sunk into the ground (cones read as toy tents).
					var variant: int = 1 + int(_hash01(x, y, 61) * 2.999)
					var width_scale: float = 1.6 + roll * 1.3
					var tall: float = 1.3 + _hash01(x, y, 17) * 1.5
					var tilt := Basis.from_euler(Vector3((_hash01(x, y, 67) - 0.5) * 0.5, 0.0, (_hash01(x, y, 71) - 0.5) * 0.5))
					var massif := Basis(Vector3.UP, _hash01(x, y, 13) * TAU) * tilt
					peaks.append(Transform3D(massif.scaled(Vector3(width_scale, width_scale * tall, width_scale)), center + jitter * 0.6 + Vector3(0, -0.35, 0)))
					peak_variants.append(variant)
				GameEnums.Terrain.HILLS:
					if roll < 0.3:
						tufts.append(Transform3D(yaw.scaled(Vector3.ONE * 0.6), center + jitter))
						tuft_colors.append(Color(0.9, 0.85, 0.6))
					if roll > 0.82:
						rocks.append(Transform3D(yaw.scaled(Vector3.ONE * (0.35 + roll * 0.3)), center + jitter))
				_:
					pass
	_add_multimesh(_decor_root, Models3D.grass_tuft_mesh(), tufts, tuft_colors, 70.0, false)
	for scenery_kind: String in scenery.keys():
		var scenery_mesh: Mesh = Models3D.scenery_mesh(scenery_kind)
		if scenery_mesh != null:
			var placed: Array[Transform3D] = scenery[scenery_kind]
			var white: Array[Color] = []
			white.resize(placed.size())
			white.fill(Color.WHITE)
			_add_multimesh(_decor_root, scenery_mesh, placed, white, 80.0, false)
	for variant: int in range(1, 4):
		var group: Array[Transform3D] = []
		for k: int in range(peaks.size()):
			if peak_variants[k] == variant:
				group.append(peaks[k])
		var variant_colors: Array[Color] = []
		variant_colors.resize(group.size())
		variant_colors.fill(Color.WHITE)
		var rock: Mesh = Models3D.nature_mesh("Rock_Medium_%d" % variant, 1.7, true)
		_add_multimesh(_decor_root, rock if rock != null else Models3D.peak_mesh(), group, variant_colors)
	var rock_colors: Array[Color] = []
	for _i: int in range(rocks.size()):
		rock_colors.append(Color.WHITE)
	_add_multimesh(_decor_root, Models3D.rock_mesh(), rocks, rock_colors, 140.0, false)


const CHUNK_CELLS: float = 12.0


## Instances are grouped into map chunks so off-screen and far-away chunks are
## skipped. `range_end` hides chunks beyond that distance (0 = always drawn);
## small scenery casts no shadows.
func _add_multimesh(
	parent: Node3D, mesh: Mesh, transforms: Array[Transform3D], colors: Array[Color],
	range_end: float = 0.0, shadows: bool = true
) -> void:
	if transforms.is_empty():
		return
	var chunk_size: float = CHUNK_CELLS * grid.cell_size * S
	var buckets: Dictionary = {}
	for i: int in range(transforms.size()):
		var origin: Vector3 = transforms[i].origin
		var key := Vector2i(int(floor(origin.x / chunk_size)), int(floor(origin.z / chunk_size)))
		if not buckets.has(key):
			buckets[key] = [] as Array[int]
		(buckets[key] as Array[int]).append(i)
	for key: Vector2i in buckets.keys():
		var indices: Array[int] = buckets[key]
		var centre := Vector3((float(key.x) + 0.5) * chunk_size, 0.0, (float(key.y) + 0.5) * chunk_size)
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = true
		multimesh.mesh = mesh
		multimesh.instance_count = indices.size()
		for n: int in range(indices.size()):
			var source: int = indices[n]
			var local: Transform3D = transforms[source]
			local.origin -= centre
			multimesh.set_instance_transform(n, local)
			multimesh.set_instance_color(n, colors[source] if source < colors.size() else Color.WHITE)
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = multimesh
		instance.position = centre
		if range_end > 0.0:
			instance.visibility_range_end = range_end
			instance.visibility_range_end_margin = 6.0
			instance.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		if not shadows:
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(instance)


func _rebuild_resources() -> void:
	_dirty_resources = false
	for child: Node in _resource_root.get_children():
		child.queue_free()
	if grid == null:
		return
	var cs: float = grid.cell_size * S
	var per_kind: Dictionary = {}
	var colors: Dictionary = {}
	for kind: String in Models3D.TREE_KINDS:
		per_kind[kind] = [] as Array[Transform3D]
		colors[kind] = [] as Array[Color]
	for key: Variant in _trees.keys():
		var node: ResourceNode = _trees[key] as ResourceNode
		if node == null or node.is_depleted():
			continue
		var kind: String = _tree_kind(node.cell)
		var ratio: float = clampf(float(node.amount) / maxf(1.0, float(node.initial_amount)), 0.0, 1.0)
		var scale_value: float = (0.8 + 0.4 * _hash01(node.cell.x, node.cell.y, 17)) * (0.6 + 0.4 * ratio)
		var basis := Basis(Vector3.UP, _hash01(node.cell.x, node.cell.y, 19) * TAU).scaled(Vector3.ONE * scale_value)
		var origin := Vector3(
			(float(node.cell.x) + 0.5 + (_hash01(node.cell.x, node.cell.y, 23) - 0.5) * 0.5) * cs,
			0.0,
			(float(node.cell.y) + 0.5 + (_hash01(node.cell.x, node.cell.y, 29) - 0.5) * 0.5) * cs
		)
		(per_kind[kind] as Array[Transform3D]).append(Transform3D(basis, origin))
		var tone: float = 0.9 + 0.2 * _hash01(node.cell.x, node.cell.y, 31)
		(colors[kind] as Array[Color]).append(Color(tone, tone, tone))
	for kind: String in Models3D.TREE_KINDS:
		_add_multimesh(_resource_root, Models3D.tree_mesh(kind), per_kind[kind], colors[kind], 170.0)
	var rock_groups: Dictionary = {"stone": [] as Array[Transform3D], "iron": [] as Array[Transform3D], "gold": [] as Array[Transform3D]}
	for key: Variant in _stones.keys():
		var stone: ResourceNode = _stones[key] as ResourceNode
		if stone == null or stone.is_depleted():
			continue
		var ratio_s: float = clampf(float(stone.amount) / maxf(1.0, float(stone.initial_amount)), 0.0, 1.0)
		var group: String = stone.resource_id if rock_groups.has(stone.resource_id) else "stone"
		# A heap of rocks that thins out as the deposit is worked.
		var pieces: int = maxi(1, int(ceil(ratio_s * 7.0)))
		for piece: int in range(pieces):
			var seed_a: int = 100 + piece * 7
			var piece_scale: float = (0.34 + 0.22 * _hash01(stone.cell.x, stone.cell.y, seed_a)) * (1.0 if group == "stone" else 0.85)
			if piece == 0:
				piece_scale *= 1.5
			var spread: float = 0.0 if piece == 0 else 0.75
			var rock_basis := Basis(Vector3.UP, _hash01(stone.cell.x, stone.cell.y, seed_a + 1) * TAU).scaled(Vector3(piece_scale, piece_scale * (0.7 + 0.5 * _hash01(stone.cell.x, stone.cell.y, seed_a + 2)), piece_scale))
			var offset := Vector3((_hash01(stone.cell.x, stone.cell.y, seed_a + 3) - 0.5) * 2.0 * spread, 0.0, (_hash01(stone.cell.x, stone.cell.y, seed_a + 4) - 0.5) * 2.0 * spread)
			(rock_groups[group] as Array[Transform3D]).append(
				Transform3D(rock_basis, Vector3((float(stone.cell.x) + 0.5) * cs, 0.0, (float(stone.cell.y) + 0.5) * cs) + offset)
			)
	for group_id: String in rock_groups.keys():
		var group_transforms: Array[Transform3D] = rock_groups[group_id]
		var group_colors: Array[Color] = []
		group_colors.resize(group_transforms.size())
		group_colors.fill(Color.WHITE)
		_add_multimesh(_resource_root, Models3D.ore_mesh(group_id), group_transforms, group_colors)


func _tree_kind(cell: Vector2i) -> String:
	var roll: float = _hash01(cell.x, cell.y, 43)
	# Regional groves: pine woods, oak woods and mixed stands, as in Stronghold.
	var region: float = sin(float(cell.x) * 0.07 + 0.8) * cos(float(cell.y) * 0.06 + sin(float(cell.x) * 0.03) * 2.0)
	if roll > 0.96:
		return "dead"
	if roll > 0.92:
		return "twisted"
	if region > 0.2:
		if roll < 0.4:
			return "pine"
		if roll < 0.75:
			return "pine2"
		return "birch" if roll < 0.85 else "oak"
	if region < -0.2:
		if roll < 0.4:
			return "oak"
		if roll < 0.75:
			return "oak2"
		return "birch" if roll < 0.88 else "pine"
	if roll < 0.2:
		return "oak"
	if roll < 0.4:
		return "oak2"
	if roll < 0.55:
		return "birch"
	if roll < 0.75:
		return "pine"
	return "pine2"


## Worn earth around every building footprint, like Stronghold's trodden
## yards: recomputed only when the set of buildings changes.
func _refresh_dirt() -> void:
	if building_manager == null:
		return
	var sig: int = 17
	var cells: Dictionary = {}
	for instance: BuildingInstance in building_manager.get_all():
		var definition: BuildingDefinition = definitions.get(instance.definition_id, null) as BuildingDefinition
		if definition == null:
			continue
		var fp: Vector2i = instance.get_footprint(definition)
		sig = sig * 31 + instance.id * 7 + instance.origin.x * 13 + instance.origin.y
		for dy: int in range(-1, fp.y + 1):
			for dx: int in range(-1, fp.x + 1):
				cells[instance.origin + Vector2i(dx, dy)] = true
	if sig == _dirt_signature:
		return
	_dirt_signature = sig
	_dirt_cells = cells
	_dirty_terrain = true


func _rebuild_buildings() -> void:
	_refresh_dirt()
	_dirty_buildings = false
	if grid == null:
		return
	var alive: Dictionary = {}
	for instance: BuildingInstance in _buildings:
		if instance == null:
			continue
		alive[instance.id] = true
		var definition: BuildingDefinition = definitions.get(instance.definition_id, null) as BuildingDefinition
		if definition == null:
			continue
		var signature: String = "%d:%d:%d:%d:%d" % [instance.state, int(floor(instance.progress * 6.0)), instance.rotation, defense_level(instance.definition_id), 1 if instance.gate_open else 0]
		var entry: Dictionary = _building_nodes.get(instance.id, {})
		if not entry.is_empty() and String(entry["signature"]) == signature:
			continue
		if not entry.is_empty():
			(entry["root"] as Node3D).queue_free()
		_building_nodes[instance.id] = _make_building_entry(instance, definition, signature)
	for id: Variant in _building_nodes.keys():
		if not alive.has(id):
			(_building_nodes[id]["root"] as Node3D).queue_free()
			_building_nodes.erase(id)


func defense_level(definition_id: String) -> int:
	if building_manager != null:
		return building_manager.level_of(definition_id)
	return 1


func _make_building_entry(instance: BuildingInstance, definition: BuildingDefinition, signature: String) -> Dictionary:
	var cells: Vector2i = instance.get_footprint(definition)
	var built: Dictionary = Models3D.build_building(instance.definition_id, cells, defense_level(instance.definition_id), instance.rotation, instance.gate_open)
	var model: Node3D = built["root"] as Node3D
	var holder := Node3D.new()
	holder.name = "B%d" % instance.id
	var center: Vector2 = grid.cell_to_world_top_left(instance.origin) + Vector2(cells) * grid.cell_size * 0.5
	holder.position = Vector3(center.x * S, 0.0, center.y * S)
	holder.add_child(model)
	if instance.state != GameEnums.BuildingState.COMPLETE:
		var progress: float = clampf(instance.progress, 0.05, 1.0)
		model.scale = Vector3(1.0, progress, 1.0)
		holder.add_child(Models3D.scaffold(cells))
	_building_root.add_child(holder)
	return {
		"root": holder,
		"signature": signature,
		"sails": built.get("sails", null),
		"smoke": built.get("smoke", null),
		"definition_id": instance.definition_id,
		"complete": instance.state == GameEnums.BuildingState.COMPLETE,
	}


# --- per-frame ----------------------------------------------------------------

func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	if _dirty_terrain:
		_rebuild_terrain()
	_resource_cooldown -= delta
	if _dirty_resources and _resource_cooldown <= 0.0:
		_resource_cooldown = 2.5
		_rebuild_resources()
	if _dirty_buildings:
		_rebuild_buildings()
	_animate_buildings()
	_update_hover()
	_sync_people(delta)
	_sync_enemies(delta)
	_sync_arrows(delta)
	_update_corpses(delta)
	_update_ghost()


func _animate_buildings() -> void:
	for id: Variant in _building_nodes.keys():
		var entry: Dictionary = _building_nodes[id]
		if not bool(entry["complete"]):
			continue
		var working: bool = workplace_system != null and workplace_system.is_working(int(id))
		var sails: Node3D = entry["sails"] as Node3D
		if sails != null and working:
			sails.rotation.z += get_process_delta_time() * 1.4
		var smoke: Node3D = entry["smoke"] as Node3D
		if smoke != null:
			smoke.visible = working
			if working:
				var dusty: bool = ["quarry", "iron_mine", "gold_mine", "market"].has(String(entry["definition_id"]))
				Models3D.animate_smoke(smoke, _time, dusty)
	_update_rally_flag()
	_update_deposit_label()
	# Highlight the selected building.
	var selected: Dictionary = _building_nodes.get(_selected_building_id, {})
	if selected.is_empty():
		_highlight.visible = false
		return
	var holder: Node3D = selected["root"] as Node3D
	var instance: BuildingInstance = building_manager.get_instance(_selected_building_id) if building_manager != null else null
	if instance == null:
		_highlight.visible = false
		return
	var definition: BuildingDefinition = definitions.get(instance.definition_id, null) as BuildingDefinition
	var cells: Vector2i = instance.get_footprint(definition)
	_highlight.visible = true
	_highlight.position = holder.position + Vector3(0, 0.06, 0)
	_highlight.scale = Vector3(float(cells.x) * Models3D.CELL + 0.4, 0.1, float(cells.y) * Models3D.CELL + 0.4)
	var pulse: float = 0.2 + 0.12 * sin(_time * 4.0)
	(_highlight.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.9, 0.5, pulse)


func inspect_deposit(cell: Vector2i) -> void:
	_deposit_cell = cell


func _update_deposit_label() -> void:
	if _deposit_label == null:
		_deposit_label = Label3D.new()
		_deposit_label.name = "DepositLabel"
		_deposit_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_deposit_label.no_depth_test = true
		_deposit_label.font_size = 40
		_deposit_label.pixel_size = 0.012
		_deposit_label.outline_size = 10
		_deposit_label.modulate = Color("#ffe9a8")
		_deposit_label.visible = false
		add_child(_deposit_label)
	var node: ResourceNode = null
	if world_manager != null and _deposit_cell.x >= 0:
		node = world_manager.get_stone_node(_deposit_cell)
	if node == null or node.is_depleted():
		_deposit_label.visible = false
		return
	var names: Dictionary = {"stone": "Stone", "iron": "Iron ore", "gold": "Gold"}
	_deposit_label.text = "%s deposit\n%d / %d" % [names.get(node.resource_id, "Deposit"), node.amount, node.initial_amount]
	var cs: float = grid.cell_size * S
	_deposit_label.position = Vector3((float(node.cell.x) + 0.5) * cs, 2.6, (float(node.cell.y) + 0.5) * cs)
	_deposit_label.visible = true


## A red pennant marks the selected building's rally point.
func _update_rally_flag() -> void:
	if _rally_flag == null:
		_rally_flag = Node3D.new()
		_rally_flag.name = "RallyFlag"
		var st: SurfaceTool = LowPoly.begin()
		LowPoly.cylinder(st, Vector3.ZERO, 0.06, 2.2, 5, Color("#5a4630"))
		LowPoly.box(st, Vector3(0.38, 1.85, 0), Vector3(0.75, 0.5, 0.04), Color("#c0392b"))
		_rally_flag.add_child(Models3D.mesh_instance(LowPoly.finish(st)))
		_rally_flag.visible = false
		add_child(_rally_flag)
	if military_system == null or not military_system.has_rally(_selected_building_id):
		_rally_flag.visible = false
		return
	var point: Vector2 = military_system.rally_points[_selected_building_id]
	_rally_flag.visible = true
	_rally_flag.position = Vector3(point.x * S, 0.0, point.y * S)
	_rally_flag.rotation.y = sin(_time * 2.0) * 0.12


func _sync_people(delta: float) -> void:
	if population_manager == null:
		return
	var seen: Dictionary = {}
	for node: Villager in population_manager.get_all_nodes():
		if node.data == null:
			continue
		var id: int = node.data.id
		seen[id] = true
		var profession: String = node.data.profession_id
		if military_system != null and military_system.is_archer(id):
			profession = "archer"
		var rig: Dictionary = _people.get(id, {})
		if rig.is_empty() or String(rig["profession"]) != profession:
			if not rig.is_empty():
				(rig["root"] as Node3D).queue_free()
			rig = Models3D.build_person(profession, id)
			rig["profession"] = profession
			rig["phase"] = 0.0
			rig["yaw"] = 0.0
			_people[id] = rig
			_people_root.add_child(rig["root"] as Node3D)
		var held: String = ""
		if hauling_system != null and hauling_system.get_load_amount(id) > 0:
			held = hauling_system.get_load_resource(id)
			if held.is_empty():
				held = "sack"
		_pose_person(rig, node.global_position, node.velocity, node.visible, node.is_selected(), held, node.data.activity, delta)
		_apply_combat_pose(rig, ("soldier:%d" if military_system.is_soldier(int(id)) else "villager:%d") % int(id), delta)
		_update_bar(rig, node.is_selected() or _hover_key == "p:%d" % id, node.data.health / 100.0)
	for id: Variant in _people.keys():
		if not seen.has(id):
			_retire_rig(_people[id], _dying.has("p:%d" % int(id)))
			_dying.erase("p:%d" % int(id))
			_people.erase(id)


func _sync_enemies(delta: float) -> void:
	if military_system == null:
		return
	var seen: Dictionary = {}
	for id: Variant in military_system.enemies.keys():
		var raider: Raider = military_system.enemies[id] as Raider
		if raider == null:
			continue
		seen[id] = true
		var rig: Dictionary = _enemy_people.get(id, {})
		if rig.is_empty() and raider.kind == "wolf":
			rig = Models3D.build_wolf()
			if not rig.is_empty():
				rig["last"] = raider.global_position
				rig["yaw"] = 0.0
				rig["moving"] = false
				_enemy_people[id] = rig
				_people_root.add_child(rig["root"] as Node3D)
		if rig.is_empty():
			rig = Models3D.build_person("raider", int(id))
			rig["profession"] = "archer" if raider.kind == "raider_archer" else "raider"
			rig["phase"] = 0.0
			rig["yaw"] = 0.0
			_enemy_people[id] = rig
			_people_root.add_child(rig["root"] as Node3D)
		var last: Vector2 = rig.get("last", raider.global_position)
		var velocity: Vector2 = (raider.global_position - last) / maxf(0.0001, delta)
		rig["last"] = raider.global_position
		if bool(rig.get("wolf", false)):
			var wolf_root: Node3D = rig["root"] as Node3D
			wolf_root.position = Vector3(raider.global_position.x * S, 0.0, raider.global_position.y * S)
			var running: bool = velocity.length() > 6.0
			if running:
				rig["yaw"] = lerp_angle(float(rig["yaw"]), atan2(velocity.x, velocity.y), clampf(delta * 8.0, 0.0, 1.0))
			wolf_root.rotation.y = float(rig["yaw"])
			if running != bool(rig["moving"]):
				rig["moving"] = running
				Models3D.play_any(rig["model"] as Node, ["gallop", "walk"] if running else ["idle"])
			_update_bar(rig, _hover_key == "e:%d" % int(id), raider.health / maxf(1.0, raider.max_health))
			continue
		_pose_person(rig, raider.global_position, velocity, true, false, "", GameEnums.Activity.MOVING, delta)
		_apply_combat_pose(rig, "raider:%d" % int(id), delta)
		_update_bar(rig, _hover_key == "e:%d" % int(id), raider.health / maxf(1.0, raider.max_health))
	for id: Variant in _enemy_people.keys():
		if not seen.has(id):
			_retire_rig(_enemy_people[id], _dying.has("e:%d" % int(id)))
			_dying.erase("e:%d" % int(id))
			_enemy_people.erase(id)


func _pose_person(
	rig: Dictionary, world_position: Vector2, velocity: Vector2, shown: bool,
	selected: bool, carried: String, activity: int, delta: float
) -> void:
	var root: Node3D = rig["root"] as Node3D
	var target := Vector3(world_position.x * S, 0.0, world_position.y * S)
	root.position = target
	root.scale = Vector3.ONE * PERSON_SCALE
	root.visible = shown
	(rig["ring"] as Node3D).visible = selected
	var profession: String = String(rig.get("profession", ""))
	_show_carried(rig, carried)
	var moving: bool = velocity.length() > 4.0
	if rig.has("skinned"):
		_pose_skinned(rig, root, velocity, moving, carried, activity, delta)
		return
	var swing: float = 0.0
	if moving:
		rig["yaw"] = lerp_angle(float(rig["yaw"]), atan2(velocity.x, velocity.y), clampf(delta * 10.0, 0.0, 1.0))
		rig["phase"] = float(rig["phase"]) + delta * 9.0
		swing = sin(float(rig["phase"])) * 0.75
	root.rotation.y = float(rig["yaw"])
	var body: Node3D = rig["body"] as Node3D
	body.position.y = absf(sin(float(rig["phase"]))) * 0.05 if moving else 0.0
	body.position.z = 0.0
	(rig["leg_l"] as Node3D).rotation.x = swing
	(rig["leg_r"] as Node3D).rotation.x = -swing
	var arm_l: Node3D = rig["arm_l"] as Node3D
	var arm_r: Node3D = rig["arm_r"] as Node3D
	var working: bool = not moving and carried.is_empty() and (
		activity == GameEnums.Activity.GATHERING or activity == GameEnums.Activity.BUILDING
	)
	var tool_name: String = _tool_for(profession, activity)
	_show_tool(rig, tool_name if carried.is_empty() else "")
	var lean: float = 0.0
	if not carried.is_empty():
		# Hold the goods out in front with both hands.
		arm_l.rotation.x = -0.95 + swing * 0.1
		arm_r.rotation.x = -0.95 - swing * 0.1
		lean = -0.05
	elif working and tool_name == "hammer":
		# One hand holds the work, the other drives the hammer.
		var beat: float = 0.5 + 0.5 * sin(_time * 7.0 + float(rig["yaw"]))
		arm_r.rotation.x = -0.6 - 1.5 * beat
		arm_l.rotation.x = -0.75
		lean = 0.12 + 0.05 * beat
	elif working and (tool_name == "axe" or tool_name == "pick"):
		# Two-handed overhead swing with the whole body behind it.
		var swing_t: float = 0.5 + 0.5 * sin(_time * 4.5 + float(rig["yaw"]))
		var chop: float = swing_t * swing_t
		arm_r.rotation.x = -0.45 - 2.1 * (1.0 - chop)
		arm_l.rotation.x = arm_r.rotation.x + 0.1
		lean = 0.32 * chop - 0.1
	elif working:
		var sway: float = sin(_time * 3.0 + float(rig["yaw"]))
		arm_r.rotation.x = -0.5 - 0.35 * sway
		arm_l.rotation.x = -0.3 + 0.2 * sway
		lean = 0.1
	else:
		arm_l.rotation.x = -swing * 0.8
		arm_r.rotation.x = swing * 0.8
	(rig["body"] as Node3D).rotation.x = lean
	if rig.has("anim"):
		_play_person_animation(rig["anim"] as AnimationPlayer, moving, activity)


## Animated characters: face the walking direction, pick a clip, keep the hand
## tool in the palm.
func _pose_skinned(rig: Dictionary, root: Node3D, velocity: Vector2, moving: bool, carried: String, activity: int, delta: float) -> void:
	if moving:
		rig["yaw"] = lerp_angle(float(rig["yaw"]), atan2(velocity.x, velocity.y), clampf(delta * 10.0, 0.0, 1.0))
	root.rotation.y = float(rig["yaw"])
	var profession: String = String(rig.get("profession", ""))
	var tool_name: String = _tool_for(profession, activity)
	var working: bool = not moving and carried.is_empty() and (
		activity == GameEnums.Activity.GATHERING or activity == GameEnums.Activity.BUILDING
	)
	_show_tool(rig, tool_name if carried.is_empty() else "")
	var wanted: String = "idle"
	if int(rig.get("attack_frame", -10)) >= Engine.get_process_frames() - 3:
		wanted = "punch" if String(rig.get("profession", "")) == "archer" else "slash"
	elif moving:
		wanted = "run" if velocity.length() > 85.0 else "walk"
	elif working:
		wanted = "slash" if (tool_name == "axe" or tool_name == "pick") else "punch"
	_play_clip(rig, wanted)
	var attach: BoneAttachment3D = rig.get("attach") as BoneAttachment3D
	var grip: Node3D = rig.get("grip") as Node3D
	if attach != null and grip != null and attach.is_inside_tree():
		var hand: Basis = attach.global_transform.basis.orthonormalized()
		grip.global_transform = Transform3D(hand * Basis(Vector3.RIGHT, GRIP_TILT) * Basis.IDENTITY.scaled(Vector3.ONE * PERSON_SCALE), attach.global_transform.origin)


const GRIP_TILT: float = 0.0
const CLIP_WORDS: Dictionary = {
	"idle": ["idle"], "walk": ["walk"], "run": ["run"], "slash": ["slash", "punch"], "punch": ["punch"],
	"death": ["death"],
}


func _play_clip(rig: Dictionary, wanted: String) -> void:
	if String(rig.get("clip", "")) == wanted:
		return
	var player: AnimationPlayer = rig.get("anim") as AnimationPlayer
	if player == null:
		return
	rig["clip"] = wanted
	var words: Array = CLIP_WORDS.get(wanted, [wanted])
	Models3D.play_any(player.get_parent(), words)


func _tool_for(profession: String, activity: int) -> String:
	match profession:
		"builder":
			return "hammer"
		"woodcutter":
			return "axe"
		"stone_miner", "iron_miner", "gold_miner":
			return "pick"
		_:
			# Anyone building a site carries a hammer.
			return "hammer" if activity == GameEnums.Activity.BUILDING else ""


func _show_tool(rig: Dictionary, wanted: String) -> void:
	var tools: Dictionary = rig.get("tools", {})
	for key: Variant in tools.keys():
		(tools[key] as Node3D).visible = String(key) == wanted


func _show_carried(rig: Dictionary, resource: String) -> void:
	var carry: Node3D = rig["sack"] as Node3D
	carry.visible = not resource.is_empty()
	var loads: Dictionary = rig.get("loads", {})
	var kind: String = "logs" if resource == "wood" else resource
	if not loads.has(kind):
		kind = "sack"
	for key: Variant in loads.keys():
		(loads[key] as Node3D).visible = String(key) == kind and not resource.is_empty()


## Plays "walk", "work" or "idle" clips from an authored model when present.
func _play_person_animation(player: AnimationPlayer, moving: bool, activity: int) -> void:
	var wanted: String = "walk" if moving else "idle"
	if not moving and (activity == GameEnums.Activity.GATHERING or activity == GameEnums.Activity.BUILDING) \
			and player.has_animation("work"):
		wanted = "work"
	if player.has_animation(wanted) and player.current_animation != wanted:
		player.play(wanted)


## Short-lived streak for an arrow fired by a tower.
func add_tracer(from_position: Vector2, to_position: Vector2) -> void:
	if not is_active():
		return
	var start := Vector3(from_position.x * S, 5.5, from_position.y * S)
	var end := Vector3(to_position.x * S, 1.2, to_position.y * S)
	var mesh_instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.06, 0.06, start.distance_to(end))
	mesh_instance.mesh = box
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1.0, 0.92, 0.6)
	mesh_instance.material_override = material
	add_child(mesh_instance)
	mesh_instance.look_at_from_position((start + end) * 0.5, end, Vector3.UP)
	get_tree().create_timer(0.18).timeout.connect(mesh_instance.queue_free)


func _on_cycle_completed(building_id: int, definition_id: String, _amount: int) -> void:
	if definition_id != "hunt_game" or _ambient == null or building_manager == null:
		return
	var instance: BuildingInstance = building_manager.get_instance(building_id)
	if instance != null:
		_ambient.hunt(Vector2(instance.origin) + Vector2.ONE)


func _on_attack(kind: String, attacker_id: int, target_position: Vector2) -> void:
	_attacks["%s:%d" % [kind, attacker_id]] = {"target": target_position, "left": ATTACK_SECONDS}


const ATTACK_SECONDS: float = 0.5
const CORPSE_LINGER: float = 14.0
const CORPSE_FADE: float = 3.0


## Swings, lunges and bow draws while a unit is fighting.
func _apply_combat_pose(rig: Dictionary, key: String, delta: float) -> void:
	var attack: Dictionary = _attacks.get(key, {})
	if attack.is_empty():
		return
	if rig.has("skinned"):
		rig["attack_frame"] = Engine.get_process_frames()
		var to_foe: Vector2 = Vector2(attack["target"]) - Vector2((rig["root"] as Node3D).position.x, (rig["root"] as Node3D).position.z) / S
		if to_foe.length() > 1.0:
			rig["yaw"] = atan2(to_foe.x, to_foe.y)
		attack["left"] = float(attack["left"]) - delta
		if float(attack["left"]) <= 0.0:
			_attacks.erase(key)
		return
	attack["left"] = float(attack["left"]) - delta
	if float(attack["left"]) <= 0.0:
		_attacks.erase(key)
		return
	var t: float = 1.0 - float(attack["left"]) / ATTACK_SECONDS
	var root: Node3D = rig["root"] as Node3D
	var to_target: Vector2 = Vector2(attack["target"]) - Vector2(root.position.x, root.position.z) / S
	if to_target.length() > 1.0:
		rig["yaw"] = atan2(to_target.x, to_target.y)
		root.rotation.y = float(rig["yaw"])
	var arm_l: Node3D = rig["arm_l"] as Node3D
	var arm_r: Node3D = rig["arm_r"] as Node3D
	var body: Node3D = rig["body"] as Node3D
	if String(rig.get("profession", "")) == "archer":
		arm_l.rotation.x = -1.55
		arm_r.rotation.x = -1.45 + 0.5 * sin(t * PI)
		body.rotation.x = -0.04
	else:
		var strike: float = smoothstep(0.25, 0.7, t)
		arm_r.rotation.x = -2.5 + 2.9 * strike
		arm_l.rotation.x = -0.7
		body.rotation.x = 0.32 * sin(t * PI)
		body.position.z = 0.28 * sin(t * PI)


func _update_bar(rig: Dictionary, shown: bool, ratio: float) -> void:
	var bar: Node3D = rig["bar"] as Node3D
	bar.visible = shown
	if not shown:
		return
	var clamped: float = clampf(ratio, 0.0, 1.0)
	var holder: Node3D = rig["bar_fill"] as Node3D
	holder.scale.x = maxf(0.02, clamped)
	holder.position.x = -(1.0 - clamped) * Models3D.BAR_WIDTH * 0.5
	var color: Color = Color("#6fd06a") if clamped > 0.6 else (Color("#e6c452") if clamped > 0.3 else Color("#e0564a"))
	(rig["bar_fill_material"] as StandardMaterial3D).albedo_color = color


## Mouse hover: the person nearest the cursor, if close enough.
func _update_hover() -> void:
	_hover_key = ""
	var viewport: Viewport = get_viewport()
	if viewport == null or viewport.gui_get_hovered_control() != null:
		return
	var ground: Vector2 = ground_point(viewport.get_mouse_position())
	var best: float = 22.0
	for id: Variant in _people.keys():
		var root: Node3D = (_people[id] as Dictionary)["root"] as Node3D
		var distance: float = (Vector2(root.position.x, root.position.z) / S).distance_to(ground)
		if root.visible and distance < best:
			best = distance
			_hover_key = "p:%d" % int(id)
	for id: Variant in _enemy_people.keys():
		var root: Node3D = (_enemy_people[id] as Dictionary)["root"] as Node3D
		var distance: float = (Vector2(root.position.x, root.position.z) / S).distance_to(ground)
		if distance < best:
			best = distance
			_hover_key = "e:%d" % int(id)


## A removed unit either lies down as a corpse (killed) or just disappears.
func _retire_rig(rig: Dictionary, killed: bool) -> void:
	var root: Node3D = rig["root"] as Node3D
	if not killed:
		root.queue_free()
		return
	(rig["bar"] as Node3D).visible = false
	(rig["ring"] as Node3D).visible = false
	(rig["sack"] as Node3D).visible = false
	var skinned: bool = rig.has("skinned")
	if skinned:
		_show_tool(rig, "")
		rig["clip"] = ""
		_play_clip(rig, "death")
		var player: AnimationPlayer = rig.get("anim") as AnimationPlayer
		if player != null and player.current_animation != "":
			player.get_animation(player.current_animation).loop_mode = Animation.LOOP_NONE
	_corpses.append({"root": root, "age": 0.0, "yaw": root.rotation.y, "skinned": skinned})


func _update_corpses(delta: float) -> void:
	var keep: Array[Dictionary] = []
	for corpse: Dictionary in _corpses:
		corpse["age"] = float(corpse["age"]) + delta
		var age: float = float(corpse["age"])
		var root: Node3D = corpse["root"] as Node3D
		if not is_instance_valid(root):
			continue
		var fall: float = smoothstep(0.0, 0.55, age)
		if not bool(corpse.get("skinned", false)):
			root.rotation.x = -fall * PI * 0.5
			root.position.y = 0.12 * fall
		if age > CORPSE_LINGER:
			var fade: float = clampf((age - CORPSE_LINGER) / CORPSE_FADE, 0.0, 1.0)
			root.position.y = 0.12 - fade * 0.7
		if age > CORPSE_LINGER + CORPSE_FADE:
			root.queue_free()
			continue
		keep.append(corpse)
	_corpses = keep


## Flying arrows from towers and archers, with a gentle arc.
func _sync_arrows(delta: float) -> void:
	if projectile_system == null:
		return
	var alive: Dictionary = {}
	for arrow: Dictionary in projectile_system.arrows:
		var id: int = int(arrow["id"])
		alive[id] = true
		var progress: float = clampf(1.0 - Vector2(arrow["pos"]).distance_to(arrow["target"]) / float(arrow["total"]), 0.0, 1.0)
		var arc: float = sin(progress * PI) * minf(2.6, float(arrow["total"]) * S * 0.18)
		var height: float = lerpf(2.4, 1.2, progress) + arc
		var goal := Vector3(Vector2(arrow["pos"]).x * S, height, Vector2(arrow["pos"]).y * S)
		var entry: Dictionary = _arrow_nodes.get(id, {})
		if entry.is_empty():
			var mesh_instance := Models3D.mesh_instance(Models3D.arrow_mesh())
			add_child(mesh_instance)
			mesh_instance.position = Vector3(Vector2(arrow["from"]).x * S, height, Vector2(arrow["from"]).y * S)
			entry = {"node": mesh_instance}
			_arrow_nodes[id] = entry
		var node: Node3D = entry["node"] as Node3D
		var before: Vector3 = node.position
		node.position = before.move_toward(goal, 26.0 * delta + before.distance_to(goal) * 0.35)
		var heading: Vector3 = goal - before
		if heading.length() > 0.01:
			node.look_at(node.position + heading, Vector3.UP)
	for id: Variant in _arrow_nodes.keys():
		if not alive.has(id):
			((_arrow_nodes[id] as Dictionary)["node"] as Node3D).queue_free()
			_arrow_nodes.erase(id)


func _update_ghost() -> void:
	if placement_manager == null or placement_manager.active_definition_id.is_empty():
		_ghost.visible = false
		return
	var definition: BuildingDefinition = definitions.get(placement_manager.active_definition_id, null) as BuildingDefinition
	if definition == null:
		_ghost.visible = false
		return
	var cells: Vector2i = placement_manager.footprint
	var top_left: Vector2 = grid.cell_to_world_top_left(placement_manager.hover_cell)
	var center: Vector2 = top_left + Vector2(cells) * grid.cell_size * 0.5
	var height: float = maxf(0.6, float(BUILDING_HEIGHTS.get(definition.id, 2.0)) * 0.75)
	_ghost.visible = true
	_ghost.scale = Vector3(float(cells.x) * Models3D.CELL, height, float(cells.y) * Models3D.CELL)
	_ghost.position = Vector3(center.x * S, height * 0.5, center.y * S)
	_ghost_material.albedo_color = Color(0.3, 0.9, 0.35, 0.42) if placement_manager.valid else Color(0.95, 0.25, 0.22, 0.45)


func _hash01(x: int, y: int, salt: int) -> float:
	var value: int = (x * 73856093) ^ (y * 19349663) ^ (salt * 83492791)
	value = (value ^ (value >> 13)) * 1274126177
	value = value ^ (value >> 16)
	return float(value & 0xFFFF) / 65535.0
