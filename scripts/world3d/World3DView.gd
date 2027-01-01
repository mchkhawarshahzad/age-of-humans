class_name World3DView
extends Node3D

## 3D presentation of the same simulation. Logical positions stay 2D
## (x, y) and map to (x, 0, z) here at 1/16 scale, so a 32 px cell becomes a
## 2 unit square. Nothing in this node changes game state.

const S: float = 1.0 / 16.0
## Height of the fog sheet above the ground, in 3D units (just over the tree tops).
const FOG_HEIGHT: float = 4.5
const PITCH_DEGREES: float = 52.0
const BASE_DISTANCE: float = 38.0
## Beyond this camera distance (zoomed out) the shadow pass is skipped.
const SHADOWS_OFF_DISTANCE: float = 60.0
const PERSON_SCALE: float = 1.45
## Children are drawn smaller than adults.
const CHILD_SCALE: float = 0.68
const BUILDING_HEIGHTS: Dictionary = {
	"keep": 4.2, "well": 2.3, "house": 3.2, "woodcutter": 2.2, "storage": 3.2, "granary": 3.2,
	"farm": 0.8, "mill": 4.3, "bakery": 3.2, "smithy": 3.4, "market": 2.4,
	"quarry": 1.0, "iron_mine": 1.6, "gold_mine": 1.6, "barracks": 3.4,
	"sheep_pen": 0.8, "orchard": 2.4, "fishing_hut": 1.9, "dock": 1.6, "shipyard": 2.4, "hunting_lodge": 2.4, "pasture": 0.9, "wall": 3.2, "tavern": 3.2, "chapel": 3.6, "tech_center": 4.2,
	"warehouse": 3.6, "trading_post": 2.4, "merchant_house": 5.0, "archery_range": 2.0, "stable": 3.0, "armory": 3.4, "siege_workshop": 3.2, "guard_post": 4.2, "platform": 5.0, "moat": 0.2, "road": 0.1, "bridge": 0.7,
	"maypole": 5.6, "flower_bed": 0.5, "rose_garden": 1.8, "wayside_shrine": 2.0, "wooden_cross": 2.4, "lily_pond": 0.3, "heraldic_banners": 4.2,
	"burning_stake": 3.4, "pillory": 2.2, "stocks": 1.0, "gallows": 4.2, "whipping_post": 2.4, "iron_cages": 3.4, "dungeon": 2.2,
}

var defense_system: DefenseSystem = null  ## for the range ring (levels and workshops extend reach)
var camera: Camera3D = null
var fog: FogOfWar = null
var _fog_plane: MeshInstance3D = null
var _fog_revision: int = -1
var sun: DirectionalLight3D = null
var moon: DirectionalLight3D = null
var night_lights: NightLights = null
var _night: float = 0.0
var _tint_colour: Color = Color(1, 1, 1)
var player_color: int = 0
var _season_id: String = "spring"
## Player-chosen grading preset (see ColorGrade).
var color_grade: int = 0
var _weather_id: String = "clear"
var _deposit_marks: Node3D = null
var _range_ring: MeshInstance3D = null
const RALLY_DASH_COUNT: int = 130
var _rally_dashes: Node3D = null
var _bird_flock: Birds = null
var _bird_timer: float = 0.0
var _snow: float = 0.0
var _snow_target: float = 0.0
var _wet: float = 0.0
var _wet_target: float = 0.0
## Storm lightning: seconds until the next strike and the strike's remaining flash.
var _lightning_in: float = 9.0
var _flash: float = 0.0
signal lightning_struck
## Counts strikes (used by tests).
var lightning_count: int = 0
var _marks_ore: String = ""
var _marks_dirty: bool = false
var _mark_material: StandardMaterial3D = null
var world_environment: WorldEnvironment = null
var grid: GridManager = null
var definitions: Dictionary = {}
var terrain_definitions: Array[TerrainDefinition] = []
var population_manager: PopulationManager = null
var garrison_system: GarrisonSystem = null
## Figures standing inside the open cut-away, and the residents they stand for.
var _garrison_figures: Array[Node3D] = []
var _garrison_shown: Array = []
const GARRISON_FIGURES_MAX: int = 12
var military_system: MilitarySystem = null
var placement_manager: PlacementManager = null
var hauling_system: HaulingSystem = null
var workplace_system: WorkplaceSystem = null
var building_manager: BuildingManager = null
var territory: TerritorySystem = null
var tech_tier: int = 0
var _territory_mesh: MeshInstance3D = null
var _territory_version: int = -1
var _territory_color: int = -1

var _terrain: PackedByteArray = PackedByteArray()
var _terrain_seed: int = 0
var _trees: Dictionary = {}
var _stones: Dictionary = {}
var _buildings: Array[BuildingInstance] = []
var _selected_building_id: int = -1
## The player's civilization (its architecture) and a `() -> int` giving the age index that sets its stage.
var player_civ: String = Civilizations.DEFAULT_ID
var stage_probe: Callable = Callable()
## `(enemy_id) -> {"civ": String, "stage": int}` for a rival lord's fort or building ("" when unknown).
var rival_style_probe: Callable = Callable()
## `(enemy_id) -> String`: the civilization whose uniform a rival soldier wears.
var rival_unit_civ_probe: Callable = Callable()


func _rival_style(enemy_id: int) -> Dictionary:
	if rival_style_probe.is_valid():
		var style: Variant = rival_style_probe.call(enemy_id)
		if typeof(style) == TYPE_DICTIONARY and not (style as Dictionary).is_empty():
			return style as Dictionary
	return {"civ": "", "stage": 0}


## The civilization whose architecture kit builds the player's models. Aldmere is the settlement's own
## hand-modelled look (authored houses, towers and keep), so it keeps those; the other civilizations,
## and every rival, use the architecture kit.
func kit_civ() -> String:
	return player_civ


func civ_stage() -> int:
	return Civilizations.stage_for_age(int(stage_probe.call()) if stage_probe.is_valid() else 0)
var _rally_flag: Node3D = null
var _rally_flag_color: int = -1
var _deposit_label: Label3D = null
var _deposit_cell: Vector2i = Vector2i(-1, -1)
var world_manager: WorldManager = null
var post_system: PostSystem = null
var ship_system: ShipSystem = null
var _ships: Dictionary = {}  # "dock:index" -> {"node": Node3D, "kind": String, "pos": Vector2, "yaw": float}
var _dirty_terrain: bool = false
var _dirty_resources: bool = false
var _dirty_buildings: bool = false
var _resource_cooldown: float = 0.0
var _renderer: TerrainRenderer = null
var _reflections_wanted: bool = false
var _height_wanted: bool = false
var _motion_blur: MotionBlur = null
var _mirror_view: SubViewport = null
var _mirror_camera: Camera3D = null
var _mirror_clock: float = 0.0
var _slow_time: float = 0.0
var _mirror_frames: int = 0
var _mirror_shows_water: bool = false
var _gov_time: float = 0.0
## How long the last trees-and-ground rebuild took (seconds), for the overlay.
var rebuild_seconds: float = 0.0
var _gov_frames: int = 0
var _gov_warmup: int = 1
var auto_lowered: String = ""
var _biomes: PackedByteArray = PackedByteArray()
var _dirty_masks: bool = false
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
var _ghost_model: Node3D = null
var _ghost_key: String = ""
var _ghost_overlay: StandardMaterial3D = null
var _ghost_valid: bool = true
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
	_build_fog_plane()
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
	_effects = Effects3D.new()
	_effects.name = "Effects"
	add_child(_effects)
	_build_overlays()
	visible = false


var projectile_system: ProjectileSystem = null
var _effects: Effects3D = null
## Asks "is this building training anyone?" (set by the game session); drives the drill dust.
var training_probe: Callable = Callable()
const DRILL_BUILDINGS: Array[String] = ["barracks", "archery_range", "stable", "siege_workshop"]
## Optional sound player (set by the session) for felled trees and ships.
var sfx: SfxPlayer = null
var _felled_seen: Dictionary = {}
var _falling: Array = []
var _wake_timer: float = 0.0
var _ship_ring: MeshInstance3D = null
var _ship_rings: Dictionary = {}


## One selection ring per selected ship (made on demand, kept for reuse).
func _ship_ring_for(key: Variant) -> MeshInstance3D:
	if not _ship_rings.has(key):
		var ring := MeshInstance3D.new()
		ring.mesh = _ship_ring.mesh
		ring.material_override = _ship_ring.material_override
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ring)
		_ship_rings[key] = ring
	return _ship_rings[key] as MeshInstance3D
var _trail_timer: float = 0.0
## False until the first sync of people / buildings: whatever exists at load time is not "created".
var _people_synced: bool = false
var _buildings_synced: bool = false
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
	if not EventBus.age_celebrated.is_connected(_on_age_celebrated):
		EventBus.age_celebrated.connect(_on_age_celebrated)
	if not military_system.attack_performed.is_connected(_on_attack):
		military_system.attack_performed.connect(_on_attack)
		military_system.enemy_killed.connect(func(enemy_id: int) -> void: _dying["e:%d" % enemy_id] = true)
		military_system.unit_routed.connect(func(at: Vector2) -> void:
			if _effects != null and visible:
				_effects.burst("dust", Vector3(at.x * S, 0.4, at.y * S), 1.6))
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

func set_terrain(terrain: PackedByteArray, seed_value: int, biomes: PackedByteArray = PackedByteArray()) -> void:
	if terrain == _terrain and seed_value == _terrain_seed and biomes == _biomes:
		return
	_biomes = biomes
	_terrain = terrain
	_terrain_seed = seed_value
	_dirty_terrain = true


func set_resources(trees: Dictionary, stones: Dictionary) -> void:
	_trees = trees
	_felled_seen.clear()
	_felled_ready = false
	_dirty_masks = true
	_stones = stones
	_dirty_resources = true
	_dirty_masks = true


func set_buildings(instances: Array[BuildingInstance]) -> void:
	_buildings = instances
	_dirty_buildings = true


## Every selected building (the group a double-click picked); the first is the one the card shows.
var _selected_building_ids: Array[int] = []
var _group_marks: Dictionary = {}


func set_selected_buildings(ids: Array[int]) -> void:
	_selected_building_ids = ids.duplicate()


func set_selected_building(building_id: int) -> void:
	_selected_building_id = building_id


## How wet the ground is for a weather id (0 dry .. 1 soaked).
static func wetness_for(weather_id: String) -> float:
	return {"rain": 0.75, "storm": 1.0, "drizzle": 0.4}.get(weather_id, 0.0)


func set_snow_target(amount: float) -> void:
	_snow_target = clampf(amount, 0.0, 1.0)


## Season and weather steer how often and how strongly house chimneys smoke.
func set_climate(season_id: String, weather_id: String) -> void:
	_season_id = season_id
	_weather_id = weather_id
	_wet_target = wetness_for(weather_id)


## Smoke for one chimney: {"on": bool, "strength": 0..1, "lean": Vector2 (wind)}.
## Cold and snow keep fires lit and the smoke thick; storms lay it over in the wind;
## hot weather lights fires only now and then, and some houses stay cold.
func chimney_state(building_id: int, occupied: bool = true) -> Dictionary:
	var slot: int = int(_time / 18.0)
	var roll: float = float(abs(hash("%d:%d" % [building_id, slot])) % 1000) / 1000.0
	# Each hearth burns a little differently: a steady per-building density.
	var density: float = 0.8 + 0.4 * float(abs(hash("d%d" % building_id)) % 1000) / 1000.0
	var chance: float = 0.9  # an occupied home keeps its fire lit most of the time
	var strength: float = 0.8 * density
	var wind: float = 0.0
	if _season_id == "winter" or _weather_id == "snow":
		chance = 1.0  # heating: every occupied home burns, thick smoke
		strength = 1.2 * density
	elif _weather_id == "drought" or _season_id == "summer":
		chance = 0.2
		strength = 0.5 * density
	elif _season_id == "autumn":
		chance = 0.95
	if _weather_id == "storm":
		chance = maxf(chance, 0.85)
		wind = 1.0
	elif _weather_id == "rain":
		wind = 0.3
		chance = maxf(chance, 0.6)
	var direction: float = 0.6 + sin(_time * 0.05) * 0.3
	return {
		"on": occupied and roll < chance, "strength": strength,
		"lean": Vector2(cos(direction), sin(direction)) * wind,
	}


## Home id -> people living there (refreshed once a second): an empty house has a cold hearth.
var _occupancy: Dictionary = {}
var _occupancy_stamp: float = -10.0


func _home_occupied(building_id: int, definition_id: String) -> bool:
	if _time - _occupancy_stamp > 1.0 and population_manager != null:
		_occupancy_stamp = _time
		_occupancy.clear()
		for id: Variant in population_manager.villagers.keys():
			var data: VillagerData = population_manager.villagers[id] as VillagerData
			if data != null and data.home_id >= 0:
				_occupancy[data.home_id] = int(_occupancy.get(data.home_id, 0)) + 1
	if definition_id == "barracks":
		return military_system != null and not military_system.get_soldier_ids().is_empty()
	if definition_id == "tavern":
		return workplace_system != null and workplace_system.is_working(building_id)
	return int(_occupancy.get(building_id, 0)) > 0


func set_tint(tint: Color) -> void:
	LowPoly.shared_material().set_shader_parameter("albedo_color", tint.lerp(Color.WHITE, 0.7))
	_tint_colour = tint


# --- camera -----------------------------------------------------------------

## The strategy camera. The controller feeds a target (centre, zoom, yaw); the view eases
## the shown zoom, yaw and tilt towards it so zooming, turning and tilting glide. The
## centre follows exactly because panning is already velocity-based. Smoothing is off
## until `smooth_camera` is set (headless tests move the camera instantly).
const PITCH_MIN: float = 9.0
const PITCH_MAX: float = 80.0
var pitch_degrees: float = PITCH_DEGREES
var smooth_camera: bool = false
var _target_zoom: float = 1.0
var _target_yaw: float = 0.0
var _target_pitch: float = PITCH_DEGREES
var _shown_zoom: float = 1.0
var _shown_yaw: float = 0.0
var _shown_pitch: float = PITCH_DEGREES
var _camera_ready: bool = false


func set_view(center: Vector2, zoom_value: float, rotation_radians: float) -> void:
	if camera == null or not camera.is_inside_tree():
		return
	_view_center = center
	_target_zoom = zoom_value
	_target_yaw = rotation_radians
	_target_pitch = clampf(pitch_degrees, PITCH_MIN, PITCH_MAX)
	if not smooth_camera or not _camera_ready:
		_shown_zoom = _target_zoom
		_shown_yaw = _target_yaw
		_shown_pitch = _target_pitch
		_camera_ready = true
	_place_camera(_view_center, _shown_zoom, _shown_yaw, _shown_pitch)


func _place_camera(center: Vector2, zoom_value: float, yaw: float, pitch_deg: float) -> void:
	var target := Vector3(center.x * S, 0.0, center.y * S)
	var distance: float = BASE_DISTANCE / maxf(0.1, zoom_value)
	var pitch: float = deg_to_rad(pitch_deg)
	var forward := Vector3(sin(yaw), 0.0, -cos(yaw))
	var position_3d: Vector3 = target - forward * distance * cos(pitch) + Vector3.UP * distance * sin(pitch)
	camera.look_at_from_position(position_3d, target, Vector3.UP)
	_fit_shadows(distance)


## Ease the shown camera towards its target (called every frame).
func _ease_camera(delta: float) -> void:
	if not smooth_camera or camera == null or not camera.is_inside_tree():
		return
	var blend: float = 1.0 - exp(-delta * 11.0)
	_shown_zoom = lerpf(_shown_zoom, _target_zoom, blend)
	_shown_yaw = lerp_angle(_shown_yaw, _target_yaw, blend)
	_shown_pitch = lerpf(_shown_pitch, _target_pitch, blend)
	_place_camera(_view_center, _shown_zoom, _shown_yaw, _shown_pitch)


## Where a screen point would land on the ground if the camera already sat at the given
## target. Used to keep the point under the cursor fixed while zooming.
func ground_point_at(screen_position: Vector2, center: Vector2, zoom_value: float, yaw: float) -> Vector2:
	if camera == null or not camera.is_inside_tree():
		return screen_position
	var saved: Transform3D = camera.global_transform
	var saved_center: Vector2 = _view_center
	_view_center = center
	_place_camera(center, zoom_value, yaw, _shown_pitch)
	var result: Vector2 = ground_point(screen_position)
	camera.global_transform = saved
	_view_center = saved_center
	return result


## Shadows are the most expensive part of this view: every tree and building
## is drawn a second time per shadow split. The shadow range follows the camera
## distance, and zoomed far out, where shadows are only a few pixels wide, the
## pass is skipped entirely. Measured in tools/benchmark.gd (see
## documentation/PERFORMANCE.md).
func _fit_shadows(camera_distance: float) -> void:
	if sun == null:
		return
	var wanted: bool = _quality_shadows and camera_distance < maxf(SHADOWS_OFF_DISTANCE, _quality_shadow_range)
	if sun.shadow_enabled != wanted:
		sun.shadow_enabled = wanted
	sun.directional_shadow_max_distance = clampf(camera_distance * 1.8, 40.0, maxf(50.0, _quality_shadow_range * 1.5))


## Where a screen point lands on flat ground, in 2D world coordinates.
## 0..1 share of water within ~14 cells of the camera centre (for ambience).
## Working forges and mills within earshot of the camera (for the ambient sound).
func workshops_nearby() -> Dictionary:
	var result: Dictionary = {"forge": 0, "mill": 0}
	if workplace_system == null or building_manager == null:
		return result
	for instance: BuildingInstance in building_manager.get_all():
		var kind: String = "forge" if instance.definition_id == "smithy" else ("mill" if instance.definition_id == "mill" else "")
		if kind.is_empty() or not instance.is_complete() or not workplace_system.is_working(instance.id):
			continue
		if grid.cell_to_world(instance.origin).distance_to(_view_center) < 360.0 / maxf(0.4, _shown_zoom):
			result[kind] = int(result[kind]) + 1
	return result


## Rain wetness 0..1 (for the audio).
func wetness() -> float:
	return _wet


func water_nearby() -> float:
	if grid == null or _terrain.is_empty():
		return 0.0
	var centre: Vector2i = grid.world_to_cell(_view_center)
	var count: int = 0
	for dy: int in range(-14, 15, 2):
		for dx: int in range(-14, 15, 2):
			var cell := centre + Vector2i(dx, dy)
			if grid.is_inside(cell) and int(_terrain[grid.index(cell)]) == GameEnums.Terrain.WATER:
				count += 1
	return clampf(float(count) / 30.0, 0.0, 1.0)


## How much forest surrounds the camera, 0..1 (drives the rustle of leaves).
func forest_nearby() -> float:
	if grid == null or world_manager == null:
		return 0.0
	var centre: Vector2i = grid.world_to_cell(_view_center)
	var count: int = 0
	for dy: int in range(-12, 13, 2):
		for dx: int in range(-12, 13, 2):
			var cell := centre + Vector2i(dx, dy)
			if grid.is_inside(cell) and world_manager.has_tree(cell):
				count += 1
	return clampf(float(count) / 40.0, 0.0, 1.0)


func ground_point(screen_position: Vector2) -> Vector2:
	if camera == null or not camera.is_inside_tree():
		return screen_position
	var origin: Vector3 = camera.project_ray_origin(screen_position)
	var direction: Vector3 = camera.project_ray_normal(screen_position)
	if direction.y > -0.0001:
		return _view_center
	var t: float = -origin.y / direction.y
	var hit: Vector3 = origin + direction * t
	# Raised ground: re-aim at the plane through the terrain under the first guess.
	for _i: int in range(3):
		var level: float = ground_y(hit.x, hit.z)
		if level < 0.01:
			break
		hit = origin + direction * ((level - origin.y) / direction.y)
	return Vector2(hit.x, hit.z) / S


func to_screen(world_position: Vector2) -> Vector2:
	if camera == null or not camera.is_inside_tree():
		return world_position
	return camera.unproject_position(Vector3(world_position.x * S, ground_y(world_position.x * S, world_position.y * S), world_position.y * S))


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
	_sky = SkyDome.new()
	env.sky = _sky.sky
	env.background_mode = Environment.BG_SKY
	env.background_color = Color("#a9c3d6")
	env.fog_sky_affect = 0.25
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#d6cdb2")
	env.ambient_light_energy = 0.7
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
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(sun)
	moon = DirectionalLight3D.new()
	moon.name = "Moon"
	moon.rotation_degrees = Vector3(-48.0, 140.0, 0.0)
	moon.light_color = Color(0.55, 0.65, 0.95)
	moon.light_energy = 0.0
	moon.shadow_enabled = false
	add_child(moon)
	night_lights = NightLights.new()
	night_lights.name = "NightLights"
	add_child(night_lights)


## A dark sheet above the ground whose alpha comes from the fog-of-war texture.
func _build_fog_plane() -> void:
	if fog == null or fog.texture == null:
		return
	var world: Vector2 = grid.world_bounds().size
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(world.x * S, world.y * S)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_texture = fog.texture
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Default priority (0): the territory border (20) and health bars (10/11) draw over the fog.
	# (The old value of 200 exceeded the engine's maximum of 127 and logged an error at start-up.)
	_fog_plane = MeshInstance3D.new()
	_fog_plane.name = "FogOfWar"
	_fog_plane.mesh = mesh
	_fog_plane.material_override = material
	_fog_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fog_plane.position = Vector3(world.x * S * 0.5, FOG_HEIGHT, world.y * S * 0.5)
	add_child(_fog_plane)


func _build_overlays() -> void:
	_mark_material = StandardMaterial3D.new()
	_mark_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mark_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mark_material.albedo_color = Color(1.0, 0.85, 0.2, 0.5)
	_mark_material.no_depth_test = true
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


func _rebuild_terrain() -> void:
	_dirty_terrain = false
	_terrain_epoch += 1
	if grid == null or _terrain.is_empty() or terrain_definitions.is_empty():
		return
	if _renderer == null:
		_renderer = TerrainRenderer.new()
		_renderer.name = "TerrainRenderer"
		_renderer.set_reflections(_reflections_wanted, _mirror_view.get_texture() if _mirror_view != null else null)
		_renderer.set_height_detail(_height_wanted)
		add_child(_renderer)
	var cs: float = grid.cell_size * S
	# One colour per grid corner: the average of the four cells around it, with
	# soft large-scale noise. The renderer interpolates these over a fine mesh.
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
					var painted: Color = BiomeMap.ground(_biome_at(cx, cy), base)
					sum.r += painted.r
					sum.g += painted.g
					sum.b += painted.b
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
			corner_colors[vy * (width + 1) + vx] = Color(
				sum.r / n * shade * patch_tint.r, sum.g / n * shade * patch_tint.g, sum.b / n * shade * patch_tint.b, 1.0
			)
	_renderer.build(grid.size, cs, corner_colors)
	_renderer.update_relief(_terrain, GameEnums.Terrain.HILLS, GameEnums.Terrain.MOUNTAIN, GameEnums.Terrain.WATER, _terrain_seed)
	_renderer.set_snow(_snow)
	_renderer.set_wet(_wet)
	_rebuild_masks()
	_rebuild_decor()


## Water, trodden yards and deposit rubble feed the terrain shaders as a texture.
func _rebuild_masks() -> void:
	_dirty_masks = false
	if _renderer == null or grid == null or _terrain.is_empty():
		return
	var rubble: Dictionary = {}
	for key: Variant in _stones.keys():
		var node: ResourceNode = _stones[key] as ResourceNode
		if node != null and not node.is_depleted():
			rubble[node.cell] = true
	var woods: Dictionary = {}
	for key: Variant in _trees.keys():
		var tree: ResourceNode = _trees[key] as ResourceNode
		if tree != null and not tree.is_depleted():
			woods[tree.cell] = true
	_renderer.update_masks(_terrain, GameEnums.Terrain.WATER, _dirt_cells, rubble, woods)


## Ground cover for a roll in 0..1: each climate has its own mix of plants.
func _scenery_for(pick: float, biome: int) -> String:
	match biome:
		BiomeMap.STEPPE:
			return "bush" if pick < 0.45 else ("pebbles" if pick < 0.8 else ("flowers2" if pick < 0.9 else "fern"))
		BiomeMap.BOREAL:
			return "fern" if pick < 0.45 else ("mushroom" if pick < 0.65 else ("pebbles" if pick < 0.85 else "bush"))
		BiomeMap.DESERT:
			return "pebbles" if pick < 0.6 else ("bush" if pick < 0.85 else "fern")
		BiomeMap.SNOW:
			return "pebbles" if pick < 0.5 else ("fern" if pick < 0.8 else "bush")
		BiomeMap.VOLCANIC:
			return "pebbles" if pick < 0.85 else "bush"
		BiomeMap.LUSH:
			return "flowers" if pick < 0.35 else ("flowers2" if pick < 0.6 else ("bush_flowers" if pick < 0.75 else ("fern" if pick < 0.92 else "bush")))
	return "flowers" if pick < 0.3 else ("flowers2" if pick < 0.45 else ("bush" if pick < 0.6 else ("bush_flowers" if pick < 0.64 else ("fern" if pick < 0.88 else ("mushroom" if pick < 0.94 else "pebbles")))))


func _biome_at(x: int, y: int) -> int:
	if grid == null or _biomes.size() <= y * grid.size.x + x or x < 0 or y < 0 or x >= grid.size.x:
		return BiomeMap.TEMPERATE
	return int(_biomes[y * grid.size.x + x])


## Height of the drawn ground (3D units) under a 3D x/z position.
func ground_y(x: float, z: float) -> float:
	return _renderer.height_at(x, z) if _renderer != null else 0.0


## True when an orthogonal neighbour is on the other side of the shore
## (water next to land, or land next to water).
func _touches_other(x: int, y: int, is_water: bool) -> bool:
	for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var cell := Vector2i(x + step.x, y + step.y)
		if not grid.is_inside(cell):
			continue
		var other_water: bool = int(_terrain[grid.index(cell)]) == GameEnums.Terrain.WATER
		if other_water != is_water:
			return true
	return false


func _rebuild_decor() -> void:
	if _ambient != null:
		if world_manager != null:
			_ambient.wildlife = world_manager.wildlife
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
			var shore_neighbour: bool = _touches_other(x, y, kind == GameEnums.Terrain.WATER)
			if kind == GameEnums.Terrain.WATER and shore_neighbour and roll < 0.45:
				if not scenery.has("lily"):
					scenery["lily"] = [] as Array[Transform3D]
				(scenery["lily"] as Array[Transform3D]).append(Transform3D(yaw, center + jitter + Vector3(0, -0.1, 0)))
			elif kind != GameEnums.Terrain.WATER and shore_neighbour and roll < 0.55 and kind != GameEnums.Terrain.MOUNTAIN:
				if not scenery.has("reeds"):
					scenery["reeds"] = [] as Array[Transform3D]
				(scenery["reeds"] as Array[Transform3D]).append(Transform3D(yaw.scaled(Vector3.ONE * (0.8 + roll * 0.7)), center + jitter))
			match kind:
				GameEnums.Terrain.GRASS, GameEnums.Terrain.FERTILE:
					# Boulder outcrops: a few big rocks with smaller ones around them,
					# placed by a hash so they are the same on every load.
					if _hash01(x, y, 131) > 0.993 and kind == GameEnums.Terrain.GRASS:
						if not scenery.has("rock"):
							scenery["rock"] = [] as Array[Transform3D]
						for r: int in range(3 + int(_hash01(x, y, 133) * 4.0)):
							var around: float = _hash01(x, y, 140 + r) * TAU
							var reach: float = 0.0 if r == 0 else (0.5 + 1.6 * _hash01(x, y, 150 + r)) * cs
							var rock_scale: float = 0.6 * (1.0 if r == 0 else 0.3 + 0.45 * _hash01(x, y, 160 + r)) * (0.8 + 0.5 * _hash01(x, y, 170))
							var rock_basis := Basis.from_euler(Vector3((_hash01(x, y, 180 + r) - 0.5) * 0.5, _hash01(x, y, 190 + r) * TAU, (_hash01(x, y, 200 + r) - 0.5) * 0.5))
							(scenery["rock"] as Array[Transform3D]).append(Transform3D(rock_basis.scaled(Vector3(rock_scale, rock_scale * 0.8, rock_scale)), center + Vector3(cos(around) * reach, -0.08, sin(around) * reach)))
					if roll < 0.22:
						tufts.append(Transform3D(yaw.scaled(Vector3.ONE * (0.8 + roll * 2.0)), center + jitter))
						tuft_colors.append(Color(1.1, 1.1, 0.9) if kind == GameEnums.Terrain.FERTILE else BiomeMap.tint(_biome_at(x, y)).lerp(Color.WHITE, 0.15))
					elif roll < 0.35:
						var pick: float = _hash01(x, y, 53)
						var scenery_kind: String = _scenery_for(pick, _biome_at(x, y))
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
					# Scree/talus skirt at the foot where the massif meets open ground.
					var open_dir := Vector2.ZERO
					for off: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						var nb := Vector2i(x, y) + off
						if grid.is_inside(nb) and int(_terrain[grid.index(nb)]) != GameEnums.Terrain.MOUNTAIN:
							open_dir += Vector2(off)
					if open_dir != Vector2.ZERO:
						open_dir = open_dir.normalized()
						for k: int in range(4):
							var side: float = (_hash01(x, y, 90 + k) - 0.5) * 1.6
							var out: float = 0.8 + _hash01(x, y, 95 + k) * 0.9
							var spot := center + Vector3(open_dir.x * out - open_dir.y * side, -0.1, open_dir.y * out + open_dir.x * side) * 1.0
							var scale_k: float = 0.7 + _hash01(x, y, 99 + k) * 0.9
							rocks.append(Transform3D(Basis(Vector3.UP, _hash01(x, y, 103 + k) * TAU).scaled(Vector3(scale_k, scale_k * 0.8, scale_k)), spot))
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
			# Meadow boulders are mossy and small so they are not mistaken for a stone deposit.
			white.fill(Color(0.7, 0.8, 0.6) if scenery_kind == "rock" else Color.WHITE)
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
	if parent == _decor_root and _density < 0.999:
		# Thin out decoration on lower settings (deterministic, so the world does not shimmer).
		var kept: Array[Transform3D] = []
		var kept_colors: Array[Color] = []
		for i: int in range(transforms.size()):
			if _hash01(i, int(transforms[i].origin.x * 7.0), 211) < _density:
				kept.append(transforms[i])
				kept_colors.append(colors[i] if i < colors.size() else Color.WHITE)
		transforms = kept
		colors = kept_colors
		if transforms.is_empty():
			return
	if range_end > 0.0:
		range_end *= _range_scale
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
			local.origin.y += ground_y(local.origin.x, local.origin.z)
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
		if not shadows and not _quality_small_shadows:
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(instance)


func _rebuild_resources() -> void:
	set_deferred("_felled_ready", true)  # felling animations start after the first pass
	_dirty_resources = false
	_marks_dirty = true
	for child: Node in _resource_root.get_children():
		child.queue_free()
	if grid == null:
		return
	var cs: float = grid.cell_size * S
	var per_kind: Dictionary = {}
	var colors: Dictionary = {}
	var under: Dictionary = {}
	for kind: String in Models3D.TREE_KINDS:
		per_kind[kind] = [] as Array[Transform3D]
		colors[kind] = [] as Array[Color]
	for key: Variant in _trees.keys():
		var node: ResourceNode = _trees[key] as ResourceNode
		if node == null:
			continue
		if node.is_depleted():
			if grid != null and grid.is_occupied(node.cell):
				continue  # a building now stands on this stump
			# A felled tree leaves a stump (and, the first time, falls over).
			var fell_key: Variant = key
			if not _felled_seen.has(fell_key):
				_felled_seen[fell_key] = true
				_start_fall(node.cell)
			if not under.has("stump"):
				under["stump"] = [] as Array[Transform3D]
			var sbasis := Basis(Vector3.UP, _hash01(node.cell.x, node.cell.y, 19) * TAU).scaled(Vector3.ONE * (0.9 + 0.3 * _hash01(node.cell.x, node.cell.y, 17)))
			(under["stump"] as Array[Transform3D]).append(Transform3D(sbasis, Vector3((float(node.cell.x) + 0.5) * cs, 0.0, (float(node.cell.y) + 0.5) * cs)))
			continue
		var kind: String = _tree_kind(node.cell)
		var ratio: float = clampf(float(node.amount) / maxf(1.0, float(node.initial_amount)), 0.0, 1.0)
		# Forest depth: trees with many neighbours are tall old growth, lone and
		# edge trees are smaller and younger, so a grove has a ragged outline.
		var neighbours: int = 0
		for ny: int in range(-1, 2):
			for nx: int in range(-1, 2):
				if (nx != 0 or ny != 0) and _trees.has("%d,%d" % [node.cell.x + nx, node.cell.y + ny]):
					neighbours += 1
		var depth: float = clampf(float(neighbours) / 6.0, 0.0, 1.0)
		var age: float = 0.72 + 0.4 * depth
		var scale_value: float = (0.8 + 0.4 * _hash01(node.cell.x, node.cell.y, 17)) * (0.6 + 0.4 * ratio) * age
		var stretch: float = 0.88 + 0.28 * _hash01(node.cell.x, node.cell.y, 37)
		var lean := Basis.from_euler(Vector3(
			(_hash01(node.cell.x, node.cell.y, 41) - 0.5) * 0.14, _hash01(node.cell.x, node.cell.y, 19) * TAU,
			(_hash01(node.cell.x, node.cell.y, 47) - 0.5) * 0.14))
		var basis: Basis = lean.scaled(Vector3(scale_value, scale_value * stretch, scale_value))
		var origin := Vector3(
			(float(node.cell.x) + 0.5 + (_hash01(node.cell.x, node.cell.y, 23) - 0.5) * 0.95) * cs,
			0.0,
			(float(node.cell.y) + 0.5 + (_hash01(node.cell.x, node.cell.y, 29) - 0.5) * 0.95) * cs
		)
		(per_kind[kind] as Array[Transform3D]).append(Transform3D(basis, origin))
		var tone: float = 0.88 + 0.24 * _hash01(node.cell.x, node.cell.y, 31)
		var hue: float = _hash01(node.cell.x, node.cell.y, 67) - 0.5
		(colors[kind] as Array[Color]).append(Color(tone * (1.0 + 0.1 * hue), tone, tone * (1.0 - 0.12 * hue)))
		# Saplings at the ragged edge of the wood.
		if neighbours < 5 and _hash01(node.cell.x, node.cell.y, 71) < 0.55:
			var sapling_at: Vector3 = origin + Vector3((_hash01(node.cell.x, node.cell.y, 73) - 0.5) * 2.2, 0.0, (_hash01(node.cell.x, node.cell.y, 79) - 0.5) * 2.2)
			var sapling_scale: float = 0.3 + 0.25 * _hash01(node.cell.x, node.cell.y, 83)
			(per_kind[kind] as Array[Transform3D]).append(Transform3D(Basis(Vector3.UP, _hash01(node.cell.x, node.cell.y, 89) * TAU).scaled(Vector3.ONE * sapling_scale), sapling_at))
			(colors[kind] as Array[Color]).append(Color(tone * 1.05, tone * 1.1, tone))
		# Undergrowth at the foot of some trees: ferns, bushes, mushrooms.
		var under_roll: float = _hash01(node.cell.x, node.cell.y, 111)
		if under_roll < (0.8 if neighbours < 5 else 0.5):
			var under_kind: String = "fern" if under_roll < 0.25 else ("bush" if under_roll < 0.55 else "mushroom")
			var offset := Vector3((_hash01(node.cell.x, node.cell.y, 113) - 0.5) * 1.4, 0.0, (_hash01(node.cell.x, node.cell.y, 117) - 0.5) * 1.4)
			if not under.has(under_kind):
				under[under_kind] = [] as Array[Transform3D]
			var us: float = 0.7 + 0.5 * _hash01(node.cell.x, node.cell.y, 119)
			(under[under_kind] as Array[Transform3D]).append(Transform3D(Basis(Vector3.UP, _hash01(node.cell.x, node.cell.y, 121) * TAU).scaled(Vector3.ONE * us), origin + offset))
	for under_kind: String in under.keys():
		var under_mesh: Mesh = Models3D.scenery_mesh(under_kind)
		if under_mesh == null:
			continue
		var under_list: Array[Transform3D] = under[under_kind]
		var under_colors: Array[Color] = []
		under_colors.resize(under_list.size())
		under_colors.fill(Color.WHITE)
		_add_multimesh(_resource_root, under_mesh, under_list, under_colors, 80.0, false)
	for kind: String in Models3D.TREE_KINDS:
		_add_multimesh(_resource_root, Models3D.tree_mesh(kind), per_kind[kind], colors[kind], 170.0)
	_build_deposit_formations(cs)


## Each deposit cell becomes a heap of overlapping boulders that merges with its
## neighbours into one connected formation. Stone is pale grey; iron and gold sit
## in dark host rock studded with rust-red or glittering ore. Heaps shrink as the
## deposit is mined out.
func _build_deposit_formations(cs: float) -> void:
	var batches: Dictionary = {}
	for key: Variant in _stones.keys():
		var node: ResourceNode = _stones[key] as ResourceNode
		if node == null or node.is_depleted():
			continue
		var ore: String = node.resource_id
		var ratio: float = clampf(float(node.amount) / maxf(1.0, float(node.initial_amount)), 0.0, 1.0)
		var shrink: float = 0.55 + 0.45 * ratio
		var host: String = "stone" if ore == "stone" else "dark"
		var cx: int = node.cell.x
		var cy: int = node.cell.y
		var centre := Vector3((float(cx) + 0.5) * cs, 0.0, (float(cy) + 0.5) * cs)
		# Host boulders: big, different sizes and heights.
		for b: int in range(3):
			var seed_b: int = 200 + b * 11
			var width: float = (0.95 + 0.7 * _hash01(cx, cy, seed_b)) * shrink * (1.25 if b == 0 else 1.0)
			var tall: float = 0.75 + 0.85 * _hash01(cx, cy, seed_b + 1)
			var yaw: float = _hash01(cx, cy, seed_b + 2) * TAU
			var lean := Basis.from_euler(Vector3((_hash01(cx, cy, seed_b + 3) - 0.5) * 0.4, yaw, (_hash01(cx, cy, seed_b + 4) - 0.5) * 0.4))
			var spread: float = 0.0 if b == 0 else 0.7
			var at: Vector3 = centre + Vector3((_hash01(cx, cy, seed_b + 5) - 0.5) * 2.0 * spread, -0.12, (_hash01(cx, cy, seed_b + 6) - 0.5) * 2.0 * spread)
			_deposit_piece(batches, 1 + (cx * 7 + cy * 3 + b) % 3, host, Transform3D(lean.scaled(Vector3(width, width * tall, width)), at))
		# Bridging boulders where the neighbouring cell also holds a deposit.
		for step: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			var other: ResourceNode = _stones.get("%d,%d" % [cx + step.x, cy + step.y], null) as ResourceNode
			if other == null or other.is_depleted():
				continue
			var mid: Vector3 = centre + Vector3(float(step.x), -0.1, float(step.y)) * cs * 0.5
			var bw: float = (0.9 + 0.5 * _hash01(cx, cy, 240 + step.x * 3 + step.y)) * shrink
			var bridge_yaw := Basis(Vector3.UP, _hash01(cx, cy, 250 + step.x) * TAU)
			_deposit_piece(batches, 1 + (cx + cy + step.x) % 3, host, Transform3D(bridge_yaw.scaled(Vector3(bw, bw * 0.9, bw)), mid))
		# Ore: rusty or golden chunks heaped on and around the host rock.
		var chunk_kind: String = "granite" if ore == "stone" else ore
		var chunks: int = maxi(1, int(ceil(ratio * (4.0 if ore == "stone" else 9.0))))
		for c: int in range(chunks):
			var seed_c: int = 300 + c * 13
			var size_c: float = (0.3 + 0.28 * _hash01(cx, cy, seed_c)) * (1.0 if ore == "stone" else 1.55)
			var ring: float = 0.35 + 0.65 * _hash01(cx, cy, seed_c + 1)
			var angle: float = _hash01(cx, cy, seed_c + 2) * TAU
			var lift: float = 0.0 if ore == "stone" else 0.25 + 0.8 * _hash01(cx, cy, seed_c + 3) * (1.0 - ring * 0.5)
			var chunk_basis := Basis(Vector3.UP, _hash01(cx, cy, seed_c + 4) * TAU).scaled(Vector3(size_c, size_c * (0.7 + 0.5 * _hash01(cx, cy, seed_c + 5)), size_c))
			_deposit_piece(batches, 1 + c % 3, chunk_kind, Transform3D(chunk_basis, centre + Vector3(cos(angle) * ring * 0.95, lift, sin(angle) * ring * 0.95)))
		# Loose rubble scattered around the foot of the formation.
		for r: int in range(6):
			var seed_r: int = 400 + r * 7
			var size_r: float = 0.16 + 0.2 * _hash01(cx, cy, seed_r)
			var dist_r: float = 1.1 + 0.9 * _hash01(cx, cy, seed_r + 1)
			var ang_r: float = _hash01(cx, cy, seed_r + 2) * TAU
			var basis_r := Basis(Vector3.UP, _hash01(cx, cy, seed_r + 3) * TAU).scaled(Vector3(size_r, size_r * 0.7, size_r))
			_deposit_piece(batches, 1 + r % 3, host, Transform3D(basis_r, centre + Vector3(cos(ang_r) * dist_r, -0.08, sin(ang_r) * dist_r)))
	for batch_key: String in batches.keys():
		var parts: PackedStringArray = batch_key.split(":")
		var group: Array[Transform3D] = batches[batch_key]
		var mesh: Mesh = Models3D.tinted_rock(int(parts[0]), parts[1])
		if mesh == null:
			continue
		var group_colors: Array[Color] = []
		group_colors.resize(group.size())
		group_colors.fill(Color.WHITE)
		_add_multimesh(_resource_root, mesh, group, group_colors)


func _deposit_piece(batches: Dictionary, variant: int, kind: String, xf: Transform3D) -> void:
	var key: String = "%d:%s" % [variant, kind]
	if not batches.has(key):
		batches[key] = [] as Array[Transform3D]
	(batches[key] as Array[Transform3D]).append(xf)


func _tree_kind(cell: Vector2i) -> String:
	var roll: float = _hash01(cell.x, cell.y, 43)
	# Regional groves: pine woods, oak woods and mixed stands, as in Stronghold.
	var region: float = sin(float(cell.x) * 0.07 + 0.8) * cos(float(cell.y) * 0.06 + sin(float(cell.x) * 0.03) * 2.0)
	var biome: int = _biome_at(cell.x, cell.y)
	if roll > 0.96:
		return "dead"
	if roll > 0.92:
		return "twisted"
	if biome == BiomeMap.BOREAL or biome == BiomeMap.SNOW:
		return "pine" if roll < 0.55 else ("pine2" if roll < 0.9 else "birch")
	if biome == BiomeMap.DESERT:
		return "twisted" if roll < 0.45 else ("dead" if roll < 0.7 else "oak")
	if biome == BiomeMap.VOLCANIC:
		return "dead" if roll < 0.6 else "twisted"
	if biome == BiomeMap.STEPPE:
		return "twisted" if roll < 0.35 else ("oak" if roll < 0.7 else "dead")
	if biome == BiomeMap.LUSH:
		return "oak2" if roll < 0.4 else ("oak" if roll < 0.75 else "birch")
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
	_dirty_masks = true


func _rebuild_buildings() -> void:
	_refresh_dirt()
	_dirty_buildings = false
	if grid == null:
		return
	var alive: Dictionary = {}
	var shared: int = 0
	for instance: BuildingInstance in _buildings:
		if instance != null and _building_nodes.has(instance.id):
			shared += 1
	# A wholesale change (new game, load) shares no ids and starts no effects.
	var effects_on: bool = _buildings_synced and (shared > 0 or _building_nodes.is_empty())
	for instance: BuildingInstance in _buildings:
		if instance == null:
			continue
		alive[instance.id] = true
		var definition: BuildingDefinition = definitions.get(instance.definition_id, null) as BuildingDefinition
		if definition == null:
			continue
		var signature: String = "%d:%d:%d:%d:%d" % [instance.state, int(floor(instance.progress * 6.0)), instance.rotation, defense_level(instance.definition_id), (building_manager.age_tier_of(instance.definition_id) if building_manager != null else 0) * 10 + civ_stage()]
		signature += ":" + player_civ
		if instance.definition_id == "wall":
			signature += ":w%d" % _wall_link_mask(instance)
		var entry: Dictionary = _building_nodes.get(instance.id, {})
		if not entry.is_empty():
			entry["gate_target"] = 1.0 if instance.gate_open else 0.0
		if not entry.is_empty() and String(entry["signature"]) == signature:
			continue
		var was_complete: bool = bool(entry.get("complete", false))
		if not entry.is_empty():
			(entry["root"] as Node3D).queue_free()
		var fresh: Dictionary = _make_building_entry(instance, definition, signature)
		_building_nodes[instance.id] = fresh
		if night_lights != null:
			night_lights.register(instance.id, fresh["model"] as Node3D, instance.definition_id, fresh["base_cells"] as Vector2i, bool(fresh["complete"]))
		if effects_on and _effects != null:
			var spot: Vector3 = fresh["position"] as Vector3
			var reach: float = float(fresh["half_size"])
			if entry.is_empty():
				_effects.burst_area("dust", spot, reach, 4, 0.9)
			elif bool(fresh["complete"]) and was_complete and String(entry["signature"]).split(":")[4] != String(signature).split(":")[4]:
				# Age upgrade: the new masonry rises out of the ground in a cloud of dust.
				fresh["rise"] = 0.0
				fresh["site_height"] = maxf(float(fresh["site_height"]), _model_top(fresh["model"] as Node3D) * 1.05)
				_set_build_cut(fresh["model"] as Node3D, spot.y)
				_effects.burst_area("dust", spot, reach, 12, 1.6)
				_effects.burst_area("build", spot + Vector3(0, 0.5, 0), reach, 8, 1.6)
			elif bool(fresh["complete"]) and not was_complete:
				_effects.burst_area("build", spot + Vector3(0, 0.5, 0), reach, 6, 1.2)
				_effects.burst_area("dust", spot, reach, 4, 1.0)
			elif not bool(fresh["complete"]):
				_effects.burst("dust", spot + Vector3(reach * 0.6, 0.0, reach * 0.6), 0.5)
	_buildings_synced = true
	for id: Variant in _building_nodes.keys():
		if not alive.has(id):
			var gone: Dictionary = _building_nodes[id]
			if effects_on and _effects != null:
				var at: Vector3 = gone["position"] as Vector3
				var span: float = float(gone["half_size"])
				_effects.burst_area("debris", at + Vector3(0, 0.4, 0), span, 6, 1.0 + span * 0.2)
				_effects.burst_area("dust", at, span, 6, 1.6)
			_collapse_and_free(gone["root"] as Node3D, effects_on)
			if night_lights != null:
				night_lights.unregister(int(id))
			_building_nodes.erase(id)
	_rebuild_roads()


const ROAD_CHUNK: int = 8
var _road_chunks: Dictionary = {}
var _road_key: String = ""
var _worn_chunks: Dictionary = {}
var _worn_key: String = ""
var _worn_seen: int = -1
var _worn_timer: float = 0.0


## All finished road cells become one continuous, terrain-following surface (see RoadRibbon), built in 8x8-cell chunks so a
## new piece of road only rebuilds the chunks it touches. Its material follows the civilization's age.
func _rebuild_roads() -> void:
	var cells: Dictionary = {}
	for instance: BuildingInstance in _buildings:
		if instance != null and instance.definition_id == "road" and instance.state == GameEnums.BuildingState.COMPLETE:
			cells[instance.origin] = true
	_add_door_spurs(cells)
	# Each paid road level lays the next, finer surface (an older age never gets a better road than a higher level buys).
	var material: String = RoadRibbon.material_for_stage(civ_stage() + defense_level("road") - 1)
	var key: String = "%s:%s" % [material, player_civ]
	var wipe: bool = key != _road_key
	_road_key = key
	_sync_ribbon(_road_chunks, cells, material, Civilizations.color(player_civ, "stone"), RoadRibbon.HALF_WIDTH, wipe)


## A short track from a road to the doorstep of every finished building that stands within four cells of it, so streets
## reach the houses and workshops beside them (drawn only; the buildings are not changed).
func _add_door_spurs(cells: Dictionary) -> void:
	if cells.is_empty() or grid == null:
		return
	var spurs: Dictionary = {}
	for instance: BuildingInstance in _buildings:
		if instance == null or instance.state != GameEnums.BuildingState.COMPLETE or instance.definition_id in ["road", "bridge", "wall", "gate", "moat", "platform", "farm", "well"]:
			continue
		var definition: BuildingDefinition = definitions.get(instance.definition_id, null) as BuildingDefinition
		if definition == null:
			continue
		var fp: Vector2i = instance.get_footprint(definition)
		# The doorstep is the cell in front (south) of the middle of the building.
		var door := Vector2i(instance.origin.x + fp.x / 2, instance.origin.y + fp.y)
		var best := Vector2i(-1000, -1000)
		var best_d: int = 5
		for cell: Vector2i in cells.keys():
			var d: int = maxi(absi(cell.x - door.x), absi(cell.y - door.y))
			if d < best_d:
				best_d = d
				best = cell
		if best.x == -1000 or best_d == 0:
			continue
		var at: Vector2i = door
		var steps: int = 0
		while at != best and steps < 8:
			steps += 1
			if grid.is_inside(at) and not grid.is_occupied(at) and int(_terrain[grid.index(at)]) != GameEnums.Terrain.WATER:
				spurs[at] = true
			else:
				spurs.clear()
				break
			at += Vector2i(signi(best.x - at.x), signi(best.y - at.y))
		cells.merge(spurs)
		spurs.clear()


## Paths that walking has worn into the ground, drawn as narrow bare-earth tracks (not over roads, buildings or water).
func _rebuild_worn() -> void:
	if world_manager == null or grid == null:
		return
	_worn_seen = world_manager.worn_version
	var cells: Dictionary = {}
	for cell: Variant in world_manager.worn_cells().keys():
		var at: Vector2i = cell as Vector2i
		if not grid.is_inside(at) or grid.is_occupied(at) or int(_terrain[grid.index(at)]) == GameEnums.Terrain.WATER:
			continue
		cells[at] = true
	_sync_ribbon(_worn_chunks, cells, "dirt", Color("#8a7350"), 0.2, false)


func _sync_ribbon(store: Dictionary, cells: Dictionary, material: String, tint: Color, half_width: float, wipe: bool) -> void:
	var signatures: Dictionary = {}
	for cell: Vector2i in cells.keys():
		var chunk := Vector2i(floori(float(cell.x) / ROAD_CHUNK), floori(float(cell.y) / ROAD_CHUNK))
		for dy: int in range(-1, 2):
			for dx: int in range(-1, 2):
				var near := Vector2i(chunk.x + dx, chunk.y + dy)
				# A cell near a chunk border also shapes the neighbouring chunk's edge.
				var local := Vector2i(cell.x - near.x * ROAD_CHUNK, cell.y - near.y * ROAD_CHUNK)
				if local.x < -2 or local.y < -2 or local.x > ROAD_CHUNK + 1 or local.y > ROAD_CHUNK + 1:
					continue
				signatures[near] = int(signatures.get(near, 0)) + cell.x * 7919 + cell.y * 104729 + cell.x * cell.y + 1
	for chunk: Variant in store.keys():
		if wipe or not signatures.has(chunk):
			((store[chunk] as Dictionary)["node"] as Node).queue_free()
			store.erase(chunk)
	for chunk: Variant in signatures.keys():
		var signature: int = int(signatures[chunk])
		if store.has(chunk) and int((store[chunk] as Dictionary)["signature"]) == signature:
			continue
		if store.has(chunk):
			((store[chunk] as Dictionary)["node"] as Node).queue_free()
			store.erase(chunk)
		var origin := Vector2i((chunk as Vector2i).x * ROAD_CHUNK, (chunk as Vector2i).y * ROAD_CHUNK)
		var mesh: ArrayMesh = RoadRibbon.build(cells, Callable(self, "ground_y"), material, tint, 17, origin, Vector2i(ROAD_CHUNK, ROAD_CHUNK), half_width)
		if mesh == null:
			store[chunk] = {"signature": signature, "node": Node3D.new()}
			continue
		var node := MeshInstance3D.new()
		node.name = "Ribbon_%d_%d" % [(chunk as Vector2i).x, (chunk as Vector2i).y]
		node.mesh = mesh
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_building_root.add_child(node)
		store[chunk] = {"signature": signature, "node": node}


## A small wooden bucket on a rope above the well's shaft; the view raises and lowers it.
func _well_bucket() -> Node3D:
	var root := Node3D.new()
	root.name = "WellBucket"
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("#6b4a2b")
	wood.roughness = 0.9
	var rope_material := StandardMaterial3D.new()
	rope_material.albedo_color = Color("#b79f6a")
	var body := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.17
	cylinder.bottom_radius = 0.13
	cylinder.height = 0.26
	cylinder.radial_segments = 8
	body.mesh = cylinder
	body.material_override = wood
	root.add_child(body)
	var rope := MeshInstance3D.new()
	var line := BoxMesh.new()
	line.size = Vector3(0.025, 1.6, 0.025)
	rope.mesh = line
	rope.material_override = rope_material
	rope.position = Vector3(0, 0.93, 0)
	root.add_child(rope)
	return root


## A pulled-down building does not just vanish: it slumps, sinks and tilts for a moment, then goes.
func _collapse_and_free(root: Node3D, animate: bool) -> void:
	if root == null or not is_instance_valid(root):
		return
	if not animate or not root.is_inside_tree():
		root.queue_free()
		return
	var tween: Tween = root.create_tween()
	tween.set_parallel(true)
	tween.tween_property(root, "scale:y", 0.08, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(root, "rotation:z", root.rotation.z + 0.12, 0.7)
	tween.tween_property(root, "position:y", root.position.y - 0.4, 0.7)
	tween.chain().tween_callback(root.queue_free)


## Which side of the building water is on, as a unit step (x, z), or ZERO when there is none.
func _water_side(instance: BuildingInstance, cells: Vector2i) -> Vector2i:
	if grid == null or _terrain.is_empty():
		return Vector2i.ZERO
	var mid := Vector2i(instance.origin.x + cells.x / 2, instance.origin.y + cells.y / 2)
	for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var edge := Vector2i(mid.x + step.x * (cells.x / 2 + 1), mid.y + step.y * (cells.y / 2 + 1))
		if grid.is_inside(edge) and int(_terrain[grid.index(edge)]) == GameEnums.Terrain.WATER:
			return step
	return Vector2i.ZERO


func defense_level(definition_id: String) -> int:
	if building_manager != null:
		return building_manager.level_of(definition_id)
	return 1


## Wall material of a building: its category style, or the plaster/stone of its age tier.
func _wall_style_of(instance: BuildingInstance, definition: BuildingDefinition) -> int:
	var tier: int = building_manager.age_tier_of(instance.definition_id) if building_manager != null else 0
	var style: int = int(building_manager.upgrades.tier_info(tier).get("wall_style", -1)) if tier > 0 else -1
	if style >= 0:
		return style
	var base_style: int = Models3D.wall_style_for(instance.definition_id, definition.category)
	if definition.category == "housing" and instance.definition_id != "keep":
		# Houses are not clones: most are lime-washed plaster, some limestone or sandstone.
		var roll: float = _hash01(instance.origin.x, instance.origin.y, 211)
		return 2 if roll < 0.5 else (1 if roll < 0.78 else 0)
	return base_style


## A small, stable brightness and warmth difference per building, so a street of one type reads as
## separate hand-built houses rather than copies.
func _building_tone(instance: BuildingInstance) -> Color:
	var tone: float = 0.9 + 0.2 * _hash01(instance.origin.x, instance.origin.y, 223)
	var warmth: float = _hash01(instance.origin.x, instance.origin.y, 227) - 0.5
	return Color(tone * (1.0 + 0.08 * warmth), tone, tone * (1.0 - 0.1 * warmth))


func _wall_level_of(instance: BuildingInstance) -> int:
	var tier: int = building_manager.age_tier_of(instance.definition_id) if building_manager != null else 0
	var level: int = int(building_manager.upgrades.tier_info(tier).get("wall_level", 0)) if tier > 0 else 0
	return maxi(defense_level(instance.definition_id) + tech_tier, level)


## Bit mask of the wall, gate and tower cells around a wall cell (see Models3D.set_wall_links).
func _wall_link_mask(instance: BuildingInstance) -> int:
	var mask: int = 0
	for i: int in range(8):
		var step := Vector2i(int(Models3D.WALL_DIRS[i].x), int(Models3D.WALL_DIRS[i].y))
		var other: BuildingInstance = building_manager.get_at_cell(instance.origin + step) if building_manager != null else null
		if other != null and other != instance and other.definition_id in ["wall", "gate", "tower"]:
			mask |= 1 << i
	return mask


func _make_building_entry(instance: BuildingInstance, definition: BuildingDefinition, signature: String) -> Dictionary:
	Models3D.set_wall_links(_wall_link_mask(instance) if instance.definition_id == "wall" else 0)
	var cells: Vector2i = instance.get_footprint(definition)
	var built: Dictionary = Models3D.build_building(instance.definition_id, Models3D.unrotated_cells(instance.definition_id, cells, instance.rotation), defense_level(instance.definition_id), instance.rotation, instance.gate_open, instance.id, kit_civ(), civ_stage())
	var model: Node3D = built["root"] as Node3D
	Models3D.orient(model, instance.definition_id, instance.rotation)
	var holder := Node3D.new()
	holder.name = "B%d" % instance.id
	var center: Vector2 = grid.cell_to_world_top_left(instance.origin) + Vector2(cells) * grid.cell_size * 0.5
	holder.position = Vector3(center.x * S, ground_y(center.x * S, center.y * S), center.y * S)
	if definition.spans_water:
		holder.position.y = TerrainRenderer.WATER_LEVEL
	holder.add_child(model)
	if instance.definition_id == "road" and instance.state == GameEnums.BuildingState.COMPLETE:
		# Finished roads are drawn together as one continuous surface (see _rebuild_roads), not as a tile each.
		model.visible = false
	Models3D.set_wall_style(model, _wall_style_of(instance, definition), _wall_level_of(instance))
	if definition.category != "defense" and instance.definition_id != "keep":
		Models3D.tint_team(model, _building_tone(instance))
	if instance.state != GameEnums.BuildingState.COMPLETE:
		var progress: float = clampf(instance.progress, 0.02, 1.0)
		holder.add_child(Models3D.scaffold(cells))
		holder.add_child(Models3D.site_materials(cells, progress))
	var wheel: Node3D = null
	if instance.definition_id == "mill" and instance.state == GameEnums.BuildingState.COMPLETE:
		var shore: Vector2i = _water_side(instance, cells)
		if shore != Vector2i.ZERO:
			# A mill beside water is a watermill: the sails come off and a wheel dips into the stream.
			var sails_node: Node3D = built.get("sails", null) as Node3D
			if sails_node != null:
				sails_node.visible = false
			wheel = Models3D.water_wheel()
			var half_w: float = float(cells.x) * Models3D.CELL * 0.5
			var half_d: float = float(cells.y) * Models3D.CELL * 0.5
			wheel.position = Vector3(float(shore.x) * (half_w + 0.35), 1.2, float(shore.y) * (half_d + 0.35))
			if shore.x != 0:
				wheel.rotation.y = PI * 0.5
			holder.add_child(wheel)
	var door_parts: Dictionary = {}
	if definition.housing_capacity > 0 and instance.state == GameEnums.BuildingState.COMPLETE and instance.definition_id != "keep":
		door_parts = _make_door(model)
		holder.add_child(door_parts["node"] as Node3D)
	var interior: Node3D = null
	if instance.definition_id == "bakery" and instance.state == GameEnums.BuildingState.COMPLETE:
		interior = Models3D.bakery_interior()
		interior.visible = false
		holder.add_child(interior)
	var bucket: Node3D = null
	if instance.definition_id == "well" and instance.state == GameEnums.BuildingState.COMPLETE:
		bucket = _well_bucket()
		holder.add_child(bucket)
	var site_height: float = 0.0
	if instance.state != GameEnums.BuildingState.COMPLETE:
		# The walls rise from the ground: everything above the shown height is cut away.
		site_height = _model_top(model) * 1.05
		_hide_flags(model)
		_set_build_cut(model, holder.position.y + site_height * clampf(instance.progress, 0.02, 1.0))
	var crops: Dictionary = {}
	if instance.definition_id == "farm" and instance.state == GameEnums.BuildingState.COMPLETE:
		crops = Models3D.farm_crops()
		holder.add_child(crops["root"] as Node3D)
	_building_root.add_child(holder)
	return {
		"crops": crops,
		"bucket": bucket,
		"site_height": site_height,
		"site_shown": clampf(instance.progress, 0.02, 1.0),
		"farm_t": randf() * FARM_PERIOD,
		"interior": interior,
		"door_pivot": door_parts.get("pivot", null),
		"door_open": 0.0,
		"door_until": 0.0,
		"roof": 0.0,
		"baker_seen": -10.0,
		"baker_state": {},
		"root": holder,
		"model": model,
		"base_cells": Models3D.unrotated_cells(instance.definition_id, cells, instance.rotation),
		"signature": signature,
		"sails": built.get("sails", null),
		"animals": built.get("animals", []),
		"fruit": built.get("fruit", null),
		"fruit_season": "",
		"pen_size": built.get("pen_size", Vector2.ZERO),
		"wheel": wheel,
		"leaves": built.get("leaves", null),
		"gate_t": 1.0 if instance.gate_open else 0.0,
		"gate_target": 1.0 if instance.gate_open else 0.0,
		"smoke": built.get("smoke", null),
		"definition_id": instance.definition_id,
		"complete": instance.state == GameEnums.BuildingState.COMPLETE,
		"position": holder.position,
		"half_size": maxf(float(cells.x), float(cells.y)) * grid.cell_size * S * 0.5,
	}


# --- per-frame ----------------------------------------------------------------

func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	if _motion_blur != null:
		_motion_blur.track(camera, delta)
	if celebration_left > 0.0:
		var before: int = int(celebration_left * 2.0)
		celebration_left -= delta
		if int(celebration_left * 2.0) != before and visible:
			_celebrate_age()
	_ease_camera(delta)
	_update_territory_border()
	_update_mirror(delta)
	_update_governor(delta)
	_update_wind(delta)
	if _fog_plane != null and fog != null:
		_fog_plane.visible = fog.enabled
	_update_sun()
	_worn_timer -= delta
	if _worn_timer <= 0.0:
		_worn_timer = 3.0
		if world_manager != null and world_manager.worn_version != _worn_seen:
			_rebuild_worn()
	_update_birds(delta)
	if not is_equal_approx(_wet, _wet_target):
		# Ground soaks quicker than it dries.
		_wet = move_toward(_wet, _wet_target, delta * (0.2 if _wet < _wet_target else 0.06))
		if _renderer != null:
			_renderer.set_wet(_wet)
	_update_lightning(delta)
	if not is_equal_approx(_snow, _snow_target):
		_snow = move_toward(_snow, _snow_target, delta * 0.25)
		if _renderer != null:
			_renderer.set_snow(_snow)
	var rebuild_started: int = 0
	if (_dirty_masks and not _dirty_terrain and _resource_cooldown <= 0.0) or (_dirty_resources and _resource_cooldown <= 0.0):
		rebuild_started = Time.get_ticks_usec()
	if _dirty_masks and not _dirty_terrain and _resource_cooldown <= 0.0:
		_rebuild_masks()
	if _dirty_terrain:
		_rebuild_terrain()
	_resource_cooldown -= delta
	if _dirty_resources and _resource_cooldown <= 0.0:
		_resource_cooldown = 2.5
		_rebuild_resources()
	if rebuild_started > 0:
		# Rebuilding trees and ground masks stalls a frame; on big maps it took half a second. Wait long
		# enough afterwards that it costs at most about three percent of the time.
		var spent: float = float(Time.get_ticks_usec() - rebuild_started) / 1000000.0
		_resource_cooldown = clampf(spent * 30.0, 2.5, 20.0)
		rebuild_seconds = spent
	if _dirty_buildings:
		_rebuild_buildings()
	_animate_buildings()
	_update_damage_effects(delta)
	_update_interior()
	_update_fire_pit()
	_update_hover()
	_update_people_lod(delta)
	_update_markers(delta)
	_update_route_overlay()
	_update_area_rings()
	_update_object_ring()
	_sync_banners()
	_update_shoppers(delta)
	_sync_people(delta)
	_sync_enemies(delta)
	_sync_ships(delta)
	_sync_arrows(delta)
	_update_falling(delta)
	_update_corpses(delta)
	_update_ghost()


## Far-out views: people stop casting shadows (they are a few pixels tall and each one is
## around eleven extra draw calls in the shadow pass).
var _people_shadows: bool = true
var _lod_clock: float = 0.0


func _update_people_lod(delta: float) -> void:
	_lod_clock += delta
	if _lod_clock < 0.4:
		return
	_lod_clock = 0.0
	var want: bool = _shown_zoom >= PEOPLE_SHADOW_ZOOM
	if want == _people_shadows:
		return
	_people_shadows = want
	_set_shadows(_people_root, want)


const PEOPLE_SHADOW_ZOOM: float = 0.8


func _set_shadows(node: Node, on: bool) -> void:
	for child: Node in node.get_children():
		var mesh: MeshInstance3D = child as MeshInstance3D
		if mesh != null:
			if on:
				if mesh.has_meta("shadow_was"):
					mesh.cast_shadow = int(mesh.get_meta("shadow_was")) as GeometryInstance3D.ShadowCastingSetting
					mesh.remove_meta("shadow_was")
			elif not mesh.has_meta("shadow_was"):
				mesh.set_meta("shadow_was", int(mesh.cast_shadow))
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_set_shadows(child, on)


## Felling animation: the crown tips over, then dust and leaves puff up.
func _start_fall(cell: Vector2i) -> void:
	if _effects == null or not visible or _falling.size() >= 8 or not _felled_ready:
		return
	var cs: float = grid.cell_size * S
	var foot := Vector3((float(cell.x) + 0.5) * cs, 0.0, (float(cell.y) + 0.5) * cs)
	if Vector2(foot.x, foot.z).distance_to(_view_center * S) > 70.0:
		return
	var node := Models3D.mesh_instance(Models3D.falling_tree_mesh())
	node.position = foot
	add_child(node)
	_falling.append({"node": node, "t": 0.0, "yaw": _hash01(cell.x, cell.y, 5) * TAU})


var _felled_ready: bool = false


func _update_falling(delta: float) -> void:
	for entry: Dictionary in _falling.duplicate():
		var node: Node3D = entry["node"]
		entry["t"] = float(entry["t"]) + delta
		var t: float = clampf(float(entry["t"]) / 1.0, 0.0, 1.0)
		var tilt: float = t * t * (PI * 0.5)
		node.rotation = Vector3(0.0, 0.0, 0.0)
		node.basis = Basis(Vector3.UP, float(entry["yaw"])) * Basis(Vector3.RIGHT, tilt)
		if t >= 1.0:
			var at: Vector3 = node.position + node.basis * Vector3(0, 0.3, 2.4)
			_effects.burst("dust", at, 1.0)
			_effects.burst("leaves", at + Vector3(0, 0.8, 0), 1.2)
			if sfx != null:
				sfx.play("treefall", sfx.distance_db(Vector2(node.position.x, node.position.z) / S))
			node.queue_free()
			_falling.erase(entry)


## Townsfolk who browse around a working market by day. Purely decorative: they are not
## villagers of the simulation and are only drawn near the camera.
const SHOPPERS_PER_MARKET: int = 3
var _shoppers: Dictionary = {}  # market building id -> Array of {"rig", "pos", "goal", "wait"}
var _shopper_clock: float = 0.0


func _update_shoppers(delta: float) -> void:
	if building_manager == null or grid == null:
		return
	var day: bool = _night < 0.55
	var live: Dictionary = {}
	for instance: BuildingInstance in building_manager.get_all():
		if instance.definition_id != "market" or not instance.is_complete():
			continue
		var definition: BuildingDefinition = building_manager.get_definition(instance.definition_id)
		var size: Vector2i = instance.get_footprint(definition)
		var centre: Vector2 = grid.cell_to_world(instance.origin) + Vector2(size) * grid.cell_size * 0.5 - Vector2(grid.cell_size, grid.cell_size) * 0.5
		var near: bool = centre.distance_to(_view_center) < 700.0 / maxf(0.4, _shown_zoom)
		var crowd: Array = _shoppers.get(instance.id, [])
		if crowd.is_empty() and day and near:
			for k: int in range(SHOPPERS_PER_MARKET):
				var rig: Dictionary = Models3D.build_person(["orchardist", "shepherd", "fisherman"][k % 3], instance.id * 7 + k)
				Models3D.dye_cloth(rig["root"] as Node3D, Models3D.clothing_color(player_color, instance.id + k))
				rig["profession"] = "shopper"
				rig["yaw"] = 0.0
				rig["phase"] = 0.0
				add_child(rig["root"] as Node3D)
				crowd.append({"rig": rig, "pos": centre + Vector2.from_angle(float(k) * 2.1) * (float(maxi(size.x, size.y)) * grid.cell_size * 0.5 + 30.0), "goal": centre, "wait": float(k)})
			_shoppers[instance.id] = crowd
		live[instance.id] = true
		var radius: float = float(maxi(size.x, size.y)) * grid.cell_size * 0.5 + 34.0
		for shopper: Dictionary in crowd:
			var rig2: Dictionary = shopper["rig"]
			var visible_now: bool = day and near
			var velocity := Vector2.ZERO
			if visible_now:
				var here: Vector2 = shopper["pos"]
				var goal: Vector2 = shopper["goal"]
				if float(shopper["wait"]) > 0.0:
					shopper["wait"] = float(shopper["wait"]) - delta
				elif here.distance_to(goal) < 4.0 or goal == centre:
					shopper["goal"] = centre + Vector2.from_angle(randf() * TAU) * radius * randf_range(0.8, 1.2)
					shopper["wait"] = randf_range(1.5, 5.0)
				else:
					velocity = (goal - here).normalized() * 30.0
					shopper["pos"] = here + velocity * delta
					rig2["yaw"] = atan2(velocity.x, velocity.y)
			_pose_person(rig2, shopper["pos"], velocity, visible_now, false, "", GameEnums.Activity.IDLE, delta)
	for id: Variant in _shoppers.keys().duplicate():
		if not live.has(id):
			for shopper: Dictionary in _shoppers[id]:
				((shopper["rig"] as Dictionary)["root"] as Node3D).queue_free()
			_shoppers.erase(id)


## Order markers: a ring that contracts and fades where units were sent (green move, red attack, blue sail).
var _markers: Array[Dictionary] = []
const MARKER_MIN_SECONDS: float = 1.0
const MARKER_MAX_SECONDS: float = 60.0
const MARKER_FADE_SECONDS: float = 0.5
const MARKER_PULSE: float = 0.9


## One colour per kind of command: move green, attack red, attack-move orange, patrol blue,
## rally gold, sail light blue, unreachable (invalid) dark red.
static func marker_colour(kind: String) -> Color:
	return {
		"attack": Color("#e0453a"), "attack_move": Color("#ff9a3c"), "patrol": Color("#6fd0ff"),
		"patrol_point": Color("#6fd0ff"), "rally": Color("#ffd24a"), "sail": Color("#58b4ff"),
		"invalid": Color("#b02a2a"),
	}.get(kind, Color("#7be06a"))


func show_destination(world_position: Variant, kind: Variant, info: Variant = {}) -> void:
	if not visible or not world_position is Vector2:
		return
	var at: Vector2 = world_position
	while _markers.size() >= 6:
		((_markers.pop_front() as Dictionary)["node"] as Node3D).queue_free()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.7
	torus.outer_radius = 0.85
	torus.rings = 16
	torus.ring_segments = 6
	var ring := MeshInstance3D.new()
	ring.mesh = torus
	var colour: Color = marker_colour(String(kind))
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = colour
	material.no_depth_test = true
	ring.material_override = material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position = Vector3(at.x * S, ground_y(at.x * S, at.y * S) + 0.15, at.y * S)
	add_child(ring)
	_markers.append({"node": ring, "t": 0.0, "colour": colour, "material": material, "kind": String(kind), "info": info if typeof(info) == TYPE_DICTIONARY else {}, "at": at})


## True while someone is still on the way to the marked spot (or the marked enemy still stands).
func _marker_wanted(entry: Dictionary) -> bool:
	var info: Dictionary = entry["info"]
	match String(entry["kind"]):
		"sail":
			if ship_system == null:
				return false
			for dock_key: Variant in ship_system.ships.keys():
				for ship: Dictionary in ship_system.ships[dock_key]:
					if bool(ship.get("ordered", false)) and ship.has("goal") and (ship["goal"] as Vector2).distance_to(entry["at"]) < 4.0:
						return true
			return false
		"attack":
			if military_system == null or military_system.get_enemy(int(info.get("enemy", -1))) == null:
				return false
			for id: Variant in info.get("ids", []):
				if int(military_system.orders.get(int(id), -1)) == int(info.get("enemy", -1)):
					return true
			return false
		_:
			if population_manager == null:
				return false
			for id: Variant in info.get("ids", []):
				var data: VillagerData = population_manager.get_villager_data(int(id))
				if data != null and data.activity == GameEnums.Activity.MOVING and data.current_task != null and not data.current_task.completed and data.current_task.type == GameEnums.TaskType.MOVE and data.current_task.destination.distance_to(entry["at"]) < 160.0:
					return true
			return false


## A marker belongs to the units it was issued to: it is only shown while one of them is selected
## (rally and sail markers, which have no unit list, always show for their short life).
func _marker_visible(entry: Dictionary) -> bool:
	var ids: Array = (entry["info"] as Dictionary).get("ids", [])
	if ids.is_empty() or selection_controller == null:
		return true
	var selected: Array[int] = selection_controller.get_selected_villager_ids()
	for id: Variant in ids:
		if selected.has(int(id)):
			return true
	return false


const DASH_LENGTH: float = 0.7
const DASH_GAP: float = 0.5
const DASH_SPEED: float = 2.2  ## world units per second the dashes travel towards the destination
const DASH_PATHS_MAX: int = 12
var _dash_mesh: ImmediateMesh = null
var _dash_node: MeshInstance3D = null


## Animated dashed lines from each selected unit to the spot it was sent to, hugging the terrain.
## The dashes run towards the destination; a line disappears with its marker when the unit arrives.
func _update_dash_lines() -> void:
	if _dash_node == null:
		_dash_mesh = ImmediateMesh.new()
		_dash_node = MeshInstance3D.new()
		_dash_node.mesh = _dash_mesh
		_dash_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.vertex_color_use_as_albedo = true
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.no_depth_test = true
		_dash_node.material_override = material
		add_child(_dash_node)
	_dash_mesh.clear_surfaces()
	if selection_controller == null or population_manager == null:
		return
	var selected: Array[int] = selection_controller.get_selected_villager_ids()
	if selected.is_empty():
		return
	var seconds: float = float(Time.get_ticks_msec()) / 1000.0
	var open: bool = false
	var drawn: int = 0
	var vertices: int = 0
	for entry: Dictionary in _markers:
		if entry.has("fade") or ["sail", "rally", "invalid"].has(String(entry["kind"])):
			continue
		var colour: Color = entry["colour"]
		var goal: Vector2 = entry["at"]
		for value: Variant in (entry["info"] as Dictionary).get("ids", []):
			var id: int = int(value)
			if not selected.has(id) or drawn >= DASH_PATHS_MAX:
				continue
			var node: Villager = population_manager.get_villager_node(id)
			if node == null:
				continue
			var data: VillagerData = node.data
			# Only units still on the way: arrived or re-ordered units drop out at once.
			if data == null or data.current_task == null or data.current_task.type != GameEnums.TaskType.MOVE or data.current_task.completed:
				continue
			var points: Array[Vector2] = [node.global_position]
			for waypoint: Vector2 in node.remaining_path():
				points.append(waypoint)
			if points[points.size() - 1].distance_to(goal) > 1.0:
				points.append(goal)
			if not open:
				_dash_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
				open = true
			vertices += _dash_polyline(points, colour, seconds)
			drawn += 1
	# Everyday walks (to bed, the fire, a meal, water) of the selected villagers: a softer line.
	for id: int in selected:
		if drawn >= DASH_PATHS_MAX:
			break
		var walker: Villager = population_manager.get_villager_node(id)
		if walker == null or walker.data == null or walker.data.life_state == "":
			continue
		var walk_task: VillagerTask = walker.data.current_task
		if walk_task == null or walk_task.type != GameEnums.TaskType.MOVE or walk_task.completed or walk_task.target_id != DailyLifeSystem.MOVE_MARK:
			continue
		var route: Array[Vector2] = [walker.global_position]
		for waypoint: Vector2 in walker.remaining_path():
			route.append(waypoint)
		if route.size() < 2:
			continue
		if not open:
			_dash_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
			open = true
		vertices += _dash_polyline(route, Color("#e8d27a"), seconds)
		drawn += 1
	if open:
		if vertices == 0:
			# Every dash was in a gap this frame: a surface needs at least one triangle.
			for _corner: int in range(3):
				_dash_mesh.surface_set_color(Color(0, 0, 0, 0))
				_dash_mesh.surface_add_vertex(Vector3.ZERO)
		_dash_mesh.surface_end()


## Returns how many vertices were added (a line that is all gap adds none).
func _dash_polyline(points: Array[Vector2], colour: Color, seconds: float) -> int:
	var added: int = 0
	var travelled: float = 0.0
	var half_width: float = 0.07
	for index: int in range(points.size() - 1):
		var from_point: Vector2 = points[index] * S
		var to_point: Vector2 = points[index + 1] * S
		var length: float = from_point.distance_to(to_point)
		if length < 0.001:
			continue
		var steps: int = maxi(1, int(ceil(length / 0.4)))
		var side: Vector2 = (to_point - from_point).normalized().orthogonal() * half_width
		for step: int in range(steps):
			var start: Vector2 = from_point.lerp(to_point, float(step) / float(steps))
			var finish: Vector2 = from_point.lerp(to_point, float(step + 1) / float(steps))
			var segment_length: float = length / float(steps)
			var phase: float = fposmod(travelled - seconds * DASH_SPEED, DASH_LENGTH + DASH_GAP)
			travelled += segment_length
			if phase > DASH_LENGTH:
				continue
			var a := Vector3(start.x, ground_y(start.x, start.y) + 0.14, start.y)
			var b := Vector3(finish.x, ground_y(finish.x, finish.y) + 0.14, finish.y)
			var offset := Vector3(side.x, 0.0, side.y)
			var fade: float = clampf(1.0 - phase / DASH_LENGTH * 0.45, 0.4, 1.0)
			var tint := Color(colour.r, colour.g, colour.b, fade)
			for vertex: Vector3 in [a - offset, a + offset, b + offset, a - offset, b + offset, b - offset]:
				_dash_mesh.surface_set_color(tint)
				_dash_mesh.surface_add_vertex(vertex)
				added += 1
	return added


## Rings pulse over the destination until everyone sent there has arrived (at most a minute), then fade.
## Patrol routes of the selected soldiers, the waypoints being laid, and a ghost of the formation
## at the cursor while a move / attack-move / patrol order is being aimed.
var selection_controller: SelectionController = null
var _route_mesh: ImmediateMesh = null
var _route_node: MeshInstance3D = null
var _route_ghosts: MultiMeshInstance3D = null
const ROUTE_GHOSTS_MAX: int = 40


func _update_route_overlay() -> void:
	if selection_controller == null or military_system == null or population_manager == null:
		return
	if _route_node == null:
		_route_mesh = ImmediateMesh.new()
		_route_node = MeshInstance3D.new()
		_route_node.mesh = _route_mesh
		_route_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.vertex_color_use_as_albedo = true
		material.no_depth_test = true
		_route_node.material_override = material
		add_child(_route_node)
		var ghost := MultiMesh.new()
		ghost.transform_format = MultiMesh.TRANSFORM_3D
		var disc := CylinderMesh.new()
		disc.top_radius = 0.28
		disc.bottom_radius = 0.28
		disc.height = 0.05
		ghost.mesh = disc
		ghost.instance_count = ROUTE_GHOSTS_MAX
		ghost.visible_instance_count = 0
		_route_ghosts = MultiMeshInstance3D.new()
		_route_ghosts.multimesh = ghost
		_route_ghosts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var ghost_material := StandardMaterial3D.new()
		ghost_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ghost_material.albedo_color = Color(0.5, 0.9, 0.45, 0.55)
		ghost_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_route_ghosts.material_override = ghost_material
		add_child(_route_ghosts)
	_route_mesh.clear_surfaces()
	var drawn: Dictionary = {}
	var selected: Array[int] = selection_controller.get_selected_villager_ids()
	var surface_open: bool = false
	for id: int in selected:
		var group: int = int(military_system.soldier_orders.route_of.get(id, 0))
		if group == 0 or drawn.has(group):
			continue
		drawn[group] = true
		var route: Dictionary = military_system.soldier_orders.routes.get(group, {})
		var points: Array = route.get("points", [])
		if points.size() < 1:
			continue
		if not surface_open:
			_route_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
			surface_open = true
		var colour: Color = Color("#6fd0ff") if String(route.get("kind", "")) == SoldierOrders.PATROL else Color("#ff9a3c")
		var loop: bool = String(route.get("kind", "")) == SoldierOrders.PATROL and points.size() > 2
		for index: int in range(points.size() - (0 if loop else 1)):
			_route_segment(points[index] as Vector2, points[(index + 1) % points.size()] as Vector2, colour)
	var pending: Array[Vector2] = selection_controller.patrol_points
	if not pending.is_empty():
		if not surface_open:
			_route_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
			surface_open = true
		for index: int in range(pending.size() - 1):
			_route_segment(pending[index], pending[index + 1], Color("#9be36f"))
	if surface_open:
		_route_mesh.surface_end()
	var multi: MultiMesh = _route_ghosts.multimesh
	multi.visible_instance_count = 0
	var tool: int = selection_controller.tool
	if tool != GameEnums.Tool.MOVE and tool != GameEnums.Tool.ATTACK_MOVE and tool != GameEnums.Tool.PATROL:
		return
	var viewport: Viewport = get_viewport()
	if selected.is_empty() or viewport == null or viewport.gui_get_hovered_control() != null:
		return
	var aim: Vector2 = ground_point(viewport.get_mouse_position())
	var centre: Vector2 = military_system.centre_of_ids(selected)
	var places: Array[Vector2] = Formation.offsets(population_manager.formation, mini(selected.size(), ROUTE_GHOSTS_MAX), aim - centre, population_manager.world_manager.grid.cell_size * 0.8)
	multi.visible_instance_count = places.size()
	for index: int in range(places.size()):
		var spot: Vector2 = aim + places[index]
		multi.set_instance_transform(index, Transform3D(Basis.IDENTITY, Vector3(spot.x * S, ground_y(spot.x * S, spot.y * S) + 0.12, spot.y * S)))


## Circles of the marked work areas, shown while the window is open or the area tool is active.
var work_area_system: WorkAreaSystem = null
var daily_life: DailyLifeSystem = null
var _fire_pit_view: Node3D = null
var _door_hooked: bool = false
var _fire_sound_at: float = 0.0
var _inspect_id: int = -1  ## house shown cut-away, or -1
var _inspect_applied: int = -1
var _inspect_node: Node3D = null


func _on_door_used(building_id: int, _entering: bool) -> void:
	var entry: Dictionary = _building_nodes.get(building_id, {}) as Dictionary
	if entry.is_empty():
		return
	entry["door_until"] = _time + 1.8
	if sfx != null:
		var at: Vector3 = entry["position"] as Vector3
		sfx.play("door", sfx.distance_db(Vector2(at.x, at.z) / S) - 6.0)


## Bounds of a model in its holder's space.
func _model_bounds(node: Node3D) -> AABB:
	var box := AABB()
	var first: bool = true
	var stack: Array = [[node, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var current: Node = item[0]
		var xf: Transform3D = item[1]
		if current is Node3D:
			xf = xf * (current as Node3D).transform
		if current is MeshInstance3D and (current as MeshInstance3D).mesh != null and current.name != "Flag" and current.name != "Smoke":
			var part: AABB = xf * (current as MeshInstance3D).mesh.get_aabb()
			box = part if first else box.merge(part)
			first = false
		for child: Node in current.get_children():
			stack.append([child, xf])
	return box


## A hinged door on the south face (the side villagers walk to): frame, dark doorway, swinging leaf.
func _make_door(model: Node3D) -> Dictionary:
	var bounds: AABB = _model_bounds(model)
	var door := Node3D.new()
	door.name = "Door"
	door.position = Vector3(bounds.position.x + bounds.size.x * 0.5, 0.0, bounds.end.z - 0.5)
	var dark := MeshInstance3D.new()
	var dark_mesh := BoxMesh.new()
	dark_mesh.size = Vector3(0.62, 1.15, 0.04)
	dark.mesh = dark_mesh
	dark.position = Vector3(0, 0.575, 0)
	var dark_material := StandardMaterial3D.new()
	dark_material.albedo_color = Color("#1c1510")
	dark.material_override = dark_material
	door.add_child(dark)
	var pivot := Node3D.new()
	pivot.name = "Pivot"
	pivot.position = Vector3(-0.29, 0, 0.03)
	var leaf := MeshInstance3D.new()
	var leaf_mesh := BoxMesh.new()
	leaf_mesh.size = Vector3(0.58, 1.12, 0.06)
	leaf.mesh = leaf_mesh
	leaf.position = Vector3(0.29, 0.56, 0)
	var leaf_material := StandardMaterial3D.new()
	leaf_material.albedo_color = Color("#5a3a20")
	leaf.material_override = leaf_material
	pivot.add_child(leaf)
	var handle := MeshInstance3D.new()
	var handle_mesh := SphereMesh.new()
	handle_mesh.radius = 0.04
	handle_mesh.height = 0.08
	handle.mesh = handle_mesh
	handle.position = Vector3(0.5, 0.55, 0.05)
	var handle_material := StandardMaterial3D.new()
	handle_material.albedo_color = Color("#d4b25a")
	handle.material_override = handle_material
	pivot.add_child(handle)
	door.add_child(pivot)
	return {"node": door, "pivot": pivot}


func _animate_door(entry: Dictionary, delta: float) -> void:
	var pivot: Node3D = entry.get("door_pivot", null) as Node3D
	if pivot == null:
		return
	var target: float = 1.0 if _time < float(entry.get("door_until", 0.0)) else 0.0
	var now: float = move_toward(float(entry.get("door_open", 0.0)), target, delta / 0.35)
	entry["door_open"] = now
	pivot.rotation.y = -smoothstep(0.0, 1.0, now) * 1.55


## Damaged buildings show it: below 60% health a building puffs dust from the roof now and then,
## below 30% it also throws sparks. Only buildings near the camera are looked at.
var _damage_timer: float = 0.0
const DAMAGE_PERIOD: float = 0.9
const DAMAGE_VIEW_RANGE: float = 110.0


func _update_damage_effects(delta: float) -> void:
	_damage_timer += delta
	if _damage_timer < DAMAGE_PERIOD or building_manager == null or _effects == null:
		return
	_damage_timer = 0.0
	var centre := Vector3(_view_center.x * S, 0.0, _view_center.y * S)
	for id: Variant in _building_nodes.keys():
		var entry: Dictionary = _building_nodes[id]
		var instance: BuildingInstance = building_manager.get_instance(int(id))
		if instance == null or not instance.is_complete() or not entry.has("root"):
			continue
		var holder: Node3D = entry["root"] as Node3D
		if holder.position.distance_to(centre) > DAMAGE_VIEW_RANGE:
			continue
		var ratio: float = instance.health / maxf(1.0, building_manager.max_health_of(instance.definition_id))
		# Scorch and grime in the shader grow as health falls under 60% (and clear again after repair).
		var worn: float = snappedf(clampf((0.6 - ratio) / 0.6, 0.0, 1.0), 0.05)
		if not is_equal_approx(worn, float(entry.get("worn", 0.0))):
			entry["worn"] = worn
			Models3D.set_damage(entry["model"] as Node3D, worn)
		# Real roof damage once a building is badly hurt: a charred hole, snapped rafters, a fallen corner.
		var severity: float = snappedf(clampf((0.5 - ratio) / 0.5, 0.0, 1.0), 0.25)
		if not is_equal_approx(severity, float(entry.get("roof_damage", 0.0))):
			entry["roof_damage"] = severity
			var old_damage: Node = holder.get_node_or_null("RoofDamage")
			if old_damage != null:
				old_damage.queue_free()
			if severity > 0.0:
				if not entry.has("top"):
					entry["top"] = _model_top(entry["model"] as Node3D)
				var cells_here: Vector2i = building_manager.get_definition(instance.definition_id).footprint
				holder.add_child(Models3D.damage_geometry(cells_here, float(entry["top"]), severity, int(id)))
		if ratio >= 0.6 or ratio <= 0.0:
			continue
		if not entry.has("top"):
			entry["top"] = _model_top(entry["model"] as Node3D)
		var roof: Vector3 = holder.position + Vector3(randf_range(-0.8, 0.8), float(entry["top"]) * 0.9, randf_range(-0.8, 0.8))
		if randf() < (0.45 if ratio >= 0.3 else 0.8):
			_effects.burst("dust", roof, 0.6 if ratio >= 0.3 else 0.9)
		if ratio < 0.3 and randf() < 0.5:
			_effects.burst("spark", roof, 0.8)


## Cut a house open so the inside shows (roof and upper walls hidden, beds and table in view).
func inspect_interior(building_id: int) -> void:
	_inspect_id = building_id


func inspected_interior() -> int:
	return _inspect_id


func _update_interior() -> void:
	if _inspect_applied == _inspect_id:
		_spin_interior()
		_update_garrison_figures()
		return
	var old: Dictionary = _building_nodes.get(_inspect_applied, {}) as Dictionary
	if not old.is_empty():
		_set_build_cut(old["model"] as Node3D, 100000.0)
	if _inspect_node != null:
		_inspect_node.queue_free()
		_inspect_node = null
	_garrison_figures.clear()
	_garrison_shown = []
	_inspect_applied = _inspect_id
	var entry: Dictionary = _building_nodes.get(_inspect_id, {}) as Dictionary
	if entry.is_empty() or not bool(entry["complete"]):
		_inspect_id = -1
		_inspect_applied = -1
		return
	var holder: Node3D = entry["root"] as Node3D
	var top: float = _model_top(entry["model"] as Node3D)
	_set_build_cut(entry["model"] as Node3D, holder.position.y + clampf(top * 0.3, 0.7, 1.0))
	var open_instance: BuildingInstance = building_manager.get_instance(_inspect_id) if building_manager != null else null
	var open_definition: BuildingDefinition = building_manager.get_definition(open_instance.definition_id) if open_instance != null else null
	if open_instance != null and open_definition != null:
		_inspect_node = BuildingInteriors.build(open_instance.definition_id, open_instance.get_footprint(open_definition))
	else:
		_inspect_node = Models3D.house_interior()
	holder.add_child(_inspect_node)


## Soldiers and villagers sheltering in a building are hidden in the world; in the open cut-away they stand
## inside, so a garrisoned tower shows its crew.
func _update_garrison_figures() -> void:
	if _inspect_node == null or garrison_system == null or not _inspect_node.has_meta("size"):
		return
	var residents: Array = (garrison_system.garrisons.get(_inspect_id, []) as Array).duplicate()
	if residents == _garrison_shown:
		return
	_garrison_shown = residents
	for figure: Node3D in _garrison_figures:
		if is_instance_valid(figure):
			figure.queue_free()
	_garrison_figures.clear()
	var size: Vector2 = _inspect_node.get_meta("size") as Vector2
	for index: int in range(mini(residents.size(), GARRISON_FIGURES_MAX)):
		var data: VillagerData = population_manager.villagers.get(int(residents[index]), null) as VillagerData if population_manager != null else null
		var profession: String = data.profession_id if data != null and data.profession_id != "" else "soldier"
		var rig: Dictionary = Models3D.build_person(profession, int(residents[index]))
		var figure: Node3D = rig["root"] as Node3D
		Models3D.dye_cloth(figure, Models3D.clothing_color(player_color, int(residents[index])))
		Models3D.add_civ_outfit(rig, player_civ, int(residents[index]), false)
		var spot: Dictionary = BuildingInteriors.garrison_spot(index, size)
		figure.position = spot["position"] as Vector3
		figure.rotation.y = float(spot["yaw"])
		_inspect_node.add_child(figure)
		_garrison_figures.append(figure)


## Millstones and gear wheels in an open building turn: the interior shows work in progress.
func _spin_interior() -> void:
	if _inspect_node == null:
		return
	for child: Node in _inspect_node.get_children():
		if child is Node3D and child.has_meta("spin_speed"):
			var angle: float = _time * float(child.get_meta("spin_speed"))
			if String(child.get_meta("spin_axis", "y")) == "y":
				(child as Node3D).rotation.y = angle
			else:
				(child as Node3D).rotation.z = angle


## Where a sleeper lies in the cut-away house (world pixels), or INF when no house is open.
func _bed_spot(building_id: int, villager_id: int) -> Vector2:
	var entry: Dictionary = _building_nodes.get(building_id, {}) as Dictionary
	if entry.is_empty() or daily_life == null:
		return Vector2(INF, INF)
	var index: int = maxi(0, daily_life.occupants_of(building_id).find(villager_id)) % 4
	var at: Vector3 = (entry["position"] as Vector3) + Vector3(-1.2 + float(index) * 0.8, 0.0, 0.5)
	return Vector2(at.x, at.z) / S


## The settlement fire: stone ring, logs, flickering flame and light (stronger at night), a thread of smoke.
func _update_fire_pit() -> void:
	if daily_life != null and not _door_hooked:
		_door_hooked = true
		daily_life.door_used.connect(_on_door_used)
	if daily_life == null or not daily_life.has_fire_pit() or _building_root == null:
		if _fire_pit_view != null:
			_fire_pit_view.visible = false
		return
	if _fire_pit_view == null:
		_fire_pit_view = Models3D.fire_pit()
		_building_root.add_child(_fire_pit_view)
	var at: Vector2 = daily_life.fire_pit_position
	_fire_pit_view.position = Vector3(at.x * S, ground_y(at.x * S, at.y * S), at.y * S)
	_fire_pit_view.visible = true
	var night: float = 1.0 if daily_life.is_night() else 0.35
	Models3D.animate_fire_pit(_fire_pit_view, _time, night)
	if sfx != null and _time >= _fire_sound_at:
		_fire_sound_at = _time + randf_range(3.5, 7.0)
		sfx.play("crackle", sfx.distance_db(at) - 14.0)
var area_localization: LocalizationRepository = null
var _area_banners: Dictionary = {}  ## area id -> Label3D shown at the circle's centre
var _area_mesh: ImmediateMesh = null
var _area_node: MeshInstance3D = null
const AREA_SEGMENTS: int = 48
const AREA_MARKS_MAX: int = 400
var _area_marks: MultiMeshInstance3D = null
var _area_mark_clock: float = 0.0


func _update_area_rings() -> void:
	if work_area_system == null:
		return
	var aiming: bool = selection_controller != null and selection_controller.tool == GameEnums.Tool.AREA
	var show: bool = not work_area_system.areas.is_empty() or aiming  # marked areas stay visible on the map
	if _area_node == null:
		if not show:
			return
		_area_mesh = ImmediateMesh.new()
		_area_node = MeshInstance3D.new()
		_area_node.mesh = _area_mesh
		_area_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.vertex_color_use_as_albedo = true
		material.no_depth_test = true
		_area_node.material_override = material
		add_child(_area_node)
	_area_mesh.clear_surfaces()
	_area_node.visible = show
	if _area_marks != null:
		_area_marks.visible = show
	if not show:
		for banner: Label3D in _area_banners.values():
			banner.visible = false
		return
	_area_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	var seconds: float = float(Time.get_ticks_msec()) / 1000.0
	var live_ids: Dictionary = {}
	for area: Dictionary in work_area_system.areas:
		var colour: Color = Color(String(WorkAreaSystem.KINDS[area["kind"]]["colour"]))
		var enabled: bool = bool(area["enabled"])
		if not enabled:
			colour = colour.darkened(0.55)
		var centre: Vector2 = area["center"]
		var radius: float = work_area_system.radius_world(area)
		# The circle breathes, and a second ring ripples outwards, so marked areas read at a glance.
		var breathe: float = 1.0 + 0.025 * sin(seconds * 2.4 + float(area["id"]))
		var ripple: float = fposmod(seconds * 0.35 + float(area["id"]) * 0.21, 1.0)
		var bright: Color = colour.lightened(0.25 * (0.5 + 0.5 * sin(seconds * 3.0))) if enabled else colour
		for ring: int in range(2):
			var ring_radius: float = radius * breathe if ring == 0 else radius * (0.55 + 0.45 * ripple)
			var ring_colour: Color = bright if ring == 0 else Color(colour.r, colour.g, colour.b, 1.0 - ripple)
			if ring == 1:
				ring_colour = colour.lerp(Color(0, 0, 0), ripple * 0.8)
			for index: int in range(AREA_SEGMENTS):
				var first: float = TAU * float(index) / float(AREA_SEGMENTS)
				var second: float = TAU * float(index + 1) / float(AREA_SEGMENTS)
				var a: Vector2 = centre + Vector2(cos(first), sin(first)) * ring_radius
				var b: Vector2 = centre + Vector2(cos(second), sin(second)) * ring_radius
				_area_mesh.surface_set_color(ring_colour)
				_area_mesh.surface_add_vertex(Vector3(a.x * S, ground_y(a.x * S, a.y * S) + 0.25, a.y * S))
				_area_mesh.surface_set_color(ring_colour)
				_area_mesh.surface_add_vertex(Vector3(b.x * S, ground_y(b.x * S, b.y * S) + 0.25, b.y * S))
		if int(area["id"]) == work_area_system.selected_id:
			_draw_area_handles(centre, radius, colour if work_area_system.drag_valid else Color(1.0, 0.25, 0.2), seconds)
		_update_area_banner(area, centre, colour, seconds)
		live_ids[int(area["id"])] = true
	for stale: int in _area_banners.keys():
		if not live_ids.has(stale):
			(_area_banners[stale] as Label3D).queue_free()
			_area_banners.erase(stale)
	if aiming and get_viewport().gui_get_hovered_control() == null:
		var aim: Vector2 = ground_point(get_viewport().get_mouse_position())
		var aim_radius: float = work_area_system.pending_radius
		var aim_colour := Color.WHITE
		if work_area_system.moving_id >= 0:
			var moved: Dictionary = work_area_system.get_area(work_area_system.moving_id)
			if not moved.is_empty():
				aim_radius = float(moved["radius"])
				aim_colour = Color(String(WorkAreaSystem.KINDS[moved["kind"]]["colour"]))
		elif work_area_system.pending_kind != "":
			aim_colour = Color(String(WorkAreaSystem.KINDS[work_area_system.pending_kind]["colour"]))
		for index: int in range(AREA_SEGMENTS):
			var first_angle: float = TAU * float(index) / float(AREA_SEGMENTS)
			var second_angle: float = TAU * float(index + 1) / float(AREA_SEGMENTS)
			var from_point: Vector2 = aim + Vector2(cos(first_angle), sin(first_angle)) * aim_radius * grid.cell_size
			var to_point: Vector2 = aim + Vector2(cos(second_angle), sin(second_angle)) * aim_radius * grid.cell_size
			_area_mesh.surface_set_color(aim_colour)
			_area_mesh.surface_add_vertex(Vector3(from_point.x * S, ground_y(from_point.x * S, from_point.y * S) + 0.3, from_point.y * S))
			_area_mesh.surface_set_color(aim_colour)
			_area_mesh.surface_add_vertex(Vector3(to_point.x * S, ground_y(to_point.x * S, to_point.y * S) + 0.3, to_point.y * S))
	_area_mesh.surface_end()
	_highlight_area_resources()


## A floating title at the middle of a marked area: kind, number and how many villagers work it.
func _update_area_banner(area: Dictionary, centre: Vector2, colour: Color, seconds: float) -> void:
	var area_id: int = int(area["id"])
	var label: Label3D = _area_banners.get(area_id) as Label3D
	if label == null:
		label = Label3D.new()
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.fixed_size = false
		label.font_size = 48
		label.pixel_size = 0.014
		label.outline_size = 14
		label.outline_modulate = Color(0.05, 0.04, 0.03, 0.95)
		add_child(label)
		_area_banners[area_id] = label
	var kind: String = String(area["kind"])
	var fallback: String = String(WorkAreaSystem.KINDS[kind]["name"])
	var title: String = area_localization.translate("hud.areas.kind." + kind, fallback) if area_localization != null else fallback
	var workers: int = work_area_system.workers_in(area).size()
	label.text = "%s #%d\n%d/%d" % [title, area_id, workers, int(area["max_workers"])]
	if area_id == work_area_system.selected_id:
		label.text += "\n" + (area_localization.translate("hud.areas.radius", "Radius") if area_localization != null else "Radius") + " %.1f" % float(area["radius"])
		var names: PackedStringArray = PackedStringArray()
		for worker_id: int in work_area_system.workers_in(area):
			var worker: VillagerData = population_manager.get_villager_data(worker_id) if population_manager != null else null
			if worker != null and names.size() < 4:
				names.append(worker.villager_name)
		if not names.is_empty():
			label.text += "\n" + ", ".join(names)
	var status: String = work_area_system.status_of(area)
	if status != "" and status != "off":
		label.text += "\n" + (area_localization.translate("hud.areas.status." + status, status) if area_localization != null else status)
	label.modulate = colour.lightened(0.45) if bool(area["enabled"]) else Color(0.7, 0.7, 0.7)
	label.visible = true
	var bob: float = 0.12 * sin(seconds * 2.0 + float(area_id))
	label.position = Vector3(centre.x * S, ground_y(centre.x * S, centre.y * S) + 2.6 + bob, centre.y * S)


## The selected work area: a bold rim and eight handles to grab (drag the rim to resize, the middle to move).
func _draw_area_handles(centre: Vector2, radius: float, colour: Color, seconds: float) -> void:
	var rim: Color = colour.lightened(0.5)
	for index: int in range(AREA_SEGMENTS):
		var first: float = TAU * float(index) / float(AREA_SEGMENTS)
		var second: float = TAU * float(index + 1) / float(AREA_SEGMENTS)
		for grow: float in [0.985, 1.015]:
			var a: Vector2 = centre + Vector2(cos(first), sin(first)) * radius * grow
			var b: Vector2 = centre + Vector2(cos(second), sin(second)) * radius * grow
			_area_mesh.surface_set_color(rim)
			_area_mesh.surface_add_vertex(Vector3(a.x * S, ground_y(a.x * S, a.y * S) + 0.3, a.y * S))
			_area_mesh.surface_set_color(rim)
			_area_mesh.surface_add_vertex(Vector3(b.x * S, ground_y(b.x * S, b.y * S) + 0.3, b.y * S))
	var pulse: float = 0.5 + 0.5 * sin(seconds * 5.0)
	for handle: int in range(8):
		var angle: float = TAU * float(handle) / 8.0
		var at: Vector2 = centre + Vector2(cos(angle), sin(angle)) * radius
		var size: float = (4.0 + 1.5 * pulse) * (radius / maxf(radius, 1.0)) + 3.0
		var corners: Array[Vector2] = [at + Vector2(-size, -size), at + Vector2(size, -size), at + Vector2(size, size), at + Vector2(-size, size)]
		for corner: int in range(4):
			var p0: Vector2 = corners[corner]
			var p1: Vector2 = corners[(corner + 1) % 4]
			_area_mesh.surface_set_color(Color.WHITE)
			_area_mesh.surface_add_vertex(Vector3(p0.x * S, ground_y(p0.x * S, p0.y * S) + 0.35, p0.y * S))
			_area_mesh.surface_set_color(Color.WHITE)
			_area_mesh.surface_add_vertex(Vector3(p1.x * S, ground_y(p1.x * S, p1.y * S) + 0.35, p1.y * S))


## Marks the trees and rock/ore deposits that lie inside enabled work areas (refreshed twice a second).
func _highlight_area_resources() -> void:
	if _area_marks == null:
		var disc := CylinderMesh.new()
		disc.top_radius = 0.5
		disc.bottom_radius = 0.5
		disc.height = 0.05
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = disc
		multi.instance_count = AREA_MARKS_MAX
		multi.visible_instance_count = 0
		_area_marks = MultiMeshInstance3D.new()
		_area_marks.multimesh = multi
		_area_marks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = Color(1.0, 0.95, 0.4, 0.8)
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.no_depth_test = true
		_area_marks.material_override = material
		add_child(_area_marks)
	_area_marks.visible = true
	_area_mark_clock += get_process_delta_time()
	if _area_mark_clock < 0.5 or world_manager == null:
		return
	_area_mark_clock = 0.0
	var multi_mesh: MultiMesh = _area_marks.multimesh
	var count: int = 0
	for area: Dictionary in work_area_system.areas:
		if not bool(area["enabled"]):
			continue
		var kind: String = String(area["kind"])
		var wanted: String = String(WorkAreaSystem.KINDS[kind]["output"])
		var centre_cell: Vector2i = grid.world_to_cell(area["center"] as Vector2)
		var reach: int = int(ceil(float(area["radius"])))
		for y: int in range(centre_cell.y - reach, centre_cell.y + reach + 1):
			for x: int in range(centre_cell.x - reach, centre_cell.x + reach + 1):
				var cell := Vector2i(x, y)
				if count >= AREA_MARKS_MAX or not grid.is_inside(cell):
					continue
				var hit: bool = false
				if kind == "forest":
					var tree: ResourceNode = world_manager.get_tree_node(cell)
					hit = tree != null and tree.amount > 0 and not tree.sapling
				elif wanted == "stone" or wanted == "iron" or wanted == "gold":
					var rock: ResourceNode = world_manager.get_stone_node(cell)
					hit = rock != null and rock.amount > 0 and rock.resource_id == wanted
				if not hit:
					continue
				var spot: Vector2 = grid.cell_to_world(cell)
				if not work_area_system.contains(area, spot):
					continue
				multi_mesh.set_instance_transform(count, Transform3D(Basis.IDENTITY, Vector3(spot.x * S, ground_y(spot.x * S, spot.y * S) + 0.15, spot.y * S)))
				count += 1
	multi_mesh.visible_instance_count = count


## Player banners follow BannerSystem: rebuilt when the system changes or the civilisation colour
## does; banners on a building ride on its roof (re-placed every second so upgrades keep them on top).
var banner_system: BannerSystem = null
var banner_design_preview: Dictionary = {}
var banner_preview_rotation: float = 0.0
var _banner_root: Node3D = null
var _banner_nodes: Dictionary = {}
var _banner_version: int = -1
var _banner_colour: int = -1
var _banner_clock: float = 0.0
var _banner_ghost: Node3D = null
var _banner_ghost_key: String = ""


func _civ_colour() -> Color:
	return Color(String(Models3D.PLAYER_COLORS[clampi(player_color, 0, Models3D.PLAYER_COLORS.size() - 1)]["color"]))


func _sync_banners() -> void:
	if banner_system == null:
		return
	if _banner_root == null:
		_banner_root = Node3D.new()
		_banner_root.name = "Banners"
		add_child(_banner_root)
	_banner_clock += get_process_delta_time()
	var rebuild: bool = _banner_version != banner_system.version or _banner_colour != player_color
	if rebuild:
		_banner_version = banner_system.version
		_banner_colour = player_color
		for node: Variant in _banner_nodes.values():
			(node as Node3D).queue_free()
		_banner_nodes.clear()
		for banner: Dictionary in banner_system.banners:
			var node: Node3D = BannerModel.build(banner["design"] as Dictionary, _civ_colour())
			_banner_root.add_child(node)
			_banner_nodes[int(banner["id"])] = node
	if rebuild or _banner_clock >= 1.0:
		_banner_clock = 0.0
		for banner: Dictionary in banner_system.banners:
			var node: Node3D = _banner_nodes.get(int(banner["id"]), null) as Node3D
			if node == null:
				continue
			var at: Vector2 = banner["pos"]
			var lift: float = 0.0
			var socket: int = int(banner["socket"])
			if socket >= 0 and _building_nodes.has(socket):
				lift = _model_top((_building_nodes[socket] as Dictionary)["model"] as Node3D) * 0.98
			node.position = Vector3(at.x * S, ground_y(at.x * S, at.y * S) + lift, at.y * S)
			node.rotation.y = float(banner["rot"])
	_update_banner_ghost()


func _update_banner_ghost() -> void:
	var placing: bool = selection_controller != null and selection_controller.tool == GameEnums.Tool.BANNER
	if not placing:
		if _banner_ghost != null:
			_banner_ghost.visible = false
		return
	var key: String = "%s:%d" % [str(banner_design_preview), player_color]
	if _banner_ghost == null or key != _banner_ghost_key:
		if _banner_ghost != null:
			_banner_ghost.queue_free()
		_banner_ghost = BannerModel.build(banner_design_preview if not banner_design_preview.is_empty() else BannerSystem.default_design(), _civ_colour())
		_banner_ghost_key = key
		add_child(_banner_ghost)
	var viewport: Viewport = get_viewport()
	if viewport == null or viewport.gui_get_hovered_control() != null:
		_banner_ghost.visible = false
		return
	var aim: Vector2 = ground_point(viewport.get_mouse_position())
	var socket: int = banner_system.socket_near(aim)
	var lift: float = 0.0
	if socket >= 0:
		aim = banner_system.centre_of_socket(socket)
		if _building_nodes.has(socket):
			lift = _model_top((_building_nodes[socket] as Dictionary)["model"] as Node3D) * 0.98
	_banner_ghost.visible = true
	_banner_ghost.position = Vector3(aim.x * S, ground_y(aim.x * S, aim.y * S) + lift, aim.y * S)
	_banner_ghost.rotation.y = banner_preview_rotation


func _route_segment(from: Vector2, to: Vector2, colour: Color) -> void:
	_route_mesh.surface_set_color(colour)
	_route_mesh.surface_add_vertex(Vector3(from.x * S, ground_y(from.x * S, from.y * S) + 0.2, from.y * S))
	_route_mesh.surface_set_color(colour)
	_route_mesh.surface_add_vertex(Vector3(to.x * S, ground_y(to.x * S, to.y * S) + 0.2, to.y * S))


func _update_markers(delta: float) -> void:
	_update_dash_lines()
	for entry: Dictionary in _markers.duplicate():
		entry["t"] = float(entry["t"]) + delta
		var node: Node3D = entry["node"]
		var age: float = float(entry["t"])
		var wanted: bool = age < MARKER_MIN_SECONDS or (age < MARKER_MAX_SECONDS and _marker_wanted(entry))
		if not wanted and not entry.has("fade"):
			entry["fade"] = 0.0
		var alpha: float = 1.0
		if entry.has("fade"):
			entry["fade"] = float(entry["fade"]) + delta
			alpha = 1.0 - float(entry["fade"]) / MARKER_FADE_SECONDS
			if alpha <= 0.0:
				node.queue_free()
				_markers.erase(entry)
				continue
		var pulse: float = fmod(age, MARKER_PULSE) / MARKER_PULSE
		node.visible = _marker_visible(entry)
		node.scale = Vector3.ONE * lerpf(1.9, 0.8, 1.0 - pow(1.0 - pulse, 2.0))
		var faded: Color = entry["colour"]
		faded.a = alpha * (0.45 + 0.55 * (1.0 - pulse))
		(entry["material"] as StandardMaterial3D).albedo_color = faded


## Research finished: a shower of light over the Technology Center (or the town centre).
func on_research_completed(_tech_id: Variant) -> void:
	if _effects == null:
		return
	var spot := Vector3(_view_center.x * S, 2.0, _view_center.y * S)
	if building_manager != null:
		for instance: BuildingInstance in building_manager.get_all():
			if instance.definition_id == "tech_center" and _building_nodes.has(instance.id):
				spot = ((_building_nodes[instance.id] as Dictionary)["root"] as Node3D).global_position + Vector3(0, 3.0, 0)
				break
	_effects.burst("sparkle", spot, 1.6)
	_effects.burst("sparkle", spot + Vector3(0, 1.0, 0), 1.0)


## How far a ship leans under the wind: sailing ships heel more, and more with the side wind.
func ship_heel(yaw: float, kind: String) -> float:
	var sail_factor: float = 0.4 if kind == ShipSystem.FISHING_BOAT else 1.0
	var across: float = cos(_wind_angle) * cos(yaw) - sin(_wind_angle) * sin(yaw)
	return clampf(across * _wind_smooth * 0.12 * sail_factor, -0.25, 0.25)


## Ships moored at docks. Fishing boats put out to sea while their dock has a crew;
## trade cogs vanish over the horizon on a voyage.
var mode_system: ModeSystem = null
var _hill_marker: Node3D = null


## King of the Hill: a tall banner and a ring the size of the zone mark the hill.
func _sync_hill() -> void:
	var active: bool = mode_system != null and is_finite(mode_system.hill.x)
	if not active:
		if _hill_marker != null:
			_hill_marker.queue_free()
			_hill_marker = null
		return
	if _hill_marker == null:
		_hill_marker = Node3D.new()
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = ModeSystem.HILL_RADIUS * S - 0.15
		torus.outer_radius = ModeSystem.HILL_RADIUS * S
		ring.mesh = torus
		var material := StandardMaterial3D.new()
		material.albedo_color = Color("#ffd24a")
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.no_depth_test = true  # stays visible over hills and fog
		ring.material_override = material
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.position.y = 0.2
		_hill_marker.add_child(ring)
		var pole_st: SurfaceTool = LowPoly.begin()
		LowPoly.box(pole_st, Vector3(0, 3.5, 0), Vector3(0.12, 7.0, 0.12), Color("#3a2a1a"))
		_hill_marker.add_child(Models3D.mesh_instance(LowPoly.finish(pole_st)))
		_hill_marker.add_child(Models3D.make_flag(Vector3(0.0, 6.6, 0.06), 2.2, 1.4, Color("#e0b030")))
		add_child(_hill_marker)
	_hill_marker.position = Vector3(mode_system.hill.x * S, 0.0, mode_system.hill.y * S)


func _sync_ships(delta: float) -> void:
	_sync_hill()
	if ship_system == null:
		return
	var seen: Dictionary = {}
	if _ship_ring == null:
		_ship_ring = MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 2.0
		torus.outer_radius = 2.2
		_ship_ring.mesh = torus
		var ring_material := StandardMaterial3D.new()
		ring_material.albedo_color = Color("#ffe27a")
		ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ship_ring.material_override = ring_material
		_ship_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_ship_ring)
	for pooled: Variant in _ship_rings.values():
		(pooled as MeshInstance3D).visible = false
	_ship_ring.visible = false
	for dock_key: Variant in ship_system.ships.keys():
		var dock_id: int = int(dock_key)
		var route: Dictionary = ship_system.route_for(dock_id)
		if route.is_empty() or (route["berth"] as Array).is_empty():
			continue
		var working: bool = workplace_system != null and workplace_system.is_working(dock_id)
		var list: Array = ship_system.ships_at(dock_id)
		for index: int in range(list.size()):
			var ship: Dictionary = list[index]
			var key: String = "%d:%d" % [dock_id, index]
			seen[key] = true
			var berths: Array = route["berth"]
			var berth: Vector2 = berths[mini(index, berths.size() - 1)]
			var kind: String = String(ship["kind"])
			var away: bool = kind == ShipSystem.TRADE_COG and int(ship["away"]) > 0
			var goal: Vector2 = berth
			if kind == ShipSystem.FISHING_BOAT and working:
				goal = (route["sea"] as Vector2) + Vector2(route["dir"]).orthogonal() * float(index - 1) * 20.0
			elif away:
				goal = berth + Vector2(route["dir"]) * 900.0
			var entry: Dictionary = _ships.get(key, {})
			if entry.is_empty() or String(entry["kind"]) != kind:
				if not entry.is_empty():
					(entry["node"] as Node3D).queue_free()
				var spec: Dictionary = ShipSystem.TYPES[kind]
				var model: Node3D = Models3D.prop_fit(String(spec["model"]), float(spec["length"]))
				if model == null:
					model = Node3D.new()
				var holder := Node3D.new()
				holder.add_child(model)
				add_child(holder)
				entry = {"node": holder, "kind": kind, "pos": berth, "yaw": atan2(float(route["dir"].y), float(route["dir"].x))}
				_ships[key] = entry
			var commanded: bool = bool(ship.get("ordered", false))
			if commanded:
				goal = ship["goal"] if ship.has("goal") else ship["pos"]
				var legs: Array = ship.get("route", [])
				if not legs.is_empty():
					goal = legs[0]
				entry["pos"] = ship["pos"]
			var position: Vector2 = entry["pos"]
			var to_goal: Vector2 = goal - position
			var node: Node3D = entry["node"]
			if to_goal.length() > 4.0:
				if not commanded:
					position += to_goal.normalized() * minf(to_goal.length(), 70.0 * delta)
					entry["pos"] = position
				entry["yaw"] = lerp_angle(float(entry["yaw"]), atan2(to_goal.x, to_goal.y), clampf(delta * 3.0, 0.0, 1.0))
			if to_goal.length() > 4.0 and node.visible and _effects != null:
				_wake_timer -= delta
				if _wake_timer <= 0.0:
					_wake_timer = 0.35
					var behind: Vector3 = -Vector3(sin(float(entry["yaw"])), 0.0, cos(float(entry["yaw"])))
					_effects.burst("foam", node.position + behind * 1.6 + Vector3(0, 0.1, 0), 0.8)
					if sfx != null and randf() < 0.08:
						sfx.play("creak", sfx.distance_db(position) - 8.0)
			ship_system.seen_positions[key] = position
			node.visible = not (away and to_goal.length() < 6.0) and position.distance_to(berth) < 800.0
			if ship_system.is_selected(dock_id, index):
				var ring: MeshInstance3D = _ship_ring_for(key)
				ring.visible = true
				ring.position = Vector3(position.x * S, 0.15, position.y * S)
			node.position = Vector3(position.x * S, -0.1 + sin(_time * 1.6 + float(index)) * 0.04, position.y * S)
			node.rotation = Vector3(sin(_time * 1.3 + float(index) * 2.0) * 0.03 * (0.5 + _wind_smooth), float(entry["yaw"]), ship_heel(float(entry["yaw"]), kind))
	for pirate: Dictionary in ship_system.pirates:
		var pkey: String = "pirate:%d" % int(pirate["id"])
		seen[pkey] = true
		var pentry: Dictionary = _ships.get(pkey, {})
		if pentry.is_empty():
			var pmodel: Node3D = Models3D.prop_fit("Viking_boat", 4.0)
			if pmodel == null:
				pmodel = Node3D.new()
			var pholder := Node3D.new()
			pholder.add_child(pmodel)
			if pirate.has("kind"):
				Models3D.dress_raider_ship(pholder, String(pirate["kind"]))
				pholder.scale = Vector3.ONE * float((NavalAi.KINDS[String(pirate["kind"])] as Dictionary)["scale"])
			# A tall black pennant with a red band marks it as a raider.
			var flag_st: SurfaceTool = LowPoly.begin()
			LowPoly.box(flag_st, Vector3(0, 3.0, 0), Vector3(0.08, 3.4, 0.08), Color("#2a1c12"))
			pholder.add_child(Models3D.mesh_instance(LowPoly.finish(flag_st)))
			var pennant: MeshInstance3D = Models3D.make_flag(Vector3(0.0, 4.4, 0.04), 0.95, 0.7, Color("#1b1b1b"))
			pennant.rotation.y = -PI * 0.5
			pholder.add_child(pennant)
			add_child(pholder)
			pentry = {"node": pholder, "kind": "pirate", "pos": pirate["pos"], "yaw": 0.0, "last": pirate["pos"]}
			_ships[pkey] = pentry
		var pnode: Node3D = pentry["node"]
		var pstep: Vector2 = Vector2(pirate["pos"]) - Vector2(pentry["last"])
		if pstep.length() > 0.01:
			pentry["yaw"] = lerp_angle(float(pentry["yaw"]), atan2(pstep.x, pstep.y), clampf(delta * 3.0, 0.0, 1.0))
		pentry["last"] = pirate["pos"]
		pnode.position = Vector3(Vector2(pirate["pos"]).x * S, -0.1 + sin(_time * 1.6 + float(pirate["id"])) * 0.05, Vector2(pirate["pos"]).y * S)
		pnode.rotation = Vector3(0.0, float(pentry["yaw"]), ship_heel(float(pentry["yaw"]), "pirate"))
	for key: Variant in _ships.keys().duplicate():
		if not seen.has(key):
			((_ships[key] as Dictionary)["node"] as Node3D).queue_free()
			_ships.erase(key)


## --- graphics quality ------------------------------------------------------
var quality: int = GraphicsQuality.HIGH
var _density: float = 1.0
var _range_scale: float = 1.0
var _quality_shadows: bool = true
var _quality_shadow_range: float = 60.0
var _quality_small_shadows: bool = false


## Applies a preset (Low / Medium / High / Ultra). Shadows, SSAO, glow, anti-aliasing and
## render scale change at once; decoration density and view range rebuild the scenery.
var _vignette: Vignette = null


func apply_quality(level: int) -> void:
	quality = clampi(level, GraphicsQuality.LOW, GraphicsQuality.CUSTOM)
	var preset: Dictionary = GraphicsQuality.preset(quality)
	if _vignette == null:
		_vignette = Vignette.new()
		add_child(_vignette)
	_vignette.set_strength(GraphicsQuality.vignette_for(quality))
	var rebuild: bool = not is_equal_approx(_density, float(preset["density"])) or not is_equal_approx(_range_scale, float(preset["range"])) or _quality_small_shadows != bool(preset["small_shadows"])
	_density = float(preset["density"])
	_range_scale = float(preset["range"])
	_quality_shadows = bool(preset["shadows"])
	_quality_shadow_range = float(preset["shadow_range"])
	_quality_small_shadows = bool(preset["small_shadows"])
	if world_environment != null and world_environment.environment != null:
		world_environment.environment.ssao_enabled = bool(preset["ssao"])
		world_environment.environment.glow_enabled = bool(preset["glow"])
		_apply_depth_effects(bool(preset.get("depth", false)))
	if sun != null:
		sun.shadow_enabled = _quality_shadows
		match int(preset["splits"]):
			1:
				sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			2:
				sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			_:
				sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun.directional_shadow_max_distance = float(preset["shadow_distance"])
	var viewport: Viewport = get_viewport()
	if viewport != null:
		viewport.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][clampi(int(preset["msaa"]), 0, 2)]
		viewport.scaling_3d_scale = float(preset["scale"])
	if _bird_flock != null:
		_bird_flock.visible = bool(preset["birds"])
	if night_lights != null:
		night_lights.max_lights = int(preset["lights"])
	_birds_enabled = bool(preset["birds"])
	if rebuild:
		_dirty_terrain = true
		_dirty_resources = true
		_dirty_masks = true


var _birds_enabled: bool = true
## Bumped whenever the ground is rebuilt, so cached placements on the terrain are redone.
var _terrain_epoch: int = 0


## Ultra and Cinematic only (Forward+/Mobile renderers; the Compatibility renderer ignores both): a gentle
## far depth-of-field blur so distant hills soften like a tilt-shift photograph, and a thin volumetric haze
## that picks out the sun. Both are cheap settings but cost GPU time, so the lower levels keep them off.
func _apply_depth_effects(enabled: bool) -> void:
	_reflections_wanted = enabled and reflections_supported()
	_set_up_mirror(_reflections_wanted)
	if _renderer != null:
		_renderer.set_reflections(_reflections_wanted, _mirror_view.get_texture() if _mirror_view != null else null)
		_renderer.set_height_detail(enabled)
	_height_wanted = enabled
	if _motion_blur == null:
		_motion_blur = MotionBlur.new()
		add_child(_motion_blur)
	_motion_blur.enabled = enabled
	var env: Environment = world_environment.environment
	env.volumetric_fog_enabled = enabled
	if enabled:
		env.volumetric_fog_density = 0.004
		env.volumetric_fog_albedo = Color("#e8e2d0")
		env.volumetric_fog_length = 120.0
		env.volumetric_fog_anisotropy = 0.55
	if enabled:
		var attributes := CameraAttributesPractical.new()
		attributes.dof_blur_far_enabled = true
		attributes.dof_blur_far_distance = 140.0
		attributes.dof_blur_far_transition = 160.0
		attributes.dof_blur_amount = 0.05
		world_environment.camera_attributes = attributes
	else:
		world_environment.camera_attributes = null


## What the slow-machine governor does after a stretch of frames averaging `avg_delta` seconds: below 22
## frames a second it drops to Low, and if that is still slow it renders at 0.6 scale. Returns the new
## {"quality", "scale"}; unchanged when the game runs well enough or there is nothing left to lower.
static func governor_step(avg_delta: float, level: int, scale: float) -> Dictionary:
	if avg_delta <= 1.0 / 22.0:
		return {"quality": level, "scale": scale}
	if level != GraphicsQuality.LOW:
		return {"quality": GraphicsQuality.LOW, "scale": minf(scale, GraphicsQuality.PRESETS[GraphicsQuality.LOW]["scale"] as float)}
	if scale > 0.62:
		return {"quality": level, "scale": 0.6}
	return {"quality": level, "scale": scale}


## Called every frame: after 6 seconds of frames that are too slow, lowers the graphics (for this run only;
## the saved choice is not changed). Not in headless runs, whose frame times mean nothing.
func _update_governor(delta: float) -> void:
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	_gov_time += delta
	_gov_frames += 1
	if _gov_time < 6.0:
		return
	var avg: float = _gov_time / float(maxi(1, _gov_frames))
	_gov_time = 0.0
	_gov_frames = 0
	if _gov_warmup > 0:
		_gov_warmup -= 1
		return
	var viewport: Viewport = get_viewport()
	var step: Dictionary = governor_step(avg, quality, viewport.scaling_3d_scale)
	if int(step["quality"]) != quality:
		apply_quality(int(step["quality"]))
		auto_lowered = "graphics lowered to Low automatically (%.0f FPS)" % (1.0 / avg)
	elif not is_equal_approx(float(step["scale"]), viewport.scaling_3d_scale):
		viewport.scaling_3d_scale = float(step["scale"])
		auto_lowered = "render scale lowered to 0.6 automatically (%.0f FPS)" % (1.0 / avg)


## The mirror: a second viewport that shares this world and renders it from a camera reflected in the water
## plane, at half the window's size. It only runs while water is near the view.
func _set_up_mirror(enabled: bool) -> void:
	if not enabled:
		if _mirror_view != null:
			_mirror_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
			_mirror_view.queue_free()
			_mirror_view = null
			_mirror_camera = null
		return
	if _mirror_view != null:
		return
	_mirror_view = SubViewport.new()
	_mirror_view.name = "WaterMirror"
	_mirror_view.size = Vector2i(640, 360)
	_mirror_view.msaa_3d = Viewport.MSAA_DISABLED
	_mirror_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_mirror_view.transparent_bg = false
	_mirror_view.handle_input_locally = false
	_mirror_view.gui_disable_input = true
	add_child(_mirror_view)
	_mirror_camera = Camera3D.new()
	_mirror_camera.name = "MirrorCamera"
	_mirror_camera.fov = camera.fov
	_mirror_camera.near = camera.near
	_mirror_camera.far = camera.far
	_mirror_view.add_child(_mirror_camera)
	_mirror_camera.make_current()


## Follows the main camera each frame; sleeps when there is no water to show.
func _update_mirror(delta: float) -> void:
	if _mirror_view == null or camera == null or not camera.is_inside_tree():
		return
	# A slow machine gets no mirror: if the game stays under 24 frames a second for 3 seconds with it on,
	# it and the parallax are switched off for good (the next graphics change may turn them on again).
	_slow_time = _slow_time + delta if delta > 1.0 / 24.0 else maxf(0.0, _slow_time - delta)
	if _slow_time > 3.0:
		_slow_time = 0.0
		_reflections_wanted = false
		_height_wanted = false
		if _renderer != null:
			_renderer.set_reflections(false, null)
			_renderer.set_height_detail(false)
		_set_up_mirror(false)
		return
	_mirror_clock -= delta
	_mirror_frames += 1
	if _mirror_clock <= 0.0:
		_mirror_clock = 0.5
		var window: Vector2i = get_viewport().get_visible_rect().size as Vector2i
		var wanted := Vector2i(maxi(192, window.x / 3), maxi(108, window.y / 3))
		if wanted != _mirror_view.size:
			_mirror_view.size = wanted
		var shows_water: bool = water_nearby() > 0.0 or _water_is_visible()
		_mirror_shows_water = shows_water
	# Redraw the mirror only every third frame, and only while water is in view.
	if _mirror_shows_water and _mirror_frames % 3 == 0:
		_mirror_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_mirror_camera.global_transform = mirrored_transform(camera.global_transform, TerrainRenderer.water_level())
	_mirror_camera.fov = camera.fov
	_mirror_camera.near = camera.near
	_mirror_camera.far = camera.far


## Whether any water lies inside the screen (the nearby test only looks around the view centre).
func _water_is_visible() -> bool:
	if grid == null or _terrain.is_empty() or camera == null:
		return false
	var rect: Rect2 = get_viewport().get_visible_rect()
	for fx: float in [0.1, 0.5, 0.9]:
		for fy: float in [0.2, 0.5, 0.8]:
			var ground: Vector2 = ground_point(Vector2(rect.size.x * fx, rect.size.y * fy))
			var cell: Vector2i = grid.world_to_cell(ground)
			if grid.is_inside(cell) and int(_terrain[grid.index(cell)]) == GameEnums.Terrain.WATER:
				return true
	return false


## Planar water reflections need a second viewport; there is none in the headless test runs.
static func reflections_supported() -> bool:
	return DisplayServer.get_name() != "headless"


## Camera transform for the mirror image of `view` in the horizontal plane y = `level`: the position is
## reflected, and so is the viewing direction; the up vector stays up.
static func mirrored_transform(view: Transform3D, level: float) -> Transform3D:
	var at: Vector3 = view.origin
	var forward: Vector3 = -view.basis.z
	var mirrored_at := Vector3(at.x, 2.0 * level - at.y, at.z)
	var mirrored_forward := Vector3(forward.x, -forward.y, forward.z)
	return Transform3D(Basis.looking_at(mirrored_forward, Vector3.UP), mirrored_at)


## Slow sun cycle (one loop per DAY_CYCLE seconds): the sun swings across the
## sky, low sun gives long warm shadows, high sun is bright and neutral.
const DAY_CYCLE: float = 300.0
## Night is moonlit, not black: roofs, fields and villagers stay readable for the player.
const NIGHT_MOON: float = 0.75
const NIGHT_AMBIENT: Color = Color("#3d4f80")
const NIGHT_AMBIENT_ENERGY: float = 0.62


## Time of day on the visual clock: dawn at 0.25, noon at 0.5, dusk at 0.75.
func day_phase() -> float:
	# The sun follows the game calendar, so it is dark when villagers' night begins (and the day pauses
	# and speeds up with the game). The standalone loop only runs before a game exists.
	if daily_life != null and daily_life.calendar != null:
		return solar_phase(daily_life.day_progress())
	return fposmod(_time / DAY_CYCLE + 0.4, 1.0)


## The sun is up for 79 % of the day (sunrise 0.105, sunset 0.895 on the game clock) and down for 21 %: the
## long, bright day and short night the game is meant to have. The clock's progress is stretched onto the
## sun's own phase (0.25 sunrise, 0.5 noon, 0.75 sunset).
const SUNRISE_AT: float = 0.105
const SUNSET_AT: float = 0.895


static func solar_phase(progress: float) -> float:
	var p: float = fposmod(progress, 1.0)
	if p >= SUNRISE_AT and p <= SUNSET_AT:
		return 0.25 + (p - SUNRISE_AT) / (SUNSET_AT - SUNRISE_AT) * 0.5
	var night_length: float = 1.0 - (SUNSET_AT - SUNRISE_AT)
	var into_night: float = fposmod(p - SUNSET_AT, 1.0)
	return fposmod(0.75 + into_night / night_length * 0.5, 1.0)


## 0 (full day) .. 1 (deep night).
func night_amount() -> float:
	return _night


## Low mist: thickest just after dawn, and heavier in rain, snow and storms (0 clear .. ~1.3).
func mist_amount(phase: float) -> float:
	var dawn: float = 1.0 - clampf(absf(phase - 0.29) / 0.09, 0.0, 1.0)
	var weather: float = {"rain": 0.5, "snow": 0.6, "storm": 1.0}.get(_weather_id, 0.0)
	return clampf(dawn * 0.9 + weather, 0.0, 1.3)


var _sky: SkyDome = null
var _sky_clock: float = 0.0


func _update_sun() -> void:
	if sun == null:
		return
	var phase: float = day_phase()
	var elevation: float = sin((phase - 0.25) * TAU)  # -1 midnight .. 1 noon
	var daylight: float = smoothstep(-0.1, 0.3, elevation)
	_night = 1.0 - daylight
	var height: float = clampf(elevation, 0.0, 1.0)
	var pitch: float = lerpf(-8.0, -62.0, height)
	sun.rotation_degrees = Vector3(pitch, -38.0 + cos(phase * TAU) * 55.0, 0.0)
	sun.light_energy = daylight * lerpf(0.85, 1.15, height)
	var warm := Color(1.0, 0.7, 0.5)
	var noon := Color(1.0, 0.95, 0.84)
	sun.light_color = warm.lerp(noon, smoothstep(0.1, 0.8, height)).lerp(_tint_colour, 0.3)
	if moon != null:
		moon.light_energy = _night * NIGHT_MOON
	if _sky != null:
		# Overcast weather thickens the clouds; storms are nearly solid.
		var cover: float = 0.45 + {"rain": 0.3, "snow": 0.3, "storm": 0.45}.get(_weather_id, 0.0)
		var heading: float = deg_to_rad(-38.0 + cos(phase * TAU) * 55.0)
		_sky.update(elevation, Vector2(sin(heading), cos(heading)), _night, cover, _time, Color(1, 1, 1))
	if world_environment != null and world_environment.environment != null:
		var env: Environment = world_environment.environment
		env.background_color = Color("#0c1322").lerp(Color("#a9c3d6").lerp(Color("#e0a878"), (1.0 - smoothstep(0.0, 0.35, elevation)) * daylight * 0.55), daylight)
		env.ambient_light_color = NIGHT_AMBIENT.lerp(AGE_LIGHT[age_light_index], daylight)
		env.ambient_light_energy = lerpf(NIGHT_AMBIENT_ENERGY, 0.7, daylight)
		env.fog_light_color = Color("#1a2238").lerp(Color("#d4d2bc"), daylight)
		env.fog_density = 0.0016 * (1.0 + 3.0 * mist_amount(phase))
		if _flash > 0.0:
			env.ambient_light_color = env.ambient_light_color.lerp(Color(0.85, 0.9, 1.0), _flash * 0.7)
			env.ambient_light_energy += _flash * 1.1
			env.background_color = env.background_color.lerp(Color(0.9, 0.93, 1.0), _flash * 0.6)
		# Grading: overcast weather drains colour, autumn warms it, deep winter cools it.
		var saturation: float = 1.0
		match _weather_id:
			"storm": saturation = 0.78
			"rain": saturation = 0.88
			"snow": saturation = 0.92
		saturation *= {"autumn": 1.06, "winter": 0.94}.get(_season_id, 1.0)
		var grade: Dictionary = ColorGrade.preset(color_grade)
		saturation *= float(grade["sat"])
		env.adjustment_contrast = 1.08 * float(grade["contrast"])
		env.tonemap_exposure = 1.05 * float(grade["exposure"])
		env.adjustment_saturation = lerpf(env.adjustment_saturation, saturation, clampf(get_process_delta_time() * 0.8, 0.0, 1.0))
	if night_lights != null:
		night_lights.update(get_process_delta_time(), _night, Vector3(_view_center.x * S, 0.0, _view_center.y * S), _time, Callable(workplace_system, "is_working") if workplace_system != null else Callable())


## Storms throw an occasional flash: the sky and ambient light jump white for a moment, with a
## quick second flicker. `lightning_in` counts down only while the weather is a storm.
func _update_lightning(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta * 3.5)
	if _weather_id != "storm":
		_lightning_in = 6.0
		return
	_lightning_in -= delta
	if _lightning_in <= 0.0:
		_lightning_in = randf_range(7.0, 16.0)
		_flash = 1.0
		lightning_count += 1
		lightning_struck.emit()
	elif _flash > 0.0 and _flash < 0.55 and randf() < delta * 4.0:
		_flash = 0.9


func _update_birds(delta: float) -> void:
	if not _birds_enabled:
		if _bird_flock != null:
			_bird_flock.visible = false
		return
	if _bird_flock != null:
		_bird_flock.visible = true
	if _bird_flock == null:
		_bird_flock = Birds.new()
		_bird_flock.name = "Birds"
		add_child(_bird_flock)
		if grid != null:
			var bounds: Rect2 = grid.world_bounds()
			_bird_flock.set_bounds(Rect2(bounds.position * S, bounds.size * S), _view_center * S)
	_bird_timer -= delta
	if _bird_timer <= 0.0:
		_bird_timer = 2.0
		_bird_flock.set_water(water_nearby())
	_bird_flock.update(delta, Vector3(_view_center.x * S, 0.0, _view_center.y * S))


const GATE_SWING_SECONDS: float = 0.9


func _animate_buildings() -> void:
	for id: Variant in _building_nodes.keys():
		var entry: Dictionary = _building_nodes[id]
		if not bool(entry["complete"]):
			continue
		# Buildings well outside the view do not need their doors, smoke, sails or fields animated this frame.
		var entry_at: Vector3 = entry["position"] as Vector3
		var in_view: bool = in_animation_range(Vector2(entry_at.x / S, entry_at.z / S).distance_to(_view_center), _shown_zoom)
		if not in_view and not entry.has("rise") and entry.get("leaves", null) == null and entry.get("interior", null) == null and String(entry["definition_id"]) != "pasture" and String(entry["definition_id"]) != "sheep_pen":
			continue
		_animate_door(entry, get_process_delta_time())
		# Whether a workplace is running changes slowly: ask about four times a second, not every frame.
		if _time >= float(entry.get("working_next", 0.0)):
			entry["working_next"] = _time + 0.2 + float(int(id) % 4) * 0.03
			entry["working"] = workplace_system != null and workplace_system.is_working(int(id))
		var working: bool = bool(entry["working"])
		if training_probe.is_valid() and DRILL_BUILDINGS.has(String(entry["definition_id"])) and _effects != null and _time >= float(entry.get("drill_next", 0.0)):
			# Soldiers in training: a puff of drill-yard dust by the door every second or so.
			entry["drill_next"] = _time + 1.1 + float(int(id) % 5) * 0.12
			if bool(training_probe.call(int(id))):
				_effects.burst("dust", (entry["position"] as Vector3) + Vector3(0.0, 0.3, 1.8), 0.8)
		var sails: Node3D = entry["sails"] as Node3D
		if sails != null and working:
			sails.rotation.z += get_process_delta_time() * 1.4
		var wheel_node: Node3D = entry.get("wheel", null) as Node3D
		if wheel_node != null and working:
			wheel_node.rotation.x -= get_process_delta_time() * 1.1
		var leaves: Node3D = entry.get("leaves", null) as Node3D
		if leaves != null:
			# Follow the live gate state every frame (auto gates change without a rebuild).
			var gate_instance: BuildingInstance = building_manager.get_instance(int(id)) if building_manager != null else null
			if gate_instance != null:
				entry["gate_target"] = 1.0 if gate_instance.gate_open else 0.0
			var gate_now: float = float(entry["gate_t"])
			var gate_goal: float = float(entry["gate_target"])
			if not is_equal_approx(gate_now, gate_goal):
				gate_now = move_toward(gate_now, gate_goal, get_process_delta_time() / GATE_SWING_SECONDS)
				entry["gate_t"] = gate_now
				# Ease in/out so the leaves start and stop gently.
				Models3D.swing_gate_leaves(leaves, smoothstep(0.0, 1.0, gate_now))
		var fruit: Node3D = entry.get("fruit", null) as Node3D
		if fruit != null and String(entry["fruit_season"]) != _season_id:
			entry["fruit_season"] = _season_id
			Models3D.set_fruit_season(fruit, _season_id)
		var herd: Array = entry.get("animals", []) as Array
		if not herd.is_empty():
			var pen_at: Vector2 = grid.cell_to_world(building_manager.get_instance(int(id)).origin) if building_manager.get_instance(int(id)) != null else _view_center
			if pen_at.distance_to(_view_center) < 900.0 / maxf(0.4, _shown_zoom):
				var pen: Vector2 = entry.get("pen_size", Vector2.ZERO)
				PenLife.tick(herd, get_process_delta_time(), PenLife.wants_shelter(_season_id, _weather_id), pen.x, pen.y)
		var smoke: Node3D = entry["smoke"] as Node3D
		if smoke != null:
			var home: bool = Models3D.HOME_SMOKE.has(String(entry["definition_id"]))
			# A chimney's state changes slowly (occupancy, season, weather): work it out about twice a second per
			# building instead of every frame.
			var climate: Dictionary = {"on": working, "strength": 1.0, "lean": Vector2.ZERO}
			if home:
				if _time >= float(entry.get("climate_next", 0.0)):
					entry["climate_next"] = _time + 0.5 + float(int(id) % 5) * 0.1
					entry["climate"] = chimney_state(int(id), _home_occupied(int(id), String(entry["definition_id"])))
				climate = entry["climate"] as Dictionary
			var smoking: bool = bool(climate["on"]) if home else working
			smoke.visible = smoking
			if smoking:
				var dusty: bool = ["quarry", "iron_mine", "gold_mine", "market"].has(String(entry["definition_id"]))
				Models3D.animate_smoke(smoke, _time, dusty, float(climate["strength"]), climate["lean"] as Vector2)
		if not (entry["crops"] as Dictionary).is_empty():
			_animate_farm(int(id), entry)
		var bucket_node: Node3D = entry.get("bucket", null) as Node3D
		if bucket_node != null and is_instance_valid(bucket_node):
			# The bucket is lowered into the shaft and hauled up again on its rope.
			var cycle: float = fposmod(_time * 0.35 + float(int(id) % 7) * 0.4, 1.0)
			var depth: float = sin(cycle * PI)
			bucket_node.position.y = 1.15 - depth * 0.95
			bucket_node.rotation.z = sin(_time * 2.3 + float(int(id))) * 0.05 * (1.0 - depth)
		if entry.has("rise"):
			var rise: float = minf(1.0, float(entry["rise"]) + get_process_delta_time() / 3.0)
			entry["rise"] = rise
			if rise >= 1.0:
				entry.erase("rise")
				_set_build_cut(entry["model"] as Node3D, 100000.0)
			else:
				_set_build_cut(entry["model"] as Node3D, (entry["position"] as Vector3).y + float(entry["site_height"]) * rise)
			if int(rise * 10.0) != int(float(entry.get("rise_fx", 0.0)) * 10.0) and _effects != null:
				entry["rise_fx"] = rise
				_effects.burst_area("dust", entry["position"] as Vector3, float(entry["half_size"]), 2, 0.7)
		elif float(entry.get("site_height", 0.0)) > 0.0 and building_manager != null:
			var site: BuildingInstance = building_manager.get_instance(int(id))
			if site != null and site.state != GameEnums.BuildingState.COMPLETE:
				var target: float = clampf(site.progress, 0.02, 1.0)
				var shown: float = lerpf(float(entry["site_shown"]), target, clampf(get_process_delta_time() * 2.5, 0.0, 1.0))
				entry["site_shown"] = shown
				_set_build_cut(entry["model"] as Node3D, (entry["position"] as Vector3).y + float(entry["site_height"]) * shown)
		var interior: Node3D = entry.get("interior", null) as Node3D
		if interior != null:
			_animate_bakery(int(id), entry, interior)
	_update_rally_flag()
	_update_deposit_label()
	_update_group_marks()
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


## A soft marker under every building of a multi-selection (the first one has the stronger highlight).
func _update_group_marks() -> void:
	var wanted: Array[int] = []
	if _selected_building_ids.size() > 1:
		for id: int in _selected_building_ids:
			if id != _selected_building_id and _building_nodes.has(id):
				wanted.append(id)
	for id: Variant in _group_marks.keys():
		if not wanted.has(int(id)) or not _building_nodes.has(int(id)):
			(_group_marks[id] as Node3D).queue_free()
			_group_marks.erase(id)
	for id: int in wanted:
		var mark: MeshInstance3D = _group_marks.get(id, null) as MeshInstance3D
		if mark == null:
			mark = MeshInstance3D.new()
			mark.mesh = _highlight.mesh
			mark.material_override = _highlight.material_override
			add_child(mark)
			_group_marks[id] = mark
		var entry: Dictionary = _building_nodes[id]
		var holder: Node3D = entry["root"] as Node3D
		var instance: BuildingInstance = building_manager.get_instance(id) if building_manager != null else null
		var definition: BuildingDefinition = definitions.get(instance.definition_id, null) as BuildingDefinition if instance != null else null
		if definition == null:
			mark.visible = false
			continue
		var cells: Vector2i = instance.get_footprint(definition)
		mark.visible = true
		mark.position = holder.position + Vector3(0, 0.06, 0)
		mark.scale = Vector3(float(cells.x) * Models3D.CELL + 0.4, 0.1, float(cells.y) * Models3D.CELL + 0.4)


## Top of a model in building-local metres (the tallest vertex of its meshes).
func _model_top(node: Node3D) -> float:
	var top: float = 0.0
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null and node.name != "Flag":
		top = (node as MeshInstance3D).get_aabb().end.y * node.scale.y + node.position.y
	for child: Node in node.get_children():
		if child is Node3D:
			top = maxf(top, _model_top(child as Node3D) + node.position.y * 0.0)
	return top


func _hide_flags(node: Node) -> void:
	if node.name == "Flag" and node is Node3D:
		(node as Node3D).visible = false
	for child: Node in node.get_children():
		_hide_flags(child)


func _set_build_cut(node: Node, world_height: float) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).set_instance_shader_parameter("build_cut", world_height)
	for child: Node in node.get_children():
		_set_build_cut(child, world_height)


const HUNT_RUN_SPEED: float = 110.0
## World pixels around the view centre inside which buildings are animated (divided by the zoom).
const VIEW_ANIMATION_RANGE: float = 1400.0


## True when something `distance` world pixels from the view centre is close enough to be worth animating
## (`margin` widens the circle for things that must be right the moment they scroll into view).
static func in_animation_range(distance: float, zoom: float, margin: float = 1.0) -> bool:
	return distance < VIEW_ANIMATION_RANGE * margin / maxf(0.35, zoom)


## One hunt as the hunter is drawn (see WorkplaceSystem._hunt_progress for the sim side): out
## from the lodge to the marked animal, aim and shoot at half-cycle, pick the kill up, carry it
## home and dress it at the doorstep before the meat goes to the store. `p` is the cycle
## fraction, so the picture always matches the real kill.
func _hunter_round(building_id: int, villager_id: int, rig: Dictionary) -> Dictionary:
	var lodge: Dictionary = _building_nodes.get(building_id, {}) as Dictionary
	if lodge.is_empty() or not bool(lodge["complete"]) or world_manager == null:
		return {}
	var p: float = workplace_system.progress_fraction(building_id)
	if p < float(rig.get("hunt_p", 0.0)) - 0.2:
		rig.erase("prey")
		rig["shot"] = false
	rig["hunt_p"] = p
	var half: float = float(lodge["half_size"])
	var base: Vector3 = lodge["position"] as Vector3
	var door: Vector3 = base + Vector3(half * 0.45 + float(villager_id % 2) * 0.6, 0.0, half + 0.8)
	if not rig.has("prey") and p < 0.5:
		var wildlife: WildlifeSystem = world_manager.wildlife
		var marked: int = int(wildlife.hunt_marks.get(building_id, -1))
		for animal: Dictionary in wildlife.animals:
			if int(animal["id"]) == marked:
				var cell_pos: Vector2 = animal["pos"] as Vector2
				rig["prey"] = Vector3(cell_pos.x * grid.cell_size * S, 0.0, cell_pos.y * grid.cell_size * S)
	var idle: Dictionary = {"pos": door, "vel": Vector2.ZERO, "activity": GameEnums.Activity.IDLE, "held": "", "yaw": 0.0}
	if not rig.has("prey"):
		return idle
	var prey: Vector3 = rig["prey"] as Vector3
	var to_prey: Vector3 = prey - door
	var heading: Vector3 = to_prey.normalized() if to_prey.length() > 0.1 else Vector3(0, 0, 1)
	var stand_off: Vector3 = prey - heading * 2.4
	var face: float = atan2(heading.x, heading.z)
	var run := Vector2(heading.x, heading.z) * HUNT_RUN_SPEED
	if p < 0.35:
		var t: float = smoothstep(0.0, 1.0, p / 0.35)
		return {"pos": door.lerp(stand_off, t), "vel": run if t < 0.98 else Vector2.ZERO, "activity": GameEnums.Activity.IDLE, "held": ""}
	if p < 0.5:
		if p > 0.45 and not bool(rig.get("shot", false)):
			rig["shot"] = true
			add_tracer(Vector2(stand_off.x, stand_off.z) / S, Vector2(prey.x, prey.z) / S)
		return {"pos": stand_off, "vel": Vector2.ZERO, "activity": GameEnums.Activity.IDLE, "held": "", "yaw": face}
	if p < 0.6:
		var u: float = smoothstep(0.0, 1.0, (p - 0.5) / 0.1)
		return {"pos": stand_off.lerp(prey, u), "vel": run * 0.4 if u < 0.98 else Vector2.ZERO, "activity": GameEnums.Activity.GATHERING if u >= 0.98 else GameEnums.Activity.IDLE, "held": "", "yaw": face}
	if p < 0.9:
		var back: float = smoothstep(0.0, 1.0, (p - 0.6) / 0.3)
		return {"pos": prey.lerp(door, back), "vel": -run * 0.6 if back < 0.98 else Vector2.ZERO, "activity": GameEnums.Activity.IDLE, "held": "meat"}
	return {"pos": door, "vel": Vector2.ZERO, "activity": GameEnums.Activity.GATHERING, "held": "", "yaw": PI}


const FARM_PERIOD: float = 150.0
const ROW_STAGGER: float = 4.0


## Where a row of wheat is in its yearly round (u in 0..1): ploughed, sown, growing, ripe,
## harvested. `job` names what a farmer does to it right now and `progress` how far along.
static func _row_stage(u: float) -> Dictionary:
	if u < 0.08:
		return {"growth": 0.0, "gold": false, "job": "plough", "progress": u / 0.08}
	if u < 0.16:
		return {"growth": 0.1, "gold": false, "job": "sow", "progress": (u - 0.08) / 0.08}
	if u < 0.7:
		return {"growth": lerpf(0.1, 1.0, (u - 0.16) / 0.54), "gold": false, "job": "", "progress": 0.0}
	if u < 0.78:
		return {"growth": 1.0, "gold": true, "job": "", "progress": 0.0}
	if u < 0.9:
		var p: float = (u - 0.78) / 0.12
		return {"growth": lerpf(1.0, 0.12, p), "gold": true, "job": "harvest", "progress": p}
	return {"growth": 0.12, "gold": true, "job": "", "progress": 0.0}


## Wheat grows, ripens and is cut row by row while the farm is staffed and in season.
func _animate_farm(id: int, entry: Dictionary) -> void:
	if workplace_system != null and workplace_system.is_working(id):
		entry["farm_t"] = float(entry["farm_t"]) + get_process_delta_time()
	var rows: Array = (entry["crops"] as Dictionary)["rows"] as Array
	for i: int in range(rows.size()):
		var stage: Dictionary = _row_stage(fposmod(float(entry["farm_t"]) - float(i) * ROW_STAGGER, FARM_PERIOD) / FARM_PERIOD)
		var parts: Dictionary = rows[i] as Dictionary
		var growth: float = float(stage["growth"])
		(parts["row"] as Node3D).visible = growth > 0.02
		(parts["row"] as Node3D).scale = Vector3(1.0, growth, 1.0)
		(parts["green"] as Node3D).visible = not bool(stage["gold"])
		(parts["gold"] as Node3D).visible = bool(stage["gold"])
		# Cut wheat is tied into sheaves that appear along the row, then are carried off.
		var phase: float = fposmod(float(entry["farm_t"]) - float(i) * ROW_STAGGER, FARM_PERIOD) / FARM_PERIOD
		var bundles: Array[Node] = (parts["sheaves"] as Node3D).get_children()
		var shown: int = 0
		if phase >= 0.78 and phase < 0.93:
			shown = int(ceilf(clampf((phase - 0.78) / 0.12, 0.0, 1.0) * float(bundles.size())))
		for j: int in range(bundles.size()):
			(bundles[j] as Node3D).visible = j < shown


## The row a farmer is working on, with the spot to stand at and the tool to hold; empty
## when there is nothing to plough, sow or reap right now.
func _farm_job(building_id: int, villager_id: int) -> Dictionary:
	var entry: Dictionary = _building_nodes.get(building_id, {}) as Dictionary
	if entry.is_empty() or (entry["crops"] as Dictionary).is_empty():
		return {}
	if workplace_system == null or not workplace_system.is_working(building_id):
		return {}
	var active: Array = []
	for i: int in range(7):
		var stage: Dictionary = _row_stage(fposmod(float(entry["farm_t"]) - float(i) * ROW_STAGGER, FARM_PERIOD) / FARM_PERIOD)
		if String(stage["job"]) != "":
			active.append({"row": i, "stage": stage})
	var workers: Array = workplace_system.get_workplace(building_id).get("workers", []) as Array
	if active.is_empty():
		# Nothing to plough, sow or reap right now: weed and tend a row inside the field.
		var tend_row: int = (maxi(0, workers.find(villager_id)) * 2 + 1) % 7
		var sweep: float = sin(_time * 0.25 + float(villager_id)) * 1.9
		return {
			"pos": (entry["position"] as Vector3) + Vector3(sweep, 0.0, 2.1 - 0.7 * float(tend_row) + 0.38),
			"tool": "hoe",
			"job": "tend",
		}
	var pick: Dictionary = active[maxi(0, workers.find(villager_id)) % active.size()] as Dictionary
	var stage_pick: Dictionary = pick["stage"] as Dictionary
	var forward: bool = int(pick["row"]) % 2 == 0
	var along: float = float(stage_pick["progress"])
	var x: float = lerpf(-2.2, 2.2, along if forward else 1.0 - along)
	var local := Vector3(x, 0.0, 2.1 - 0.7 * float(pick["row"]) + 0.38)
	return {
		"pos": (entry["position"] as Vector3) + local,
		"tool": {"plough": "hoe", "sow": "", "harvest": "scythe"}[String(stage_pick["job"])],
		"job": String(stage_pick["job"]),
	}


## Roof cutaway: the roof dissolves while the baker works (or the bakery is selected) and
## the oven glows; it closes again when nobody is inside.
func _animate_bakery(id: int, entry: Dictionary, interior: Node3D) -> void:
	var seen_recently: bool = _time - float(entry["baker_seen"]) < 0.6
	var target: float = 1.0 if (seen_recently or id == _selected_building_id) else 0.0
	var before: float = float(entry["roof"])
	var amount: float = move_toward(before, target, get_process_delta_time() * 1.6)
	if not is_equal_approx(amount, before):
		entry["roof"] = amount
		Models3D.set_roof_open(entry["root"] as Node3D, amount)
	interior.visible = amount > 0.05
	if not interior.visible:
		return
	var state: Dictionary = entry["baker_state"] as Dictionary
	var baking: bool = bool(state.get("oven_loaves", false))
	var flicker: float = 0.85 + 0.15 * sin(_time * 13.0) * sin(_time * 7.3)
	(interior.get_node("Flame") as OmniLight3D).light_energy = (2.2 if baking else 1.0) * flicker * amount
	(interior.get_node("Glow") as MeshInstance3D).scale = Vector3.ONE * (1.0 if baking else 0.8)
	(interior.get_node("OvenLoaves") as Node3D).visible = baking
	(interior.get_node("TableLoaves") as Node3D).visible = bool(state.get("table_loaves", false))


## Indoor trades that step to the doorstep while working, and the tool they use.
const INDOOR_WORK_TOOLS: Dictionary = {"blacksmith": "hammer", "miller": "", "merchant": ""}


## One 12 s round of the baker's cutaway routine, in building-local metres: knead at the
## table, carry the tray to the oven, bake, then bring the loaves back and set them down.
func _baker_round(t: float) -> Dictionary:
	var table := Vector3(-0.55, 0.0, 0.4)
	var oven := Vector3(0.8, 0.0, -0.05)
	var phase: float = fposmod(t, 12.0)
	var result: Dictionary = {"pos": table, "moving": false, "dir": Vector2.ZERO, "held": "", "oven_loaves": false, "table_loaves": false}
	if phase < 3.5:
		result["table_loaves"] = phase < 0.8
	elif phase < 4.5:
		result["pos"] = table.lerp(oven, phase - 3.5)
		result["moving"] = true
		result["held"] = "bread"
	elif phase < 8.0:
		result["pos"] = oven
		result["oven_loaves"] = phase > 5.2
	elif phase < 9.0:
		result["pos"] = oven.lerp(table, phase - 8.0)
		result["moving"] = true
		result["held"] = "bread"
	else:
		result["pos"] = table
		result["table_loaves"] = true
	if bool(result["moving"]):
		var direction: Vector3 = (oven - table) * (1.0 if phase < 6.0 else -1.0)
		result["dir"] = Vector2(direction.x, direction.z).normalized()
	return result


## A ring on the ground under the clicked tree or animal (kind "tree" with a cell, "animal" with an id).
var _object_ring: MeshInstance3D = null
var _object_kind: String = ""
var _object_ref: Variant = null


func inspect_object(kind: String, reference: Variant) -> void:
	var cleared: bool = (kind == "tree" and reference is Vector2i and (reference as Vector2i).x < 0) or (kind == "animal" and int(reference) < 0)
	if cleared:
		if _object_kind == kind:
			_object_kind = ""
		return
	_object_kind = kind
	_object_ref = reference


func _update_object_ring() -> void:
	if _object_ring == null:
		var torus := TorusMesh.new()
		torus.inner_radius = 0.8
		torus.outer_radius = 0.95
		torus.rings = 24
		torus.ring_segments = 6
		_object_ring = MeshInstance3D.new()
		_object_ring.mesh = torus
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = Color("#ffe27a")
		material.no_depth_test = true
		_object_ring.material_override = material
		_object_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_object_ring)
	_object_ring.visible = false
	var at := Vector2.ZERO
	if _object_kind == "tree" and world_manager != null and _object_ref is Vector2i:
		if world_manager.get_tree_node(_object_ref) == null:
			_object_kind = ""
			return
		at = world_manager.grid.cell_to_world(_object_ref)
	elif _object_kind == "animal" and world_manager != null:
		var index: int = world_manager.wildlife._index_of(int(_object_ref))
		if index < 0:
			_object_kind = ""
			return
		at = (world_manager.wildlife.animals[index]["pos"] as Vector2) * world_manager.grid.cell_size
	else:
		return
	_object_ring.visible = true
	var pulse: float = 1.0 + 0.08 * sin(float(Time.get_ticks_msec()) / 220.0)
	_object_ring.scale = Vector3(pulse, 1.0, pulse)
	_object_ring.position = Vector3(at.x * S, ground_y(at.x * S, at.y * S) + 0.12, at.y * S)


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
	if _rally_flag != null and _rally_flag_color != player_color:
		_rally_flag.queue_free()
		_rally_flag = null
	if _rally_flag == null:
		_rally_flag_color = player_color
		_rally_flag = Node3D.new()
		_rally_flag.name = "RallyFlag"
		var st: SurfaceTool = LowPoly.begin()
		LowPoly.cylinder(st, Vector3.ZERO, 0.06, 2.2, 5, Color("#5a4630"))
		_rally_flag.add_child(Models3D.mesh_instance(LowPoly.finish(st)))
		_rally_flag.add_child(Models3D.make_flag(Vector3(0.02, 1.85, 0), 0.75, 0.5, Color(String(Models3D.PLAYER_COLORS[clampi(player_color, 0, Models3D.PLAYER_COLORS.size() - 1)]["color"]))))
		_rally_flag.visible = false
		add_child(_rally_flag)
	if military_system == null or not military_system.has_rally(_selected_building_id):
		_rally_flag.visible = false
		_update_rally_line(false, Vector3.ZERO, Vector3.ZERO)
		return
	var point: Vector2 = military_system.rally_points[_selected_building_id]
	var source: BuildingInstance = building_manager.get_instance(_selected_building_id) if building_manager != null else null
	if source != null:
		var source_def: BuildingDefinition = definitions.get(source.definition_id, null) as BuildingDefinition
		var span: Vector2 = Vector2(source_def.footprint) if source_def != null else Vector2.ONE
		var from_world: Vector2 = grid.cell_to_world_top_left(source.origin) + span * grid.cell_size * 0.5
		_update_rally_line(true, Vector3(from_world.x * S, 0.0, from_world.y * S), Vector3(point.x * S, 0.0, point.y * S))
	_rally_flag.visible = true
	_rally_flag.position = Vector3(point.x * S, ground_y(point.x * S, point.y * S), point.y * S)
	_rally_flag.rotation.y = sin(_time * 2.0) * 0.12


## Marching dashes from the selected building to its rally flag.
func _update_rally_line(active: bool, from_point: Vector3, to_point: Vector3) -> void:
	if _rally_dashes == null:
		_rally_dashes = Node3D.new()
		_rally_dashes.name = "RallyDashes"
		add_child(_rally_dashes)
		var box := BoxMesh.new()
		box.size = Vector3(0.24, 0.05, 0.75)
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = Color(0.95, 0.35, 0.25)
		for i: int in range(RALLY_DASH_COUNT):
			var dash := MeshInstance3D.new()
			dash.mesh = box
			dash.material_override = material
			dash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			dash.visible = false
			_rally_dashes.add_child(dash)
	var length: float = from_point.distance_to(to_point)
	var direction: Vector3 = (to_point - from_point) / maxf(0.001, length)
	var yaw: float = atan2(direction.x, direction.z)
	var shift: float = fposmod(_time * 1.5, 1.0)
	for i: int in range(RALLY_DASH_COUNT):
		var dash: MeshInstance3D = _rally_dashes.get_child(i) as MeshInstance3D
		var along: float = (float(i) + shift) * 1.3
		dash.visible = active and along < length
		if dash.visible:
			dash.position = from_point + direction * along + Vector3(0.0, 0.16, 0.0)
			dash.rotation.y = yaw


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
		var riding: bool = false
		if military_system != null and military_system.is_archer(id):
			profession = "archer"
		elif military_system != null and military_system.is_cavalry(id):
			profession = "knight"
			riding = true
		elif military_system != null and military_system.is_siege(id):
			profession = "siege_" + String(military_system.siege[id])
		var rig: Dictionary = _people.get(id, {})
		if rig.is_empty() or String(rig["profession"]) != profession:
			if not rig.is_empty():
				(rig["root"] as Node3D).queue_free()
			rig = Models3D.build_person("soldier" if profession.begins_with("siege_") else profession, id)
			Models3D.dye_cloth(rig["root"] as Node3D, Models3D.clothing_color(player_color, id))
			if not profession.begins_with("siege_"):
				var fights: bool = ["soldier", "archer", "spearman", "knight", "horseman"].has(profession) or riding
				Models3D.add_civ_outfit(rig, player_civ, id, fights)
				if fights:
					Models3D.add_civ_gear(rig, player_civ)
			if profession.begins_with("siege_"):
				Models3D.attach_siege(rig, profession.trim_prefix("siege_"))
			if riding:
				Models3D.mount_horse(rig, Color("#8a5a36") if id % 2 == 0 else Color("#4a3a30"))
			rig["profession"] = profession
			rig["dyed"] = player_color
			rig["phase"] = 0.0
			rig["yaw"] = 0.0
			_people[id] = rig
			_people_root.add_child(rig["root"] as Node3D)
			if not _people_shadows:
				_set_shadows(rig["root"] as Node3D, false)
			if _people_synced:
				_effects.burst("poof", Vector3(node.global_position.x * S, 0.2, node.global_position.y * S), 1.3)
		if int(rig.get("dyed", player_color)) != player_color:
			rig["dyed"] = player_color
			Models3D.dye_cloth(rig["root"] as Node3D, Models3D.clothing_color(player_color, id))
		if _people_synced and not node.is_selected() and not in_animation_range(node.global_position.distance_to(_view_center), _shown_zoom, 1.6):
			continue  # far outside the view: nobody sees this person move, and they catch up when it scrolls near
		var held: String = ""
		if hauling_system != null and hauling_system.get_load_amount(id) > 0:
			held = hauling_system.get_load_resource(id)
			if held.is_empty():
				held = "sack"
		var shown_activity: int = node.data.activity
		if shown_activity == GameEnums.Activity.IDLE and node.data.workplace_id >= 0 and Villager.OPEN_AIR_PROFESSIONS.has(node.data.profession_id) \
				and (workplace_system == null or workplace_system.is_working(node.data.workplace_id)):
			shown_activity = GameEnums.Activity.GATHERING  # tending the field
			if node.data.profession_id == "stone_miner" and node.visible:
				# Pickaxe strike: chips fly off the rock every couple of seconds.
				rig["strike"] = float(rig.get("strike", randf() * 1.6)) - delta
				if float(rig["strike"]) <= 0.0:
					rig["strike"] = 1.1 + randf() * 0.5
					rig["strike_fire"] = true
		var shown_position: Vector2 = node.global_position
		var shown_velocity: Vector2 = node.velocity
		var shown_visible: bool = node.visible and node.data.inside_id < 0  # asleep indoors: out of sight
		if not node.visible and node.data.profession_id == "baker" and node.data.workplace_id >= 0:
			var entry: Dictionary = _building_nodes.get(node.data.workplace_id, {}) as Dictionary
			if (
				not entry.is_empty() and entry.get("interior", null) != null
				and workplace_system != null and workplace_system.is_working(node.data.workplace_id)
			):
				# Inside the cut-away bakery: the baker is drawn at the table and oven.
				var step_state: Dictionary = _baker_round(_time + float(id) * 1.7)
				var spot: Vector3 = (entry["position"] as Vector3) + (step_state["pos"] as Vector3)
				shown_position = Vector2(spot.x, spot.z) / S
				shown_velocity = (step_state["dir"] as Vector2) * 60.0 if bool(step_state["moving"]) else Vector2.ZERO
				if not bool(step_state["moving"]):
					rig["yaw"] = PI
				shown_visible = float(entry["roof"]) > 0.3
				shown_activity = GameEnums.Activity.GATHERING
				held = String(step_state["held"])
				entry["baker_seen"] = _time
				entry["baker_state"] = step_state
		rig["tool_override"] = ""
		if not node.visible and INDOOR_WORK_TOOLS.has(node.data.profession_id) and node.data.workplace_id >= 0 and workplace_system != null and workplace_system.is_working(node.data.workplace_id):
			# Indoor trades are shown at the doorstep while the workshop is running.
			var shop: Dictionary = _building_nodes.get(node.data.workplace_id, {}) as Dictionary
			if not shop.is_empty() and bool(shop["complete"]):
				var half: float = float(shop["half_size"])
				var door: Vector3 = (shop["position"] as Vector3) + Vector3(half * 0.45, 0.0, half + 0.8)
				shown_position = Vector2(door.x, door.z) / S
				shown_velocity = Vector2.ZERO
				shown_visible = true
				shown_activity = GameEnums.Activity.GATHERING
				rig["yaw"] = PI
				rig["tool_override"] = String(INDOOR_WORK_TOOLS[node.data.profession_id])
		if node.data.profession_id == "hunter" and node.data.workplace_id >= 0 and held.is_empty() \
				and node.data.activity == GameEnums.Activity.IDLE and workplace_system != null and workplace_system.is_working(node.data.workplace_id):
			var hunt: Dictionary = _hunter_round(node.data.workplace_id, int(id), rig)
			if not hunt.is_empty():
				var spot_h: Vector3 = hunt["pos"] as Vector3
				shown_position = Vector2(spot_h.x, spot_h.z) / S
				shown_velocity = hunt["vel"] as Vector2
				shown_visible = true
				shown_activity = int(hunt["activity"])
				held = String(hunt["held"])
				if hunt.has("yaw"):
					rig["yaw"] = float(hunt["yaw"])
		if node.data.profession_id == "stone_miner" and node.visible and node.data.workplace_id >= 0 and held.is_empty():
			# Quarrymen work at the rock face inside the quarry, not on the grass beside it.
			var quarry_entry: Dictionary = _building_nodes.get(node.data.workplace_id, {}) as Dictionary
			var quarry_at: Variant = null
			if not quarry_entry.is_empty() and String(quarry_entry["definition_id"]) == "quarry" and workplace_system != null and workplace_system.is_working(node.data.workplace_id):
				var quarry_pos: Vector3 = quarry_entry["position"] as Vector3
				var gap: Vector2 = Vector2(node.global_position.x * S - quarry_pos.x, node.global_position.y * S - quarry_pos.z)
				if absf(gap.x) < 7.0 and absf(gap.y) < 7.0:
					var crew: Array = workplace_system.get_workplace(node.data.workplace_id).get("workers", []) as Array
					var slot: int = maxi(0, crew.find(int(id))) % 3
					var quarry_instance: BuildingInstance = building_manager.get_instance(node.data.workplace_id) if building_manager != null else null
					var turn: float = -float(quarry_instance.rotation if quarry_instance != null else 0) * PI * 0.5
					var local := Vector3(lerpf(-1.1, 1.1, float(slot) / 2.0), 0.0, -0.8)
					var world_spot: Vector3 = quarry_pos + Basis(Vector3.UP, turn) * local
					quarry_at = Vector2(world_spot.x, world_spot.z) / S
					rig["quarry_yaw"] = PI + turn
			if quarry_at != null or rig.has("off"):
				var wanted: Vector2 = quarry_at as Vector2 if quarry_at != null else node.global_position
				var standing: Vector2 = rig.get("off", node.global_position) as Vector2
				var way: Vector2 = wanted - standing
				if way.length() > 3.0:
					standing += way.normalized() * minf(way.length(), 75.0 * delta)
					shown_velocity = way.normalized() * 75.0
				else:
					standing = wanted
					shown_velocity = Vector2.ZERO
					if quarry_at != null:
						rig["yaw"] = float(rig["quarry_yaw"])
						rig["tool_override"] = "pick"
						shown_activity = GameEnums.Activity.GATHERING
				shown_position = standing
				if quarry_at == null and shown_velocity == Vector2.ZERO:
					rig.erase("off")
				else:
					rig["off"] = standing
		if node.data.profession_id == "farmer" and node.visible:
			var job: Dictionary = {}
			if node.data.workplace_id >= 0 and held.is_empty() and (
				node.data.activity == GameEnums.Activity.IDLE or node.data.activity == GameEnums.Activity.MOVING
				or node.data.activity == GameEnums.Activity.GATHERING
			):
				var farm_entry: Dictionary = _building_nodes.get(node.data.workplace_id, {}) as Dictionary
				if not farm_entry.is_empty():
					var farm_spot: Vector3 = farm_entry["position"] as Vector3
					var near: Vector2 = Vector2(node.global_position.x * S - farm_spot.x, node.global_position.y * S - farm_spot.z)
					if absf(near.x) < 7.0 and absf(near.y) < 7.0:
						job = _farm_job(node.data.workplace_id, int(id))
			if not job.is_empty() or rig.has("off"):
				var goal: Vector2 = node.global_position
				if not job.is_empty():
					var spot3: Vector3 = job["pos"] as Vector3
					goal = Vector2(spot3.x, spot3.z) / S
				var here: Vector2 = rig.get("off", node.global_position) as Vector2
				var offset: Vector2 = goal - here
				if offset.length() > 3.0:
					here += offset.normalized() * minf(offset.length(), 75.0 * delta)
					shown_velocity = offset.normalized() * 75.0
				else:
					here = goal
					shown_velocity = Vector2.ZERO
					if not job.is_empty():
						rig["yaw"] = PI
						rig["tool_override"] = String(job["tool"])
						shown_activity = GameEnums.Activity.GATHERING
						if randf() < delta * 0.7:
							_effects.burst("dust", Vector3(here.x * S, 0.15, here.y * S), 0.35)
				shown_position = here
				if job.is_empty() and shown_velocity == Vector2.ZERO:
					rig.erase("off")
				else:
					rig["off"] = here
		if bool(rig.get("strike_fire", false)):
			rig["strike_fire"] = false
			if _effects != null and shown_visible:
				var chip_spot := Vector3(shown_position.x * S, 0.6, shown_position.y * S) + Vector3(sin(float(rig["yaw"])), 0.0, cos(float(rig["yaw"]))) * 0.7
				_effects.burst("debris", chip_spot, 0.7)
				_effects.burst("dust", chip_spot, 0.6)
		if node.data.activity == GameEnums.Activity.BUILDING and node.data.current_task != null and node.data.current_task.type == GameEnums.TaskType.BUILD and node.velocity == Vector2.ZERO:
			# Builders stand at the wall facing the site, hammering; chips fly with each blow.
			var site_entry: Dictionary = _building_nodes.get(node.data.current_task.target_id, {}) as Dictionary
			if not site_entry.is_empty():
				var site_pos: Vector3 = site_entry["position"] as Vector3
				var to_site := Vector3(site_pos.x - shown_position.x * S, 0.0, site_pos.z - shown_position.y * S)
				rig["yaw"] = atan2(to_site.x, to_site.z)
				rig["strike"] = float(rig.get("strike", randf())) - delta
				if float(rig["strike"]) <= 0.0:
					rig["strike"] = 0.8 + randf() * 0.4
					if _effects != null and shown_visible:
						var forward := Vector3(sin(float(rig["yaw"])), 0.0, cos(float(rig["yaw"])))
						_effects.burst("debris", Vector3(shown_position.x * S, 0.9, shown_position.y * S) + forward * 0.8, 0.4)
		_apply_life_look(rig, node, id, shown_velocity)
		if node.data.inside_id >= 0 and node.data.inside_id == _inspect_id:
			# Cut-away house: the sleeper is drawn in bed.
			var bed: Vector2 = _bed_spot(_inspect_id, int(id))
			if bed.x != INF:
				shown_position = bed
				shown_visible = true
				shown_velocity = Vector2.ZERO
				rig["yaw"] = 0.0
		_pose_person(rig, shown_position, shown_velocity, shown_visible, node.is_selected(), held, shown_activity, delta)
		if node.data != null and node.data.life_stage == GameEnums.LifeStage.CHILD:
			(rig["root"] as Node3D).scale *= CHILD_SCALE
		if post_system != null and post_system.where.has(int(id)):
			(rig["root"] as Node3D).position.y += post_system.height_of(int(id))
		_apply_combat_pose(rig, ("soldier:%d" if military_system.is_soldier(int(id)) else "villager:%d") % int(id), delta)
		_apply_flinch(rig, node.data.health, delta)
		_update_bar(rig, node.is_selected() or _hover_key == "p:%d" % id, node.data.health / 100.0)
	_people_synced = true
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
		if raider.kind == "fort":
			var fort_style: Dictionary = _rival_style(int(id))
			var fort_key: String = "%s:%d" % [String(fort_style["civ"]), int(fort_style["stage"])]
			if not rig.is_empty() and String(rig.get("civ_key", fort_key)) != fort_key:
				# The lord has advanced a stage: the stronghold is rebuilt in the next one.
				(rig["root"] as Node3D).queue_free()
				rig = {}
				_enemy_people.erase(id)
			if rig.is_empty():
				rig = Models3D.build_fort(String(fort_style["civ"]), int(fort_style["stage"]))
				rig["civ_key"] = fort_key
				_enemy_people[id] = rig
				_people_root.add_child(rig["root"] as Node3D)
			if rig.get("placed_at", Vector2(INF, INF)) != raider.global_position or int(rig.get("placed_epoch", -1)) != _terrain_epoch:
				rig["placed_at"] = raider.global_position
				rig["placed_epoch"] = _terrain_epoch
				(rig["root"] as Node3D).position = Vector3(raider.global_position.x * S, ground_y(raider.global_position.x * S, raider.global_position.y * S), raider.global_position.y * S)
			_update_bar(rig, true, raider.health / maxf(1.0, raider.max_health))
			continue
		if raider.is_siege():
			if rig.is_empty():
				rig = Models3D.build_siege(raider.kind)
				rig["last"] = raider.global_position
				rig["yaw"] = 0.0
				_enemy_people[id] = rig
				_people_root.add_child(rig["root"] as Node3D)
			var siege_root: Node3D = rig["root"] as Node3D
			var siege_last: Vector2 = rig.get("last", raider.global_position)
			var siege_move: Vector2 = raider.global_position - siege_last
			if siege_move.length() > 0.05:
				rig["yaw"] = lerp_angle(float(rig["yaw"]), atan2(siege_move.x, siege_move.y), clampf(delta * 4.0, 0.0, 1.0))
			rig["last"] = raider.global_position
			siege_root.position = Vector3(raider.global_position.x * S, ground_y(raider.global_position.x * S, raider.global_position.y * S), raider.global_position.y * S)
			siege_root.rotation.y = float(rig["yaw"])
			_animate_siege(rig, raider.kind, "%s:%d" % [raider.kind, int(id)], siege_move.length() > 0.05, delta)
			_update_bar(rig, raider.health < raider.max_health or _hover_key == "e:%d" % int(id), raider.health / maxf(1.0, raider.max_health))
			continue
		if raider.kind.begins_with("r_"):
			var structure_style: Dictionary = _rival_style(int(id))
			var structure_key: String = "%s:%d" % [String(structure_style["civ"]), int(structure_style["stage"])]
			if not rig.is_empty() and String(rig.get("civ_key", structure_key)) != structure_key:
				(rig["root"] as Node3D).queue_free()
				rig = {}
				_enemy_people.erase(id)
			if rig.is_empty():
				rig = Models3D.build_rival_structure(raider.structure_type(), String(structure_style["civ"]), int(structure_style["stage"]))
				_enemy_people[id] = rig
				_people_root.add_child(rig["root"] as Node3D)
				if _people_synced:
					_effects.burst("build", Vector3(raider.global_position.x * S, 0.5, raider.global_position.y * S), 1.0)
			var structure_root: Node3D = rig["root"] as Node3D
			# Rival buildings do not move: place and scale them again only when something changed, and skip the
			# ones far outside the view once they have been placed.
			if rig.has("placed_at") and not in_animation_range(raider.global_position.distance_to(_view_center), _shown_zoom, 1.6) and raider.health >= raider.max_health and raider.build_progress >= 1.0:
				continue
			if rig.get("placed_at", Vector2(INF, INF)) != raider.global_position or int(rig.get("placed_epoch", -1)) != _terrain_epoch:
				rig["placed_at"] = raider.global_position
				rig["placed_epoch"] = _terrain_epoch
				structure_root.position = Vector3(raider.global_position.x * S, ground_y(raider.global_position.x * S, raider.global_position.y * S), raider.global_position.y * S)
			if not is_equal_approx(float(rig.get("placed_progress", -1.0)), raider.build_progress):
				rig["placed_progress"] = raider.build_progress
				structure_root.scale = Vector3(1.0, lerpf(0.3, 1.0, clampf(raider.build_progress, 0.0, 1.0)), 1.0)
			_update_bar(rig, raider.build_progress < 1.0 or raider.health < raider.max_health or _hover_key == "e:%d" % int(id), raider.health / maxf(1.0, raider.max_health))
			continue
		if rig.is_empty() and raider.kind == "wolf":
			rig = Models3D.build_wolf()
			if not rig.is_empty():
				rig["last"] = raider.global_position
				rig["yaw"] = 0.0
				rig["moving"] = false
				_enemy_people[id] = rig
				_people_root.add_child(rig["root"] as Node3D)
		if rig.is_empty():
			# Fighters wear and carry what their role says: archers a bow, raiders a spear,
			# defenders spear and shield; all tinted red so they read as the enemy.
			var fighter: String = "raider"
			if raider.kind == "raider_archer" or raider.kind == "wall_archer":
				fighter = "archer"
			elif raider.kind == "defender" or ["shield", "heavy", "spearman"].has(raider.role):
				fighter = "soldier"
			rig = Models3D.build_person("builder" if raider.kind == "peasant" else ("merchant" if raider.kind == "caravan" else fighter), int(id))
			if raider.kind != "peasant" and raider.kind != "caravan":
				var role_look: Dictionary = UnitRoles.stats(raider.role) if raider.role != "" else {}
				# The role shows in size and colour: big steel-grey heavies, golden riders, pale shield men.
				Models3D.tint_team(rig["root"] as Node3D, role_look.get("tint", Color(1.0, 0.62, 0.55)) as Color)
				(rig["root"] as Node3D).scale *= float(role_look.get("scale", 1.0))
				var unit_civ: String = String(rival_unit_civ_probe.call(int(id))) if rival_unit_civ_probe.is_valid() else ""
				if unit_civ != "":
					# Each civilization's soldiers wear its own colours.
					var look: Dictionary = Civilizations.info(unit_civ).get("army_look", {}) as Dictionary
					Models3D.dye_cloth(rig["root"] as Node3D, Color(String(look.get("tunic", "#a02a24"))), 0.8)
					Models3D.add_civ_outfit(rig, unit_civ, int(id), true)
					Models3D.add_civ_gear(rig, unit_civ)
			if raider.role == UnitRoles.LIGHT_CAVALRY or raider.role == UnitRoles.HEAVY_CAVALRY:
				Models3D.mount_horse(rig, Color("#7a5236") if raider.role == UnitRoles.LIGHT_CAVALRY else Color("#3a2e2a"))
			rig["profession"] = fighter
			rig["phase"] = 0.0
			rig["yaw"] = 0.0
			_enemy_people[id] = rig
			_people_root.add_child(rig["root"] as Node3D)
			if _people_synced:
				_effects.burst("dust", Vector3(raider.global_position.x * S, 0.2, raider.global_position.y * S), 0.8)
		# The simulation moves enemies in steps, so frame-to-frame motion alternates between nothing
		# and a jump: that made legs shake. Glide the drawn position toward the simulated one and
		# smooth the speed that drives the walk cycle.
		var shown: Vector2 = rig.get("shown", raider.global_position)
		var glide: Vector2 = shown.lerp(raider.global_position, 1.0 - exp(-delta * 9.0))
		if glide.distance_to(raider.global_position) > 160.0:
			glide = raider.global_position
		var raw_velocity: Vector2 = (glide - shown) / maxf(0.0001, delta)
		var velocity: Vector2 = (rig.get("smooth_velocity", Vector2.ZERO) as Vector2).lerp(raw_velocity, 1.0 - exp(-delta * 8.0))
		rig["shown"] = glide
		rig["smooth_velocity"] = velocity
		rig["last"] = raider.global_position
		if bool(rig.get("wolf", false)):
			var wolf_root: Node3D = rig["root"] as Node3D
			wolf_root.position = Vector3(glide.x * S, ground_y(glide.x * S, glide.y * S), glide.y * S)
			var running: bool = velocity.length() > 6.0
			if running:
				rig["yaw"] = lerp_angle(float(rig["yaw"]), atan2(velocity.x, velocity.y), clampf(delta * 8.0, 0.0, 1.0))
			wolf_root.rotation.y = float(rig["yaw"])
			if running != bool(rig["moving"]):
				rig["moving"] = running
				Models3D.play_any(rig["model"] as Node, ["gallop", "walk"] if running else ["idle"])
			_update_bar(rig, _hover_key == "e:%d" % int(id), raider.health / maxf(1.0, raider.max_health))
			continue
		if raider.kind == "caravan":
			rig["profession"] = "merchant"
			_pose_person(rig, glide, velocity, true, false, raider.job, GameEnums.Activity.MOVING, delta)
			_update_bar(rig, raider.health < raider.max_health or _hover_key == "e:%d" % int(id), raider.health / maxf(1.0, raider.max_health))
			continue
		if raider.kind == "peasant":
			var peasant_job: String = {"build": "builder", "repair": "builder", "rebuild": "builder", "wood": "woodcutter", "stone": "stone_miner", "food": "farmer"}.get(raider.job, "farmer")
			rig["profession"] = peasant_job
			var peasant_activity: int = GameEnums.Activity.MOVING
			if raider.working:
				peasant_activity = GameEnums.Activity.BUILDING if raider.job == "build" or raider.job == "repair" or raider.job == "rebuild" else GameEnums.Activity.GATHERING
			_pose_person(rig, glide, velocity, true, false, raider.job if raider.carrying else "", peasant_activity, delta)
			_update_bar(rig, raider.health < raider.max_health or _hover_key == "e:%d" % int(id), raider.health / maxf(1.0, raider.max_health))
			continue
		_pose_person(rig, glide, velocity, true, false, "", GameEnums.Activity.MOVING, delta)
		if bool(rig.get("mounted", false)):
			Models3D.animate_horse(rig, _time, velocity.length())
		if raider.on_wall:
			(rig["root"] as Node3D).position.y = raider.perch + ground_y(glide.x * S, glide.y * S)
		_apply_combat_pose(rig, "raider:%d" % int(id), delta)
		_apply_flinch(rig, raider.health, delta)
		_update_bar(rig, _hover_key == "e:%d" % int(id), raider.health / maxf(1.0, raider.max_health))
	# Fog of war: hide what the player has not seen.
	for id: Variant in _enemy_people.keys():
		var fogged: Raider = military_system.enemies.get(id) as Raider
		if fogged != null:
			((_enemy_people[id] as Dictionary)["root"] as Node3D).visible = fogged.visible
	for id: Variant in _enemy_people.keys():
		if not seen.has(id):
			if bool((_enemy_people[id] as Dictionary).get("structure", false)):
				var gone: Node3D = (_enemy_people[id] as Dictionary)["root"] as Node3D
				_effects.burst("debris", gone.position + Vector3(0, 1.0, 0), 1.6)
				_effects.burst("dust", gone.position + Vector3(0, 0.4, 0), 1.6)
				gone.queue_free()
				_dying.erase("e:%d" % int(id))
				_enemy_people.erase(id)
				continue
			_retire_rig(_enemy_people[id], _dying.has("e:%d" % int(id)))
			_dying.erase("e:%d" % int(id))
			_enemy_people.erase(id)


## Posture and held things from the villager's daily-life state; sounds on each change.
func _apply_life_look(rig: Dictionary, node: Villager, id: Variant, velocity: Vector2) -> void:
	var data: VillagerData = node.data
	var base: String = ""
	var arm: String = ""
	var tool_name: String = ""
	var face_fire: bool = false
	if velocity.length() <= 4.0:
		match data.life_state:
			DailyLifeSystem.SLEEPING:
				base = "lie"
			DailyLifeSystem.EATING:
				arm = "eat"
				tool_name = "bread"
				face_fire = true
			DailyLifeSystem.DRINKING:
				arm = "drink"
				tool_name = "cup"
			DailyLifeSystem.AT_FIRE:
				face_fire = true
				match data.pose:
					"sit":
						base = "sit"
					"talk":
						arm = "talk"
					"warm":
						arm = "warm"
	if tool_name == "" and data.held.begins_with("water"):
		tool_name = "bucket"
	rig["life_base"] = base
	rig["life_arm"] = arm
	rig["life_tool"] = tool_name
	if face_fire and daily_life != null and daily_life.has_fire_pit():
		var to_fire: Vector2 = daily_life.fire_pit_position - node.global_position
		if to_fire.length() > 1.0:
			rig["yaw"] = lerp_angle(float(rig["yaw"]), atan2(to_fire.x, to_fire.y), 0.2)
	var previous: String = String(rig.get("life_seen", ""))
	if previous != data.life_state:
		rig["life_seen"] = data.life_state
		if sfx != null and node.visible and data.inside_id < 0:
			var at: Vector2 = node.global_position
			match data.life_state:
				DailyLifeSystem.EATING:
					sfx.play("munch", sfx.distance_db(at) - 10.0)
				DailyLifeSystem.DRINKING:
					sfx.play("gulp", sfx.distance_db(at) - 10.0)
				DailyLifeSystem.TO_STORE_WATER:
					sfx.play("bucket", sfx.distance_db(at) - 8.0)
	if data.life_state == DailyLifeSystem.SLEEPING and data.inside_id == _inspect_id and sfx != null and _time >= float(rig.get("snore_at", 0.0)):
		rig["snore_at"] = _time + randf_range(3.0, 6.0)
		sfx.play("snore", -10.0)


const LIFE_SIT_DROP: float = 0.43


## Poses the skeleton by hand (the model has no sit, eat or sleep clips). Returns true when it
## took over from the animation player this frame.
func _apply_life_pose(rig: Dictionary, root: Node3D, moving: bool) -> bool:
	var skeleton: Skeleton3D = rig.get("skeleton") as Skeleton3D
	var player: AnimationPlayer = rig.get("anim") as AnimationPlayer
	var base: String = String(rig.get("life_base", ""))
	var arm: String = String(rig.get("life_arm", ""))
	var wanted: bool = skeleton != null and not moving and (base != "" or arm != "")
	if not wanted:
		if bool(rig.get("posed", false)):
			rig["posed"] = false
			if skeleton != null:
				skeleton.reset_bone_poses()
			root.rotation.x = 0.0
			rig["clip"] = ""  # replay the animation
		return false
	rig["posed"] = true
	if player != null and player.is_playing():
		player.stop()
	skeleton.reset_bone_poses()
	var lying: bool = base == "lie"
	root.rotation.x = -PI * 0.5 if lying else 0.0
	if lying:
		root.position.y += 0.22 * PERSON_SCALE
	if base == "sit":
		_bone_move(skeleton, "hips", Vector3(0, -LIFE_SIT_DROP, 0))
		for side: String in ["L", "R"]:
			_bone_turn(skeleton, "thigh." + side, -90.0)
			_bone_turn(skeleton, "shin." + side, 90.0)
	elif lying:
		for side: String in ["L", "R"]:
			_bone_turn(skeleton, "upper_arm." + side, 8.0)
			_bone_turn(skeleton, "shin." + side, 12.0)
	var sway: float = sin(_time * 3.0 + float(rig["yaw"]) * 2.0)
	match arm:
		"eat", "drink":
			_bone_turn(skeleton, "upper_arm.R", -15.0)
			_bone_turn(skeleton, "forearm.R", -135.0 + (8.0 * sway if arm == "drink" else 4.0 * sway))
			_bone_turn(skeleton, "upper_arm.L", -10.0)
		"warm":
			_bone_turn(skeleton, "upper_arm.L", -50.0)
			_bone_turn(skeleton, "forearm.L", -10.0)
			_bone_turn(skeleton, "upper_arm.R", -50.0)
			_bone_turn(skeleton, "forearm.R", -10.0)
		"talk":
			_bone_turn(skeleton, "upper_arm.R", -45.0 - 20.0 * sway)
			_bone_turn(skeleton, "forearm.R", -50.0 + 15.0 * sway)
			_bone_turn(skeleton, "upper_arm.L", -10.0)
	if base == "sit" and arm == "":
		_bone_turn(skeleton, "upper_arm.L", -35.0)
		_bone_turn(skeleton, "upper_arm.R", -35.0)
		_bone_turn(skeleton, "forearm.L", -25.0)
		_bone_turn(skeleton, "forearm.R", -25.0)
	return true


func _bone_turn(skeleton: Skeleton3D, bone: String, degrees: float) -> void:
	var index: int = skeleton.find_bone(bone)
	if index < 0:
		return
	var rest: Quaternion = skeleton.get_bone_rest(index).basis.get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(index, rest * Quaternion(Vector3.RIGHT, deg_to_rad(degrees)))


func _bone_move(skeleton: Skeleton3D, bone: String, offset: Vector3) -> void:
	var index: int = skeleton.find_bone(bone)
	if index >= 0:
		skeleton.set_bone_pose_position(index, skeleton.get_bone_rest(index).origin + offset)


func _place_grip(rig: Dictionary) -> void:
	var attach: BoneAttachment3D = rig.get("attach") as BoneAttachment3D
	var grip: Node3D = rig.get("grip") as Node3D
	if attach != null and grip != null and attach.is_inside_tree():
		var hand: Basis = attach.global_transform.basis.orthonormalized()
		grip.global_transform = Transform3D(hand * Basis(Vector3.RIGHT, GRIP_TILT) * Basis.IDENTITY.scaled(Vector3.ONE * PERSON_SCALE), attach.global_transform.origin)


func _pose_person(
	rig: Dictionary, world_position: Vector2, velocity: Vector2, shown: bool,
	selected: bool, carried: String, activity: int, delta: float
) -> void:
	var root: Node3D = rig["root"] as Node3D
	var target := Vector3(world_position.x * S, ground_y(world_position.x * S, world_position.y * S), world_position.y * S)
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
		rig["phase"] = float(rig["phase"]) + delta * 9.0 * clampf(velocity.length() / 96.0, 0.4, 2.5)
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
	if not String(rig.get("tool_override", "")).is_empty():
		tool_name = String(rig["tool_override"])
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
	elif working and TRADE_POSES.has(tool_name):
		var trade: Dictionary = trade_pose(tool_name, _time + float(rig["yaw"]) * 0.7)
		arm_r.rotation.x = float(trade["arm_r"])
		arm_l.rotation.x = float(trade["arm_l"])
		arm_r.rotation.z = float(trade["arm_r_z"])
		lean = float(trade["lean"])
	elif working:
		var sway: float = sin(_time * 3.0 + float(rig["yaw"]))
		arm_r.rotation.x = -0.5 - 0.35 * sway
		arm_l.rotation.x = -0.3 + 0.2 * sway
		lean = 0.1
	else:
		arm_l.rotation.x = -swing * 0.8
		arm_r.rotation.x = swing * 0.8
	if not (working and TRADE_POSES.has(tool_name)):
		arm_r.rotation.z = 0.0
	(rig["body"] as Node3D).rotation.x = lean
	if rig.has("anim"):
		_play_person_animation(rig["anim"] as AnimationPlayer, moving, activity)


## Tools with their own working motion (fishing, picking fruit, herding), see `trade_pose`.
const TRADE_POSES: Array[String] = ["rod", "basket", "crook"]


## Arm angles for a trade tool at time `t`, repeating every few seconds:
##   rod    - wind the rod back, flick it forward to cast, hold it out, then reel in with small turns;
##   basket - reach up to a branch, pluck, then lower the fruit to the basket on the other arm;
##   crook  - lean on the crook and sweep the free arm out to turn the flock, then rest.
## Returns arm_r / arm_l (rotation.x), arm_r_z (sideways swing of the right arm) and body lean.
static func trade_pose(tool_name: String, t: float) -> Dictionary:
	match tool_name:
		"rod":
			var c: float = fposmod(t / 7.0, 1.0)
			if c < 0.2:  # wind back
				var k: float = c / 0.2
				return {"arm_r": lerpf(-0.8, -2.5, k), "arm_l": -0.5, "arm_r_z": 0.0, "lean": lerpf(0.05, -0.12, k)}
			if c < 0.3:  # cast
				var k2: float = (c - 0.2) / 0.1
				return {"arm_r": lerpf(-2.5, -0.9, k2), "arm_l": -0.5, "arm_r_z": 0.0, "lean": lerpf(-0.12, 0.2, k2)}
			if c < 0.65:  # wait, tiny twitches
				return {"arm_r": -0.9 + 0.04 * sin(t * 5.0), "arm_l": -0.45, "arm_r_z": 0.0, "lean": 0.08}
			var reel: float = (c - 0.65) / 0.35  # reel in
			return {"arm_r": -1.0, "arm_l": -0.6 + 0.35 * sin(reel * TAU * 3.0), "arm_r_z": 0.0, "lean": 0.05}
		"basket":
			var cycle: float = fposmod(t / 4.0, 1.0)
			if cycle < 0.35:  # reach up
				var up: float = cycle / 0.35
				return {"arm_r": lerpf(-0.4, -2.6, up), "arm_l": -0.7, "arm_r_z": 0.0, "lean": lerpf(0.0, -0.12, up)}
			if cycle < 0.5:  # pluck with a small tug
				return {"arm_r": -2.6 + 0.2 * sin((cycle - 0.35) * 60.0), "arm_l": -0.7, "arm_r_z": 0.0, "lean": -0.12}
			var down: float = (cycle - 0.5) / 0.5  # lower to the basket
			return {"arm_r": lerpf(-2.6, -0.5, smoothstep(0.0, 1.0, down)), "arm_l": -0.75, "arm_r_z": 0.0, "lean": lerpf(-0.12, 0.1, down)}
		"crook":
			var turn: float = fposmod(t / 6.0, 1.0)
			var sweep: float = smoothstep(0.55, 0.7, turn) * (1.0 - smoothstep(0.85, 1.0, turn))
			return {"arm_r": -0.35 - 0.9 * sweep, "arm_l": -0.25, "arm_r_z": -0.8 * sweep, "lean": 0.06 - 0.06 * sweep}
	return {"arm_r": -0.5, "arm_l": -0.3, "arm_r_z": 0.0, "lean": 0.1}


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
	var life_tool: String = String(rig.get("life_tool", ""))
	var posed_now: bool = not moving and (String(rig.get("life_base", "")) != "" or String(rig.get("life_arm", "")) != "")
	if (life_tool != "" or posed_now) and carried.is_empty():
		_show_tool(rig, life_tool)  # off-duty: no axe in hand
	var foot_ik: FootIk = rig.get("foot_ik") as FootIk
	if foot_ik != null:
		# Feet plant on the sloping ground at High quality and above (never while sitting or lying).
		foot_ik.ground = Callable(self, "ground_y")
		foot_ik.body_ground = root.position.y
		foot_ik.active = quality >= GraphicsQuality.HIGH and quality != GraphicsQuality.CUSTOM
	if rig.has("pilot") and _apply_life_pose(rig, root, moving):
		if foot_ik != null:
			foot_ik.active = false
		_place_grip(rig)
		return
	var wanted: String = "idle"
	var pilot: bool = rig.has("pilot")
	if int(rig.get("attack_frame", -10)) >= Engine.get_process_frames() - 3:
		wanted = ("shoot" if String(rig.get("profession", "")) == "archer" else "attack") if pilot else ("punch" if String(rig.get("profession", "")) == "archer" else "slash")
	elif moving:
		wanted = "run" if velocity.length() > 135.0 else "walk"
	elif working:
		if pilot:
			# The authored villager has a clip per job.
			wanted = {"axe": "chop", "pick": "mine", "hammer": "build"}.get(tool_name, "gather")
		else:
			wanted = "slash" if (tool_name == "axe" or tool_name == "pick") else "punch"
	_play_clip(rig, wanted)
	var clip_player: AnimationPlayer = rig.get("anim") as AnimationPlayer
	if working and clip_player != null:
		_work_effects(rig, root, tool_name, clip_player)
	if clip_player != null:
		# Feet keep pace with the ground: faster travel, faster stride.
		clip_player.speed_scale = clampf(velocity.length() / (150.0 if velocity.length() > 135.0 else 75.0), 0.6, 2.2) if moving else 1.0
	var attach: BoneAttachment3D = rig.get("attach") as BoneAttachment3D
	var grip: Node3D = rig.get("grip") as Node3D
	if attach != null and grip != null and attach.is_inside_tree():
		var hand: Basis = attach.global_transform.basis.orthonormalized()
		grip.global_transform = Transform3D(hand * Basis(Vector3.RIGHT, GRIP_TILT) * Basis.IDENTITY.scaled(Vector3.ONE * PERSON_SCALE), attach.global_transform.origin)


const GRIP_TILT: float = 0.0


## Chips, sparks or dust at the moment a swing lands: once per animation loop,
## in front of the worker.
func _work_effects(rig: Dictionary, root: Node3D, tool_name: String, player: AnimationPlayer) -> void:
	if _effects == null or not visible:
		return
	var length: float = maxf(0.2, player.current_animation_length)
	var position_in_clip: float = player.current_animation_position / length
	var previous: float = float(rig.get("fx_phase", 0.0))
	rig["fx_phase"] = position_in_clip
	var impact: float = 0.5
	if not ((previous < impact and position_in_clip >= impact) or position_in_clip < previous - 0.5 and impact <= position_in_clip):
		return
	var yaw: float = float(rig["yaw"])
	var spot: Vector3 = root.position + Vector3(sin(yaw), 0.0, cos(yaw)) * 1.0 + Vector3(0.0, 0.7, 0.0)
	match tool_name:
		"axe":
			if sfx != null:
				sfx.play("chop", sfx.distance_db(Vector2(spot.x, spot.z) / S) - 8.0)
			_effects.burst("chips", spot, 1.0)
		"pick":
			if sfx != null:
				sfx.play("clink", sfx.distance_db(Vector2(spot.x, spot.z) / S) - 8.0)
			_effects.burst("stone", spot, 1.0)
			_effects.burst("spark", spot, 0.7)
		"hammer":
			if sfx != null:
				sfx.play("hammer", sfx.distance_db(Vector2(spot.x, spot.z) / S) - 6.0)
			_effects.burst("spark", spot, 0.6)
			_effects.burst("dust", spot - Vector3(0, 0.5, 0), 0.4)

const CLIP_WORDS: Dictionary = {
	"idle": ["idle"], "walk": ["walk"], "run": ["run"], "slash": ["slash", "punch"], "punch": ["punch"],
	"death": ["death"], "attack": ["attack", "slash"], "shoot": ["shoot", "punch"], "chop": ["chop", "slash"], "mine": ["mine", "slash"],
	"build": ["build", "punch"], "gather": ["gather", "punch"],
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
	if Models3D.TRADE_TOOLS.has(profession):
		return String(Models3D.TRADE_TOOLS[profession])
	# Anyone building a site carries a hammer.
	return "hammer" if activity == GameEnums.Activity.BUILDING else ""


func _show_tool(rig: Dictionary, wanted: String) -> void:
	var tools: Dictionary = rig.get("tools", {})
	for key: Variant in tools.keys():
		(tools[key] as Node3D).visible = String(key) == wanted
	var held_items: Dictionary = rig.get("held_items", {})
	for key: Variant in held_items.keys():
		(held_items[key] as Node3D).visible = String(key) == wanted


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


## Ambient light for each age: dawn-warm for the first, cooler and brighter as the realm grows.
const AGE_LIGHT: Array[Color] = [Color("#d6cdb2"), Color("#d8d2b8"), Color("#e0d4b0"), Color("#d4d8e0"), Color("#e6dcc4")]
var age_light_index: int = 0
var celebration_left: float = 0.0


func _on_age_celebrated(index: int) -> void:
	age_light_index = clampi(index, 0, AGE_LIGHT.size() - 1)
	if world_environment != null and world_environment.environment != null:
		world_environment.environment.ambient_light_color = AGE_LIGHT[age_light_index]
	celebration_left = 3.0
	_celebrate_age()


## Sparkle bursts rise from the keep a few times over three seconds.
func _celebrate_age() -> void:
	if _effects == null or military_system == null:
		return
	var at: Vector2 = military_system.get_keep_position()
	for n: int in range(4):
		var angle: float = TAU * float(n) / 4.0
		var place := Vector3(at.x * S + cos(angle) * 2.5, 2.5, at.y * S + sin(angle) * 2.5)
		_effects.burst("sparkle", place, 2.0)
	_effects.burst("sparkle", Vector3(at.x * S, 5.0, at.y * S), 3.0)


func _on_attack(kind: String, attacker_id: int, target_position: Vector2) -> void:
	_attacks["%s:%d" % [kind, attacker_id]] = {"target": target_position, "left": ATTACK_SECONDS}
	if _effects != null and visible:
		_effects.burst("hit", Vector3(target_position.x * S, 0.9, target_position.y * S), 1.0)


## Ram beam thrusts forward on each blow; catapult arm snaps up and falls back; wheels rumble when rolling.
func _animate_siege(rig: Dictionary, kind: String, key: String, moving_now: bool, delta: float) -> void:
	var part: Node3D = rig.get("moving", null) as Node3D
	if part == null:
		return
	var attack: Dictionary = _attacks.get(key, {})
	var swing: float = 0.0
	if not attack.is_empty():
		swing = sin(clampf(1.0 - float(attack["left"]) / ATTACK_SECONDS, 0.0, 1.0) * PI)
		if swing > 0.9 and not bool(rig.get("struck", false)) and _effects != null:
			rig["struck"] = true
			var root: Node3D = rig["root"] as Node3D
			var ahead: Vector3 = root.position + Vector3(sin(root.rotation.y), 0.0, cos(root.rotation.y)) * 2.2
			_effects.burst("debris" if kind == "ram" else "dust", ahead + Vector3(0, 0.6, 0), 0.8)
			if sfx != null:
				sfx.play("thud", sfx.distance_db(Vector2(ahead.x, ahead.z) / S))
		elif swing < 0.2:
			rig["struck"] = false
	if kind == "ram":
		part.position.z = swing * 0.9
	else:
		part.rotation.x = -swing * 1.1
	var root_node: Node3D = rig["root"] as Node3D
	root_node.position.y += sin(_time * 14.0) * 0.03 if moving_now else 0.0


const FLINCH_SECONDS: float = 0.25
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


## A hit makes the figure recoil: the body snaps back and eases upright over a quarter second.
## The whole body pivot tilts, so skinned (authored) rigs recoil too.
func _apply_flinch(rig: Dictionary, health: float, delta: float) -> void:
	var previous: float = float(rig.get("health_seen", health))
	rig["health_seen"] = health
	if health < previous - 0.5:
		rig["flinch"] = FLINCH_SECONDS
	var left: float = float(rig.get("flinch", 0.0))
	if left <= 0.0 or not rig.has("body"):
		return
	left = maxf(0.0, left - delta)
	rig["flinch"] = left
	var recoil: float = sin(left / FLINCH_SECONDS * PI)
	var body: Node3D = rig["body"] as Node3D
	body.rotation.x = -0.4 * recoil
	body.position.z -= 0.12 * recoil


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
		_trail_timer -= delta
		if _trail_timer <= 0.0 and _effects != null:
			_trail_timer = 0.05
			_effects.burst("trail", node.position, 0.6)
		var heading: Vector3 = goal - before
		if heading.length() > 0.01:
			node.look_at(node.position + heading, Vector3.UP)
	for id: Variant in _arrow_nodes.keys():
		if not alive.has(id):
			((_arrow_nodes[id] as Dictionary)["node"] as Node3D).queue_free()
			_arrow_nodes.erase(id)


## While placing a quarry or mine, a pulsing ring marks every matching deposit.
func _update_deposit_marks(active_id: String) -> void:
	var wanted: String = ""
	if not active_id.is_empty():
		var def: BuildingDefinition = definitions.get(active_id, null) as BuildingDefinition
		if def != null:
			wanted = def.requires_deposit
	if _marks_ore != wanted or (not wanted.is_empty() and _marks_dirty):
		_marks_ore = wanted
		_marks_dirty = false
		if _deposit_marks != null:
			_deposit_marks.queue_free()
			_deposit_marks = null
		if not wanted.is_empty() and world_manager != null:
			_deposit_marks = Node3D.new()
			add_child(_deposit_marks)
			for node: ResourceNode in world_manager.get_all_stones():
				if node.resource_id != wanted or node.is_depleted():
					continue
				var ring := MeshInstance3D.new()
				var disc := CylinderMesh.new()
				disc.top_radius = 2.6
				disc.bottom_radius = 2.6
				disc.height = 0.04
				ring.mesh = disc
				ring.material_override = _mark_material
				ring.position = Vector3((float(node.cell.x) + 0.5) * grid.cell_size * S, 0.14, (float(node.cell.y) + 0.5) * grid.cell_size * S)
				_deposit_marks.add_child(ring)
	if _deposit_marks != null:
		_mark_material.albedo_color.a = 0.5 + 0.25 * sin(_time * 4.0)


## A thin ring showing the reach of a selected (or about to be placed) tower.
func _update_range_ring() -> void:
	var reach: float = 0.0
	var centre := Vector2.ZERO
	if placement_manager != null and not placement_manager.active_definition_id.is_empty():
		var placing: BuildingDefinition = definitions.get(placement_manager.active_definition_id, null) as BuildingDefinition
		if placing != null and placing.attack_range > 0.0:
			reach = defense_system.range_of(placing) if defense_system != null else placing.attack_range
			var cells: Vector2i = placement_manager.footprint
			centre = grid.cell_to_world_top_left(placement_manager.hover_cell) + Vector2(cells) * grid.cell_size * 0.5
	elif building_manager != null and _selected_building_id >= 0:
		var instance: BuildingInstance = building_manager.get_instance(_selected_building_id)
		var chosen: BuildingDefinition = definitions.get(instance.definition_id, null) as BuildingDefinition if instance != null else null
		if chosen != null and chosen.attack_range > 0.0:
			reach = defense_system.range_of(chosen) if defense_system != null else chosen.attack_range
			centre = grid.cell_to_world_top_left(instance.origin) + Vector2(chosen.footprint) * grid.cell_size * 0.5
	if reach <= 0.0:
		if _range_ring != null:
			_range_ring.visible = false
		return
	if _range_ring == null:
		_range_ring = MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.98
		torus.outer_radius = 1.0
		torus.rings = 64
		torus.ring_segments = 4
		_range_ring.mesh = torus
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = Color(1.0, 0.95, 0.6, 0.8)
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_range_ring.material_override = material
		_range_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_range_ring)
	_range_ring.visible = true
	var radius: float = reach * S
	_range_ring.scale = Vector3(radius, 1.0, radius)
	_range_ring.position = Vector3(centre.x * S, 0.2, centre.y * S)


func _update_ghost() -> void:
	_update_range_ring()
	_update_deposit_marks("" if placement_manager == null else placement_manager.active_definition_id)
	if placement_manager == null or placement_manager.active_definition_id.is_empty():
		_ghost.visible = false
		_clear_ghost_model()
		return
	var definition: BuildingDefinition = definitions.get(placement_manager.active_definition_id, null) as BuildingDefinition
	if definition == null:
		_ghost.visible = false
		_clear_ghost_model()
		return
	var cells: Vector2i = placement_manager.footprint
	var top_left: Vector2 = grid.cell_to_world_top_left(placement_manager.hover_cell)
	var center: Vector2 = top_left + Vector2(cells) * grid.cell_size * 0.5
	var tint: Color = Color(0.3, 0.9, 0.35, 0.42) if placement_manager.valid else Color(0.95, 0.25, 0.22, 0.45)
	var ground: float = ground_y(center.x * S, center.y * S)
	_ghost.visible = true
	# The footprint stays a thin coloured plate (green fits, red does not); the building itself
	# is previewed as the real model, so you see what you are about to place.
	_ghost.scale = Vector3(float(cells.x) * Models3D.CELL, 0.08, float(cells.y) * Models3D.CELL)
	_ghost.position = Vector3(center.x * S, 0.04 + ground, center.y * S)
	_ghost_material.albedo_color = tint
	_update_ghost_model(definition.id, cells, Vector3(center.x * S, ground, center.y * S), placement_manager.valid)


func _clear_ghost_model() -> void:
	if _ghost_model != null:
		_ghost_model.queue_free()
		_ghost_model = null
		_ghost_key = ""


func _update_ghost_model(definition_id: String, cells: Vector2i, at: Vector3, valid: bool) -> void:
	var level: int = building_manager.level_of(definition_id) if building_manager != null else 1
	var key: String = "%s:%d:%d:%d:%d:%s:%d" % [definition_id, cells.x, cells.y, placement_manager.rotation, level, player_civ, civ_stage()]
	var recolour: bool = false
	if key != _ghost_key or _ghost_model == null:
		recolour = true
		_clear_ghost_model()
		var built: Dictionary = Models3D.build_building(definition_id, Models3D.unrotated_cells(definition_id, cells, placement_manager.rotation), level, placement_manager.rotation, false, -1, kit_civ(), civ_stage())
		var model: Node3D = built.get("root", null) as Node3D
		if model == null:
			return
		Models3D.orient(model, definition_id, placement_manager.rotation)
		_ghost_model = Node3D.new()
		_ghost_model.name = "GhostModel"
		_ghost_model.add_child(model)
		_ghost_key = key
		for mesh: Node in model.find_children("*", "MeshInstance3D", true, false):
			(mesh as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_ghost_model)
	_ghost_model.position = at
	if _ghost_valid != valid or _ghost_overlay == null:
		recolour = true
		_ghost_valid = valid
		if _ghost_overlay == null:
			_ghost_overlay = StandardMaterial3D.new()
			_ghost_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_ghost_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ghost_overlay.albedo_color = Color(0.35, 0.95, 0.4, 0.22) if valid else Color(1.0, 0.25, 0.2, 0.32)
	if recolour:
		for mesh: Node in _ghost_model.find_children("*", "MeshInstance3D", true, false):
			(mesh as MeshInstance3D).material_overlay = _ghost_overlay


func _hash01(x: int, y: int, salt: int) -> float:
	var value: int = (x * 73856093) ^ (y * 19349663) ^ (salt * 83492791)
	value = (value ^ (value >> 13)) * 1274126177
	value = value ^ (value >> 16)
	return float(value & 0xFFFF) / 65535.0


## Territory border: a soft ribbon in the player's colour laid along the contour of the claimed
## ground. It is rebuilt only when the territory or the colour changes.
func _update_territory_border() -> void:
	if territory == null or grid == null:
		return
	territory.update()
	if territory.version == _territory_version and player_color == _territory_color and _territory_mesh != null:
		return
	_territory_version = territory.version
	_territory_color = player_color
	if _territory_mesh == null:
		_territory_mesh = MeshInstance3D.new()
		_territory_mesh.name = "TerritoryBorder"
		_territory_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var shader := Shader.new()
		shader.code = TERRITORY_SHADER
		var material := ShaderMaterial.new()
		material.shader = shader
		material.render_priority = 20
		_territory_mesh.material_override = material
		add_child(_territory_mesh)
	_territory_mesh.mesh = _territory_ribbon()


## The border is a dashed line whose dashes march along it (UV.x is the distance along the contour).
const TERRITORY_SHADER: String = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
uniform float dash_length = 4.5;
uniform float speed = 0.45;
void fragment() {
	float phase = fract(UV.x / dash_length - TIME * speed);
	float dash = smoothstep(0.0, 0.07, phase) * (1.0 - smoothstep(0.5, 0.57, phase));
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a * dash;
}
"""


func _territory_ribbon() -> ArrayMesh:
	var colour := Color(String(Models3D.PLAYER_COLORS[clampi(player_color, 0, Models3D.PLAYER_COLORS.size() - 1)]["color"])).lightened(0.25)
	var cell_world: float = grid.cell_size * S
	var vertices := PackedVector3Array()
	var colours := PackedColorArray()
	var indices := PackedInt32Array()
	var half: float = 0.7 * cell_world  # ribbon half-width
	var uvs := PackedVector2Array()
	var travelled: float = 0.0
	const SUBDIVISIONS: int = 4
	for segment: Array in territory.segments:
		var whole_a: Vector2 = (segment[0] as Vector2) * cell_world
		var whole_b: Vector2 = (segment[1] as Vector2) * cell_world
		if (whole_b - whole_a).length() < 0.0001:
			continue
		# Short pieces let the ribbon follow hills; every vertex is draped on the terrain.
		for piece: int in range(SUBDIVISIONS):
			var a: Vector2 = whole_a.lerp(whole_b, float(piece) / float(SUBDIVISIONS))
			var b: Vector2 = whole_a.lerp(whole_b, float(piece + 1) / float(SUBDIVISIONS))
			var along: Vector2 = b - a
			var normal: Vector2 = Vector2(-along.y, along.x).normalized() * half
			var base: int = vertices.size()
			var starts: float = travelled
			travelled += along.length()
			# outer edge fades out, the centre line is solid, the inner edge fades out again
			for point: Vector2 in [a, b]:
				var u: float = starts if point == a else travelled
				for lateral: int in range(3):
					var side: float = 1.0 - float(lateral)
					var px: float = point.x + normal.x * side
					var pz: float = point.y + normal.y * side
					uvs.append(Vector2(u, float(lateral) * 0.5))
					vertices.append(Vector3(px, ground_y(px, pz) + 0.14, pz))
					colours.append(Color(colour.r, colour.g, colour.b, 0.95 if lateral == 1 else 0.0))
			# vertices: 0 a+n, 1 a, 2 a-n, 3 b+n, 4 b, 5 b-n
			for quad: Array in [[0, 1, 4, 3], [1, 2, 5, 4]]:
				indices.append_array(PackedInt32Array([base + quad[0], base + quad[1], base + quad[2], base + quad[0], base + quad[2], base + quad[3]]))
	var mesh := ArrayMesh.new()
	if vertices.is_empty():
		return mesh
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


var _wind_clock: float = 0.0
var _wind_angle: float = 0.35
var _wind_smooth: float = 0.6


## Wind for the vegetation shaders: a slowly turning direction, gusts that come and go, and
## stronger wind in rain and storms. Parameters are pushed a few times a second.
func _update_wind(delta: float) -> void:
	_wind_clock += delta
	if _wind_clock < 0.25:
		return
	var step: float = _wind_clock
	_wind_clock = 0.0
	_wind_angle += step * 0.02
	var base: float = 0.55 + 0.2 * sin(_time * 0.07) + 0.12 * sin(_time * 0.31 + 1.3)
	match _weather_id:
		"storm":
			base += 0.9
		"rain", "snow":
			base += 0.3
		"drought":
			base -= 0.15
	_wind_smooth = lerpf(_wind_smooth, maxf(0.05, base), clampf(step * 0.8, 0.0, 1.0))
	Models3D.set_wind(Vector2(cos(_wind_angle), sin(_wind_angle)), _wind_smooth)


## Finished construction techs (masonry, lime mortar) make the walls of every building cleaner.
func set_tech_tier(tier: int) -> void:
	if tier == tech_tier:
		return
	tech_tier = tier
	if building_manager == null:
		return
	for id: Variant in _building_nodes.keys():
		var instance: BuildingInstance = building_manager.get_instance(int(id))
		var definition: BuildingDefinition = building_manager.get_definition(instance.definition_id) if instance != null else null
		var entry: Dictionary = _building_nodes[id]
		if definition != null and entry.has("root"):
			Models3D.set_wall_style(entry["root"] as Node3D, _wall_style_of(instance, definition), _wall_level_of(instance))
